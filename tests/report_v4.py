"""Rebuild V4 aggregate reports from completed Godot workers. Standard library only."""
import argparse
import csv
import json
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean, pstdev

OUT = Path("builds")
FOCUS = (1, 2, 3, 4, 9, 11, 15, 17)
POLICIES = ("random", "long", "goal", "energy", "LONG_ENDPOINT", "ENERGY_ENDPOINT")
TIERS = ("Обычный", "Сложный", "Суперсложный")


def save_csv(name, rows):
    with (OUT / name).open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def table(header, rows):
    result = ["", "| " + header + " |", "| " + " | ".join(["---"] * len(header.split("|"))) + " |"]
    return result + ["| " + " | ".join(map(str, r)) + " |" for r in rows] + [""]


def pct(n, d):
    return f"{100*n/d:.2f}%" if d else "—"


def num(n, d=1):
    return f"{n/d:.2f}" if d else "—"


def lines(task, workers):
    for i in range(1, workers + 1):
        with (OUT / f"{task}-v4-{i}.jsonl").open(encoding="utf-8") as file:
            for line in file:
                yield json.loads(line)


def refill(workers):
    data = {}
    counts = Counter()
    for level, origin, policy, model, games in lines("refill", workers):
        key = level, origin, policy, model
        assert key not in data and len(games) == 20
        assert (origin-7000003-level) in range(0, 11300, 113)
        assert level in FOCUS and policy in ("long", "energy") and model in "ABCD"
        wins, points, left, turns, shuffle, dry, longest, stalled = map(list, zip(*games))
        data[key] = dict(level=level, origin=origin, policy=policy, model=model,
                         wins=sum(wins), p=sum(wins)/20, score_mean=mean(points),
                         score_sd=round(pstdev(points), 4), left_mean=mean(left),
                         left_sd=round(pstdev(left), 4), moves=sum(turns), shuffles=sum(shuffle),
                         dry=sum(dry), max_dry_mean=mean(longest), max_dry=max(longest), stalled=sum(stalled))
        counts[level, policy, model] += 1
    assert len(data) == 6400 and set(counts.values()) == {100}
    ordered = [data[k] for k in sorted(data)]
    save_csv("REFILL_V4.csv", ordered)
    text = ["# Пополнение после хода · эксперимент V4", "",
            "128 000 полных партий PURE_GAMEPLAY на правилах начисления очков V3. "
            "Для каждого из восьми заказов взяты 100 полей V3 и 20 отдельных состояний потока на поле. "
            "Внутри пары совпадают поле, начальное состояние пополнения и политика. "
            "Каждое испытание начинается с глубокой копии. Варианты получают ровно два вызова RNG на цветок. "
            "Использованы политики long и energy, которым недоступен будущий поток. "
            "Результаты по каждому старту и вероятность победы из 20 повторов есть в [CSV](REFILL_V4.csv).", "",
            "- A сохраняет независимые цвет и силу V3.",
            "- B меняет только цвет. В мешке по две копии каждого разрешённого цвета, выбор без возвращения.",
            "- C меняет только цвет. После шести пропусков добавляется 35 к весу за каждый последующий шаг, до +140 при базовом весе 100. Серии остаются возможными.",
            "- D меняет только силу. В мешке по две копии 1, 2 и 3. Цвета берутся по A.", "",
            "Начальные состояния берутся из отдельного RandomNumberGenerator с seed = origin × 7919. "
            "Вмешательства в уже стоящие цветы нет. Ходы в парных партиях могут разойтись после первого заполнения. "
            "Проверка изоляции подаёт 120 запросов каждому варианту и сравнивает нетронутую ось и состояние RNG.", "",
            "В столбцах σ указано среднее по полям стандартное отклонение внутри 20 прогонов с делителем 20. "
            "Переменный исход означает, что на одном поле были и победы, и поражения. "
            "При нуле побед низкая дисперсия сама по себе не означает улучшения.", "",
            "Сухой ход означает отсутствие среди просмотренных вариантов подготовки от 7 единиц, цветения, "
            "сбора целевого цвета, прямого бутона или доступа к целевому льду либо снегу. "
            "Серия — средний по партиям максимум таких ходов подряд. Без прогресса — не уменьшился остаток основной цели. "
            "Для очков сюда также включён прирост меньше четверти равномерного темпа (цель / базовые ходы), кроме победного хода. "
            "Частичное повреждение слоя может не уменьшить остаток цели.", ""]
    header = ("Заказ | Бот | Модель | Победы | Переменный исход | σ очков | σ остатка | "
              "Перемешиваний / 1000 | Сухие ходы | Серия | Макс. | Без прогресса")
    summary = []
    for level in (None, *FOCUS):
        for policy in ((None, "long", "energy") if level is None else ("long", "energy")):
            for model in "ABCD":
                group = [r for r in ordered if (not level or r["level"] == level)
                         and (not policy or r["policy"] == policy) and r["model"] == model]
                totals = Counter()
                for r in group:
                    totals.update({k:v for k,v in r.items() if isinstance(v, (float, int))})
                n, m = len(group), totals["moves"]
                summary.append([level or "Все", policy or "Оба", model, pct(totals["wins"], 20*n),
                                pct(sum(0 < r["p"] < 1 for r in group), n), num(totals["score_sd"], n),
                                num(totals["left_sd"], n), num(1000*totals["shuffles"], m),
                                pct(totals["dry"], m), f'{totals["max_dry_mean"]/n:.3f}',
                                max(r["max_dry"] for r in group), pct(totals["stalled"], m)])
    text += table(header, summary)
    diffs = []
    for policy in ["long", "energy"]:
        for model in "BCD":
            diff = [r["wins"]-data[i,s,p,"A"]["wins"] for (i,s,p,k),r in data.items() if k==model and p==policy]
            diffs.append([policy, model, sum(diff), num(mean(diff)*5), sum(d>0 for d in diff),
                          diff.count(0), sum(d<0 for d in diff)])
    text += ["## Парная разница относительно A", ""] + table(
        "Бот | Модель | Разница побед | Разница, п. п. | Полей лучше | Равно | Хуже", diffs)
    text += ["## Выбор для 0.12.0-dev", "",
             "Оставлено независимое пополнение A. Мешок цветов уменьшил разброс очков, "
             "но дал на 1 114 побед меньше и на 4 412 перемешиваний больше. "
             "При мягком ограничении пропусков обе стратегии потеряли победы. "
             "Мешок энергии уменьшил среднее внутриполевое отклонение очков примерно на 1%, "
             "с разницей в 49 побед в пользу A на 32 000 партий на вариант. "
             "Направление эффекта зависит от заказа. На этих данных нет оснований заменять текущую систему.", ""]
    text += ["Решение и ограничения эксперимента приведены в [основном отчёте](GAMEPLAY_V4.md)."]
    (OUT / "REFILL_EXPERIMENTS_V4.md").write_text("\n".join(text)+"\n", encoding="utf-8", newline="\n")


def collect(workers, count):
    groups = defaultdict(Counter)
    levels = {}
    seen = set()
    for level, origin, mode, tier, policy, results in lines("campaign", workers):
        assert (level, origin, policy) not in seen and policy in POLICIES
        seen.add((level, origin, policy))
        assert (origin-7000003-level) in range(0, 113*count, 113) and 1 <= level <= 100
        assert sorted(results) == list("ABCD")
        levels[level] = (mode, tier)
        for model, result in results.items():
            score, left, turns, shuffles, longest, old, eff, bonus = result
            win = int(old>0)
            assert old <= eff <= 3 and old <= bonus <= 3 and (not win)==(eff==bonus==0)
            assert left >= 0 and turns >= 1 and (win or not left)
            c = groups[level, policy, model]
            c.update(games=1, score=score, moves=turns, remaining=left, wins=win,
                     shuffles=shuffles, length_max_sum=longest, one_turn=int(win and turns==1),
                     only_here=int(win and not results["A"][5]), only_A=int(not win and results["A"][5]>0))
            for name, value in [("points",old), ("eff",eff), ("bonus",bonus)]:
                c[name+str(value)] += 1
    assert len(seen)==600*count and len(groups)==2400
    csvrows = []
    for (level, policy, model), c in sorted(groups.items()):
        mode, tier = levels[level]
        assert c["games"]==count
        csvrows.append(dict(level=level, goal=mode, difficulty=tier, policy=policy, model=model,
                            **{k:c[k] for k in ("games","wins","moves","remaining","score","shuffles",
                                               "length_max_sum","one_turn","only_here","only_A")},
                            **{name+str(i):c[name+str(i)] for name in ("points","eff","bonus") for i in range(4)}))
    for r in csvrows:
        assert r["wins"]-groups[r["level"],r["policy"],"A"]["wins"]==r["only_here"]-r["only_A"]
    save_csv("GAMEPLAY_V4.csv", csvrows)
    return groups, levels


def distribution(c, key):
    return "/".join(str(c[key+str(k)]) for k in range(1,4))


def sensitivity(workers):
    groups = defaultdict(Counter)
    for i in range(1, workers+1):
        obj = json.loads((OUT/f"campaign-v4-{i}-pairs.json").read_text(encoding="utf-8"))
        for key, counts in obj.items():
            model, policy, phase, kind, band = key.split("/")
            for label in ["Все", phase, policy, band]:
                groups[kind, label, model].update(counts)
    result = ["## Чувствительность", "",
              "Длина указана для короткого варианта при удлинении. Все доли рассчитаны от числа пар в строке. "
              "Столбцы потери и приобретения победы относятся только к последнему ходу. "
              "Ухудшение цели включено в любое изменение цели. Разворот сравнивает выбранный путь с обратным.", ""]
    for kind in ("extend","reverse"):
        data = []
        for label in ["Все","3-4","5-7","8-10","11+","first","middle","win","last",*POLICIES]:
            for model in "AD":
                c = groups[kind,label,model]
                assert c["pairs"] and c["lost"]<=c["won"]<=c["last"]
                data.append([label, model, c["pairs"], *[pct(c[k],c["pairs"]) for k in (
                    "different","half","severe","less","progress","worse")], c["win_change"],
                    c["last"],c["won"],c["lost"],c["gain"]])
        result += ["### "+("Добавление цветка" if kind=="extend" else "Разворот")]
        result += table("Срез | Модель | Пар | Очки изменились | Потеря >50% | >75% | Меньше раскрытий | "
                        "Цель изм. | Цель хуже | Смена победы | Последних | Побед до | Потеряно | Приобретено", data)
    return result


def campaign(workers, count):
    groups, levels = collect(workers, count)

    def totals(model, policy=None, ids=None):
        total = Counter()
        for (i,p,m), c in groups.items():
            if model==m and (policy is None or policy==p) and (ids is None or i in ids):
                total.update(c)
        return total

    pricing = json.loads((OUT/"pricing-v4.json").read_text(encoding="utf-8"))
    base = pricing["A"]
    text = ["# Числа V4 · Godot 4.8", "",
            f"Полная кампания по {count} полей на заказ, шесть стратегий, четыре модели, {2400*count} партий. "
            "Числа звёзд записаны как количество побед с одной, двумя и тремя звёздами. "
            "Для каждой траектории оценка по очкам, по эффективности и через бонус вычислена отдельно. "
            "Поражения получают ноль. В [CSV](GAMEPLAY_V4.csv) приведены суммы по каждому заказу, боту и модели.", "",
            "## Пересчёт фиксированных ходов", "",
            f"В записях {base['games']} партий, {base['moves']} ходов, {base['long_moves']} линий длиной от восьми, "
            f"{base['pairs']} пар с допустимым префиксом. Сумма A совпала с исходной для каждой записи. "
            "В столбце «Норма» очки поделены на отношение общей суммы к A. Последние два столбца показывают, "
            "сколько исходных записей по очковой цели достигли порога до и после нормировки. "
            "Обрезанные победой траектории здесь не продолжаются."]
    data = []
    for key, r in pricing.items():
        data.append([key,num(r["ratio"]*100),pct(r["link"],r["points"]),num(r["long_points"],r["long_moves"]),
                     num(r["long_points"]/r["ratio"],r["long_moves"]),r["half"],r["severe"],r["one"],r["target"],r["normalized"]])
    text += table("Формула | Сумма, % A | Доля линии | Очки 8+ | Норма 8+ | Потерь >50% | >75% | "
                  "Цель за ход | Достигли | Норма", data)
    text += ["## Полные партии", "",
             "В нормированных очках используется коэффициент из фиксированных записей. "
             "В игре пороги и цели не пересчитывались. «Только здесь» и «Только A» сравнивают те же seed и стратегию."]
    data = []
    for policy in (None,*POLICIES):
        for model, formula in zip("ABCD",("A","B30","C4","D30-6-4")):
            c = totals(model,policy)
            data.append([policy or "Все",model,c["wins"],pct(c["wins"],c["games"]),c["only_here"],c["only_A"],
                         num(c["score"],c["games"]),num(c["score"]/pricing[formula]["ratio"],c["games"]),
                         num(c["remaining"],c["wins"]),num(1000*c["shuffles"],c["moves"]),c["one_turn"]])
    text += table("Стратегия | Модель | Побед | Доля | Только здесь | Только A | Средние очки | Норма | "
                  "Запас при победе | Перемешиваний / 1000 | Побед за ход",data)
    text += ["## Оценка одних и тех же побед", "",
             "Эффективность даёт максимум из рейтинга за очки и рейтинга за экономию ходов. "
             "Бонус прибавляет 500 очков за каждый сбережённый базовый ход только для сравнения с порогами."]
    data = []
    cuts = [("Кампания",None,None)]
    cuts += [(p,p,None) for p in POLICIES]
    cuts += [(label,None,{i for i in levels if levels[i][1]==k}) for k,label in enumerate(TIERS)]
    cuts += [(mode,None,{i for i in levels if levels[i][0]==mode}) for mode in sorted({m for m,t in levels.values()})]
    for label, policy, ids in cuts:
        for model in ("ABCD" if label=="Кампания" else "AD"):
            c = totals(model,policy,ids)
            data.append([label,model,c["games"],c["wins"],pct(c["wins"],c["games"]),distribution(c,"points"),
                         distribution(c,"eff"),distribution(c,"bonus"),pct(c["eff3"],c["wins"]),pct(c["bonus3"],c["wins"])])
    text += table("Срез | Модель | Партий | Побед | Доля | Очки | Эффективность | Бонус | 3 зв. эфф. | 3 зв. бонус",data)
    text += ["## Первые 20 заказов", "",
             "Победы указаны по всем стратегиям и отдельно по каждой из шести. "
             "A использует старые звёзды, D — оценку по эффективности."]
    data = []
    for i in range(1,21):
        for model in "AD":
            c = totals(model,ids={i})
            data.append([i,levels[i][0],model,c["wins"],pct(c["wins"],c["games"]),
                         *[groups[i,p,model]["wins"] for p in POLICIES],num(c["score"],c["games"]),
                         num(c["remaining"],c["wins"]),distribution(c,"points"),distribution(c,"eff"),
                         distribution(c,"bonus"),num(1000*c["shuffles"],c["moves"])])
    text += table("№ | Цель | Модель | Побед | Доля | random | long | goal | energy | LONG_ENDPOINT | "
                  "ENERGY_ENDPOINT | Очки | Запас побед | По очкам | Эффективность | Бонус | Перемешиваний / 1000",data)
    text += ["## Проблемные уровни", "",
             "Для проверки отобраны заказы с долей побед D ниже 5%, падением не менее 5 процентных пунктов "
             "или отсутствием трёх звёзд при десяти и более победах. По 120 партий на заказ для каждой модели. Выборка не доказывает непроходимость."]
    data = []
    for i in sorted(levels):
        a,b = [totals(m,ids={i}) for m in "AD"]
        flags = []
        if 20*b["wins"]<b["games"]:
            flags.append("нет побед" if not b["wins"] else "редкие победы")
        if 20*(a["wins"]-b["wins"])>=b["games"]:
            flags.append("снижение")
        if b["wins"]>=10 and not b["eff3"]:
            flags.append("нет 3 звёзд")
        if flags:
            data.append([i,levels[i][0],TIERS[levels[i][1]],a["wins"],b["wins"],b["eff3"],", ".join(flags)])
    text += table("№ | Цель | Сложность | Победы A | Победы D | Три звезды D | Повод",data)
    text += sensitivity(workers)
    (OUT/"GAMEPLAY_V4_DATA.md").write_text("\n".join(text),encoding="utf-8",newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("task", choices=("refill","campaign"))
    parser.add_argument("workers", type=int)
    parser.add_argument("--count", type=int, default=20)
    args = parser.parse_args()
    if args.task=="refill":
        refill(args.workers)
    else:
        campaign(args.workers, args.count)
    print("PASS report",args.task)
