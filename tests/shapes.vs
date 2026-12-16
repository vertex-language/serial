// Structs and enums, and deserializing from values in memory.
package serial_tests

import { HashMap, SortedMap } from "collections"
import { Deserialize, Serialize } from "serial"
import { Error, IgnoredAny, IntoDeserializer, Unexpected } from "serial/de"
import { Error as ValueError, MapDeserializer, SeqDeserializer, StrDeserializer } from "serial/de/value"
import { Bytes, ByteBuf } from "serial/bytes"
import { Token, assertTokens, assertSerTokens, assertDeTokens, assertDeTokensError } from "serial/test"

@test
func structs() {
    let s = Sibling { rfilename: "a.bin".toString(), size: Some(3) }
    assertTokens(&s, &[
        Token.Struct { name: "Sibling", len: 2 },
        Token.Str("rfilename"), Token.Str("a.bin"),
        Token.Str("size"), Token.Some, Token.U64(3),
        Token.StructEnd
    ])
    // Any order, unknown fields skipped, missing options empty.
    assertDeTokens(&Sibling { rfilename: "b".toString(), size: None }, &[
        Token.Map { len: Some(2) },
        Token.Str("extra"), Token.Seq { len: Some(1) }, Token.Map { len: Some(0) }, Token.MapEnd, Token.SeqEnd,
        Token.Str("rfilename"), Token.Str("b"),
        Token.MapEnd
    ])
    assertDeTokens(&s, &[Token.Seq { len: Some(2) }, Token.Str("a.bin"), Token.Some, Token.U64(3), Token.SeqEnd])
    assertDeTokensError<Sibling>(&[Token.Struct { name: "Sibling", len: 2 }, Token.StructEnd], "missing field `rfilename`")
    assertDeTokensError<Sibling>(&[
        Token.Struct { name: "Sibling", len: 2 },
        Token.Str("rfilename"), Token.Str("b"),
        Token.Str("rfilename")
    ], "duplicate field `rfilename`")
    assertDeTokensError<Sibling>(&[Token.Str("b")], "invalid type: string \"b\", expected struct Sibling")
}

@test
func enums() {
    assertTokens(&Shape.Unit, &[Token.UnitVariant { name: "Shape", variant: "Unit" }])
    assertTokens(&Shape.Newtype(1), &[Token.NewtypeVariant { name: "Shape", variant: "Newtype" }, Token.I32(1)])
    assertTokens(&Shape.Tuple(1, "x".toString()), &[
        Token.TupleVariant { name: "Shape", variant: "Tuple", len: 2 },
        Token.I32(1), Token.Str("x"),
        Token.TupleVariantEnd
    ])
    assertTokens(&Shape.Struct { a: 1 }, &[
        Token.StructVariant { name: "Shape", variant: "Struct", len: 1 },
        Token.Str("a"), Token.I32(1),
        Token.StructVariantEnd
    ])
    // The same, written as a name and then the data.
    assertTokens(&Shape.Unit, &[Token.Enum { name: "Shape" }, Token.Str("Unit"), Token.Unit])
    assertTokens(&Shape.Newtype(1), &[Token.Enum { name: "Shape" }, Token.Str("Newtype"), Token.I32(1)])
    assertTokens(&Shape.Tuple(1, "x".toString()), &[
        Token.Enum { name: "Shape" }, Token.Str("Tuple"),
        Token.Seq { len: Some(2) }, Token.I32(1), Token.Str("x"), Token.SeqEnd
    ])
    assertTokens(&Shape.Struct { a: 1 }, &[
        Token.Enum { name: "Shape" }, Token.Str("Struct"),
        Token.Map { len: Some(1) }, Token.Str("a"), Token.I32(1), Token.MapEnd
    ])
    // A variant can come as its index.
    assertDeTokens(&Shape.Newtype(1), &[Token.Enum { name: "Shape" }, Token.U32(1), Token.I32(1)])
    assertDeTokensError<Shape>(&[Token.UnitVariant { name: "Shape", variant: "Cube" }], "unknown variant `Cube`, expected one of `Unit`, `Newtype`, `Tuple`, `Struct`")
}

@test
func bytes() {
    let data: &static [uint8] = &[1, 2]
    assertTokens(&ByteBuf.from(vec[1, 2]), &[Token.Bytes(&[1, 2])])
    assertDeTokens(&ByteBuf.from(vec[1, 2]), &[Token.ByteBuf(&[1, 2])])
    assertDeTokens(&ByteBuf.from(vec[1, 2]), &[Token.Seq { len: Some(2) }, Token.U8(1), Token.U8(2), Token.SeqEnd])
    assertSerTokens(&Bytes(data), &[Token.Bytes(&[1, 2])])
    assertDeTokens(&Bytes(data), &[Token.BorrowedBytes(&[1, 2])])
}

@test
func ignoredValues() {
    assertDeTokens(&IgnoredAny, &[
        Token.Map { len: None },
        Token.Str("a"), Token.Seq { len: None }, Token.Some, Token.I32(1), Token.SeqEnd,
        Token.Str("b"), Token.NewtypeVariant { name: "E", variant: "V" }, Token.Unit,
        Token.MapEnd
    ])
}

@test
func valuesInMemory() {
    let n: Result<uint8, ValueError> = Deserialize.deserialize((5 as int64).intoDeserializer())
    assertEq(n.unwrap(), 5)
    let big: Result<uint8, ValueError> = Deserialize.deserialize((500 as int64).intoDeserializer())
    assertEq(big.unwrapErr().toString(), "invalid value: integer `500`, expected uint8")
    let shape: Result<Shape, ValueError> = Shape.deserialize("Unit".intoDeserializer())
    assertEq(shape.unwrap(), Shape.Unit)
    let wrong: Result<Shape, ValueError> = Shape.deserialize("Newtype".intoDeserializer())
    assertEq(wrong.unwrapErr().toString(), "invalid type: unit variant, expected newtype variant")

    let list: Result<Vec<uint16>, ValueError> = Deserialize.deserialize(vec[1 as uint8, 2].intoDeserializer())
    assertEq(list.unwrap(), vec[1, 2])
    let long: Result<(uint8, uint8), ValueError> = Deserialize.deserialize(vec[1 as uint8, 2, 3].intoDeserializer())
    assertEq(long.unwrapErr().toString(), "invalid length 3, expected 2 elements in sequence")

    let map: SortedMap<&static string, uint64> = [("size", 7)].intoIter().collect()
    let copied: Result<HashMap<string, uint32>, ValueError> = Deserialize.deserialize(map.clone().intoDeserializer())
    assertEq(copied.unwrap()["size"], 7)
    // A map reads as a sequence of pairs, too.
    let pairs: Result<Vec<(string, uint64)>, ValueError> = Deserialize.deserialize(map.intoDeserializer())
    assertEq(pairs.unwrap(), vec[("size".toString(), 7)])
    let missing: Result<Sibling, ValueError> = {
        let empty: SortedMap<&static string, uint64> = SortedMap.new()
        Deserialize.deserialize(empty.intoDeserializer())
    }
    assertEq(missing.unwrapErr().toString(), "missing field `rfilename`")
}

@test
func errorText() {
    let exp = "thing"
    let cases: [(Unexpected<static>, &static string); 9] = [
        (Unexpected.Bool(true), "boolean `true`"),
        (Unexpected.Float(1.0), "floating point `1.0`"),
        (Unexpected.Float(float64.INFINITY), "floating point `inf`"),
        (Unexpected.Char('c'), "character `c`"),
        (Unexpected.Str("a\n"), "string \"a\\n\""),
        (Unexpected.Bytes(&[1]), "byte array"),
        (Unexpected.Unit, "unit value"),
        (Unexpected.Map, "map"),
        (Unexpected.Other("date"), "date")
    ]
    for (unexp, text) in cases {
        let e: ValueError = Error.invalidType(unexp, &exp)
        assertEq(e.toString(), format("invalid type: {text}, expected thing"))
    }
    let none: ValueError = Error.unknownField("x", &[])
    assertEq(none.toString(), "unknown field `x`, there are no fields")
}
