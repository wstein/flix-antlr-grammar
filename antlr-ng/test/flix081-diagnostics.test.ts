import { describe, expect, it } from "vitest";
import { CharStream, CommonTokenStream } from "antlr4ng";
import { FlixLexer } from "../src/generated/FlixLexer.js";
import { FlixParser } from "../src/generated/FlixParser.js";

describe("Flix 0.81 parser diagnostics", () => {
    for (const [source, rejected] of [
            ["def f(): Int32 = { 1 2 }", true],
            ["def f(): Bool = { false true }", true],
            ["def f(): Int32 = { 1 + 2 }", false],
            ["enum E(Int32) { case C }", true],
            ["eff E { def op[a](x: a): a def next(): Unit }", true],
            ["eff E { def op(): Unit \\ IO }", true],
            ["eff E { def op(): Int32 -> Int32 \\ IO \\ IO }", true],
            ["eff E { def op(): Int32 -> Int32 : Type \\ IO }", false],
            ["eff E { def op(): Int32 -> (Int32 -> Int32 \\ IO) \\ IO }", false],
            ["eff E { def op(): Int32 -> (Int32 -> Int32 \\ IO \\ IO) \\ IO }", true],
            ["eff E { def op(): Int32 -> (Int32 -> Int32 : Type \\ IO) \\ IO }", false],
            ["eff E { def op(): List[Int32 -> Int32 : Type \\ IO] }", false],
            ["eff E { def op(): List[Int32 -> Int32 \\ IO \\ IO] }", true],
            ["eff E { def op(): Int32 -> (Int32 -> Int32 : Type \\ IO \\ IO) \\ IO }", true],
            ["eff E { def op(): Int32 -> Int32 -> Int32 \\ IO \\ IO }", false],
            ["eff E { def op(): Int32 -> Int32 -> Int32 : Type \\ IO \\ IO }", false],
            ["eff E { def op(): Int32 -> Int32 -> Int32 \\ IO \\ IO \\ IO }", true],
            ["eff E { def op(): Int32 -> Int32 : Type \\ IO \\ IO }", true],
            ["enum E(Int32)", false],
            ["enum E { case C }", false],
            ["eff E { def op(): Int32 -> Int32 }", false],
            ["eff E { def op(): Int32 -> Int32 \\ IO }", false],
    ] as const) {
        it(source, () => {
            const parser = new FlixParser(new CommonTokenStream(new FlixLexer(CharStream.fromString(source))));
            parser.removeErrorListeners();
            parser.compilationUnit();
            expect(parser.numberOfSyntaxErrors > 0, source).toBe(rejected);
        });
    }
});
