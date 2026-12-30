"""Проверка парного прогона и сводка. Запуск из корня проекта через compare_v3.ps1."""
import csv
import json
import sys
from pathlib import Path

OUT = Path("builds")
FOCUS = (1, 2, 3, 4, 9, 11, 15, 17)
BOTS = {"random": "Случайная", "long": "Длина", "goal": "Цель", "energy": "Энергия и конец"}


def flatten(row, prefix=""):
    result = {}
    if isinstance(row, list):
        row = dict(enumerate(row))
    for key, value in row.items():
        name = prefix + str(key)
        if isinstance(value, (list, dict)):
            result.update(flatten(value, name + "_"))
        else:
            result[name] = value
    return result


def combine(rows):
    out = {}
    for key, first in rows[0].items():
        values = [r[key] for r in rows]
        if isinstance(first, dict):
            out[key] = combine(values)
        elif isinstance(first, list):
            out[key] = list(map(sum, zip(*values)))
        elif key in ("max_length", "max_us"):
            out[key] = max(values)
        elif key not in ("id", "mode", "version"):
            out[key] = sum(values)
    return out


def load(count, workers):
    rows = {}
    for worker in range(1, workers + 1):
        for line in (OUT / f"v3-{worker}.jsonl").read_text(encoding="utf-8").splitlines():
            r = json.loads(line)
            key = r["id"], r["version"]
            assert key not in rows and r["n"] == count and r["penalty"] == 0, key
            assert sum(r["strength"]) == r["combinations"] and set(r["bots"]) == set(BOTS)
            for bot in r["bots"].values():
                assert sum(bot["stars"]) == count and bot["stars"][0] == count - bot["wins"]
                assert bot["loss"] <= bot["last_win"] <= bot["last"] <= bot["pairs"]
                assert bot["loss"] <= bot["lost_win"] <= bot["prefix_win"] <= bot["pairs"]
            rows[key] = r
    assert len(rows) == 200
    for i in range(1, 101):
        a, b = rows[i, 2], rows[i, 3]
        assert a["changed"] == b["changed"] and (i != 15 or not b["changed"])
        for policy in BOTS:
            x, y = a["bots"][policy], b["bots"][policy]
            assert x["wins"] - x["only_win"] == y["wins"] - y["only_win"]
    return rows


def pct(v, n):
    return f"{100 * v / n:.2f}%" if n else "—"


def table(title, header, data):
    return ["", "## " + title, "", "| " + header + " |",
            "| " + " | ".join(["---"] * len(header.split("|"))) + " |",
            *["| " + " | ".join(map(str, row)) + " |" for row in data]]


def summarize(rows, count):
    lines = ["# Парное сравнение стартов V2 и V3", "",
             f"Уровней 100, на каждом по {count} одинаковых начальных чисел в обеих версиях. "
             f"Всего {count * 200:,} полей и {count * 800:,} партий ботов PURE_GAMEPLAY. "
             "Методика и выводы приведены в [отчёте](GAMEPLAY_V3.md). "
             "Все суммы по заказам находятся в [CSV](GAMEPLAY_V3.csv)."]
    boards, lengths, powers, outcomes, sensitivity, pairs = [], [], [], [], [], []
    for group in ("Все", "1–15", *FOCUS):
        for version in (2, 3):
            selection = [r for (i, v), r in rows.items() if v == version and (
                group == "Все" or group == "1–15" and i <= 15 or group == i)]
            r = combine(selection)
            n, c = r["n"], r["combinations"]
            name = f"{group} · V{version}"
            boards.append([name, f"{c/n:.2f}", f"{r['choices']/n:.2f}", f"{r['independent']/n:.2f}",
                           *[pct(r[k], n) for k in ("no_bloom", "zero", "one", "single_area", "goal")]])
            lengths.append([name, f"{r['length_sum']/c:.2f}", f"{r['max_sum']/n:.2f}", r["max_length"],
                            *[pct(r[k], n) for k in ("mixed", "growth", "capped")],
                            f"{r['colors']/n:.2f}", pct(r["concentration"], n-r["zero"]),
                            f"{r['us']/n/1000:.2f}"])
            powers.append([name, *[pct(v, c) for v in r["strength"]], pct(r["normal"], n), pct(r["changed"], n)])
            for policy, label in BOTS.items():
                b = r["bots"][policy]
                win = b["wins"]
                outcomes.append([name, label, pct(win, n), b["only_win"], f"{b['remaining']/n:.2f}",
                                 f"{b['remaining']/win:.2f}" if win else "—",
                                 "/".join(map(str, b["stars"])), f"{1000*b['shuffles']/b['moves']:.2f}"])
            if group == "Все":
                for policy, label in BOTS.items():
                    sensitivity.append(pair_stats(name, label, r["bots"][policy]))
            pairs.append(pair_stats(name, "Все", combine(list(r["bots"].values()))))
    lines += table("Доступность на старте",
                   "Заказы | Наборы | С концами | Независимых | Без цветения | Нет полезных | Один набор | Один независимый | Доступ к цели", boards)
    lines += table("Длина и время",
                   "Заказы | Средняя | Средний максимум | Максимум | 3 и 5+ | Рост | Лимит поиска | Цветов | Концентрация | Старт, мс", lengths)
    lines += table("Сила по наборам и доля изменённых полей",
                   "Заказы | S < 10 | 10–14 | 15–24 | 25–36 | 37+ | Обычное цветение | Отличаются V2 и V3", powers)
    lines += table("Партии по стратегиям",
                   "Заказы | Стратегия | Победы | Только здесь | Остаток | При победе | Звёзды 0/1/2/3 | Перемешиваний на 1000 ходов", outcomes)
    lines += table("Добавление одного цветка",
                   "Заказы | Стратегия | Пар | Потеря > 50% | Доля | Побед до | Утрата победы | Последний ход | Побед до на последнем | Поражений вместо побед | Доля от побед на последнем", sensitivity + pairs)
    (OUT / "GAMEPLAY_V3_DATA.md").write_text("\n".join(lines)+"\n", encoding="utf-8", newline="\n")


def pair_stats(name, label, b):
    return [name, label, b["pairs"], b["half"], pct(b["half"], b["pairs"]),
            b["prefix_win"], b["lost_win"], b["last"], b["last_win"], b["loss"], pct(b["loss"], b["last_win"])]


def main():
    count, workers = map(int, sys.argv[1:])
    rows = load(count, workers)
    with (OUT / "GAMEPLAY_V3.csv").open("w", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=flatten(rows[1, 2]).keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerows(flatten(rows[key]) for key in sorted(rows))
    summarize(rows, count)
    print("PASS comparison", count * 200, "boards", count * 800, "games")


if __name__ == "__main__":
    main()
