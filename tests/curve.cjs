// Сравнение независимых раскладок и пути через кампанию. Запуск из GodotProject.
const fs = require('node:fs')
const assert = require('node:assert/strict')
const read = file => fs.readFileSync(file, 'utf8')
const lines = file => read(file).split(/\r?\n/)
const levels = JSON.parse(read('levels/campaign.gd').split('const LEVELS = ')[1])
const data = levels.map(l => ({ id:l.id, name:l.title, tier:l.difficulty, moves:l.moves,
    trials:[[0,0],[0,0],[0,0]], marks:l.thresholds, help:0 }))
assert.equal(data.length, 100)
for (const part of [1,26,51,76]) {
    const log = lines('builds/play'+part+'.log')
    assert(log.some(l => l.startsWith('PASS campaign 2500 games')))
    for (const line of log.filter(l => l.startsWith('L '))) {
        const a = line.split(' ').map(Number)
        const row = data[a[1]-1]
        assert.equal(row.tier,a[10])
        assert.equal(row.trials[0][1],0)
        row.trials[0] = [a[2],100]
        row.trials[3] = [a[3],a[2]]
    }
}
for (const part of [101,131,161,191]) {
    const file = 'builds/curve'+part
    assert(!/ERROR|Assertion/.test(read(file+'.err')))
    const log = lines(file+'.log')
    assert(log.some(l => l.startsWith('PASS attempts 2500 ')))
    let id = 1, n = 0, count = 0
    for (const line of log.filter(l => l.startsWith('A '))) {
        const [,level,tier,retry,won,spawned,aid] = line.split(' ').map(Number)
        const row = data[id-1]
        assert.equal(level,id)
        assert.equal(tier,row.tier)
        assert.equal(retry,n)
        assert([0,1].includes(won))
        assert.equal(spawned,0, 'Лишние автоматические бутоны на старте')
        assert.equal(aid, n>=5 ? 4 : n>=3 ? 2 : 0)
        if (aid) row.help++
        for (const mode of n ? [2] : [1,2]) {
            row.trials[mode][0] += won
            row.trials[mode][1]++
        }
        count++
        n = won ? 0 : n+1
        if (won) id = id%100+1
    }
    assert.equal(count,2500)
}
const limits = [[85,95],[40,60],[15,30],[70,85]]
const independent = [[85,95],[48,55],[15,20],[70,85]]
const totals = [0,1,2].map(m => limits.map((range,t) =>
    data.filter(r => t===3 || r.tier===t)
        .reduce(([w,n],r) => [w+r.trials[m][0], n+r.trials[m][1]], [0,0])))
// Независимая выборка для доли трёх звёзд, отдельно от калибровки.
const stars = limits.map((_,t) => data.filter(d=>t===3||d.tier===t)
    .reduce(([w,n],d)=>[w+d.trials[3][0],n+d.trials[3][1]],[0,0]))
console.log('Three stars per victory',stars)
const template = read('tests/curve.html')
const json = JSON.stringify({data,totals:[...totals,stars],limits,independent}).replace(/</g,'\\u003c')
fs.writeFileSync('builds/curve.html',template.replace('/*RESULTS*/null',()=>json))
for (const [mode,groups] of totals.entries()) {
    for (const [t,[w,n]] of groups.entries()) {
        console.log(['Independent','First','All'][mode],t,w,n,(w*100/n).toFixed(2)+'%')
        const [low,high] = (mode===0 ? independent : limits)[t]
        assert(n>0 && w*100>=low*n && w*100<=high*n,'Проверьте баланс категории '+t+' в режиме '+mode)
    }
}
assert.equal(totals[0][3][1],10000)
assert.equal(totals[2][3][1],10000)
console.log('PASS curve')
