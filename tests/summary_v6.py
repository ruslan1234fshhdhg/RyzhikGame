"""Run compare_v6.gd first. All inputs are local gameplay simulations."""
from pathlib import Path
import json
from statistics import mean
import csv

def rows(name):
    return json.loads(Path(f"builds/v6-{name}.json").read_text(encoding="utf-8"))

def dist(values):
    values = sorted(values)
    return [values[int((len(values)-1)*q)] for q in (.1,.5,.9)]

def unique(group):
    return list({(x[0],str(x[7])):x for x in group}.values())

def fixed():
    traces = rows('fixed')
    print("Unique prefix/gesture pairs",len(traces))
    for k,model in enumerate("ABC"):
        points = [x[4][k] for x in traces]
        long = [x[4][k] for x in traces if x[1]>=8]
        pairs = [(x[5][k],x[4][k]) for x in traces if x[5]]
        reverse = [abs(x[6][k]-x[4][k]) for x in traces]
        other = [abs(x[7][k]-x[4][k]) for x in traces]
        print(model,"p10/50/90",dist(points),"mean",round(mean(points),1),"long",len(long),round(mean(long),1),
              "prefix",len(pairs),[sum(b*f<a for a,b in pairs) for f in (2,4)],
              "abs reverse",round(mean(reverse),1),"change refill",sum(bool(x) for x in other),round(mean(other),1),
              "line %",round(100*sum(x[3] for x in traces)/sum(points),2))

def games():
    table = rows('games')
    for model in "ABC":
        group = [x for x in table if x[1]==model]
        print(model, "played",len(group))
        for mode in ['random','mix','bots','refill']:
            sub = [x for x in group if (x[2]==mode or mode=='bots' and x[2] not in ('random','mix','refill'))]
            if mode!='refill':
                sub = unique(sub)
            print(mode, [(sum(x[4] for x in sub if x[0]==i),sum(x[0]==i for x in sub)) for i in (1,2,3)],
                  dist([x[5] for x in sub]),round(mean(x[6] for x in sub if x[0]==2),2))
        real = unique([x for x in group if x[2]!='refill'])
        print("unique",len(real),sum(x[4] for x in real),dist([x[5] for x in real]))

def ratings():
    archive = json.loads(Path("docs/v5/winning-v5.json").read_text(encoding="utf-8"))
    data = rows("ratings")
    cases = [r for r in data if r['source']=='archive']
    assert len(cases)==283
    distinct = {}
    for r in cases:
        moves = archive[str(r['id'])][r['number']-1]['route'][:r['used6']]
        distinct[(r["id"],str(moves))] = r
    with Path("builds/v6-ratings.csv").open("w",encoding="utf-8",newline="") as out:
        writer = csv.DictWriter(out,fieldnames=data[0].keys(),lineterminator="\n")
        writer.writeheader()
        writer.writerows(data)

    def report(name,subset):
        print(name,len(subset),*[tuple(sum(r[k]==i for r in subset) for i in range(4))
             for k in ["old","score_only","stars"]],
             "higher",sum(r["stars"]>r["old"] for r in subset),
             "lower",sum(r["stars"]<r["old"] for r in subset))

    for i in (1,2,3):
        report(f"level {i}", [r for r in cases if r["id"]==i])
    report("all",cases)
    report("different V6 prefixes",list(distinct.values()))
    report("long", [r for r in cases if r["length"]>=8])
    report("strong", [r for r in cases if r["peak"]>=20])
    report("slow", [r for r in cases if r["used6"]>=7])
    report("small cascades", [r for r in cases if r["peak"]<15])
    report("random", [r for r in data if r["source"]=="random"])
    print("earlier",sum(r["used6"]<r["used5"] for r in cases))
    print("gained from bouquet",sum(r["stars"]>max(
            1+int(r["before"]>=[7500,11400,9200][r["id"]-1])+int(r["before"]>=[9800,13000,12000][r["id"]-1]),
            3 if r["combo"]>=20 and r["used6"]<=[8,7,7][r["id"]-1] else 0) for r in cases))

if __name__=="__main__":
    fixed()
    games()
    ratings()
