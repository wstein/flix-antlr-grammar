package io.github.wstein.flix.antlr

import org.antlr.v4.runtime.BaseErrorListener
import org.antlr.v4.runtime.CharStreams
import org.antlr.v4.runtime.CommonTokenStream
import org.antlr.v4.runtime.RecognitionException
import org.antlr.v4.runtime.Recognizer
import org.antlr.v4.runtime.Token
import org.antlr.v4.runtime.tree.ParseTree
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Assumptions.assumeTrue
import org.junit.jupiter.api.Test
import java.io.File

/**
 * Properties that must hold for every input, as opposed to fixtures, which only pin the inputs
 * someone thought to write down.
 *
 * These exist because fixtures and snapshots were both green while the grammar rejected nine out
 * of ten real Flix files. Fixtures inherit their author's mental model — three of the four
 * positive fixtures encoded constructs Flix does not have — and snapshot coverage can never
 * exceed fixture coverage. A property is checked against the whole corpus instead.
 *
 * Note that generating random inputs *from this grammar* would be circular: it would exercise the
 * ANTLR runtime rather than test whether the grammar matches Flix, and could not detect a missing
 * keyword or an inverted precedence table. The properties below are therefore either structural
 * (token tiling) or differential against the reference's documented behaviour (precedence).
 */
class FlixGrammarPropertiesTest {
    private class ErrorCollector : BaseErrorListener() {
        val messages = mutableListOf<String>()

        override fun syntaxError(
            recognizer: Recognizer<*, *>?,
            offendingSymbol: Any?,
            line: Int,
            charPositionInLine: Int,
            msg: String?,
            e: RecognitionException?,
        ) {
            messages += "$line:$charPositionInLine: $msg"
        }
    }

    private fun corpusFiles(): List<File> {
        val configured = System.getProperty("flix.corpus") ?: System.getenv("FLIX_CORPUS")
        val roots =
            listOfNotNull(
                configured,
                "${System.getProperty("user.home")}/github.com/flix/flix/main",
            )
        val dir = roots.map(::File).firstOrNull { it.isDirectory } ?: return emptyList()
        return dir.walkTopDown().filter { it.isFile && it.extension == "flix" }.toList()
    }

    // -----------------------------------------------------------------
    // Property 1: lossless lexing
    // -----------------------------------------------------------------

    /**
     * Every character of the input belongs to exactly one token.
     *
     * Token spans must tile the source with no gaps and no overlaps. Spans rather than token text,
     * because `$name` deliberately rewrites its text to drop the `$` while keeping its span.
     *
     * This is the cheapest possible check and it is worth more than it looks: deleting the `/` and
     * `\` lexer rules made the lexer silently drop those characters, which cost a full diagnostic
     * cycle to find by other means and, once fixed, moved the corpus parse rate from 5% to 67%.
     */
    private fun assertTokensTileInput(
        source: String,
        label: String,
    ) {
        val listener = ErrorCollector()
        val lexer = FlixLexer(CharStreams.fromString(source))
        lexer.removeErrorListeners()
        lexer.addErrorListener(listener)

        // Token indices come from ANTLR's CodePointCharStream and count **code points**;
        // `source.length` counts **UTF-16 units**. They differ by one per astral character, so
        // comparing the two reports a file's last N characters as dropped whenever it contains
        // N surrogate pairs -- which is what made TestJson.flix look like it lost its final
        // `}\n` (two U+1F600 emoji, two units, two characters). Everything below is therefore
        // in code-point space, and converts only when it has to slice the string.
        val total = source.codePointCount(0, source.length)
        var expectedNext = 0
        val dropped = StringBuilder()
        for (token in lexer.allTokens) {
            if (token.type == Token.EOF) break
            if (token.startIndex > expectedNext) {
                dropped.append(slice(source, expectedNext, token.startIndex))
            }
            assertTrue(
                token.startIndex >= expectedNext,
                "$label: tokens overlap at ${token.startIndex}",
            )
            expectedNext = token.stopIndex + 1
        }
        if (total > expectedNext) {
            dropped.append(slice(source, expectedNext, total))
        }

        assertTrue(
            dropped.isEmpty(),
            "$label: lexer dropped ${dropped.length} character(s): " +
                dropped.take(20).map { "U+%04X".format(it.code) },
        )
        assertTrue(listener.messages.isEmpty(), "$label: lexer errors ${listener.messages.take(3)}")
    }

    /** Substring by code-point index, which is the space token spans are measured in. */
    private fun slice(
        source: String,
        fromCodePoint: Int,
        toCodePoint: Int,
    ): String {
        val from = source.offsetByCodePoints(0, fromCodePoint)
        return source.substring(from, source.offsetByCodePoints(from, toCodePoint - fromCodePoint))
    }

    @Test
    fun tokensTileEveryFixture() {
        val fixtures = File("../fixtures/positive").listFiles { _, n -> n.endsWith(".flix") }.orEmpty()
        assertTrue(fixtures.isNotEmpty(), "expected positive fixtures")
        for (file in fixtures) {
            assertTokensTileInput(file.readText(), file.name)
        }
    }

    @Test
    fun tokensTileEveryCorpusFile() {
        val files = corpusFiles()
        assumeTrue(files.isNotEmpty(), "No Flix corpus available; set -Dflix.corpus=<dir>")

        // Nothing is excluded. TestJson.flix used to be, for a drop that was this test's own
        // code-point/UTF-16 confusion rather than a lexer defect (docs/DEFECTS.md D14); an
        // exclusion kept for a bug that was never in the grammar hides the next real one.
        val broken = mutableListOf<String>()
        for (file in files) {
            runCatching { assertTokensTileInput(file.readText(), file.name) }
                .onFailure { broken += "${file.name}: ${it.message?.take(120)}" }
        }
        println("token tiling: ${files.size} files checked, none excluded")
        assertTrue(
            broken.isEmpty(),
            "${broken.size} of ${files.size} corpus files lex lossily:\n" + broken.take(5).joinToString("\n"),
        )
    }

    // -----------------------------------------------------------------
    // Property 2: operator precedence
    // -----------------------------------------------------------------

    private fun parseExpr(source: String): ParseTree {
        val parser = FlixParser(CommonTokenStream(FlixLexer(CharStreams.fromString(source))))
        val listener = ErrorCollector()
        parser.removeErrorListeners()
        parser.addErrorListener(listener)
        val tree = parser.expr()
        assertTrue(listener.messages.isEmpty(), "'$source' should parse: ${listener.messages}")
        return tree
    }

    private fun parseType(source: String): ParseTree {
        val parser = FlixParser(CommonTokenStream(FlixLexer(CharStreams.fromString(source))))
        val listener = ErrorCollector()
        parser.removeErrorListeners()
        parser.addErrorListener(listener)
        val tree = parser.type()
        assertTrue(listener.messages.isEmpty(), "'$source' should parse as a type: ${listener.messages}")
        return if (tree is FlixParser.UnascribedTypeContext) tree.typeOperators() else tree
    }

    private fun shape(tree: ParseTree): String = tree.javaClass.simpleName.removeSuffix("Context")

    private fun childShapes(tree: ParseTree): List<String> = (0 until tree.childCount).map { shape(tree.getChild(it)) }

    /**
     * Pins one expression per precedence level against Parser2.Op.precedence.
     *
     * The corpus gate cannot see these: a wrongly-associated expression still parses. `and` and
     * `or` were collapsed onto a single level here, so `a or b and c` associated left and produced
     * a silently wrong tree that every other gate reported as healthy.
     */
    @Test
    fun expressionPrecedenceMatchesTheReferenceTable() {
        // Multiplicative (7) binds tighter than additive (6).
        assertEquals("AddExpr", shape(parseExpr("1 + 2 * 3")))
        assertTrue("MultExpr" in childShapes(parseExpr("1 + 2 * 3")))

        // `and` (2) binds tighter than `or` (1); collapsing them was a real defect.
        assertEquals("OrExpr", shape(parseExpr("a or b and c")))
        assertTrue("AndExpr" in childShapes(parseExpr("a or b and c")))

        // User-defined operators (11) bind tighter than additive (6): `(a |> b) + c`.
        assertEquals("AddExpr", shape(parseExpr("a |> b + c")))
        assertTrue("UserOpExpr" in childShapes(parseExpr("a |> b + c")))

        // The backtick infix (10) binds tighter than additive (6) but looser than multiplicative.
        assertEquals("MultExpr", shape(parseExpr("a `f` b * c")))

        // `discard` is level 9 — below the user operator at 11, so it takes the whole operand.
        assertEquals("DiscardExpr", shape(parseExpr("discard a <*> b")))

        // `not` is level 14, the tightest, so it binds only its immediate operand.
        assertEquals("AddExpr", shape(parseExpr("not a + b")))
        assertTrue("NotExpr" in childShapes(parseExpr("not a + b")))

        // Comparison (4) is looser than additive (6).
        assertEquals("CompareExpr", shape(parseExpr("a + b < c")))

        // `instanceof` is level 0, looser than everything.
        assertEquals("InstanceOfExpr", shape(parseExpr("a or b instanceof C")))
    }

    @Test
    fun consIsRightAssociative() {
        // `x :: y :: z` is `x :: (y :: z)`, so the nested cons is the RIGHT child.
        val tree = parseExpr("x :: y :: z")
        assertEquals("ConsExpr", shape(tree))
        assertEquals("ConsExpr", shape(tree.getChild(tree.childCount - 1)))
    }

    /**
     * Pins the type table, whose docstring is inverted in the same way the expression table's is.
     *
     * Writing the arrow as the first alternative made the loosest type operator the tightest.
     * Nothing but a shape assertion catches that; the corpus rate merely moved.
     */
    @Test
    fun typePrecedenceMatchesTheReferenceTable() {
        // The arrow is the loosest binary operator, so `a + b -> c` groups as `(a + b) -> c`.
        assertEquals("ArrowType", shape(parseType("a + b -> c")))
        assertTrue("EffectSumType" in childShapes(parseType("a + b -> c")))

        // The arrow is right-associative: `a -> (b -> c)`.
        val arrow = parseType("a -> b -> c")
        assertEquals("ArrowType", shape(arrow))
        val result = arrow.getChild(arrow.childCount - 1) as FlixParser.TypeAndEffectContext
        assertEquals("ArrowType", shape((result.type(0) as FlixParser.UnascribedTypeContext).typeOperators()))

        // An arrow result carries its effect after its complete type.
        val effectArrow = parseType("a -> b \\ ef")
        assertEquals("ArrowType", shape(effectArrow))
        val effectResult = effectArrow.getChild(effectArrow.childCount - 1) as FlixParser.TypeAndEffectContext
        assertTrue(effectResult.BACKSLASH() != null)

        // Unary is the tightest type operator.
        assertEquals("AndType", shape(parseType("not a and b")))
        assertTrue("UnaryType" in childShapes(parseType("not a and b")))
    }
}
