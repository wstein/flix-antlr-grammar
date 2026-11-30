# Flix ANTLR grammar 0.1.0 release notes (draft)

The grammar's 0.1.0 version is independent of its Flix 0.81.0 syntax target.
The shared grammar serves JVM ANTLR4 and TypeScript antlr-ng consumers. It
rejects enum shorthand combined with a body and effect operations with an effect
annotation or type parameters. Nested arrow types retain their own effects and
kind ascriptions. Parser recovery and lexer handling for malformed numeric
literals, comments and holes have also changed.

The root npm package contains the grammar sources and TypeScript lexer base.
The GitHub Release workflow produces the JVM JAR and application ZIP; the Pages
workflow publishes only the root npm grammar tarball. Generate and compile the
TypeScript target from a complete repository checkout; `antlr-ng` uses the
sibling `tools/` and `grammars/` directories. Its declared `dist/index.*`
entry points are not generated, so it is not a separate installable distribution.
Consumers using a GitHub codeload commit pin must update that pin separately; a
tag does not update their lockfile.

CI checks the stable Flix 0.81 spec artifacts as well as the historical Flix
0.80 full and fixed-subset conformance gates. The missing-binary projection
retains the native parser's rejection and models only the documented error-token
shape; it does not claim diagnostic or token-accounting equivalence. The CI
corpus remains pinned to Flix 0.80. No release artifact has been built or
published by this preparation.
