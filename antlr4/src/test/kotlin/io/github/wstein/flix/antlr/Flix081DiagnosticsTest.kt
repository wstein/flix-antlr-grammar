package io.github.wstein.flix.antlr

import org.antlr.v4.runtime.CharStreams
import org.antlr.v4.runtime.CommonTokenStream
import org.junit.jupiter.api.Assertions.assertAll
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.function.Executable

class Flix081DiagnosticsTest {
    private fun errors(source: String): Int {
        val parser = FlixParser(CommonTokenStream(FlixLexer(CharStreams.fromString(source))))
        parser.removeErrorListeners()
        parser.compilationUnit()
        return parser.numberOfSyntaxErrors
    }

    @Test
    fun rejectsIllegalEnumsAndOperations() {
        listOf(
            "enum E(Int32) { case C }",
            "restrictable enum E[s](Int32) with Eq { case C }",
            "eff E { def op(): Unit \\ IO }",
            "eff Console { def print[a: Type](value: a): Unit }",
        ).map { source ->
            Executable { assertTrue(errors(source) > 0, source) }
        }.let { assertAll(it) }
    }

    @Test
    fun arrowResultAllowsOneEffectAfterKindAscription() {
        assertAll(
            Executable { assertTrue(errors("eff E { def op(): Int32 -> Int32 \\ IO \\ IO }") > 0) },
            Executable { assertEquals(0, errors("eff E { def op(): Int32 -> Int32 : Type \\ IO }")) },
            Executable { assertEquals(0, errors("eff E { def op(): Int32 -> (Int32 -> Int32 \\ IO) \\ IO }")) },
            Executable { assertTrue(errors("eff E { def op(): Int32 -> (Int32 -> Int32 \\ IO \\ IO) \\ IO }") > 0) },
            Executable { assertEquals(0, errors("eff E { def op(): Int32 -> (Int32 -> Int32 : Type \\ IO) \\ IO }")) },
            Executable { assertEquals(0, errors("eff E { def op(): List[Int32 -> Int32 : Type \\ IO] }")) },
            Executable { assertTrue(errors("eff E { def op(): List[Int32 -> Int32 \\ IO \\ IO] }") > 0) },
            Executable {
                assertTrue(errors("eff E { def op(): Int32 -> (Int32 -> Int32 : Type \\ IO \\ IO) \\ IO }") > 0)
            },
            Executable { assertEquals(0, errors("eff E { def op(): Int32 -> Int32 -> Int32 \\ IO \\ IO }")) },
            Executable { assertEquals(0, errors("eff E { def op(): Int32 -> Int32 -> Int32 : Type \\ IO \\ IO }")) },
            Executable { assertTrue(errors("eff E { def op(): Int32 -> Int32 -> Int32 \\ IO \\ IO \\ IO }") > 0) },
            Executable { assertTrue(errors("eff E { def op(): Int32 -> Int32 : Type \\ IO \\ IO }") > 0) },
        )
    }

    @Test
    fun illegalOperationParametersKeepFollowingStructure() {
        val source = "eff E { def op[a](x: a): a def next(): Unit }"
        val lexer = FlixLexer(CharStreams.fromString(source))
        val tokens = CommonTokenStream(lexer)
        val parser = FlixParser(tokens)
        parser.removeErrorListeners()
        val tree = parser.compilationUnit()
        assertTrue(parser.numberOfSyntaxErrors > 0)
        val operations =
            tree
                .declaration()
                .single()
                .effDeclaration()
                .opDeclaration()
        assertEquals(2, operations.size)
        assertEquals("[a]", operations[0].typeParams().text)
        assertEquals("(x:a)", operations[0].formalParams().text)
        assertEquals("a", operations[0].operationType().text)
        assertEquals("next", operations[1].definitionName().text)
        tokens.fill()
        assertTrue(tokens.tokens.none { it.type == FlixLexer.INVALID_OPERATION_TYPE_PARAMETERS })
    }

    @Test
    fun acceptsValidEnumAndOperationForms() {
        for (source in listOf(
            "enum E(Int32) with Eq",
            "enum E with Eq { case C }",
            "restrictable enum E[s](Int32)",
            "eff E { def op(): Unit }",
            "eff E[a] { def op(x: a): a }",
            "eff E { def op(): Int32 -> Int32 }",
            "eff E { def op(): Int32 -> Int32 \\ IO }",
            "eff E { def op(): (Int32 -> Int32 \\ IO) }",
        )) {
            assertEquals(0, errors(source), source)
        }
    }
}
