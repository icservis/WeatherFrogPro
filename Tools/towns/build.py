#!/usr/bin/env python3
"""Builds Towns.sqlite, the town list inside the app, from GeoNames dumps. See README.md."""

import argparse
import os
import sqlite3
import unicodedata

PAGE_SIZE = 8192
LEFT_OUT = {"PPLQ", "PPLH", "PPLW", "PPLCH"}  # abandoned, historical, destroyed
KEY_LANGUAGES = set("en cs sk de fr es it pl pt nl da sv no nb nn fi hu ro hr sl sq tr".split())
# Czech names that GeoNames has wrong, by geonameid. None: the town has no Czech name of its own.
CZECH_CORRECTIONS = {
    3089658: "Osvětim",  # Oświęcim, listed under its German name
    727011: "Sofie",  # listed second, after "Sofia"
    325330: None,  # Adıyaman, listed with the name of its province
}
# Provinces and municipalities entered as the Czech name of the town that shares their name.
NOT_A_TOWN = ("provincie", "Občina ", "(")
# Letters that NFKD does not take apart. Keep in step with NameKey.swift.
SPECIAL = {"ł": "l", "ø": "o", "đ": "d", "ð": "d", "þ": "th", "ß": "ss", "æ": "ae", "œ": "oe", "ı": "i"}


def fold(text):
    """The search form of a name. NameKey.swift must give the same result."""
    out = []
    gap = False
    for character in unicodedata.normalize("NFKD", text):
        if unicodedata.category(character) == "Mn":
            continue
        for lower in character.lower():
            for mapped in SPECIAL.get(lower, lower):
                if unicodedata.category(mapped)[0] in "LN":
                    if gap and out:
                        out.append(" ")
                    gap = False
                    out.append(mapped)
                else:
                    gap = True
    return "".join(out)


def later_words(key):
    """The key from each later word on, so "budejovice" finds "ceske budejovice"."""
    words = key.split(" ")
    return [" ".join(words[i:]) for i in range(1, len(words)) if len(words[i]) >= 3]


def rows(path):
    with open(path, encoding="utf-8", newline="\n") as file:
        for line in file:
            yield line.rstrip("\n").split("\t")


def read_towns(path):
    towns = {}
    newest = ""
    for row in rows(path):
        newest = max(newest, row[18])
        if row[6] != "P" or row[7] in LEFT_OUT:
            continue
        towns[int(row[0])] = {
            "name": row[1], "ascii": row[2], "kind": 1 if row[7] == "PPLX" else 0,
            "lat": round(float(row[4]) * 10000), "lon": round(float(row[5]) * 10000),
            "country": row[8], "admin1": row[10], "population": int(row[14] or 0), "zone": row[17],
        }
    return towns, newest


def read_regions(path):
    """"CZ.52" to (geonameid, name)."""
    return {row[0]: (int(row[3]), row[1]) for row in rows(path)}


def read_alternates(path, wanted):
    """Current, formal names in the languages searched, per geonameid."""
    found = {}
    with open(path, encoding="utf-8", newline="\n") as file:
        for line in file:
            first = line.find("\t")
            second = line.find("\t", first + 1)
            third = line.find("\t", second + 1)
            if line[second + 1:third] not in KEY_LANGUAGES:
                continue
            place = int(line[first + 1:second])
            if place not in wanted:
                continue
            row = line.rstrip("\n").split("\t")
            row += [""] * (8 - len(row))
            if row[6] == "1" or row[7] == "1":  # colloquial, historic
                continue
            if row[2] == "cs" and (place in CZECH_CORRECTIONS or any(part in row[3] for part in NOT_A_TOWN)):
                continue
            found.setdefault(place, []).append(
                (int(row[0]), row[2], row[3], row[4] == "1", row[5] == "1"))
    for place, name in CZECH_CORRECTIONS.items():
        if name and place in wanted:
            found.setdefault(place, []).append((0, "cs", name, True, False))
    return found


def czech_name(main, alternates, preferred_only=False):
    """Preferred first, then not short, then the main name itself, then the oldest entry."""
    choices = [a for a in alternates if a[1] == "cs" and a[2] and (a[3] or not preferred_only)]
    if not choices:
        return None
    best = min(choices, key=lambda a: (not a[3], a[4], a[2] != main, a[0]))[2]
    return None if best == main else best


def build(cities, admin1, alternate_names, out):
    towns, newest = read_towns(cities)
    regions = read_regions(admin1)
    used = {}  # region geonameid to name
    for town in towns.values():
        region = regions.get(town["country"] + "." + town["admin1"])
        town["region"] = region[0] if region else None
        if region:
            used[region[0]] = region[1]
    alternates = read_alternates(alternate_names, towns.keys() | used.keys())

    zones = {name: number for number, name in enumerate(sorted({t["zone"] for t in towns.values()}), 1)}
    town_rows = []
    keys = set()
    for number in sorted(towns):
        town = towns[number]
        own = alternates.get(number, [])
        # A Czech town's main name is Czech already, except where GeoNames uses the English one
        # (Prague, Pilsen). Only a name marked as preferred replaces it.
        name_cs = czech_name(town["name"], own, preferred_only=town["country"] == "CZ")
        town_rows.append((
            number, town["name"], name_cs, town["region"], town["country"],
            town["lat"], town["lon"], zones[town["zone"]], town["population"], town["kind"]))

        whole = {fold(town["name"]), fold(town["ascii"])}
        worded = {fold(town["name"])}
        for _, language, name, _, _ in own:
            key = fold(name)
            whole.add(key)
            if language in ("en", "cs"):
                worded.add(key)
        for key in worded:
            whole.update(later_words(key))
        keys.update((key, number) for key in whole if key)

    region_rows = [
        (number, used[number], czech_name(used[number], alternates.get(number, [])))
        for number in sorted(used)]

    write(out, town_rows, region_rows, sorted((v, k) for k, v in zones.items()), sorted(keys), newest)
    print(f"towns {len(town_rows)}, regions {len(region_rows)}, zones {len(zones)}, keys {len(keys)}")


def write(out, towns, regions, zones, keys, newest):
    """Writes beside the target and moves it over, so a failed run leaves the old file."""
    partial = out + ".partial"
    if os.path.exists(partial):
        os.remove(partial)
    database = sqlite3.connect(partial, isolation_level=None)
    database.execute(f"PRAGMA page_size = {PAGE_SIZE}")
    database.execute("PRAGMA journal_mode = OFF")
    database.executescript("""
        BEGIN;
        CREATE TABLE towns(id INTEGER PRIMARY KEY, name TEXT NOT NULL, name_cs TEXT, region INTEGER,
            country TEXT NOT NULL, lat INTEGER NOT NULL, lon INTEGER NOT NULL, zone INTEGER NOT NULL,
            population INTEGER NOT NULL, kind INTEGER NOT NULL);
        CREATE TABLE zones(id INTEGER PRIMARY KEY, name TEXT NOT NULL);
        CREATE TABLE regions(id INTEGER PRIMARY KEY, name TEXT NOT NULL, name_cs TEXT);
        CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
        CREATE TABLE keys(key TEXT NOT NULL, town INTEGER NOT NULL, PRIMARY KEY(key, town)) WITHOUT ROWID;
    """)
    database.executemany("INSERT INTO towns VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", towns)
    database.executemany("INSERT INTO zones VALUES (?, ?)", zones)
    database.executemany("INSERT INTO regions VALUES (?, ?, ?)", regions)
    database.execute("INSERT INTO meta VALUES ('data_date', ?)", (newest,))
    database.executemany("INSERT INTO keys VALUES (?, ?)", keys)
    database.execute("CREATE INDEX towns_place ON towns(lat, lon)")
    database.execute("COMMIT")
    database.execute("VACUUM")
    database.close()
    os.replace(partial, out)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cities", required=True, help="cities1000.txt")
    parser.add_argument("--admin1", required=True, help="admin1CodesASCII.txt")
    parser.add_argument("--alternate-names", required=True, help="alternateNamesV2.txt")
    parser.add_argument("--out", required=True, help="Towns.sqlite")
    arguments = parser.parse_args()
    build(arguments.cities, arguments.admin1, arguments.alternate_names, arguments.out)


if __name__ == "__main__":
    main()
