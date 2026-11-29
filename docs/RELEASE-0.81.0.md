# Flix ANTLR grammar 0.81.0 release notes (draft)

The shared grammar targets Flix 0.81 syntax for the JVM ANTLR4 and TypeScript
antlr-ng consumers. It rejects enum shorthand combined with a body and effect
operations with an effect annotation or type parameters. Parser recovery and
lexer handling for malformed numeric literals, comments and holes have also
changed.

The root npm package contains the grammar sources and TypeScript lexer base.
The GitHub Release workflow produces the JVM JAR and application ZIP; the Pages
workflow publishes only the root npm grammar tarball. Generate and compile the
TypeScript target from a complete repository checkout; `antlr-ng` uses the
sibling `tools/` and `grammars/` directories. Its declared `dist/index.*`
entry points are not generated, so it is not a separate installable distribution.
Consumers using a GitHub codeload commit pin must update that pin separately; a
tag does not update their lockfile.

The existing automated conformance gate and CI corpus are pinned to Flix 0.80.
The 0.81 conformance gate and the missing binary operator diagnostic remain
release blockers. A separate arrow/type-nesting fix is in progress and is not
included in this branch. No release artifact has been built or published by
this preparation.
