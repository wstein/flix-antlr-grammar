# Flix 0.80 conformance

The historical published baseline targets `flix/flix@36d923ca325dc466b28c63419667e6026a80f920`
(v0.79.0). Syntax decisions follow the pinned `Lexer.scala`, `Parser2.scala`,
`TokenKind.scala` and `SyntaxTree.scala`, compared with the former 0.75.1 sources.
The shared grammar serves both the JVM ANTLR4 and TypeScript antlr-ng customers.

The migration removes `law`/`lawful` from the 82-keyword inventory, distinguishes
whitespace-sensitive `::`, parses package-qualified uses, and accepts full type tails
in schema, schema-row and extensible types. The corpus also exposed a pre-existing
comprehension omission: Parser2 accepts `pattern = expression` without `let`.

## Flix 0.80: reserved `val`

The initial 0.80 gate carried forward 40 structural identities and added two for
`identifier__reserved-val` to `remaining-divergences.json`. On `def val(): Int32 = 42`,
the reference rejects the keyword as a function name and recovers into separate `Decl.Def` and
`Decl.Val` nodes; ANTLR also rejects it but recovers into one declaration. The owner accepted exactly
these two recovery-shape differences on 15 November 2026. Both JVM and TypeScript targets test the
rejection, independently of the projected shape. This does not accept other new differences.
The published 0.80 data and runner were used for the gate below; the previous 0.79 baseline and
identities remain in `baseline-079.json` and `remaining-divergences-079.json`.

## Reproduce

```bash
scripts/flix-spec-conformance.sh
python3 -m unittest discover -s scripts -p test_conformance_binding.py
```

The gate downloads these immutable timestamped artifacts from the public flix-spec
Maven repository, or accepts local JARs through `FLIX_SPEC_DATA` and
`FLIX_SPEC_RUNNER`. Every JAR is verified before extraction or execution.
`0.80.0-20261115.222714-1` is the published snapshot used here; this is not a claim
that a stable `0.80.0` is available. No mutable snapshot alias or Gradle plugin is resolved.

| Artifact | SHA-256 |
| --- | --- |
| Data | `27419d170de4af8a4a817ad48a04aa214808e8933ea23f040635357103f7c2b3` |
| Runner | `467c7cf746799366dce795890b52dbb8f7423f98d800b1756fe8efcb3df4fa8a` |

The data pin, tree/token vocabulary digests, schema, fixture revision, fixture count,
canonical node denominator, divergence counts and remaining fixture/path/expected/
actual/reason identities are binding. The full revision is
`5d990939d513c1ef9add5285ec928ad8b222d42de6c198ec426a67992a237f51`.
The fixed 135-path revision is
`2927884fb0600e2c955ceb9888578a644ff231ef1b2b8165ddf761e4109846da`.
An optional extracted bundle argument is also compared byte for byte with all runtime
files in the SHA-checked JAR, including source text, pin, vocabulary, profiles and corpus
metadata; missing and extra runtime paths fail. The report checks remain additional.

Python's standard library is used only for artifact ZIP/SHA-256/JSON binding and
process orchestration. The comparison remains in the published runner; it is not ported.
Processes receive argument arrays and literal environment values, without shell evaluation.

## Two depth definitions

The old report recorded 88% over 136 fixtures: `818 / (818 + 113)`, rounded.
The old shell gate enforced only 75 structural and zero recovery divergences; it
had no depth gate. The new walk-depth floor of 88% preserves and strengthens that
historical measured value; it does not preserve an already-enforced check.

The historical formula is in flix-spec v0.75.2 commit
`02d8a2e7c2a9e2dac19d4c0b8513b356dc30c8c1`,
`tools/project/src/main/scala/flix/spec/Conformance.scala:138–140`:
`nodesCompared / (nodesCompared + nodesUnmapped)`. Unmapped subtrees stop the walk,
so their descendants are absent from this denominator. The old schema-6 comparison
also stopped listing/comparing after 20 divergences per fixture. Historical report
counts therefore cannot be compared directly with current schema-9 counts.

Schema 9's additional canonical-depth gate divides `nodesCompared` by
`nodesExpected`: all canonical rule nodes in the reference's published normalized
expectation, before this consumer's `elide` policy. Token leaves are not rule nodes.
Both percentages round half up, matching the runner; neither is language coverage.

The following paired runs use the same published 0.79 data, schema-9 runner and
fixture identities on both sides. The original grammar is commit `5a1853430f05d226f2c46d18bbdbe8d3e55d8955`;
its scratch map removes only the retired canonical `Decl.Law` and `CommentList` targets.
The syntax-migration rows reproduce current Main
`3e43a8427dae288a7bed94d7f2c8aa94bac50ca7`; the structure-port rows use the
same schema-9 runner, published fixture identities and canonical denominators.

| Fixed set / parser | Compared / canonical nodes | Canonical depth | Unmapped | Walk depth | Divergences |
| --- | --- | --- | --- | --- | --- |
| 166 / original | 1001 / 2412 | 42% | 127 | 89% | 121 |
| 166 / syntax migration | 1207 / 2412 | 50% | 135 | 90% | 65 |
| 135 common paths / original | 792 / 2010 | 39% | 111 | 88% | 77 |
| 135 common paths / syntax migration | 892 / 2010 | 44% | 122 | 88% | 50 |
| 166 / structure port | 1609 / 2412 | 67% | 103 | 94% | 40 |
| 135 common paths / structure port | 1244 / 2010 | 62% | 98 | 93% | 31 |

The current 0.80 sets gate independently: the 168-fixture set records the remaining structural
identities in `remaining-divergences.json` (22 after recovering missing binary operators), with canonical depth floor 67% and walk depth 94%. The 135 common paths record
11 divergences, canonical depth floor 62% and walk depth 93%. Their current canonical denominators are 2434 and 2010. The table above records the
historical 0.79 measurement. The two reserved-`val` recovery identities remain accepted.
`conformance/legacy-fixture-paths.json` records all 135 surviving paths and the one
retired trait-law fixture out of the original 136, including its replacement.
`remaining-divergences.json` records every remaining full-set divergence identity.

## Flix 0.81 identity check

`scripts/flix-spec-conformance-081.sh` checks the stable 0.81.0 data and runner
against a separate identity set. The data digest is
`5e95e6400e9c87193b46f32f9a45e468101390874d29f16f2b92e16a5051d098`; the runner digest is
`548bd3520f0eeb3eb14f3798896e9032b4fca045c33fbaad1bdb050e182a32f7`.
`FLIX_SPEC_081_DATA` and `FLIX_SPEC_081_RUNNER` may select local copies of these exact bytes.

The check accepts the surviving 0.80 identities and the two individually approved
0.81 recovery shapes in `approved-081-recovery.json`; the count and depth floors do
not permit additional differences. The independent 0.80 gates remain in force.

For a single extraneous expression token before a block closing brace, the projection
reparses that native error token and places it as the right operand of a synthetic
binary node. The JVM and TypeScript parsers remain unchanged and still reject the
input. This only adjusts the conformance projection; it does not claim native recovery
shape, error diagnostic, or token-accounting equivalence.

## Projection and claim boundaries

Labelled expression alternatives retain call roles, argument lists and synthetic
operator groups, including math-name and backtick operators. Interpolated strings
retain embedded expressions; debug interpolation keeps its outer `Expr.Expr` wrapper. The projection retains
concrete literal/Unit nodes, type applications, tuples, operators, constants,
type variables, record rows and schema forms,
enum payloads, declaration roles and grouped uses/imports. Comments are reconstructed
from native token positions. Leading docs attach to the outermost documentable node
starting at the next token; same-line trailing and orphan docs remain plain comments.
Enum commas remain outside the documentable case boundary. Multiline, CRLF and EOF
positions follow native token positions and code points.
On CRLF input, the grammar excludes `\r` from line and doc comment token text.
Flix 0.80.0 includes it. This raw-token difference is tracked in
[#50](https://github.com/wstein/flix-antlr-grammar/issues/50).

The consumer has no additional canonical `elide` classes. The pinned transparency
contract handles reference wrappers; raw `useList` retains Main's empty/singular
policy, preserving a real branching list. Removing the five remaining inherited
consumer overrides produces identical oracle lanes on both fixed sets. Removed
`CommentList` is retired vocabulary, not a newly hidden comment class.
Nonempty annotation/modifier lists are retained, including fields, local definitions
and JVM methods. Absent lists create no node; individual modifier tokens remain
unprojected. Type applications are retained; simple types use a separate transparent alternative.
Type/effect grouping rules flatten without adding a canonical wrapper. Empty braces
are an effect set; empty/field/tail-only parentheses are record rows, following
`Parser2.scala`'s dispatch. The full pre-elision canonical denominator remains binding.

Recovery agreement remains N/A: no recovery marker vocabulary is declared.
Diagnostic agreement remains N/A: projected diagnostic arrays remain empty.
Document shape passes. Token vocabulary, token accounting, token positions and
lexical correctness remain unmeasured because the adapter emits no terminal token
leaves or hidden whitespace. Native comment groups do not establish those capabilities.

## Corpus evidence

The active 0.80 corpus is the pinned compiler's `main/`: 718 regular `.flix`
files, including one deliberately truncated resiliency fixture. Both targets parse
717/717 measured files; the existing 100% baseline is not lowered.
The `dev.flix` directory is not counted as a source file.

The former CI corpus `debf7df0fdd63f2b76b7a539ebbff5243070ca6e` is retained as
a diagnostic comparison, with the same truncation exclusion. Its old law syntax is
not a separate compatibility feature. Both targets move from 690/691 to 672/691;
the existing `IfElseCoverage.flix` failure is unchanged, and all 18 newly rejected
files contain removed law syntax. The digest-verified official 0.79 compiler's
Lexer/Parser2 pipeline also rejects all 18 before weeding or type checking.
This historical compatibility change does not lower an active corpus gate.
