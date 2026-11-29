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
    fun acceptsValidEnumAndOperationForms() {
        for (source in listOf(
            "enum E(Int32) with Eq",
            "enum E with Eq { case C }",
            "restrictable enum E[s](Int32)",
            "eff E { def op(): Unit }",
            "eff E[a] { def op(x: a): a }",
            "eff E { def op(): Int32 -> Int32 \\ IO }",
            "eff E { def op(): (Int32 -> Int32 \\ IO) }",
        )) {
            assertEquals(0, errors(source), source)
        }
    }
}
