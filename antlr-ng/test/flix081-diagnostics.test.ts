import { describe, expect, it } from "vitest";
import { CharStream, CommonTokenStream } from "antlr4ng";
import { FlixLexer } from "../src/generated/FlixLexer.js";
import { FlixParser } from "../src/generated/FlixParser.js";

describe("Flix 0.81 parser diagnostics", () => {
    it("rejects illegal declarations while accepting valid forms", () => {
        for (const [source, rejected] of [
            ["enum E(Int32) { case C }", true],
            ["eff E { def op[a](x: a): a def next(): Unit }", true],
            ["eff E { def op(): Unit \\ IO }", true],
            ["enum E(Int32)", false],
            ["enum E { case C }", false],
            ["eff E { def op(): Int32 -> Int32 \\ IO }", false],
        ] as const) {
            const parser = new FlixParser(new CommonTokenStream(new FlixLexer(CharStream.fromString(source))));
            parser.removeErrorListeners();
            parser.compilationUnit();
            expect(parser.numberOfSyntaxErrors > 0, source).toBe(rejected);
        }
    });
});
