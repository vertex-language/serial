// The standard library's types, as tokens: serde's `test_ser` and `test_de`.
package serial_tests

import { Cow } from "borrow"
import { Box } from "boxed"
import { Cell, RefCell } from "cell"
import { Deque, HashMap, HashSet, SortedMap, SortedSet } from "collections"
import { CString } from "ffi"
import { PhantomData } from "marker"
import { IpAddress, Ipv4Address } from "net"
import { NonZeroUint8, Wrapping } from "num"
import { Bound, Range } from "ops"
@cfg(feature = "rc")
import { Rc, Weak } from "rc"
import { Str } from "str"
import { Mutex } from "sync"
@cfg(feature = "rc")
import { Arc } from "sync"
import { AtomicBool, AtomicInt32, AtomicUint64, Ordering } from "sync/atomic"
import { Duration, Timestamp } from "time"
import { Deserialize } from "serial"
import { Error as ValueError, I32Deserializer } from "serial/de/value"
import { Token, assertTokens, assertSerTokens, assertDeTokens, assertDeTokensError, assertCompactSerTokens, assertCompactDeTokens } from "serial/test"

@test
func primitives() {
    assertTokens(&true, &[Token.Bool(true)])
    assertTokens(&(-5 as int8), &[Token.I8(-5)])
    assertTokens(&(300 as int16), &[Token.I16(300)])
    assertTokens(&(-70000 as int32), &[Token.I32(-70000)])
    assertTokens(&(1 as int64), &[Token.I64(1)])
    assertTokens(&(200 as uint8), &[Token.U8(200)])
    assertTokens(&(1 as uint16), &[Token.U16(1)])
    assertTokens(&(1 as uint32), &[Token.U32(1)])
    assertTokens(&uint64.MAX, &[Token.U64(uint64.MAX)])
    assertTokens(&(7 as int128), &[Token.I128(7)])
    assertTokens(&(7 as uint128), &[Token.U128(7)])
    assertTokens(&(1.5 as float32), &[Token.F32(1.5)])
    assertTokens(&1.5, &[Token.F64(1.5)])
    assertTokens(&'a', &[Token.Char('a')])
    assertTokens(&(3 as uint), &[Token.U64(3)])
    assertTokens(&(-3 as int), &[Token.I64(-3)])
    assertTokens(&(), &[Token.Unit])
}

@test
func integersConvertWhenTheyFit() {
    assertDeTokens(&(1 as int8), &[Token.U64(1)])
    assertDeTokens(&(1 as uint64), &[Token.I8(1)])
    assertDeTokens(&(1 as int128), &[Token.U8(1)])
    assertDeTokens(&1.0, &[Token.I32(1)])
    assertDeTokens(&'x', &[Token.Str("x")])
    assertDeTokensError<uint8>(&[Token.I32(-1)], "invalid value: integer `-1`, expected uint8")
    assertDeTokensError<int8>(&[Token.U64(128)], "invalid value: integer `128`, expected int8")
    assertDeTokensError<uint64>(&[Token.F64(1.0)], "invalid type: floating point `1.0`, expected uint64")
    assertDeTokensError<bool>(&[Token.Str("yes")], "invalid type: string \"yes\", expected a boolean")
    assertDeTokensError<char>(&[Token.Str("ab")], "invalid value: string \"ab\", expected a character")
}

@test
func text() {
    let owned = "abc".toString()
    assertTokens(&owned, &[Token.Str("abc")])
    assertDeTokens(&owned, &[Token.String("abc")])
    assertDeTokens(&owned, &[Token.BorrowedStr("abc")])
    let borrowed: &static string = "abc"
    assertDeTokens(&borrowed, &[Token.BorrowedStr("abc")])
    assertDeTokensError<&static string>(&[Token.Str("abc")], "invalid type: string \"abc\", expected a borrowed string")
    let cow: Cow<static, Str> = Cow.Borrowed("abc")
    assertTokens(&cow, &[Token.Str("abc")])
    assertTokens(&Box.new(owned), &[Token.Str("abc")])
}

@test
func options() {
    let none: Option<int32> = None
    assertTokens(&none, &[Token.None])
    assertTokens(&Some(1 as int32), &[Token.Some, Token.I32(1)])
    assertDeTokens(&none, &[Token.Unit])
}

@test
func sequences() {
    assertTokens(&vec[1 as int32, 2], &[Token.Seq { len: Some(2) }, Token.I32(1), Token.I32(2), Token.SeqEnd])
    let empty: Vec<int32> = Vec.new()
    assertTokens(&empty, &[Token.Seq { len: Some(0) }, Token.SeqEnd])
    let set: SortedSet<int32> = [2, 1].intoIter().collect()
    assertTokens(&set, &[Token.Seq { len: Some(2) }, Token.I32(1), Token.I32(2), Token.SeqEnd])
    let one: HashSet<int32> = [1].intoIter().collect()
    assertTokens(&one, &[Token.Seq { len: Some(1) }, Token.I32(1), Token.SeqEnd])
    var deque: Deque<int32> = Deque.new()
    deque.pushBack(2)
    deque.pushFront(1)
    assertTokens(&deque, &[Token.Seq { len: Some(2) }, Token.I32(1), Token.I32(2), Token.SeqEnd])
    assertSerTokens(&[1 as int32, 2][..], &[Token.Seq { len: Some(2) }, Token.I32(1), Token.I32(2), Token.SeqEnd])
    assertDeTokensError<Vec<int32>>(&[Token.Bool(true)], "invalid type: boolean `true`, expected a sequence")
}

@test
func tuplesAndArrays() {
    assertTokens(&(1 as int32, true), &[Token.Tuple { len: 2 }, Token.I32(1), Token.Bool(true), Token.TupleEnd])
    assertTokens(&[1 as int32, 2, 3], &[Token.Tuple { len: 3 }, Token.I32(1), Token.I32(2), Token.I32(3), Token.TupleEnd])
    let none: [int32; 0] = []
    assertTokens(&none, &[Token.Tuple { len: 0 }, Token.TupleEnd])
    assertDeTokensError<(int32, int32, int32)>(&[Token.Tuple { len: 3 }, Token.I32(1), Token.TupleEnd], "invalid length 1, expected a tuple of size 3")
    assertDeTokensError<[int32; 2]>(&[Token.Seq { len: Some(2) }, Token.I32(1), Token.SeqEnd], "invalid length 1, expected an array of length 2")
}

@test
func maps() {
    let map: SortedMap<string, int32> = [("b".toString(), 2), ("a".toString(), 1)].intoIter().collect()
    assertTokens(&map, &[Token.Map { len: Some(2) }, Token.Str("a"), Token.I32(1), Token.Str("b"), Token.I32(2), Token.MapEnd])
    var one: HashMap<int32, bool> = HashMap.new()
    one.insert(1, true)
    assertTokens(&one, &[Token.Map { len: Some(1) }, Token.I32(1), Token.Bool(true), Token.MapEnd])
    // The last of two equal keys wins.
    let last: SortedMap<int32, int32> = [(1, 5)].intoIter().collect()
    assertDeTokens(&last, &[Token.Map { len: None }, Token.I32(1), Token.I32(4), Token.I32(1), Token.I32(5), Token.MapEnd])
}

@test
func results() {
    let ok: Result<int32, bool> = Ok(1)
    let err: Result<int32, bool> = Err(true)
    assertTokens(&ok, &[Token.NewtypeVariant { name: "Result", variant: "Ok" }, Token.I32(1)])
    assertTokens(&err, &[Token.NewtypeVariant { name: "Result", variant: "Err" }, Token.Bool(true)])
    assertDeTokensError<Result<int32, bool>>(&[Token.UnitVariant { name: "Result", variant: "Maybe" }], "unknown variant `Maybe`, expected `Ok` or `Err`")
}

@test
func timeAndRanges() {
    let d = Duration.new(1, 2)
    assertTokens(&d, &[
        Token.Struct { name: "Duration", len: 2 },
        Token.Str("secs"), Token.U64(1),
        Token.Str("nanos"), Token.U32(2),
        Token.StructEnd
    ])
    assertDeTokensError<Duration>(&[
        Token.Struct { name: "Duration", len: 2 },
        Token.Str("secs"), Token.U64(1),
        Token.Str("days")
    ], "unknown field `days`, expected `secs` or `nanos`")
    let t = Timestamp.UNIX_EPOCH + Duration.new(1, 2)
    assertTokens(&t, &[
        Token.Struct { name: "SystemTime", len: 2 },
        Token.Str("secs_since_epoch"), Token.U64(1),
        Token.Str("nanos_since_epoch"), Token.U32(2),
        Token.StructEnd
    ])
    let r: Range<uint32> = 1..2
    assertTokens(&r, &[
        Token.Struct { name: "Range", len: 2 },
        Token.Str("start"), Token.U32(1),
        Token.Str("end"), Token.U32(2),
        Token.StructEnd
    ])
    let b: Bound<uint8> = Bound.Included(0)
    assertTokens(&b, &[Token.NewtypeVariant { name: "Bound", variant: "Included" }, Token.U8(0)])
    let u: Bound<uint8> = Bound.Unbounded
    assertTokens(&u, &[Token.UnitVariant { name: "Bound", variant: "Unbounded" }])
}

@test
func addressesHaveTwoForms() {
    let ip = Ipv4Address.new(1, 2, 3, 4)
    assertTokens(&ip, &[Token.Str("1.2.3.4")])
    let bytes: &static [Token] = &[Token.Tuple { len: 4 }, Token.U8(1), Token.U8(2), Token.U8(3), Token.U8(4), Token.TupleEnd]
    assertCompactSerTokens(&ip, bytes)
    assertCompactDeTokens(&ip, bytes)
    let any = IpAddress.V4(ip)
    assertTokens(&any, &[Token.Str("1.2.3.4")])
    assertCompactSerTokens(&any, &[
        Token.NewtypeVariant { name: "IpAddr", variant: "V4" },
        Token.Tuple { len: 4 }, Token.U8(1), Token.U8(2), Token.U8(3), Token.U8(4), Token.TupleEnd
    ])
}

@test
func wrappers() {
    assertTokens(&Cell.new(1 as int32), &[Token.I32(1)])
    assertTokens(&RefCell.new(1 as int32), &[Token.I32(1)])
    assertSerTokens(&Mutex.new(1 as int32), &[Token.I32(1)])
    assertTokens(&Wrapping { value: 1 as int32 }, &[Token.I32(1)])
    assertTokens(&NonZeroUint8.new(1).unwrap(), &[Token.U8(1)])
    assertDeTokensError<NonZeroUint8>(&[Token.U8(0)], "invalid value: integer `0`, expected a nonzero uint8")
    let p: PhantomData<int32> = PhantomData
    assertTokens(&p, &[Token.UnitStruct { name: "PhantomData" }])
}

@test
func cStringsAndBoxedSlices() {
    let cs = CString.fromStr("hello").unwrap()
    assertSerTokens(cs.asCStr(), &[Token.Bytes(b"hello")])
    assertTokens(&cs, &[Token.Bytes(b"hello")])
    assertDeTokens(&cs, &[Token.Str("hello")])
    let ab = CString.fromStr("ab").unwrap()
    assertDeTokens(&ab, &[Token.Seq { len: Some(2) }, Token.U8(97), Token.U8(98), Token.SeqEnd])

    let bs: Box<Str> = "boxed".toString().intoBoxedStr()
    assertTokens(&bs, &[Token.Str("boxed")])
    let bv: Box<[int32]> = vec[1 as int32, 2, 3].intoBoxedSlice()
    assertTokens(&bv, &[Token.Seq { len: Some(3) }, Token.I32(1), Token.I32(2), Token.I32(3), Token.SeqEnd])
}

@test
func atomics() {
    assertSerTokens(&AtomicBool.new(true), &[Token.Bool(true)])
    assertSerTokens(&AtomicInt32.new(-7), &[Token.I32(-7)])
    assertSerTokens(&AtomicUint64.new(42), &[Token.U64(42)])
    let a: AtomicInt32 = AtomicInt32.deserialize(I32Deserializer<ValueError>.new(99)).unwrap()
    assertEq(a.load(Ordering.Relaxed), 99)
}

@cfg(feature = "rc")
@test
func rcAndArc() {
    assertTokens(&Rc.new(12 as int32), &[Token.I32(12)])
    assertTokens(&Arc.new("hi".toString()), &[Token.Str("hi")])
    let w: Weak<int32> = Weak.new()
    assertSerTokens(&w, &[Token.None])
}
