// Дополнительная сверка состояния каждого хода с распакованным оригиналом.
const assert=require('node:assert/strict'),fs=require('fs');
const G=require('../../OriginalMVP/Ryzhik-MVP/web/engine.js');
const lines=fs.readFileSync('builds/trace.jsonl','utf8').trim().split('\n');
let index=0;
function compare(g){
  assert.deepEqual(JSON.parse(lines[index++]),{...g,free:false});
}
for(let id=1;id<=20;id++) for(let n=0;n<100;n++){
  let g=G.start(id,n?13*n+id:1000+id);
  compare(g);
  while(g.moves&&G.left(g)){
    g=G.turn(g,n>74?G.options(g)[0]:G.hint(g)).g;
    compare(g)
  }
}
assert.equal(index,lines.length);
console.log('PASS',index,'states identical');
