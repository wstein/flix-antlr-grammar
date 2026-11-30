# flix-antlr-grammar

[![CI](https://github.com/wstein/flix-antlr-grammar/actions/workflows/ci.yml/badge.svg)](https://github.com/wstein/flix-antlr-grammar/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE.md)
[![ANTLR](https://img.shields.io/badge/ANTLR-4.13.2-c92a2a.svg)](https://www.antlr.org)
[![Java](https://img.shields.io/badge/Java-21%2B-orange.svg)](https://adoptium.net)
[![Gradle](https://img.shields.io/badge/Gradle-9.6.1-02303A.svg?logo=gradle&logoColor=white)](https://gradle.org)
[![Flix](https://img.shields.io/badge/Flix-0.81.0-blueviolet.svg)](https://flix.dev)
[![Corpus](https://img.shields.io/badge/corpus%20parse%20rate-100%25-brightgreen.svg)](fixtures/corpus-baseline.json)

An [ANTLR4](https://www.antlr.org) grammar for the [Flix](https://flix.dev) programming
language, derived from the reference compiler's `Lexer.scala` and `Parser2.scala` rather than
from prose documentation.

## Status

The grammar targets Flix 0.81 syntax and includes the Flix 0.80 `val` keyword and module-value
syntax. The compiler front end recognizes the declaration, but field references can still fail
later in the compiler; parsing is not a claim of usable static fields. The automated conformance
gate and CI corpus remain pinned to 0.80, as described in [conformance](docs/CONFORMANCE.md).

**Pinned 0.80 CI corpus parse rate: 100% of syntactically valid files on both targets.** The
Flix repository ships deliberately-truncated fixtures for its own resiliency tests; those are
excluded by name, and the gate fails if one of them ever parses, so the exclusion cannot go
stale unnoticed. The rate is enforced by a ratcheting gate; see [Verification](#verification).

| Area | State |
| --- | --- |
| Build, CI, Dependabot, release | done |
| Lexer: 83 keywords, operator runs, holes, interpolation modes | done |
| Parser: declarations, types, expressions, patterns | done |
| Parser: Datalog, fixpoint, effect handlers | done |
| Validation CLI and corpus gate, JVM and TypeScript targets | done |
| Java interop, anonymous classes, remaining edge cases | done |
| Syntax reference and railroad diagrams | done |

[docs/SYNTAX.md](docs/SYNTAX.md) is a syntax reference generated from the grammars, and
[docs/TREEKIND-MAP.md](docs/TREEKIND-MAP.md) maps every rule to the compiler's `TreeKind`.
[docs/RAILROAD.md](docs/RAILROAD.md) renders the key rules as Mermaid railroad diagrams.
Regenerate both with `node tools/gen-docs.mjs` after changing a grammar.

Design decisions and the reasoning behind them are recorded in
[docs/DESIGN-DEBATE.md](docs/DESIGN-DEBATE.md) and
[docs/REMEDIATION-DEBATE.md](docs/REMEDIATION-DEBATE.md). Open defects are tracked in
[docs/DEFECTS.md](docs/DEFECTS.md).

## Design in one paragraph

The grammar is **permissive by design**. Flix's own pipeline parses a deliberate superset of
the language and rejects the illegal remainder in a later phase (`Weeder2`), because a parser
that accepts more recovers better in an editor and produces far better diagnostics than a
grammar that encodes every rule as a syntax error. This grammar follows the parser, not the
weeder: `pub pub sealed def` parses, and reporting it is a validation concern.

## Use from npm projects

The grammar has its own release version, independent of the Flix version it targets.
The repository root is also an npm package (`@wstein/flix-antlr-grammar`) that ships only the grammar
sources and the antlr-ng lexer base class, so other tools can generate their own parser without
copying files. Each release tag `v<version>` is published to GitHub Pages as an immutable tarball:

```sh
npm install https://wstein.github.io/flix-antlr-grammar/wstein-flix-antlr-grammar-<version>.tgz
```

`index.json` lists every version with its integrity hash, and `latest.json` names the newest one.
The lockfile pins the integrity, so a consumer detects any change to a published version. (Not
published to the npm registry or GitHub Packages.) Before the first tag exists, a git dependency
works too: `npm install "@wstein/flix-antlr-grammar@git+https://github.com/wstein/flix-antlr-grammar.git#<commit>"`.

| Export | File |
| --- | --- |
| `@wstein/flix-antlr-grammar/grammars/FlixLexer.g4` | lexer grammar |
| `@wstein/flix-antlr-grammar/grammars/FlixParser.g4` | parser grammar |
| `@wstein/flix-antlr-grammar/FlixLexerBase.ts` | lexer base class for the antlr-ng target |

The grammars carry Java actions; see `tools/gen-antlr-ng.mjs` for the TypeScript conversion.
The Pages tarball contains only the root package files, not the complete TypeScript target.
Generate and compile that target from a complete checkout using the commands below; its
`antlr-ng/package.json` declares `dist/index.*` entry points that are not generated.

To release: align the versions in `package.json`, `gradle.properties`, `antlr-ng/package.json` and
its lockfile, merge, then push the tag `v<version>`. The Pages and GitHub Release workflows reject
a tag that differs from `package.json`; Pages also refuses to change a published version.

## Layout

```
grammars/          FlixLexer.g4 and FlixParser.g4 — the shared, canonical grammars
antlr4/            JVM target: FlixLexerBase.java, validation CLI, JUnit 5 tests
antlr-ng/          TypeScript target: FlixLexerBase.ts, generated via antlr4ng
fixtures/          positive and negative sources, CST snapshots, keyword and corpus pins
docs/              design debates, defect log, generated syntax and railroad reference
tools/             Node documentation generators
```

Both targets generate from `grammars/`: the embedded actions are Java syntax and antlr-ng's
TypeScript target ignores `options { superClass }`, so `antlr-ng`'s `npm run generate` stages a
TypeScript-adapted copy first rather than pointing antlr-ng at the grammars directly. See
[docs/DEFECTS.md](docs/DEFECTS.md) D11.

## Build

Requires JDK 21 or newer; the Gradle wrapper is checked in and pinned by checksum.

```bash
./gradlew build            # generate, compile, test, verify coverage
./gradlew ktlintFormat     # apply the formatter
./gradlew ktlintCheck      # verify formatting and lint

cd antlr-ng && npm ci && npm run generate && npm run build
```

## Verification

Hand-written tests cannot establish that a grammar covers a language. An earlier version of
this project had a green build, 38 passing tests, and a grammar that rejected nine out of ten
real Flix files, because the "corpus" test parsed two inline snippets in a temporary
directory. The gates that now exist:

| Gate | What it catches |
| --- | --- |
| Corpus parse rate, ratcheted by `fixtures/corpus-baseline.json` | Broad coverage regressions |
| `fixtures/keywords.txt` set equality, checked both ways | Keyword table drift, in either direction |
| CST snapshots in `fixtures/snapshots/` | Silent changes in tree shape |
| Negative fixtures | Over-permissiveness |

The corpus gate needs a Flix checkout, resolved from `-Dflix.corpus=<dir>` (`FLIX_CORPUS` for
the antlr-ng target), or a sibling `flix/flix` checkout. Without one it **skips** rather than
passes, so an absent corpus can never be mistaken for coverage. CI checks out a pinned corpus
and runs the gate for both targets; run it locally before proposing a grammar change:

```bash
./gradlew :antlr4:test -Dflix.corpus=/path/to/flix/main
./gradlew :antlr4:test -Dsnapshots.update=true   # after an intended tree-shape change

cd antlr-ng && npm run generate && FLIX_CORPUS=/path/to/flix/main npm test
```

Both targets are generated from the same `grammars/`, so they are expected to report the same
rate; a divergence between them means the antlr-ng target's TypeScript-adaptation step
(`tools/gen-antlr-ng.mjs`) changed grammar behaviour, not just syntax. Raise the baseline when
the rate improves; never lower it.

The [conformance gate](docs/CONFORMANCE.md) binds immutable published Flix 0.80 snapshot data
and runner artifacts, all 168 fixture identities, separate historical/canonical depth
checks, and the exact remaining structural differences. Run
`scripts/flix-spec-conformance.sh`; recovery, diagnostics and token correctness remain
explicitly unmeasured by this rule-node projection.

## Source of truth

Syntax decisions for 0.80 use the reference compiler
([`flix/flix@0c641c7`](https://github.com/flix/flix/tree/0c641c73c4635dee992d01c4364f224ea56d9a46), Flix 0.80.0); the earlier 0.79 baseline is retained in the conformance history:

| File | Authority for |
| --- | --- |
| `phase/Lexer.scala` | Tokenization, keyword and operator spellings |
| `ast/TokenKind.scala` | Token inventory and FIRST-set tables |
| `phase/Parser2.scala` | Grammar shape, operator precedence, ambiguity resolution |
| `ast/SyntaxTree.scala` | Node names (`TreeKind`) |
| `phase/Weeder2.scala` | What stays *out* of the grammar and is validated later |

Two sibling projects act as cross-checks:
[tree-sitter-flix](https://github.com/wstein/tree-sitter-flix), whose declared LR conflicts map
the hard spots, and [flix-textmate](https://github.com/wstein/flix-textmate), whose lexicon is
machine-extracted from the same compiler.

Note that both precedence docstrings in `Parser2.scala` are inverted: the code compares
`right.precedence > left.precedence`, so a larger number binds tighter. Transcribing from the
comment produces a table that is backwards in both the expression and type grammars, which is
exactly what happened here once. See [CLAUDE.md](CLAUDE.md).

## Contributing

Every change must keep `./gradlew build` green, which includes the formatter, the linter, the
test suite and the coverage floor. Grammar changes should cite the reference-compiler line they
follow and state their measured effect on the corpus parse rate.

## License

[Apache-2.0](LICENSE.md)
