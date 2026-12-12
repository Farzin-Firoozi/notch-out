#!/usr/bin/env python3
"""Checks that every language of the website covers the page as it is written now."""
import json
import pathlib
import re
import sys

site = pathlib.Path(__file__).parent.parent / "site"
page = (site / "index.html").read_text().replace("&nbsp;", " ").replace(" ", " ")
text = re.sub(r"<a [^>]*>", "<a>", page) + (site / "site.js").read_text()
files = {path.stem: json.loads(path.read_text()) for path in sorted((site / "languages").glob("*.json"))}
every_key = set().union(*files.values())

problems = [f"no longer on the page: {key}" for key in sorted(every_key) if key not in text]
# Text between tags that no translation covers. Names and code stay as they are.
body = re.sub(r"(?s)<(script|pre|svg|code).*?</\1>", "", text.split("<body>")[1].split("</body>")[0])
covered = " ".join(re.sub(r"<[^>]*>", "\n", key) for key in every_key)
same = {"Notch Out", "day.swift", "GitHub", "MK", "JO", "TS", "12:48", "32:48", "22%", "100%", "9:00"}
for piece in re.findall(r">([^<>]+)<", body):
    if piece.strip() and piece.strip() not in same and piece.strip() not in covered:
        problems.append(f"not translated: {piece.strip()}")
for code, strings in files.items():
    problems += [f"{code} lacks: {key}" for key in sorted(every_key - strings.keys())]
    for key, value in strings.items():
        marks = r"\{\w+\}|</?\w+>"
        if not value.strip() or sorted(re.findall(marks, key)) != sorted(re.findall(marks, value)):
            problems.append(f"{code} has different tags or placeholders: {key}")

print("\n".join(problems) or f"Website: {len(files)} translations, {len(every_key)} texts each, all complete.")
sys.exit(bool(problems))
