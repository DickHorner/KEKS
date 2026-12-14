# German noun forms

The generated German number forms are based on the nominative entries in
[gambolputty/german-nouns at da71a2b](https://github.com/gambolputty/german-nouns/tree/da71a2bc519b952b28c9b0b80971cff6efb508f6),
compiled by the project contributors from [German Wiktionary](https://de.wiktionary.org/).
The upstream CSV Git blob is b2bbf3c70a8a41d11581ce4e4ee2cc2425207c73.
The generated forms retain the upstream [CC BY-SA 4.0 license](GERMAN-NUMBER-LICENSE.txt).
Each dictionary entry can be traced to its lemma on German Wiktionary,
which links the entry history and author attribution.

K.E.K.S. extracts singular and plural forms and applies them to existing catalog
aliases. The generator processes the entire catalog and skips ambiguous
forms, shopping-specific mass nouns and labels whose modifiers it cannot
safely inflect. The source text is the fallback. No remote lookup or new
runtime dependency is required.

Rebuild after changing catalog membership or German catalog names:

```sh
git clone https://github.com/gambolputty/german-nouns.git /tmp/keks-german-nouns
git -C /tmp/keks-german-nouns checkout da71a2bc519b952b28c9b0b80971cff6efb508f6
python3 -B tools/build_german_number_forms.py /tmp/keks-german-nouns/german_nouns/nouns.csv
```

The bundled file contains distinct forms for 1,013 of 1,850 products across
all 19 departments (73,206 bytes). This is a coverage count. Names without a
generated pair include invariant forms, mass nouns and labels whose
inflection the generator cannot establish. Locally restored concepts may
use the literal-name fallback until an approved catalog rebuild supplies
their generated forms.
