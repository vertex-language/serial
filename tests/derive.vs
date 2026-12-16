// Comprehensive derive tests for `@derive(Serialize, Deserialize)` and all
// `@serial(…)` attributes (serde's `test_suite`).
package serial_tests

@cfg(feature = "derive")
import { SortedMap } from "collections"
@cfg(feature = "derive")
import { Serialize, Deserialize, Serializer, Deserializer } from "serial"
@cfg(feature = "derive")
import { Token, assertTokens, assertSerTokens, assertDeTokens, assertDeTokensError } from "serial/test"

// --- Structs & classes ---

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct UnitS

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct NewtypeS(int32)

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct TupleS(int32, string)

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(renameAll = "snake_case")
struct ModelInfo {
    id: string
    @serial(rename = "sha", alias = "commit_sha")
    commit: string
    @serial(default)
    gated: bool
    @serial(skipSerializingIf = "Option.isNone")
    pipelineTag: Option<string>
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
class PointClass {
    x: int32
    y: int32
}

@cfg(feature = "derive")
@test
func derivedStructsAndClasses() {
    assertTokens(&UnitS, &[Token.UnitStruct { name: "UnitS" }])
    assertTokens(&NewtypeS(42), &[Token.NewtypeStruct { name: "NewtypeS" }, Token.I32(42)])
    assertTokens(&TupleS(1, "hi".toString()), &[
        Token.TupleStruct { name: "TupleS", len: 2 },
        Token.I32(1),
        Token.Str("hi"),
        Token.TupleStructEnd
    ])

    let m = ModelInfo {
        id: "llama".toString(),
        commit: "abc".toString(),
        gated: false,
        pipelineTag: None
    }
    assertTokens(&m, &[
        Token.Struct { name: "ModelInfo", len: 3 },
        Token.Str("id"), Token.Str("llama"),
        Token.Str("sha"), Token.Str("abc"),
        Token.Str("gated"), Token.Bool(false),
        Token.StructEnd
    ])
    // Alias + default + missing Option field
    assertDeTokens(&m, &[
        Token.Struct { name: "ModelInfo", len: 2 },
        Token.Str("id"), Token.Str("llama"),
        Token.Str("commit_sha"), Token.Str("abc"),
        Token.StructEnd
    ])

    let m2 = ModelInfo {
        id: "llama".toString(),
        commit: "abc".toString(),
        gated: true,
        pipelineTag: Some("text-generation".toString())
    }
    assertTokens(&m2, &[
        Token.Struct { name: "ModelInfo", len: 4 },
        Token.Str("id"), Token.Str("llama"),
        Token.Str("sha"), Token.Str("abc"),
        Token.Str("gated"), Token.Bool(true),
        Token.Str("pipeline_tag"), Token.Some, Token.Str("text-generation"),
        Token.StructEnd
    ])

    let c = PointClass { x: 3, y: 4 }
    assertTokens(&c, &[
        Token.Struct { name: "PointClass", len: 2 },
        Token.Str("x"), Token.I32(3),
        Token.Str("y"), Token.I32(4),
        Token.StructEnd
    ])
}

// --- Generics & borrowing ---

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct Wrapper<T> {
    inner: T
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct Borrowed<a> {
    @serial(borrow)
    name: &a string
}

@cfg(feature = "derive")
@test
func genericsAndBorrow() {
    assertTokens(&Wrapper { inner: 9 as int32 }, &[
        Token.Struct { name: "Wrapper", len: 1 },
        Token.Str("inner"), Token.I32(9),
        Token.StructEnd
    ])
    let b = Borrowed { name: "ada" }
    assertDeTokens(&b, &[
        Token.Struct { name: "Borrowed", len: 1 },
        Token.Str("name"), Token.BorrowedStr("ada"),
        Token.StructEnd
    ])
}

// --- denyUnknownFields, default = "fn", skip, skipSerializing, skipDeserializing ---

@cfg(feature = "derive")
func defaultPort() -> uint16 { 8080 }

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(denyUnknownFields)
struct StrictConfig {
    host: string
    @serial(default = "defaultPort")
    port: uint16
    @serial(skip)
    runtimeId: int32
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug, Default)
@serial(default)
struct PartialDefault {
    a: int32
    b: string
}

@cfg(feature = "derive")
@test
func defaultsSkipAndDenyUnknown() {
    let cfg = StrictConfig { host: "localhost".toString(), port: 8080, runtimeId: 0 }
    assertDeTokens(&cfg, &[
        Token.Map { len: Some(1) },
        Token.Str("host"), Token.Str("localhost"),
        Token.MapEnd
    ])
    assertDeTokensError<StrictConfig>(&[
        Token.Map { len: Some(2) },
        Token.Str("host"), Token.Str("localhost"),
        Token.Str("extra")
    ], "unknown field `extra`, expected `host` or `port`")

    let pd = PartialDefault { a: 5, b: String.new() }
    assertDeTokens(&pd, &[
        Token.Map { len: Some(1) },
        Token.Str("a"), Token.I32(5),
        Token.MapEnd
    ])
}

// --- transparent, from, tryFrom, into ---

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(transparent)
struct UserId {
    raw: uint64
}

@cfg(feature = "derive")
@derive(Clone, Serialize, Deserialize, PartialEq, Debug)
@serial(from = "int32", into = "int32")
struct EvenOrAny {
    v: int32
}

@cfg(feature = "derive")
implement From<int32> for EvenOrAny {
    func from(v: int32) -> EvenOrAny { EvenOrAny { v } }
}

@cfg(feature = "derive")
implement From<EvenOrAny> for int32 {
    func from(e: EvenOrAny) -> int32 { e.v }
}

@cfg(feature = "derive")
@derive(Deserialize, PartialEq, Debug)
@serial(tryFrom = "int32")
struct Positive {
    v: int32
}

@cfg(feature = "derive")
implement TryFrom<int32> for Positive {
    type Error = &static string
    func tryFrom(v: int32) -> Result<Positive, &static string> {
        if v > 0 { Ok(Positive { v }) } else { Err("must be positive") }
    }
}

@cfg(feature = "derive")
@test
func transparentAndConversions() {
    assertTokens(&UserId { raw: 77 }, &[Token.U64(77)])
    assertTokens(&EvenOrAny { v: -3 }, &[Token.I32(-3)])
    assertDeTokens(&Positive { v: 5 }, &[Token.I32(5)])
    assertDeTokensError<Positive>(&[Token.I32(0)], "must be positive")
}

// --- serializeWith, deserializeWith, with ---

@cfg(feature = "derive")
func serDoubled<S: Serializer>(v: &int32, s: S) -> Result<S.Ok, S.Error> {
    s.serializeI32(*v * 2)
}

@cfg(feature = "derive")
func deHalved<de, D: Deserializer<de>>(d: D) -> Result<int32, D.Error> {
    let n = int32.deserialize(d)?
    Ok(n / 2)
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct Scaled {
    @serial(serializeWith = "serDoubled", deserializeWith = "deHalved")
    n: int32
}

@cfg(feature = "derive")
@test
func customWithHooks() {
    assertTokens(&Scaled { n: 21 }, &[
        Token.Struct { name: "Scaled", len: 1 },
        Token.Str("n"), Token.I32(42),
        Token.StructEnd
    ])
}

// --- flatten ---

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct Pagination {
    limit: uint64
    offset: uint64
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct UsersQuery {
    filter: string
    @serial(flatten)
    page: Pagination
}

@cfg(feature = "derive")
@test
func flattenedStructs() {
    let q = UsersQuery {
        filter: "active".toString(),
        page: Pagination { limit: 10, offset: 20 }
    }
    assertTokens(&q, &[
        Token.Map { len: None },
        Token.Str("filter"), Token.Str("active"),
        Token.Str("limit"), Token.U64(10),
        Token.Str("offset"), Token.U64(20),
        Token.MapEnd
    ])
}

// --- All 4 enum tagging modes + other + per-variant untagged ---

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(renameAll = "snake_case", renameAllFields = "kebab-case")
enum ExternalEnum {
    EmptyUnit
    OneVal(int32)
    PairVal(int32, bool)
    StructVal { firstName: string }
    @serial(other)
    Unknown
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(tag = "type")
enum InternalEnum {
    Ping
    Request { id: string }
    Paged(Pagination)
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(tag = "t", content = "c")
enum AdjacentEnum {
    Idle
    Code(int32)
    Coords(int32, int32)
    Msg { text: string }
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(untagged)
enum UntaggedEnum {
    Num(int32)
    Text(string)
    Pair(int32, int32)
}

@cfg(feature = "derive")
@test
func enumExternal() {
    assertTokens(&ExternalEnum.EmptyUnit, &[
        Token.UnitVariant { name: "ExternalEnum", variant: "empty_unit" }
    ])
    assertTokens(&ExternalEnum.OneVal(7), &[
        Token.NewtypeVariant { name: "ExternalEnum", variant: "one_val" },
        Token.I32(7)
    ])
    assertTokens(&ExternalEnum.PairVal(1, true), &[
        Token.TupleVariant { name: "ExternalEnum", variant: "pair_val", len: 2 },
        Token.I32(1), Token.Bool(true),
        Token.TupleVariantEnd
    ])
    assertTokens(&ExternalEnum.StructVal { firstName: "Ada".toString() }, &[
        Token.StructVariant { name: "ExternalEnum", variant: "struct_val", len: 1 },
        Token.Str("first-name"), Token.Str("Ada"),
        Token.StructVariantEnd
    ])
    assertDeTokens(&ExternalEnum.Unknown, &[
        Token.UnitVariant { name: "ExternalEnum", variant: "future_variant" }
    ])
}

@cfg(feature = "derive")
@test
func enumInternal() {
    assertTokens(&InternalEnum.Ping, &[
        Token.Struct { name: "Ping", len: 1 },
        Token.Str("type"), Token.Str("Ping"),
        Token.StructEnd
    ])
    assertTokens(&InternalEnum.Request { id: "1".toString() }, &[
        Token.Struct { name: "Request", len: 2 },
        Token.Str("type"), Token.Str("Request"),
        Token.Str("id"), Token.Str("1"),
        Token.StructEnd
    ])
    assertTokens(&InternalEnum.Paged(Pagination { limit: 5, offset: 0 }), &[
        Token.Map { len: None },
        Token.Str("type"), Token.Str("Paged"),
        Token.Str("limit"), Token.U64(5),
        Token.Str("offset"), Token.U64(0),
        Token.MapEnd
    ])
}

@cfg(feature = "derive")
@test
func enumAdjacent() {
    assertTokens(&AdjacentEnum.Idle, &[
        Token.Struct { name: "AdjacentEnum", len: 1 },
        Token.Str("t"), Token.Str("Idle"),
        Token.StructEnd
    ])
    assertTokens(&AdjacentEnum.Code(200), &[
        Token.Struct { name: "AdjacentEnum", len: 2 },
        Token.Str("t"), Token.Str("Code"),
        Token.Str("c"), Token.I32(200),
        Token.StructEnd
    ])
    assertDeTokens(&AdjacentEnum.Code(200), &[
        Token.Map { len: Some(2) },
        Token.Str("c"), Token.I32(200),
        Token.Str("t"), Token.Str("Code"),
        Token.MapEnd
    ])
    assertTokens(&AdjacentEnum.Msg { text: "ok".toString() }, &[
        Token.Struct { name: "AdjacentEnum", len: 2 },
        Token.Str("t"), Token.Str("Msg"),
        Token.Str("c"),
        Token.Struct { name: "Msg", len: 1 },
        Token.Str("text"), Token.Str("ok"),
        Token.StructEnd,
        Token.StructEnd
    ])
}

@cfg(feature = "derive")
@test
func enumUntagged() {
    assertTokens(&UntaggedEnum.Num(9), &[Token.I32(9)])
    assertTokens(&UntaggedEnum.Text("hi".toString()), &[Token.Str("hi")])
    assertTokens(&UntaggedEnum.Pair(1, 2), &[
        Token.Tuple { len: 2 }, Token.I32(1), Token.I32(2), Token.TupleEnd
    ])
}

// --- remote + getter ---

@cfg(feature = "derive")
@derive(PartialEq, Debug)
struct ForeignPoint {
    x: int32
    y: int32
}

@cfg(feature = "derive")
func foreignY(p: &ForeignPoint) -> int32 { p.y }

@cfg(feature = "derive")
@derive(Serialize, Deserialize)
@serial(remote = "ForeignPoint")
struct ForeignPointDef {
    x: int32
    @serial(getter = "foreignY")
    y: int32
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
struct UsesRemote {
    @serial(with = "ForeignPointDef")
    pt: ForeignPoint
}

@cfg(feature = "derive")
@test
func remoteAndGetter() {
    let u = UsesRemote { pt: ForeignPoint { x: 10, y: 20 } }
    assertTokens(&u, &[
        Token.Struct { name: "UsesRemote", len: 1 },
        Token.Str("pt"),
        Token.Struct { name: "ForeignPointDef", len: 2 },
        Token.Str("x"), Token.I32(10),
        Token.Str("y"), Token.I32(20),
        Token.StructEnd,
        Token.StructEnd
    ])
}

// --- variantIdentifier, fieldIdentifier, expecting, bound, per-variant untagged, split rename ---

@cfg(feature = "derive")
@derive(Deserialize, PartialEq, Debug)
@serial(fieldIdentifier, renameAll = "snake_case")
enum FieldId {
    FirstName
    LastName
    Other(string)
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(expecting = "a custom pair", crate = "serial")
struct SplitRename {
    @serial(rename(serialize = "out_x", deserialize = "in_x"))
    x: int32
    @serial(skipSerializing, default)
    secret: int32
}

@cfg(feature = "derive")
@derive(Serialize, Deserialize, PartialEq, Debug)
enum MixedEnum {
    Tagged(int32)
    @serial(untagged)
    RawStr(string)
}

@cfg(feature = "derive")
@test
func identifierExpectingAndMixedUntagged() {
    assertDeTokens(&FieldId.FirstName, &[Token.Str("first_name")])
    assertDeTokens(&FieldId.Other("age".toString()), &[Token.Str("age")])

    let sr = SplitRename { x: 7, secret: 99 }
    assertSerTokens(&sr, &[
        Token.Struct { name: "SplitRename", len: 1 },
        Token.Str("out_x"), Token.I32(7),
        Token.StructEnd
    ])
    assertDeTokens(&SplitRename { x: 7, secret: 0 }, &[
        Token.Map { len: Some(1) },
        Token.Str("in_x"), Token.I32(7),
        Token.MapEnd
    ])
    assertDeTokensError<SplitRename>(&[Token.Bool(true)], "invalid type: boolean `true`, expected a custom pair")

    assertTokens(&MixedEnum.Tagged(5), &[
        Token.NewtypeVariant { name: "MixedEnum", variant: "Tagged" },
        Token.I32(5)
    ])
    assertTokens(&MixedEnum.RawStr("plain".toString()), &[Token.Str("plain")])
}
