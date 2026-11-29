parser grammar FlixParser;

options {
    tokenVocab = FlixLexer;
}

// =====================================================================
// Entry point
//
// Uses and imports form a strict prefix of a compilation unit, then
// declarations follow. Datalog constraints are NOT declarations: they live
// inside `#{ ... }` expressions. Listing them here made every unmatched
// declaration retry as a constraint and report the constraint's expected set.
// =====================================================================

compilationUnit
    : usesOrImports* declaration* EOF
    ;

usesOrImports
    : useClause SEMI?
    | importClause SEMI?
    ;

useClause
    : USE packageName COLON_COLON_TIGHT ( qname ( dot LBRACE useName ( COMMA useName )* COMMA? RBRACE )? | LBRACE useName ( COMMA useName )* COMMA? RBRACE )
    | USE qname ( dot LBRACE useName ( COMMA useName )* COMMA? RBRACE )?
    ;

packageName
    : nameLowercase | nameUppercase
    ;

importClause
    : IMPORT javaQname ( dot LBRACE useName ( COMMA useName )* COMMA? RBRACE )?
    ;

// Parser2.scala's aliasedName(NAME_USE) draws both the name and its optional `=>` rename
// target from the same set (lowercase/uppercase/math name or a user-defined operator), so an
// operator can be renamed (`Op.{<>< => ><>}`) exactly like an ordinary name can.
useName
    : ( name | genericOperator ) ( ARROW_THICK_R ( name | genericOperator ) )?
    ;

// =====================================================================
// Declarations
//
// Annotations and modifiers are parsed as unconstrained repetitions. Which
// combinations are legal is a validation concern, not a syntactic one: the
// reference parses `modifier*` and rejects duplicates and illegal combinations
// in a later phase.
// =====================================================================

declaration
    : modDeclaration
    | defDeclaration
    | valDeclaration
    | enumDeclaration
    | structDeclaration
    | traitDeclaration
    | instanceDeclaration
    | effDeclaration
    | aliasDeclaration
    ;

// Nonempty lists remain explicit nodes; absent lists leave no empty context.
// The accepted annotation/modifier repetitions and their ordering are unchanged.
declPrefix
    : annotationList? modifierList?
    ;

annotationList
    : annotation+
    ;

modifierList
    : modifier+
    ;

modDeclaration
    : declPrefix MOD qname LBRACE ( usesOrImports | declaration )* RBRACE
    ;

defDeclaration
    : declPrefix ( DEF | REDEF ) definitionName typeParams? formalParams
      ( COLON typeAndEffect )? withClause? whereClause?
      ( EQUAL ( statement
                // Defer the predicate until this branch is selected. Fail at the bad token
                // so single-token deletion cannot turn the next declaration into a local def.
              | {} {false}?<fail='Invalid numeric literal.'> ERR_NUMBER
              ) )?
    ;

// Parser2 accepts module val declarations; later compiler stages may reject their use.
valDeclaration
    : declPrefix VAL nameLowercase COLON typeAndEffect EQUAL statement
    ;

// A restrictable enum's index parameter (`Expr[_][t]`'s first `[_]`) is its own single-name
// bracket group before the ordinary type-parameter list, present only when RESTRICTABLE is --
// two separate alternatives, not one `RESTRICTABLE? ... ( LBRACK typeParam RBRACK )? typeParams?`,
// because that shape would misparse an ordinary `enum Foo[T]`'s sole type-parameter list as the
// (absent) index group followed by nothing.
enumDeclaration
    : declPrefix RESTRICTABLE ENUM nameUppercase LBRACK typeParam RBRACK typeParams? enumDeclarationTail
    | declPrefix ENUM nameUppercase typeParams? enumDeclarationTail
    ;

enumDeclarationTail
    : LPAREN type ( COMMA type )* RPAREN derivations?
    | derivations? ( LBRACE enumCase* RBRACE )?
    ;

// Deliberately permissive: the reference accepts `case A, B, C`, `case A, case B,`
// and `case A case B` alike, and the enum body itself is optional.
enumCase
    : COMMA? CASE? nameUppercase ( LPAREN type ( COMMA type )* RPAREN )? COMMA?
    ;

structDeclaration
    : declPrefix STRUCT nameUppercase typeParams?
      ( LBRACE ( structField ( COMMA structField )* COMMA? )? RBRACE )?
    ;

structField
    : modifierList? nameLowercase COLON type
    ;

traitDeclaration
    : declPrefix TRAIT nameUppercase typeParams? withClause?
      ( LBRACE traitMember* RBRACE )?
    ;

traitMember
    : defDeclaration
    | assocTypeDeclaration
    ;

instanceDeclaration
    : declPrefix INSTANCE qname ( LBRACK type RBRACK )? withClause? whereClause?
      ( LBRACE instanceMember* RBRACE )?
    ;

instanceMember
    : defDeclaration
    | assocTypeDeclaration
    ;

assocTypeDeclaration
    : declPrefix TYPE nameUppercase ( typeParams | typeArgs )? ( COLON kind )? ( EQUAL type )?
    ;

aliasDeclaration
    : declPrefix TYPE ALIAS nameUppercase typeParams? EQUAL type
    ;

effDeclaration
    : declPrefix EFF nameUppercase typeParams? ( LBRACE opDeclaration* RBRACE )?
    ;

opDeclaration
    : declPrefix DEF definitionName (typeParams INVALID_OPERATION_TYPE_PARAMETERS)? formalParams? COLON operationType withClause?
    ;

// Parser2 rejects an effect annotation on an operation itself, while an arrow's
// result may carry one. Nested primary types retain the normal type grammar.
operationType
    : operationTypeOperators COLON kind # OperationAscribeType
    | operationTypeOperators            # OperationPlainType
    ;

operationTypeOperators
    : ( NOT | TILDE | RVNOT ) operationTypeOperators                         # OperationUnaryType
    | operationTypeOperators AND operationTypeOperators                         # OperationAndType
    | operationTypeOperators OR operationTypeOperators                          # OperationOrType
    | operationTypeOperators XOR operationTypeOperators                         # OperationXorType
    | operationTypeOperators AMPERSAND operationTypeOperators                   # OperationIntersectionType
    | operationTypeOperators ( PLUS | MINUS ) operationTypeOperators            # OperationSumType
    | operationTypeOperators RVAND operationTypeOperators                       # OperationRvAndType
    | operationTypeOperators ( RVADD | RVSUB ) operationTypeOperators            # OperationRvAddSubType
    | <assoc=right> operationTypeOperators ARROW_WS operationTypeResult           # OperationArrowType
    | primaryType typeArgs+                                                     # OperationApplyType
    | primaryType                                                               # OperationSimpleType
    ;

// Each arrow result owns at most one effect, after its complete (possibly
// kind-ascribed) type. A subsequent backslash belongs to the operation.
operationTypeResult
    : operationType ( BACKSLASH operationType )?
    ;

// =====================================================================
// Declaration fragments
// =====================================================================

annotation
    : ANNOTATION ( LPAREN ( expr ( COMMA expr )* )? RPAREN )?
    ;

modifier
    : PUB | SEALED | MUT
    ;

// `with` introduces trait constraints on definitions and derivations on enums;
// the reference chooses by caller context rather than by lookahead.
withClause
    : WITH constraint ( COMMA constraint )*
    ;

constraint
    : qname ( LBRACK type RBRACK )?
    ;

derivations
    : WITH qname ( COMMA qname )*
    ;

whereClause
    : WHERE equalityConstraint ( COMMA equalityConstraint )*
    ;

equalityConstraint
    : type TILDE type
    ;

typeParams
    : LBRACK typeParam ( COMMA typeParam )* RBRACK
    ;

typeParam
    : ( name | UNDERSCORE ) ( COLON kind )?
    ;

typeArgs
    : LBRACK type ( COMMA type )* RBRACK
    ;

kind
    : LPAREN kind RPAREN ( ARROW_WS kind )?
    | nameUppercase ( ARROW_WS kind )?
    ;

formalParams
    : LPAREN ( formalParam ( COMMA formalParam )* )? RPAREN
    ;

// The type ascription is optional everywhere; the reference makes its presence
// required, optional or forbidden depending on context and validates later.
formalParam
    : variableName ( COLON typeAndEffect )?
    ;

// =====================================================================
// Types
//
// TYPE_OP_PRECEDENCE lists operators LOOSEST first: `->`, rvadd/rvsub, rvand,
// `+`/`-`, `&`, xor, or, and, then unary. Equal precedence is left-associative
// and the arrow is right-associative. Its docstring claims the opposite, as
// does the expression table's; both are inverted.
// =====================================================================

// The CST stores a trailing effect outside the arrow chain. The reference
// attaches it to the last unparenthesized arrow, or to the enclosing signature
// when the type is not an arrow.
typeAndEffect
    : type
    ;

type
    : typeOperators COLON kind            # AscribeType
    | typeOperators                       # UnascribedType
    ;

// ANTLR assigns precedence by alternative order, earliest tightest, so this
// table is the reverse of TYPE_OP_PRECEDENCE, whose index 0 is the LOOSEST.
// The enclosing type rule permits one kind ascription at this level.
typeOperators
    : ( NOT | TILDE | RVNOT ) typeOperators                              # UnaryType
    | typeOperators AND typeOperators                                    # AndType
    | typeOperators OR typeOperators                                     # OrType
    | typeOperators XOR typeOperators                                    # XorType
    | typeOperators AMPERSAND typeOperators                              # EffectIntersectionType
    | typeOperators ( PLUS | MINUS ) typeOperators                       # EffectSumType
    | typeOperators RVAND typeOperators                                  # RvAndType
    | typeOperators ( RVADD | RVSUB ) typeOperators                       # RvAddSubType
    | <assoc=right> typeOperators ARROW_WS typeOperators                 # ArrowType
    | typeOperators BACKSLASH typeOperators                              # EffectAnnotatedType
    | primaryType typeArgs+                                              # ApplyType
    | primaryType                                                        # SimpleType
    ;

primaryType
    : NAME_LOWERCASE                         # VariableType
    | qname                                  # QNameType
    | nameMath                               # MathType
    | UNDERSCORE                             # WildcardType
    | STATIC_UPPER                           # StaticType
    | UNIV                                   # UnivType
    | ( TRUE | FALSE )                       # BoolType
    // A tuple type and a record-row type (`(y = Int32)`, `(x = Int32 | Tail)`, used where a
    // type alias splices into a `{...| tail}` record) share this same paren pair. The reference
    // dispatches upfront via lookahead (Parser2.scala's tupleOrRecordRowType); ANTLR's ALL(*)
    // does not need that, so both element shapes are just alternatives of one element rule.
    | LPAREN ( recordFieldOrType ( COMMA recordFieldOrType )* )? ( BAR type )? RPAREN # TupleType
    | LBRACE BAR RBRACE                                                         # EmptyRecordType
    | LBRACE ( recordFieldType ( COMMA recordFieldType )* ( BAR type )? | BAR type ) RBRACE # RecordType
    | LBRACE ( type ( COMMA type )* )? RBRACE                                    # EffectSetType
    | HASH_LBRACE ( schemaTerm ( COMMA schemaTerm )* )? ( BAR type )? RBRACE    # SchemaType
    | HASH_LPAREN ( schemaTerm ( COMMA schemaTerm )* )? ( BAR type )? RPAREN    # SchemaRowType
    | HASH_BAR ( schemaTerm ( COMMA schemaTerm )* )? ( BAR type )? BAR_HASH     # ExtensibleType
    | ANGLE_L qname ( COMMA qname )* ANGLE_R                                    # CaseSetType
    ;

// Record types use `=`, never `:`. That is what keeps `{ a = t }` distinct
// from a block and from an effect set.
recordFieldType
    : nameLowercase EQUAL type
    ;

recordFieldOrType
    : nameLowercase EQUAL type
    | type
    ;

schemaTerm
    : nameUppercase typeArgs
    | nameUppercase ( LPAREN ( type ( COMMA type )* ( SEMI type )? )? RPAREN )?
    ;

// =====================================================================
// Names
// =====================================================================

// Stops after the first lowercase segment, mirroring Parser2.scala's `nameAllowQualified`'s
// default `tail = NAME_LOWERCASE`: a namespace-qualified reference like `Foo.Bar.baz.qux` stops
// after `baz`, leaving `.qux` unconsumed for the postfix chain to turn into GetField/InvokeMethod.
// Module/type/trait/effect names are conventionally all-uppercase multi-segment paths, so this
// never stops early for them -- it is only observably different from unrestricted consumption when
// a lowercase segment is followed by more segments, which is exactly the case the reference itself
// singles out with `tail`. Was `name ( dot name )*` (unrestricted) until this fix: 1,243
// expression-position qname nodes had the wrong shape as a result (a flat qname where the
// reference produces a qname stopped at the first lowercase segment plus a postfix chain).
qname
    : ( nameUppercase dot )* ( nameLowercase | nameUppercase | nameMath )
    ;

// Unrestricted consumption -- `nameAllowQualified(..., tail = Set())` in the reference, used only
// for Java package/class paths (`java.util.List`), which have lowercase package segments that must
// NOT trigger qname's early stop. Mirrors Parser2.scala's `iimport()` (:911) and `catchRule()`
// (:2811) exactly; every other qname position uses the tail-aware `qname` above, matching the
// reference's own near-universal default.
javaQname
    : name ( dot name )*
    ;

dot : DOT | DOT_WS ;

name
    : nameLowercase
    | nameUppercase
    | nameMath
    ;

variableName
    : nameLowercase
    | nameMath
    | UNDERSCORE
    ;

// Parser2's NAME_FUNCTION = NameLowercase | NameMath | GenericOperator — used for `def` /
// `redef`, signatures, ops, local defs, handlers, and JVM methods. NameUppercase is rejected
// (E6629). Reserved operator tokens (`<=>`, `+`, …) stay on genericOperator for infix use and
// operator sections `(+)`. userDefinedOperator wraps GENERIC_OPERATOR so projection can map it
// to Ident (bare tokens are never emitted).
definitionName
    : nameLowercase
    | nameMath
    | userDefinedOperator
    ;

userDefinedOperator
    : GENERIC_OPERATOR
    ;

nameLowercase : NAME_LOWERCASE ;
// Parser2.scala's NAME_TYPE = Set(NameUppercase, KeywordStaticUppercase): `Static` doubles as
// an ordinary declaration name (`type alias Static = IO` in Prelude.flix) alongside its use as
// a type reference (the primaryExpr/primaryType STATIC_UPPER alternatives).
nameUppercase : NAME_UPPERCASE | STATIC_UPPER ;
nameMath      : NAME_MATH ;

genericOperator
    : GENERIC_OPERATOR
    | PLUS | MINUS | STAR | SLASH | BAR | AMPERSAND | CARET | EQUAL | EQUAL_EQUAL
    | BANG | BANG_EQUAL | ANGLE_L | ANGLE_R | ANGLE_L_EQUAL | ANGLE_R_EQUAL
    | ANGLED_EQUAL | ANGLED_PLUS | ARROW_THIN_L | ARROW_THICK_R | COLON_COLON_COLON
    ;

// =====================================================================
// Statements and expressions
//
// Precedence is transcribed from Parser2.Op.precedence, whose docstring is
// inverted: a LARGER number binds TIGHTER. ANTLR assigns precedence by
// alternative order, earliest tightest, so the table below reads from level 14
// (`not`) down to level 0 (`instanceof`).
//
// Note that the unary prefixes are NOT all tightest: `discard` is level 9,
// below the backtick infix at 10 and user-defined operators at 11.
// =====================================================================

statement
    : expr ( SEMI expr )* SEMI?
    ;

expr
    // --- postfix chain, tighter than every operator ---------------------
    : expr argumentList                                     # ApplyExpr
    | expr dot nameLowercase argumentList                   # InvokeMethodExpr
    | expr dot nameLowercase                                # GetFieldExpr
    | expr HASH nameLowercase                               # RecordSelectExpr
    | expr ARROW_TIGHT nameLowercase ( EQUAL expr )?        # StructFieldExpr
    | expr LBRACK expr RBRACK ( EQUAL expr )?               # IndexExpr
    // --- unary and binary operators, tightest first ---------------------
    | NOT expr                                              # NotExpr
    | ( PLUS | MINUS ) expr                                 # SignExpr
    | ( LAZY | FORCE ) expr                                 # LazyForceExpr
    | expr ( GENERIC_OPERATOR | nameMath ) expr             # UserOpExpr
    | expr BACKTICK qname BACKTICK expr                     # InfixCallExpr
    | DISCARD expr                                          # DiscardExpr
    | expr ANGLED_PLUS expr                                 # AngledPlusExpr
    | expr ( STAR | SLASH ) expr                            # MultExpr
    | expr ( PLUS | MINUS ) expr                            # AddExpr
    | <assoc=right> expr ( COLON_COLON | COLON_COLON_TIGHT | COLON_COLON_COLON ) expr # ConsExpr
    | expr ( ANGLE_L | ANGLE_R | ANGLE_L_EQUAL | ANGLE_R_EQUAL ) expr # CompareExpr
    | expr ( EQUAL_EQUAL | BANG_EQUAL | ANGLED_EQUAL ) expr # EqualityExpr
    | expr AND expr                                         # AndExpr
    | expr OR expr                                          # OrExpr
    | expr INSTANCEOF qname                                 # InstanceOfExpr
    // --- forms whose trailing expression extends greedily ---------------
    | lambdaParams ARROW_WS expr                            # LambdaExpr
    | IF LPAREN expr RPAREN expr ( ELSE expr )?             # IfExpr
    | LET pattern ( COLON typeAndEffect )? EQUAL statement  # LetExpr
    | annotationList? DEF definitionName formalParams ( COLON typeAndEffect )? EQUAL statement # LocalDefExpr
    | REGION variableName block?                            # RegionExpr
    | MATCH expr LBRACE matchRule* RBRACE                   # MatchExpr
    | MATCH pattern ARROW_WS expr                           # MatchLambdaExpr
    | EMATCH pattern ARROW_WS expr                          # EMatchLambdaExpr
    | EMATCH expr LBRACE matchRule* RBRACE                  # EMatchExpr
    | ( CHOOSE | CHOOSE_STAR ) expr LBRACE matchRule* RBRACE # ChooseExpr
    | XVAR qname argumentList?                              # ExtTagExpr
    | ( OPEN_VARIANT | OPEN_VARIANT_AS ) qname expr?        # OpenVariantExpr
    | FOREACH forFragments expr                             # ForeachExpr
    | ( FORA | FORM ) forFragments YIELD expr               # ForYieldExpr
    | TRY expr ( CATCH LBRACE catchRule* RBRACE )*          # TryCatchExpr
    | RUN expr ( WITH expr )*                               # RunWithExpr
    | HANDLER qname ( LBRACE handlerRule* RBRACE )?         # HandlerExpr
    | THROW expr                                            # ThrowExpr
    | UNSAFE type ( AS type )? block                        # UnsafeExpr
    | SPAWN expr ( AT expr )?                               # SpawnExpr
    | PAR LPAREN parFragment ( SEMI parFragment )* RPAREN YIELD expr # ParYieldExpr
    | SELECT LBRACE selectRule* RBRACE                      # SelectExpr
    | CHECKED_CAST LPAREN expr RPAREN                       # CheckedCastExpr
    | CHECKED_ECAST LPAREN expr RPAREN                      # CheckedEffectCastExpr
    | UNCHECKED_CAST LPAREN expr AS typeAndEffect RPAREN    # UncheckedCastExpr
    | NEW qname typeArgs? ( AT expr )? argumentList         # InvokeConstructorExpr
    | NEW qname typeArgs? ( AT expr )? ( LBRACE newBody* RBRACE )? # NewExpr
    | SUPER dot nameLowercase argumentList                  # InvokeSuperMethodExpr
    | SUPER argumentList                                    # InvokeSuperConstructorExpr
    | useClause SEMI expr                                   # UseExpr
    | fixpointExpr                                          # FixpointExpression
    | primaryExpr                                           # PrimaryExpression
    ;

lambdaParams
    : formalParams
    | variableName
    ;

// Parser2's arguments(), used alike by application, method and constructor calls, xvar and
// super -- so every one of them takes named arguments, as it does here. A trailing comma is a
// Parser2 error (TrailingSeparator) and a syntax error here.
argumentList
    : LPAREN ( argument ( COMMA argument )* )? RPAREN
    ;

argument
    : expr ( EQUAL expr )?
    ;

block
    : LBRACE statement? RBRACE
    ;

matchRule
    : CASE pattern ( IF expr )? ARROW_THICK_R statement COMMA?
    ;

catchRule
    : CASE variableName COLON javaQname ARROW_THICK_R statement COMMA?
    ;

handlerRule
    : DEF definitionName formalParams ( COLON typeAndEffect )? EQUAL statement COMMA?
    ;

selectRule
    : CASE pattern ARROW_THIN_L expr ARROW_THICK_R statement COMMA?
    | CASE UNDERSCORE ARROW_THICK_R statement COMMA?
    ;

// `def new(): T = ...` inside a `new Type { ... }` body overrides the constructor
// (Parser2.scala's jvmConstructor, dispatched whenever DEF is immediately followed by NEW) --
// `new` there is the literal keyword, not a name, so it cannot go through `definitionName`
// (jvmMethod) at all. Unlike jvmMethod, the reference does not accept annotations on it.
newBody
    : annotationList? DEF definitionName formalParams ( COLON typeAndEffect )? EQUAL statement
    | DEF NEW LPAREN RPAREN COLON typeAndEffect EQUAL statement
    | nameLowercase EQUAL expr COMMA?
    ;

forFragments
    : LPAREN forFragment ( SEMI forFragment )* RPAREN
    ;

forFragment
    : IF expr
    | pattern ( EQUAL | ARROW_THIN_L ) expr
    ;

parFragment
    : pattern ARROW_THIN_L expr
    ;

// =====================================================================
// Datalog and fixpoint
//
// All five fixpoint keywords share one `fixpointExpressions` rule. Repeating a
// greedy comma-separated expression list at each site is what makes `,`
// ambiguous across the whole language; sharing it confines the cost.
// =====================================================================

fixpointExpr
    : ( SOLVE | PSOLVE ) fixpointExpressions ( PROJECT qname ( COMMA qname )* )?
    | ( QUERY | PQUERY ) fixpointExpressions fixpointClause*
    | INJECT fixpointExpressions INTO predicateAndArity ( COMMA predicateAndArity )*
    ;

// Clause order is deliberately unconstrained. The reference fixes the order,
// but three chained optionals after a greedy expression list is the most
// expensive shape in the grammar; ordering is checked in validation instead.
fixpointClause
    : SELECT ( LPAREN ( expr ( COMMA expr )* )? RPAREN | expr )
    | FROM predicateAtom ( COMMA predicateAtom )*
    | WHERE expr
    | WITH LBRACE qname ( COMMA qname )* RBRACE
    ;

fixpointExpressions
    : expr ( COMMA expr )*
    ;

predicateAndArity
    : nameUppercase SLASH INT_LITERAL
    ;

constraintSet
    : HASH_LBRACE datalogConstraint* RBRACE
    ;

// A constraint is terminated by a dot followed by whitespace, which is a
// distinct token from the qualified-name separator.
datalogConstraint
    : predicateHead ( COLON_MINUS predicateBody ( COMMA predicateBody )* )? ( DOT_WS | DOT )
    ;

predicateHead
    : nameUppercase ( LPAREN ( expr ( COMMA expr )* )? ( SEMI expr )? RPAREN )?
    ;

predicateBody
    : IF LPAREN expr RPAREN
    | IF expr
    | LET ( LPAREN variableName ( COMMA variableName )* RPAREN | variableName ) EQUAL expr
    | predicateAtom
    ;

predicateAtom
    : NOT? FIX? nameUppercase
      ( LPAREN ( pattern ( COMMA pattern )* )? ( SEMI pattern )? RPAREN )?
    ;

// =====================================================================
// Primary expressions
// =====================================================================

// `Static` before `qname`: nameUppercase also accepts STATIC_UPPER for declaration names,
// so NamePrimary would otherwise steal Expr.Static. Lowercase `static` is reserved but
// unused — it must not parse as Expr.Static (lexical__static-lowercase-is-reserved-but-unused).
primaryExpr
    : STATIC_UPPER                                               # StaticPrimary
    | qname                                                      # NamePrimary
    | ( INT_LITERAL | FLOAT_LITERAL | HEX_LITERAL | CHAR_LITERAL
      | REGEX_LITERAL | TRUE | FALSE | NULL )                    # LiteralPrimary
    | plainString                                                # StringPrimary
    | interpolatedString                                         # InterpolationPrimary
    | DEBUG_INTERPOLATOR stringLiteral                           # DebugPrimary
    | HOLE_ANONYMOUS                                             # HolePrimary
    | HOLE_NAMED                                                 # NamedHolePrimary
    | HOLE_VARIABLE                                              # HoleVariablePrimary
    | BUILT_IN                                                   # IntrinsicPrimary
    | UNDERSCORE                                                 # WildcardPrimary
    | LPAREN RPAREN                                              # UnitPrimary
    | LPAREN argument RPAREN                                     # ParenPrimary
    | LPAREN argument COLON typeAndEffect RPAREN                 # AscribePrimary
    | LPAREN argument ( COLON typeAndEffect )? ( COMMA argument )+ RPAREN # TuplePrimary
    | LPAREN genericOperator RPAREN                              # OperatorSectionPrimary
    | constraintSet                                              # ConstraintSetPrimary
    | HASH_LPAREN ( predicateParam ( COMMA predicateParam )* )? RPAREN ARROW_WS expr # PredicateLambdaPrimary
    | collectionLiteral                                          # CollectionPrimary
    | recordOperation                                            # RecordPrimary
    | block                                                      # BlockPrimary
    ;

predicateParam
    : nameUppercase ( LPAREN ( type ( COMMA type )* )? ( SEMI type )? RPAREN )?
    ;

collectionLiteral
    : ARRAY_HASH LBRACE ( expr ( COMMA expr )* )? RBRACE ( AT expr )?
    | VECTOR_HASH LBRACE ( expr ( COMMA expr )* )? RBRACE
    | LIST_HASH LBRACE ( expr ( COMMA expr )* )? RBRACE
    | SET_HASH LBRACE ( expr ( COMMA expr )* )? RBRACE
    | MAP_HASH LBRACE ( mapEntry ( COMMA mapEntry )* )? RBRACE
    ;

mapEntry
    : expr ARROW_THICK_R expr
    ;

// `{}` is an empty record operation; a non-empty brace is a block unless the
// first two tokens look like a record field or a record extension/restriction.
recordOperation
    : LBRACE ( recordOpField ( COMMA recordOpField )* ( BAR expr )? )? RBRACE
    ;

recordOpField
    : ( PLUS | MINUS )? nameLowercase ( EQUAL expr )?
    ;

stringLiteral
    : plainString
    | interpolatedString
    ;

plainString
    : STRING_START STRING_CONTENT* STRING_END
    ;

interpolatedString
    : STRING_START STRING_CONTENT* INTERPOLATION_START expr INTERPOLATION_END
      ( STRING_CONTENT | INTERPOLATION_START expr INTERPOLATION_END )* STRING_END
    ;

// =====================================================================
// Patterns
// =====================================================================

pattern
    : <assoc=right> pattern ( COLON_COLON | COLON_COLON_TIGHT ) pattern # ConsPattern
    | primaryPattern                            # PrimaryPat
    ;

primaryPattern
    : qname ( LPAREN ( pattern ( COMMA pattern )* )? RPAREN )?
    | recordPattern
    | tuplePattern
    | variableName
    | MINUS ( INT_LITERAL | FLOAT_LITERAL | HEX_LITERAL )
    | INT_LITERAL
    | FLOAT_LITERAL
    | HEX_LITERAL
    | CHAR_LITERAL
    | REGEX_LITERAL
    | stringLiteral
    | TRUE
    | FALSE
    | NULL
    ;

tuplePattern
    : LPAREN ( pattern ( COMMA pattern )* )? RPAREN
    ;

recordPattern
    : LBRACE ( recordFieldPattern ( COMMA recordFieldPattern )* ( BAR pattern )? )? RBRACE
    ;

recordFieldPattern
    : nameLowercase ( EQUAL pattern )?
    ;
