package io.github.wstein.flix.antlr

import io.github.wstein.flix.antlr.cli.Projection
import org.antlr.v4.runtime.CharStreams
import org.antlr.v4.runtime.CommonTokenStream
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import java.io.File
import kotlin.io.path.createTempDirectory

class MissingBinaryRecoveryTest {
    private fun parse(source: String): Pair<FlixParser, FlixParser.CompilationUnitContext> {
        val parser = FlixParser(CommonTokenStream(FlixLexer(CharStreams.fromString(source))))
        parser.removeErrorListeners()
        return parser to parser.compilationUnit()
    }

    private fun projected(source: String): Projection.Node {
        val file = File(createTempDirectory("missing-binary").toFile(), "input.flix")
        file.writeText(source)
        return requireNotNull(Projection.projectTree(file))
    }

    private fun nodes(node: Projection.Node): List<Projection.Node> = listOf(node) + node.children.flatMap(::nodes)

    @Test
    fun sameLineMissingOperatorRetainsBothOperandsAndNextDeclaration() {
        for (expression in listOf("1 2", "false true", "1 /* comment */ 2")) {
            val source = "def f(): Int32 = { $expression }\ndef next(): Int32 = 3"
            val (parser, tree) = parse(source)
            assertTrue(parser.numberOfSyntaxErrors > 0, source)
            assertEquals(2, tree.declaration().size, source)
            val binary = nodes(projected(source)).single { it.kind == "missingBinaryExpr" }
            assertTrue(binary.children.any { it.kind == "operator" }, source)
            assertTrue(nodes(binary).count { it.kind == "PrimaryExpression" } == 2, source)
        }
    }

    @Test
    fun missingBinaryAfterSemicolonWrapsOnlyLastExpression() {
        val tree = projected("def f(): Int32 = { 0; 1 2 }")
        val binary = nodes(tree).single { it.kind == "missingBinaryExpr" }
        assertEquals(2, nodes(binary).count { it.kind == "PrimaryExpression" })
        val statement = nodes(tree).single { it.kind == "statement" && binary in it.children }
        assertEquals(2, statement.children.size)
    }

    @Test
    fun recoveredOperandExtendsStatementSpansAndOwnsPrecedingComment() {
        val tree = projected("def f(): Int32 = { 0; 1 /* note */ 2 }")
        val binary = nodes(tree).single { it.kind == "missingBinaryExpr" }
        val statement = nodes(tree).single { it.kind == "statement" && binary in it.children }
        assertEquals(2, statement.children.size)
        assertEquals(
            "0",
            statement.children
                .first()
                .start.text,
        )
        assertEquals("2", statement.stop.text)

        fun checkAncestors(node: Projection.Node): Boolean {
            val contains = node === binary || node.children.any(::checkAncestors)
            if (contains) assertTrue(node.stop.tokenIndex >= binary.stop.tokenIndex, node.kind)
            return contains
        }
        assertTrue(checkAncestors(tree))
        val comment = nodes(binary).single { it.kind == "plainComment" }
        val owner = nodes(binary).single { comment in it.children }
        val commentIndex = owner.children.indexOf(comment)
        assertTrue(commentIndex >= 0 && commentIndex + 1 < owner.children.size)
        assertEquals("2", owner.children[commentIndex + 1].start.text)
    }

    @Test
    fun nestedStatementsContainRecoveredOperandAndComment() {
        for (source in listOf(
            "def f(): Int32 = { 0; 9; 1 /* note */ 2 }",
            "def f(): Int32 = { { 0; 1 /* note */ 2 } }",
        )) {
            val tree = projected(source)
            val binary = nodes(tree).single { it.kind == "missingBinaryExpr" }

            fun check(node: Projection.Node): Boolean {
                val contains = node === binary || node.children.any(::check)
                if (contains) assertTrue(node.stop.tokenIndex >= binary.stop.tokenIndex, node.kind)
                return contains
            }
            assertTrue(check(tree))
            val comment = nodes(binary).single { it.kind == "plainComment" }
            val owner = nodes(binary).single { comment in it.children }
            assertEquals("2", owner.children[owner.children.indexOf(comment) + 1].start.text)
        }
    }

    @Test
    fun malformedTupleRetainsEnclosingBlock() {
        val source = "def f(): Unit = { (1, 2\n}"
        val tree = projected(source)
        val block = nodes(tree).single { it.kind == "block" }
        assertTrue(block.children.isNotEmpty())
    }

    @Test
    fun sameLineLetRecoversAsMissingSemicolon() {
        val source = "def f(): Int32 = { 1 let x = 2; x }"
        val (parser, _) = parse(source)
        assertTrue(parser.numberOfSyntaxErrors > 0)
        val tree = projected(source)
        assertTrue(nodes(tree).none { it.kind == "missingBinaryExpr" })
    }

    @Test
    fun incompleteMatchDoesNotConsumeFollowingDeclaration() {
        for (keyword in listOf("match", "ematch")) {
            val (parser, tree) = parse("def first(): Int32 = { $keyword x }\ndef next(): Int32 = 2")
            assertTrue(parser.numberOfSyntaxErrors > 0)
            assertEquals(2, tree.declaration().size, keyword)
        }
    }

    @Test
    fun ordinaryTopLevelDeclarationsRemainSeparate() {
        val (parser, tree) = parse("def first(): Int32 = 1\ndef next(): Int32 = 2")
        assertEquals(0, parser.numberOfSyntaxErrors)
        assertEquals(2, tree.declaration().size)
    }

    @Test
    fun newlineAndValidExpressionDoNotBecomeMissingBinary() {
        for (expression in listOf("1\n2", "1\r\n/* comment */ 2", "1 + 2")) {
            val tree = projected("def f(): Int32 = { $expression }")
            assertTrue(nodes(tree).none { it.kind == "missingBinaryExpr" }, expression)
        }
    }
}
