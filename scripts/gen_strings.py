#!/usr/bin/env python3
"""Generates the String Catalog from the design-system localization source.

Usage: python3 scripts/gen_strings.py [path/to/localization.json]
Default source: ../../docs/design-system/localization.json (spec repo checked out next to this repo).

Rules:
- Keys and vi/en values come from localization.json (CODING_RULES §0: it wins over native resources).
- en == "TBD" -> vi text is used.
- vi == "TBD" or key missing -> value from scripts/strings-gaps/*.json (one file per module; design-system
  gaps to push upstream to localization.json).
- ICU messages are kept verbatim (`{name}`, `{n, plural, …}`, `{x, select, …}`); `tr(key, ["n": "2"])` formats
  them at runtime (DesignSystem/Sources/Presentation/L10n.swift).
- `deprecated` keys (localization 0.1.13) are left out of the catalog; a gap entry for one is reported.
- `release` (e.g. "Sau 1.0.0") is written as the catalog comment so translators and reviewers see it.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SOURCE = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "..", "..", "docs", "design-system", "localization.json")
GAPS_DIR = os.path.join(HERE, "strings-gaps")
OUT = os.path.join(ROOT, "DesignSystem", "Sources", "Presentation", "Resources", "Localizable.xcstrings")


def entry_of(vi, en, comment):
    out = {"extractionState": "manual", "localizations": {"en": unit(en), "vi": unit(vi)}}
    if comment:
        out["comment"] = comment
    return out


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def main():
    source = json.load(open(SOURCE, encoding="utf-8"))["strings"]
    gaps = {}
    for name in sorted(os.listdir(GAPS_DIR)):
        if name.endswith(".json"):
            for key, value in json.load(open(os.path.join(GAPS_DIR, name), encoding="utf-8")).items():
                if key in gaps:
                    print(f"warning: {key} defined twice (latest: {name})", file=sys.stderr)
                gaps[key] = value
    catalog = {}
    comments = {}
    for key, entry in source.items():
        if entry.get("deprecated"):
            if key in gaps:
                print(f"warning: gap for deprecated {key} ignored", file=sys.stderr)
                gaps.pop(key)
            continue
        if entry.get("release"):
            comments[key] = f"release: {entry['release']}"
        vi, en = entry.get("vi", "TBD"), entry.get("en", "TBD")
        gap = gaps.get(key)
        if vi == "TBD" and gap:
            vi = gap["vi"]
            en = gap.get("en", "TBD") if en == "TBD" else en
        elif gap:
            print(f"warning: gap for {key} ignored, localization.json already has a value", file=sys.stderr)
        catalog[key] = (vi, vi if en == "TBD" else en)
    for key, gap in gaps.items():
        if key not in source:
            catalog[key] = (gap["vi"], gap.get("en") or gap["vi"])
    deprecated = {key for key, entry in source.items() if entry.get("deprecated")}
    strings = {
        key: entry_of(vi, en, comments.get(key))
        for key, (vi, en) in sorted(catalog.items()) if key not in deprecated
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"sourceLanguage": "vi", "strings": strings, "version": "1.0"}, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"{len(strings)} keys -> {os.path.relpath(OUT, ROOT)}")


if __name__ == "__main__":
    main()
