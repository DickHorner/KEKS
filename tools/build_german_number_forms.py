"""Generate German shopping-name number forms from a pinned noun lexicon."""

import argparse
import csv
import json
import re
from collections import defaultdict
from pathlib import Path

from build_shopping_candidates import CANDIDATES, normalize_name
from import_ingredient_atlas import ROOT, encode_vocabulary, git_blob_hash

OUTPUT = ROOT / "catalog" / "german-number-forms.json"
LEXICON_BLOB = "b2bbf3c70a8a41d11581ce4e4ee2cc2425207c73"

# Material and collective readings in a shopping list. The dictionary may also
# contain countable readings such as different types of flour, soap or coffee.
MASS_HEADS = set("""
Alkohol Apfelsaft Backpulver Beton Butter Dinkel Eis Essig Farbe Fleisch Futter
Erde Garn Gel Gemüse Gold Gummi Hafer Hafermilch Honig Holz Joghurt Kaffee Kakao
Karton Ketchup Kleber Kohl Konzentrat Kunststoff Lack Leder Leim Mehl Milch
Mörtel Mus Natron Obst Öl Papier Parfüm Pfeffer Pulver Quark Reis Salz Sand Saft
Sahne Schaum Schmalz Schokolade Seife Senf Serum Sirup Spinat Speiseöl Sprudel Stärke
Streu Tabak Tee Tinte Tofu Ton Waschmittel Wasser Wachs Wein Wolle Zucker
Zubehör
""".split())
# Adjectives that describe retail preparation, variety or material. Match only
# complete inflected tokens so brand-like or compound qualifiers stay literal.
ADJECTIVES = set("""
alt aromatisiert blau braun bunt dunkel einfach fein fest fettarm gefroren
gefüllt gehackt gekocht gekühlt gemahlen geräuchert geröstet geschält geschnitten
gesalzen getrocknet ganz groß grün hell frisch gelb hart kalt klein laktosefrei
mariniert mild natur paniert pflanzlich rot salzig sauer schwarz scharf
stückig süß tiefgefroren trocken ungesalzen ungesüßt vegan weich weiß
""".split())
QUALIFIER = re.compile(r"\s+(?=\(|aus\b|für\b|in\b|im\b|mit\b|ohne\b|zum\b|zur\b)")
NOUN = re.compile(r"[A-Za-zÄÖÜäöüß]+(?:-[A-Za-zÄÖÜäöüß]+)*")
ADJECTIVE_END = re.compile(r"(?P<stem>.+?)(?:er|es|e)$", re.IGNORECASE)


def read_lexicon(path):
    if git_blob_hash(path.read_bytes()) != LEXICON_BLOB:
        raise ValueError("Unexpected German noun lexicon")
    exact = defaultdict(set)
    with path.open(encoding="utf-8", newline="") as stream:
        for row in csv.DictReader(stream):
            if row["pos"] != "Substantiv":
                continue
            singular = row["nominativ singular"] or row["lemma"]
            if not NOUN.fullmatch(singular):
                continue
            plurals = {v for k, v in row.items()
                       if k.startswith("nominativ plural") and NOUN.fullmatch(v)}
            gender = row["genus"]
            if not gender:
                genders = {v for k, v in row.items() if k.startswith("genus ") and v}
                gender = next(iter(genders)) if len(genders) == 1 else ""
            preferred = row["nominativ plural"]
            if preferred and NOUN.fullmatch(preferred) and preferred != singular:
                plurals = {preferred}
            if (singular in MASS_HEADS or len(plurals) != 1
                    or gender not in {"m", "f", "n"} or singular in plurals):
                # Prevent a known unchanged, uncertain or mass noun from being
                # treated as a compound with an unrelated, shorter head.
                exact[singular.casefold()].add(None)
                for plural in plurals:
                    exact[plural.casefold()].add(None)
                continue
            plural = next(iter(plurals))
            entry = (singular, plural, gender)
            exact[singular.casefold()].add(entry)
            exact[plural.casefold()].add(entry)
    return exact


def noun_forms(word, lexicon):
    if not NOUN.fullmatch(word):
        return None
    # Prefer the longest attested head. Ambiguous forms are not approximated
    # using a shorter suffix. Unsuffixed mass nouns remain invariant.
    for offset in range(len(word)):
        if offset and len(word) - offset < 4:
            break
        head = word[offset:]
        if head[:1].upper() + head[1:] in MASS_HEADS:
            return None
        options = lexicon.get(head.casefold())
        if options is None:
            continue
        if len(options) != 1 or None in options:
            return None
        singular, plural, gender = next(iter(options))
        prefix = word[:offset]
        if prefix and not prefix.endswith("-"):
            singular = singular[:1].lower() + singular[1:]
            plural = plural[:1].lower() + plural[1:]
        return prefix + singular, prefix + plural, gender
    return None


def number_forms(label, lexicon):
    qualifier = QUALIFIER.search(label)
    cut = qualifier.start() if qualifier else len(label)
    text, tail = label[:cut], label[cut:]
    *modifiers, noun = text.split()
    forms = noun_forms(noun, lexicon)
    if forms is None:
        return None
    singular, plural, gender = forms
    if not modifiers:
        return singular + tail, plural + tail
    ends = {"m": "er", "f": "e", "n": "es"}
    singular_modifiers = []
    plural_modifiers = []
    for word in modifiers:
        if word.lower() in {"fein", "grob", "extra"}:
            singular_modifiers.append(word)
            plural_modifiers.append(word)
            continue
        match = ADJECTIVE_END.fullmatch(word)
        if not match or match["stem"].lower() not in ADJECTIVES:
            return None
        stem = match["stem"]
        singular_modifiers.append(stem + ends[gender])
        plural_modifiers.append(stem + "e")
    return " ".join([*singular_modifiers, singular]) + tail, " ".join([*plural_modifiers, plural]) + tail


def build_forms(catalog, lexicon):
    rows = []
    aliases = defaultdict(set)
    for refs, german, english, *_ in catalog:
        for label in german + english:
            aliases[normalize_name(label)].add(refs[0])

    for refs, german, *_ in catalog:
        identifier = refs[0]
        pairs = {}
        for label in german:
            if label == "Rote Beete" or aliases[normalize_name(label)] != {identifier}:
                continue
            pair = number_forms(label, lexicon)
            if pair and normalize_name(label) in map(normalize_name, pair):
                pairs[pair] = None
        if pairs:
            rows.append([identifier, list(pairs)])
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("lexicon", type=Path)
    args = parser.parse_args()
    catalog = json.loads(CANDIDATES.read_bytes())
    rows = build_forms(catalog, read_lexicon(args.lexicon))
    OUTPUT.write_bytes(encode_vocabulary(rows))
    print(f"{len(rows)}/{len(catalog)} catalog entries with number forms; "
          f"{OUTPUT.stat().st_size} bytes")


if __name__ == "__main__":
    main()
