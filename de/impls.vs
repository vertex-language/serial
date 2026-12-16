package de

import array from "array"
import { Cow, ToOwned } from "borrow"
import { Box } from "boxed"
import { Cell, RefCell } from "cell"
import { Reverse } from "cmp"
import { HashMap, HashSet, SortedMap, SortedSet, Deque, PriorityQueue } from "collections"
import { CString } from "ffi"
import "fmt"
import { BuildHasher, Hash } from "hash"
import { PhantomData } from "marker"
import "mem"
import { IpAddress, Ipv4Address, Ipv6Address, SocketAddress, SocketAddressV4, SocketAddressV6 } from "net"
import {
    NonZeroUint8, NonZeroUint16, NonZeroUint32, NonZeroUint64, NonZeroUint,
    NonZeroInt32, NonZeroInt64, NonZeroInt, Wrapping, Saturating
} from "num"
import { Bound, Range, RangeFrom, RangeInclusive, RangeTo } from "ops"
import { Path } from "path"
@cfg(feature = "rc")
import { Rc, Weak } from "rc"
import { FromStr, Str, fromUtf8 } from "str"
import { Mutex, RwLock } from "sync"
@cfg(feature = "rc")
import { Arc } from "sync"
import {
    AtomicBool, AtomicInt8, AtomicInt16, AtomicInt32, AtomicInt64, AtomicInt,
    AtomicUint8, AtomicUint16, AtomicUint32, AtomicUint64, AtomicUint
} from "sync/atomic"
import { Duration, Timestamp } from "time"
import { Deserialize, Deserializer } from "serial"

// `Deserialize` for the standard library's types. `Rc`, `Arc` and `Weak` are
// behind the `rc` feature, as in Rust, since values that were shared when
// written come back as separate copies.

/// How much room to make for `hint` elements. The hint may come straight
/// from the input, so this never asks for more than 1 MiB.
internal func cautious<T>(hint: Option<uint>) -> uint {
    let size = mem.sizeOf<T>()
    if size == 0 {
        return 0
    }
    let most = 1024 * 1024 / size
    let wanted = hint.unwrapOr(0)
    if wanted < most { wanted } else { most }
}

/// Reads the name of a field, as its index in `names`. A number is an index
/// already, for formats that don't write names.
struct FieldIndex {
    names: &static [&static string]
}

/// Reads the name of a variant, as its index in `names`.
struct VariantIndex {
    names: &static [&static string]
}

func position(names: &static [&static string], name: &[uint8]) -> Option<uint> {
    for (i, n) in names.iter().enumerate() {
        if n.asBytes() == name {
            return Some(i)
        }
    }
    None
}


implement<de> DeserializeSeed<de> for FieldIndex {
    type Value = uint
    func deserialize<D: Deserializer<de>>(self, deserializer: D) -> Result<uint, D.Error> {
        deserializer.deserializeIdentifier(self)
    }
}

implement<de> Visitor<de> for FieldIndex {
    type Value = uint

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { write(f, "{}", OneOf { names: self.names }) }

    func visitU64<E: Error>(self, v: uint64) -> Result<uint, E> {
        if v < self.names.len() as uint64 { Ok(v as uint) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }

    func visitStr<E: Error>(self, v: &string) -> Result<uint, E> {
        position(self.names, v.asBytes()).okOrElse(func() { E.unknownField(v, self.names) })
    }

    func visitBytes<E: Error>(self, v: &[uint8]) -> Result<uint, E> {
        match position(self.names, v) {
            Some(i) => Ok(i)
            None => Err(E.unknownField(&string.fromUtf8Lossy(v), self.names))
        }
    }
}

implement<de> DeserializeSeed<de> for VariantIndex {
    type Value = uint
    func deserialize<D: Deserializer<de>>(self, deserializer: D) -> Result<uint, D.Error> {
        deserializer.deserializeIdentifier(self)
    }
}

implement<de> Visitor<de> for VariantIndex {
    type Value = uint

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { write(f, "{}", OneOf { names: self.names }) }

    func visitU64<E: Error>(self, v: uint64) -> Result<uint, E> {
        if v < self.names.len() as uint64 { Ok(v as uint) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }

    func visitStr<E: Error>(self, v: &string) -> Result<uint, E> {
        position(self.names, v.asBytes()).okOrElse(func() { E.unknownVariant(v, self.names) })
    }

    func visitBytes<E: Error>(self, v: &[uint8]) -> Result<uint, E> {
        match position(self.names, v) {
            Some(i) => Ok(i)
            None => Err(E.unknownVariant(&string.fromUtf8Lossy(v), self.names))
        }
    }
}

// ---------------------------------------------------------------------------
// Numbers. Any integer is accepted if its value fits, and floats accept
// integers too, since a format may write 1.0 as 1.
// ---------------------------------------------------------------------------

struct I8Visitor

implement<de> Visitor<de> for I8Visitor {
    type Value = int8

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("int8") }

    func visitI64<E: Error>(self, v: int64) -> Result<int8, E> {
        if v >= int8.MIN as int64 && v <= int8.MAX as int64 { Ok(v as int8) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<int8, E> {
        if v <= int8.MAX as uint64 { Ok(v as int8) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for int8 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<int8, D.Error> { deserializer.deserializeI8(I8Visitor) }
}

struct I16Visitor

implement<de> Visitor<de> for I16Visitor {
    type Value = int16

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("int16") }

    func visitI64<E: Error>(self, v: int64) -> Result<int16, E> {
        if v >= int16.MIN as int64 && v <= int16.MAX as int64 { Ok(v as int16) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<int16, E> {
        if v <= int16.MAX as uint64 { Ok(v as int16) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for int16 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<int16, D.Error> { deserializer.deserializeI16(I16Visitor) }
}

struct I32Visitor

implement<de> Visitor<de> for I32Visitor {
    type Value = int32

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("int32") }

    func visitI64<E: Error>(self, v: int64) -> Result<int32, E> {
        if v >= int32.MIN as int64 && v <= int32.MAX as int64 { Ok(v as int32) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<int32, E> {
        if v <= int32.MAX as uint64 { Ok(v as int32) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for int32 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<int32, D.Error> { deserializer.deserializeI32(I32Visitor) }
}

struct I64Visitor

implement<de> Visitor<de> for I64Visitor {
    type Value = int64

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("int64") }

    func visitI64<E: Error>(self, v: int64) -> Result<int64, E> {
        Ok(v as int64)
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<int64, E> {
        if v <= int64.MAX as uint64 { Ok(v as int64) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for int64 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<int64, D.Error> { deserializer.deserializeI64(I64Visitor) }
}

struct I128Visitor

implement<de> Visitor<de> for I128Visitor {
    type Value = int128

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("int128") }

    func visitI64<E: Error>(self, v: int64) -> Result<int128, E> {
        Ok(v as int128)
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<int128, E> {
        Ok(v as int128)
    }

    func visitI128<E: Error>(self, v: int128) -> Result<int128, E> { Ok(v) }
    func visitU128<E: Error>(self, v: uint128) -> Result<int128, E> {
        if v <= int128.MAX as uint128 { Ok(v as int128) } else { Err(E.invalidValue(Unexpected.Other("uint128"), &self)) }
    }
}

implement<de> Deserialize<de> for int128 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<int128, D.Error> { deserializer.deserializeI128(I128Visitor) }
}

struct U8Visitor

implement<de> Visitor<de> for U8Visitor {
    type Value = uint8

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("uint8") }

    func visitI64<E: Error>(self, v: int64) -> Result<uint8, E> {
        if v >= 0 && v as uint64 <= uint8.MAX as uint64 { Ok(v as uint8) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<uint8, E> {
        if v <= uint8.MAX as uint64 { Ok(v as uint8) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for uint8 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<uint8, D.Error> { deserializer.deserializeU8(U8Visitor) }
}

struct U16Visitor

implement<de> Visitor<de> for U16Visitor {
    type Value = uint16

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("uint16") }

    func visitI64<E: Error>(self, v: int64) -> Result<uint16, E> {
        if v >= 0 && v as uint64 <= uint16.MAX as uint64 { Ok(v as uint16) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<uint16, E> {
        if v <= uint16.MAX as uint64 { Ok(v as uint16) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for uint16 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<uint16, D.Error> { deserializer.deserializeU16(U16Visitor) }
}

struct U32Visitor

implement<de> Visitor<de> for U32Visitor {
    type Value = uint32

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("uint32") }

    func visitI64<E: Error>(self, v: int64) -> Result<uint32, E> {
        if v >= 0 && v as uint64 <= uint32.MAX as uint64 { Ok(v as uint32) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<uint32, E> {
        if v <= uint32.MAX as uint64 { Ok(v as uint32) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for uint32 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<uint32, D.Error> { deserializer.deserializeU32(U32Visitor) }
}

struct U64Visitor

implement<de> Visitor<de> for U64Visitor {
    type Value = uint64

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("uint64") }

    func visitI64<E: Error>(self, v: int64) -> Result<uint64, E> {
        if v >= 0 { Ok(v as uint64) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<uint64, E> {
        Ok(v as uint64)
    }
}

implement<de> Deserialize<de> for uint64 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<uint64, D.Error> { deserializer.deserializeU64(U64Visitor) }
}

struct U128Visitor

implement<de> Visitor<de> for U128Visitor {
    type Value = uint128

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("uint128") }

    func visitI64<E: Error>(self, v: int64) -> Result<uint128, E> {
        if v >= 0 { Ok(v as uint128) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<uint128, E> {
        Ok(v as uint128)
    }

    func visitU128<E: Error>(self, v: uint128) -> Result<uint128, E> { Ok(v) }
    func visitI128<E: Error>(self, v: int128) -> Result<uint128, E> {
        if v >= 0 { Ok(v as uint128) } else { Err(E.invalidValue(Unexpected.Other("int128"), &self)) }
    }
}

implement<de> Deserialize<de> for uint128 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<uint128, D.Error> { deserializer.deserializeU128(U128Visitor) }
}

struct IntVisitor

implement<de> Visitor<de> for IntVisitor {
    type Value = int

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("int") }

    func visitI64<E: Error>(self, v: int64) -> Result<int, E> {
        if v >= int.MIN as int64 && v <= int.MAX as int64 { Ok(v as int) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<int, E> {
        if v <= int.MAX as uint64 { Ok(v as int) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for int {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<int, D.Error> { deserializer.deserializeI64(IntVisitor) }
}

struct UintVisitor

implement<de> Visitor<de> for UintVisitor {
    type Value = uint

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("uint") }

    func visitI64<E: Error>(self, v: int64) -> Result<uint, E> {
        if v >= 0 && v as uint64 <= uint.MAX as uint64 { Ok(v as uint) } else { Err(E.invalidValue(Unexpected.Signed(v), &self)) }
    }

    func visitU64<E: Error>(self, v: uint64) -> Result<uint, E> {
        if v <= uint.MAX as uint64 { Ok(v as uint) } else { Err(E.invalidValue(Unexpected.Unsigned(v), &self)) }
    }
}

implement<de> Deserialize<de> for uint {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<uint, D.Error> { deserializer.deserializeU64(UintVisitor) }
}

struct F32Visitor

implement<de> Visitor<de> for F32Visitor {
    type Value = float32

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("float32") }
    func visitF32<E: Error>(self, v: float32) -> Result<float32, E> { Ok(v as float32) }
    func visitF64<E: Error>(self, v: float64) -> Result<float32, E> { Ok(v as float32) }
    func visitI64<E: Error>(self, v: int64) -> Result<float32, E> { Ok(v as float32) }
    func visitU64<E: Error>(self, v: uint64) -> Result<float32, E> { Ok(v as float32) }
}

implement<de> Deserialize<de> for float32 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<float32, D.Error> { deserializer.deserializeF32(F32Visitor) }
}

struct F64Visitor

implement<de> Visitor<de> for F64Visitor {
    type Value = float64

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("float64") }
    func visitF32<E: Error>(self, v: float32) -> Result<float64, E> { Ok(v as float64) }
    func visitF64<E: Error>(self, v: float64) -> Result<float64, E> { Ok(v as float64) }
    func visitI64<E: Error>(self, v: int64) -> Result<float64, E> { Ok(v as float64) }
    func visitU64<E: Error>(self, v: uint64) -> Result<float64, E> { Ok(v as float64) }
}

implement<de> Deserialize<de> for float64 {
    @inline
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<float64, D.Error> { deserializer.deserializeF64(F64Visitor) }
}

implement<de> Deserialize<de> for float16 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<float16, D.Error> {
        Ok(deserializer.deserializeF32(F32Visitor)? as float16)
    }
}

implement<de> Deserialize<de> for bfloat16 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<bfloat16, D.Error> {
        Ok(deserializer.deserializeF32(F32Visitor)? as bfloat16)
    }
}

implement<de> Deserialize<de> for NonZeroUint8 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<NonZeroUint8, D.Error> {
        let n = uint8.deserialize(deserializer)?
        NonZeroUint8.new(n).okOrElse(func() { Error.invalidValue(Unexpected.Unsigned(0), &"a nonzero uint8") })
    }
}

implement<de> Deserialize<de> for NonZeroUint16 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<NonZeroUint16, D.Error> {
        let n = uint16.deserialize(deserializer)?
        NonZeroUint16.new(n).okOrElse(func() { Error.invalidValue(Unexpected.Unsigned(0), &"a nonzero uint16") })
    }
}

implement<de> Deserialize<de> for NonZeroUint32 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<NonZeroUint32, D.Error> {
        let n = uint32.deserialize(deserializer)?
        NonZeroUint32.new(n).okOrElse(func() { Error.invalidValue(Unexpected.Unsigned(0), &"a nonzero uint32") })
    }
}

implement<de> Deserialize<de> for NonZeroUint64 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<NonZeroUint64, D.Error> {
        let n = uint64.deserialize(deserializer)?
        NonZeroUint64.new(n).okOrElse(func() { Error.invalidValue(Unexpected.Unsigned(0), &"a nonzero uint64") })
    }
}

implement<de> Deserialize<de> for NonZeroUint {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<NonZeroUint, D.Error> {
        let n = uint.deserialize(deserializer)?
        NonZeroUint.new(n).okOrElse(func() { Error.invalidValue(Unexpected.Unsigned(0), &"a nonzero uint") })
    }
}

implement<de> Deserialize<de> for NonZeroInt32 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<NonZeroInt32, D.Error> {
        let n = int32.deserialize(deserializer)?
        NonZeroInt32.new(n).okOrElse(func() { Error.invalidValue(Unexpected.Unsigned(0), &"a nonzero int32") })
    }
}

implement<de> Deserialize<de> for NonZeroInt64 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<NonZeroInt64, D.Error> {
        let n = int64.deserialize(deserializer)?
        NonZeroInt64.new(n).okOrElse(func() { Error.invalidValue(Unexpected.Unsigned(0), &"a nonzero int64") })
    }
}

implement<de> Deserialize<de> for NonZeroInt {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<NonZeroInt, D.Error> {
        let n = int.deserialize(deserializer)?
        NonZeroInt.new(n).okOrElse(func() { Error.invalidValue(Unexpected.Unsigned(0), &"a nonzero int") })
    }
}

// ---------------------------------------------------------------------------
// Booleans and text
// ---------------------------------------------------------------------------

struct BoolVisitor

implement<de> Visitor<de> for BoolVisitor {
    type Value = bool
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a boolean") }
    func visitBool<E: Error>(self, v: bool) -> Result<bool, E> { Ok(v) }
}

implement<de> Deserialize<de> for bool {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<bool, D.Error> { deserializer.deserializeBool(BoolVisitor) }
}

struct CharVisitor

implement<de> Visitor<de> for CharVisitor {
    type Value = char
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a character") }
    func visitChar<E: Error>(self, v: char) -> Result<char, E> { Ok(v) }
    func visitStr<E: Error>(self, v: &string) -> Result<char, E> {
        var chars = v.chars()
        match (chars.next(), chars.next()) {
            (Some(c), None) => Ok(c)
            _ => Err(E.invalidValue(Unexpected.Str(v), &self))
        }
    }
}

implement<de> Deserialize<de> for char {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<char, D.Error> { deserializer.deserializeChar(CharVisitor) }
}

struct StringVisitor

implement<de> Visitor<de> for StringVisitor {
    type Value = string
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a string") }
    func visitStr<E: Error>(self, v: &string) -> Result<string, E> { Ok(v.toString()) }
    func visitString<E: Error>(self, v: string) -> Result<string, E> { Ok(v) }
    func visitBytes<E: Error>(self, v: &[uint8]) -> Result<string, E> {
        match fromUtf8(v) {
            Ok(s) => Ok(s.toString())
            Err(_) => Err(E.invalidValue(Unexpected.Bytes(v), &self))
        }
    }
    func visitByteBuf<E: Error>(self, v: Vec<uint8>) -> Result<string, E> { self.visitBytes(&v) }
}

implement<de> Deserialize<de> for string {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<string, D.Error> { deserializer.deserializeString(StringVisitor) }
}

struct BorrowedStrVisitor

implement<de> Visitor<de> for BorrowedStrVisitor {
    type Value = &de string
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a borrowed string") }
    func visitBorrowedStr<E: Error>(self, v: &de string) -> Result<&de string, E> { Ok(v) }
    func visitBorrowedBytes<E: Error>(self, v: &de [uint8]) -> Result<&de string, E> {
        fromUtf8(v).mapErr(func(_) { E.invalidValue(Unexpected.Bytes(v), &self) })
    }
}

/// Points into the input, so it fails where the input can't be borrowed
/// from: a string with escapes in JSON, or anything read from a stream. Use
/// `string` to accept those.
implement<de: a, a> Deserialize<de> for &a string {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<&a string, D.Error> {
        deserializer.deserializeStr(BorrowedStrVisitor)
    }
}

struct BorrowedBytesVisitor

implement<de> Visitor<de> for BorrowedBytesVisitor {
    type Value = &de [uint8]
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a borrowed byte array") }
    func visitBorrowedBytes<E: Error>(self, v: &de [uint8]) -> Result<&de [uint8], E> { Ok(v) }
    func visitBorrowedStr<E: Error>(self, v: &de string) -> Result<&de [uint8], E> { Ok(v.asBytes()) }
}

implement<de: a, a> Deserialize<de> for &a [uint8] {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<&a [uint8], D.Error> {
        deserializer.deserializeBytes(BorrowedBytesVisitor)
    }
}

// ---------------------------------------------------------------------------
// Types that read what they hold
// ---------------------------------------------------------------------------

implement<de, T: Deserialize<de>> Deserialize<de> for Box<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Box<T>, D.Error> { Ok(Box.new(T.deserialize(deserializer)?)) }
}

implement<de> Deserialize<de> for Box<Str> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Box<Str>, D.Error> {
        Ok(String.deserialize(deserializer)?.intoBoxedStr())
    }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Box<[T]> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Box<[T]>, D.Error> {
        Ok(Vec<T>.deserialize(deserializer)?.intoBoxedSlice())
    }
}

/// Always owned, as in Rust.
implement<de, a, T: ?Sized + ToOwned> Deserialize<de> for Cow<a, T> where T.Owned: Deserialize<de> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Cow<a, T>, D.Error> {
        let owned: T.Owned = Deserialize.deserialize(deserializer)?
        Ok(Cow.Owned(owned))
    }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Wrapping<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Wrapping<T>, D.Error> { Ok(Wrapping.new(T.deserialize(deserializer)?)) }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Saturating<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Saturating<T>, D.Error> { Ok(Saturating.new(T.deserialize(deserializer)?)) }
}

implement<de, T: Deserialize<de> + Copy> Deserialize<de> for Cell<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Cell<T>, D.Error> { Ok(Cell.new(T.deserialize(deserializer)?)) }
}

implement<de, T: Deserialize<de>> Deserialize<de> for RefCell<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<RefCell<T>, D.Error> { Ok(RefCell.new(T.deserialize(deserializer)?)) }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Mutex<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Mutex<T>, D.Error> { Ok(Mutex.new(T.deserialize(deserializer)?)) }
}

implement<de, T: Deserialize<de>> Deserialize<de> for RwLock<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<RwLock<T>, D.Error> { Ok(RwLock.new(T.deserialize(deserializer)?)) }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Reverse<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Reverse<T>, D.Error> { Ok(Reverse { value: T.deserialize(deserializer)? }) }
}

// ---------------------------------------------------------------------------
// Options, units, results
// ---------------------------------------------------------------------------

struct UnitVisitor

implement<de> Visitor<de> for UnitVisitor {
    type Value = ()
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("unit") }
    func visitUnit<E: Error>(self) -> Result<(), E> { Ok(()) }
}

implement<de> Deserialize<de> for () {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(), D.Error> { deserializer.deserializeUnit(UnitVisitor) }
}

implement<de, T> Deserialize<de> for PhantomData<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<PhantomData<T>, D.Error> {
        deserializer.deserializeUnitStruct("PhantomData", UnitVisitor)?
        Ok(PhantomData)
    }
}

struct OptionVisitor<T> {
    marker: PhantomData<T>
}

implement<de, T: Deserialize<de>> Visitor<de> for OptionVisitor<T> {
    type Value = Option<T>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("option") }
    func visitUnit<E: Error>(self) -> Result<Option<T>, E> { Ok(None) }
    func visitNone<E: Error>(self) -> Result<Option<T>, E> { Ok(None) }
    func visitSome<D: Deserializer<de>>(self, deserializer: D) -> Result<Option<T>, D.Error> { Ok(Some(T.deserialize(deserializer)?)) }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Option<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Option<T>, D.Error> {
        let visitor: OptionVisitor<T> = OptionVisitor { marker: PhantomData }
        deserializer.deserializeOption(visitor)
    }
}

struct ResultVisitor<T, F> {
    marker: PhantomData<(T, F)>
}

const resultVariants: &static [&static string] = &["Ok", "Err"]

implement<de, T: Deserialize<de>, F: Deserialize<de>> Visitor<de> for ResultVisitor<T, F> {
    type Value = Result<T, F>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("enum Result") }
    func visitEnum<A: EnumAccess<de>>(self, data: A) -> Result<Result<T, F>, A.Error> {
        let (index, variant) = data.variantSeed(VariantIndex { names: resultVariants })?
        if index == 0 { Ok(Ok(variant.newtypeVariant<T>()?)) } else { Ok(Err(variant.newtypeVariant<F>()?)) }
    }
}

implement<de, T: Deserialize<de>, F: Deserialize<de>> Deserialize<de> for Result<T, F> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Result<T, F>, D.Error> {
        let visitor: ResultVisitor<T, F> = ResultVisitor { marker: PhantomData }
        deserializer.deserializeEnum("Result", resultVariants, visitor)
    }
}

// ---------------------------------------------------------------------------
// Sequences and maps
// ---------------------------------------------------------------------------

struct VecVisitor<T> {
    marker: PhantomData<T>
}

implement<de, T: Deserialize<de>> Visitor<de> for VecVisitor<T> {
    type Value = Vec<T>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a sequence") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<Vec<T>, A.Error> {
        var items: Vec<T> = Vec.withCapacity(cautious<T>(seq.sizeHint()))
        while let Some(item) = seq.nextElement<T>()? {
            items.push(item)
        }
        Ok(items)
    }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Vec<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Vec<T>, D.Error> {
        let visitor: VecVisitor<T> = VecVisitor { marker: PhantomData }
        deserializer.deserializeSeq(visitor)
    }
}

struct DequeVisitor<T> {
    marker: PhantomData<T>
}

implement<de, T: Deserialize<de>> Visitor<de> for DequeVisitor<T> {
    type Value = Deque<T>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a sequence") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<Deque<T>, A.Error> {
        var items: Deque<T> = Deque.new()
        while let Some(item) = seq.nextElement<T>()? {
            items.pushBack(item)
        }
        Ok(items)
    }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Deque<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Deque<T>, D.Error> {
        let visitor: DequeVisitor<T> = DequeVisitor { marker: PhantomData }
        deserializer.deserializeSeq(visitor)
    }
}

struct PriorityQueueVisitor<T> {
    marker: PhantomData<T>
}

implement<de, T: Deserialize<de> + Ord> Visitor<de> for PriorityQueueVisitor<T> {
    type Value = PriorityQueue<T>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a sequence") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<PriorityQueue<T>, A.Error> {
        var items: PriorityQueue<T> = PriorityQueue.new()
        while let Some(item) = seq.nextElement<T>()? {
            items.push(item)
        }
        Ok(items)
    }
}

implement<de, T: Deserialize<de> + Ord> Deserialize<de> for PriorityQueue<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<PriorityQueue<T>, D.Error> {
        let visitor: PriorityQueueVisitor<T> = PriorityQueueVisitor { marker: PhantomData }
        deserializer.deserializeSeq(visitor)
    }
}

/// Reads into a `Vec` first: building the set once, sorted, is much faster
/// than inserting into the middle for each value.
implement<de, T: Deserialize<de> + Ord> Deserialize<de> for SortedSet<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<SortedSet<T>, D.Error> {
        let visitor: VecVisitor<T> = VecVisitor { marker: PhantomData }
        Ok(deserializer.deserializeSeq(visitor)?.intoIter().collect())
    }
}

struct HashSetVisitor<T, H> {
    marker: PhantomData<(T, H)>
}

implement<de, T: Deserialize<de> + Hash + Eq, H: BuildHasher + Default> Visitor<de> for HashSetVisitor<T, H> {
    type Value = HashSet<T, H>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a sequence") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<HashSet<T, H>, A.Error> {
        var items: HashSet<T, H> = HashSet.withCapacityAndHasher(cautious<T>(seq.sizeHint()), H.default())
        while let Some(item) = seq.nextElement<T>()? {
            items.insert(item)
        }
        Ok(items)
    }
}

implement<de, T: Deserialize<de> + Hash + Eq, H: BuildHasher + Default> Deserialize<de> for HashSet<T, H> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<HashSet<T, H>, D.Error> {
        let visitor: HashSetVisitor<T, H> = HashSetVisitor { marker: PhantomData }
        deserializer.deserializeSeq(visitor)
    }
}

struct SortedMapVisitor<K, V> {
    marker: PhantomData<(K, V)>
}

implement<de, K: Deserialize<de> + Ord, V: Deserialize<de>> Visitor<de> for SortedMapVisitor<K, V> {
    type Value = SortedMap<K, V>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a map") }
    func visitMap<A: MapAccess<de>>(self, var map: A) -> Result<SortedMap<K, V>, A.Error> {
        var entries: Vec<(K, V)> = Vec.withCapacity(cautious<(K, V)>(map.sizeHint()))
        while let Some(entry) = map.nextEntry<K, V>()? {
            entries.push(entry)
        }
        Ok(entries.intoIter().collect())
    }
}

implement<de, K: Deserialize<de> + Ord, V: Deserialize<de>> Deserialize<de> for SortedMap<K, V> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<SortedMap<K, V>, D.Error> {
        let visitor: SortedMapVisitor<K, V> = SortedMapVisitor { marker: PhantomData }
        deserializer.deserializeMap(visitor)
    }
}

struct HashMapVisitor<K, V, H> {
    marker: PhantomData<(K, V, H)>
}

implement<de, K: Deserialize<de> + Hash + Eq, V: Deserialize<de>, H: BuildHasher + Default> Visitor<de> for HashMapVisitor<K, V, H> {
    type Value = HashMap<K, V, H>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a map") }
    func visitMap<A: MapAccess<de>>(self, var map: A) -> Result<HashMap<K, V, H>, A.Error> {
        var entries: HashMap<K, V, H> = HashMap.withCapacityAndHasher(cautious<(K, V)>(map.sizeHint()), H.default())
        while let Some((key, value)) = map.nextEntry<K, V>()? {
            entries.insert(key, value)
        }
        Ok(entries)
    }
}

implement<de, K: Deserialize<de> + Hash + Eq, V: Deserialize<de>, H: BuildHasher + Default> Deserialize<de> for HashMap<K, V, H> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<HashMap<K, V, H>, D.Error> {
        let visitor: HashMapVisitor<K, V, H> = HashMapVisitor { marker: PhantomData }
        deserializer.deserializeMap(visitor)
    }
}

struct ArrayVisitor<T, const N: uint> {
    marker: PhantomData<T>
}

implement<de, T: Deserialize<de>, const N: uint> Visitor<de> for ArrayVisitor<T, N> {
    type Value = [T; N]
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result {
        if N == 0 { f.writeStr("an empty array") } else { write(f, "an array of length {}", N) }
    }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<[T; N], A.Error> {
        var slots: [Option<T>; N] = array.fromFn(func(_) { None })
        for i in 0..N {
            match seq.nextElement<T>()? {
                Some(item) => { slots[i] = Some(item) }
                None => return Err(Error.invalidLength(i, &self))
            }
        }
        Ok(array.fromFn(func(i) { slots[i].take().unwrap() }))
    }
}

implement<de, T: Deserialize<de>, const N: uint> Deserialize<de> for [T; N] {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<[T; N], D.Error> {
        let visitor: ArrayVisitor<T, N> = ArrayVisitor { marker: PhantomData }
        deserializer.deserializeTuple(N, visitor)
    }
}

struct Tuple1Visitor<T0> {
    marker: PhantomData<(T0,)>
}

implement<de, T0: Deserialize<de>> Visitor<de> for Tuple1Visitor<T0> {
    type Value = (T0,)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 1") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0,), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        Ok((v0,))
    }
}

implement<de, T0: Deserialize<de>> Deserialize<de> for (T0,) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0,), D.Error> {
        let visitor: Tuple1Visitor<T0> = Tuple1Visitor { marker: PhantomData }
        deserializer.deserializeTuple(1, visitor)
    }
}

struct Tuple2Visitor<T0, T1> {
    marker: PhantomData<(T0, T1)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>> Visitor<de> for Tuple2Visitor<T0, T1> {
    type Value = (T0, T1)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 2") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        Ok((v0, v1))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>> Deserialize<de> for (T0, T1) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1), D.Error> {
        let visitor: Tuple2Visitor<T0, T1> = Tuple2Visitor { marker: PhantomData }
        deserializer.deserializeTuple(2, visitor)
    }
}

struct Tuple3Visitor<T0, T1, T2> {
    marker: PhantomData<(T0, T1, T2)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>> Visitor<de> for Tuple3Visitor<T0, T1, T2> {
    type Value = (T0, T1, T2)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 3") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        Ok((v0, v1, v2))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>> Deserialize<de> for (T0, T1, T2) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2), D.Error> {
        let visitor: Tuple3Visitor<T0, T1, T2> = Tuple3Visitor { marker: PhantomData }
        deserializer.deserializeTuple(3, visitor)
    }
}

struct Tuple4Visitor<T0, T1, T2, T3> {
    marker: PhantomData<(T0, T1, T2, T3)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>> Visitor<de> for Tuple4Visitor<T0, T1, T2, T3> {
    type Value = (T0, T1, T2, T3)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 4") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        Ok((v0, v1, v2, v3))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3), D.Error> {
        let visitor: Tuple4Visitor<T0, T1, T2, T3> = Tuple4Visitor { marker: PhantomData }
        deserializer.deserializeTuple(4, visitor)
    }
}

struct Tuple5Visitor<T0, T1, T2, T3, T4> {
    marker: PhantomData<(T0, T1, T2, T3, T4)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>> Visitor<de> for Tuple5Visitor<T0, T1, T2, T3, T4> {
    type Value = (T0, T1, T2, T3, T4)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 5") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        Ok((v0, v1, v2, v3, v4))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4), D.Error> {
        let visitor: Tuple5Visitor<T0, T1, T2, T3, T4> = Tuple5Visitor { marker: PhantomData }
        deserializer.deserializeTuple(5, visitor)
    }
}

struct Tuple6Visitor<T0, T1, T2, T3, T4, T5> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>> Visitor<de> for Tuple6Visitor<T0, T1, T2, T3, T4, T5> {
    type Value = (T0, T1, T2, T3, T4, T5)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 6") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        Ok((v0, v1, v2, v3, v4, v5))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5), D.Error> {
        let visitor: Tuple6Visitor<T0, T1, T2, T3, T4, T5> = Tuple6Visitor { marker: PhantomData }
        deserializer.deserializeTuple(6, visitor)
    }
}

struct Tuple7Visitor<T0, T1, T2, T3, T4, T5, T6> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>> Visitor<de> for Tuple7Visitor<T0, T1, T2, T3, T4, T5, T6> {
    type Value = (T0, T1, T2, T3, T4, T5, T6)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 7") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6), D.Error> {
        let visitor: Tuple7Visitor<T0, T1, T2, T3, T4, T5, T6> = Tuple7Visitor { marker: PhantomData }
        deserializer.deserializeTuple(7, visitor)
    }
}

struct Tuple8Visitor<T0, T1, T2, T3, T4, T5, T6, T7> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>> Visitor<de> for Tuple8Visitor<T0, T1, T2, T3, T4, T5, T6, T7> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 8") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7), D.Error> {
        let visitor: Tuple8Visitor<T0, T1, T2, T3, T4, T5, T6, T7> = Tuple8Visitor { marker: PhantomData }
        deserializer.deserializeTuple(8, visitor)
    }
}

struct Tuple9Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7, T8)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>> Visitor<de> for Tuple9Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7, T8)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 9") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        let Some(v8) = seq.nextElement<T8>()? else { return Err(Error.invalidLength(8, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7, v8))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7, T8) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8), D.Error> {
        let visitor: Tuple9Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8> = Tuple9Visitor { marker: PhantomData }
        deserializer.deserializeTuple(9, visitor)
    }
}

struct Tuple10Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>> Visitor<de> for Tuple10Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 10") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        let Some(v8) = seq.nextElement<T8>()? else { return Err(Error.invalidLength(8, &self)) }
        let Some(v9) = seq.nextElement<T9>()? else { return Err(Error.invalidLength(9, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7, v8, v9))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9), D.Error> {
        let visitor: Tuple10Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9> = Tuple10Visitor { marker: PhantomData }
        deserializer.deserializeTuple(10, visitor)
    }
}

struct Tuple11Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>> Visitor<de> for Tuple11Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 11") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        let Some(v8) = seq.nextElement<T8>()? else { return Err(Error.invalidLength(8, &self)) }
        let Some(v9) = seq.nextElement<T9>()? else { return Err(Error.invalidLength(9, &self)) }
        let Some(v10) = seq.nextElement<T10>()? else { return Err(Error.invalidLength(10, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7, v8, v9, v10))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10), D.Error> {
        let visitor: Tuple11Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10> = Tuple11Visitor { marker: PhantomData }
        deserializer.deserializeTuple(11, visitor)
    }
}

struct Tuple12Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>> Visitor<de> for Tuple12Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 12") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        let Some(v8) = seq.nextElement<T8>()? else { return Err(Error.invalidLength(8, &self)) }
        let Some(v9) = seq.nextElement<T9>()? else { return Err(Error.invalidLength(9, &self)) }
        let Some(v10) = seq.nextElement<T10>()? else { return Err(Error.invalidLength(10, &self)) }
        let Some(v11) = seq.nextElement<T11>()? else { return Err(Error.invalidLength(11, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11), D.Error> {
        let visitor: Tuple12Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11> = Tuple12Visitor { marker: PhantomData }
        deserializer.deserializeTuple(12, visitor)
    }
}

struct Tuple13Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>, T12: Deserialize<de>> Visitor<de> for Tuple13Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 13") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        let Some(v8) = seq.nextElement<T8>()? else { return Err(Error.invalidLength(8, &self)) }
        let Some(v9) = seq.nextElement<T9>()? else { return Err(Error.invalidLength(9, &self)) }
        let Some(v10) = seq.nextElement<T10>()? else { return Err(Error.invalidLength(10, &self)) }
        let Some(v11) = seq.nextElement<T11>()? else { return Err(Error.invalidLength(11, &self)) }
        let Some(v12) = seq.nextElement<T12>()? else { return Err(Error.invalidLength(12, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>, T12: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12), D.Error> {
        let visitor: Tuple13Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12> = Tuple13Visitor { marker: PhantomData }
        deserializer.deserializeTuple(13, visitor)
    }
}

struct Tuple14Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>, T12: Deserialize<de>, T13: Deserialize<de>> Visitor<de> for Tuple14Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 14") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        let Some(v8) = seq.nextElement<T8>()? else { return Err(Error.invalidLength(8, &self)) }
        let Some(v9) = seq.nextElement<T9>()? else { return Err(Error.invalidLength(9, &self)) }
        let Some(v10) = seq.nextElement<T10>()? else { return Err(Error.invalidLength(10, &self)) }
        let Some(v11) = seq.nextElement<T11>()? else { return Err(Error.invalidLength(11, &self)) }
        let Some(v12) = seq.nextElement<T12>()? else { return Err(Error.invalidLength(12, &self)) }
        let Some(v13) = seq.nextElement<T13>()? else { return Err(Error.invalidLength(13, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12, v13))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>, T12: Deserialize<de>, T13: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13), D.Error> {
        let visitor: Tuple14Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13> = Tuple14Visitor { marker: PhantomData }
        deserializer.deserializeTuple(14, visitor)
    }
}

struct Tuple15Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>, T12: Deserialize<de>, T13: Deserialize<de>, T14: Deserialize<de>> Visitor<de> for Tuple15Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 15") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        let Some(v8) = seq.nextElement<T8>()? else { return Err(Error.invalidLength(8, &self)) }
        let Some(v9) = seq.nextElement<T9>()? else { return Err(Error.invalidLength(9, &self)) }
        let Some(v10) = seq.nextElement<T10>()? else { return Err(Error.invalidLength(10, &self)) }
        let Some(v11) = seq.nextElement<T11>()? else { return Err(Error.invalidLength(11, &self)) }
        let Some(v12) = seq.nextElement<T12>()? else { return Err(Error.invalidLength(12, &self)) }
        let Some(v13) = seq.nextElement<T13>()? else { return Err(Error.invalidLength(13, &self)) }
        let Some(v14) = seq.nextElement<T14>()? else { return Err(Error.invalidLength(14, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12, v13, v14))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>, T12: Deserialize<de>, T13: Deserialize<de>, T14: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14), D.Error> {
        let visitor: Tuple15Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14> = Tuple15Visitor { marker: PhantomData }
        deserializer.deserializeTuple(15, visitor)
    }
}

struct Tuple16Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15> {
    marker: PhantomData<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15)>
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>, T12: Deserialize<de>, T13: Deserialize<de>, T14: Deserialize<de>, T15: Deserialize<de>> Visitor<de> for Tuple16Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15> {
    type Value = (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a tuple of size 16") }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15), A.Error> {
        let Some(v0) = seq.nextElement<T0>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(v1) = seq.nextElement<T1>()? else { return Err(Error.invalidLength(1, &self)) }
        let Some(v2) = seq.nextElement<T2>()? else { return Err(Error.invalidLength(2, &self)) }
        let Some(v3) = seq.nextElement<T3>()? else { return Err(Error.invalidLength(3, &self)) }
        let Some(v4) = seq.nextElement<T4>()? else { return Err(Error.invalidLength(4, &self)) }
        let Some(v5) = seq.nextElement<T5>()? else { return Err(Error.invalidLength(5, &self)) }
        let Some(v6) = seq.nextElement<T6>()? else { return Err(Error.invalidLength(6, &self)) }
        let Some(v7) = seq.nextElement<T7>()? else { return Err(Error.invalidLength(7, &self)) }
        let Some(v8) = seq.nextElement<T8>()? else { return Err(Error.invalidLength(8, &self)) }
        let Some(v9) = seq.nextElement<T9>()? else { return Err(Error.invalidLength(9, &self)) }
        let Some(v10) = seq.nextElement<T10>()? else { return Err(Error.invalidLength(10, &self)) }
        let Some(v11) = seq.nextElement<T11>()? else { return Err(Error.invalidLength(11, &self)) }
        let Some(v12) = seq.nextElement<T12>()? else { return Err(Error.invalidLength(12, &self)) }
        let Some(v13) = seq.nextElement<T13>()? else { return Err(Error.invalidLength(13, &self)) }
        let Some(v14) = seq.nextElement<T14>()? else { return Err(Error.invalidLength(14, &self)) }
        let Some(v15) = seq.nextElement<T15>()? else { return Err(Error.invalidLength(15, &self)) }
        Ok((v0, v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12, v13, v14, v15))
    }
}

implement<de, T0: Deserialize<de>, T1: Deserialize<de>, T2: Deserialize<de>, T3: Deserialize<de>, T4: Deserialize<de>, T5: Deserialize<de>, T6: Deserialize<de>, T7: Deserialize<de>, T8: Deserialize<de>, T9: Deserialize<de>, T10: Deserialize<de>, T11: Deserialize<de>, T12: Deserialize<de>, T13: Deserialize<de>, T14: Deserialize<de>, T15: Deserialize<de>> Deserialize<de> for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15) {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<(T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15), D.Error> {
        let visitor: Tuple16Visitor<T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15> = Tuple16Visitor { marker: PhantomData }
        deserializer.deserializeTuple(16, visitor)
    }
}

// ---------------------------------------------------------------------------
// Ranges, times, paths, addresses
// ---------------------------------------------------------------------------

struct PairVisitor<A, B> {
    /// "struct Range", for errors.
    expecting: &static string
    fields: &static [&static string]
    marker: PhantomData<(A, B)>
}

/// A struct with two fields, from a map of both in any order or a sequence.
implement<de, A: Deserialize<de>, B: Deserialize<de>> Visitor<de> for PairVisitor<A, B> {
    type Value = (A, B)
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr(self.expecting) }
    func visitSeq<S: SeqAccess<de>>(self, var seq: S) -> Result<(A, B), S.Error> {
        let Some(a) = seq.nextElement<A>()? else { return Err(Error.invalidLength(0, &self)) }
        let Some(b) = seq.nextElement<B>()? else { return Err(Error.invalidLength(1, &self)) }
        Ok((a, b))
    }
    func visitMap<M: MapAccess<de>>(self, var map: M) -> Result<(A, B), M.Error> {
        var a: Option<A> = None
        var b: Option<B> = None
        while let Some(index) = map.nextKeySeed(FieldIndex { names: self.fields })? {
            if index == 0 {
                if a.isSome() {
                    return Err(Error.duplicateField(self.fields[0]))
                }
                a = Some(map.nextValue<A>()?)
            } else {
                if b.isSome() {
                    return Err(Error.duplicateField(self.fields[1]))
                }
                b = Some(map.nextValue<B>()?)
            }
        }
        let Some(a) = a else { return Err(Error.missingField(self.fields[0])) }
        let Some(b) = b else { return Err(Error.missingField(self.fields[1])) }
        Ok((a, b))
    }
}

struct SingleVisitor<A> {
    expecting: &static string
    fields: &static [&static string]
    marker: PhantomData<A>
}

/// A struct with one field.
implement<de, A: Deserialize<de>> Visitor<de> for SingleVisitor<A> {
    type Value = A
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr(self.expecting) }
    func visitSeq<S: SeqAccess<de>>(self, var seq: S) -> Result<A, S.Error> {
        let Some(a) = seq.nextElement<A>()? else { return Err(Error.invalidLength(0, &self)) }
        Ok(a)
    }
    func visitMap<M: MapAccess<de>>(self, var map: M) -> Result<A, M.Error> {
        var a: Option<A> = None
        while let Some(_) = map.nextKeySeed(FieldIndex { names: self.fields })? {
            if a.isSome() {
                return Err(Error.duplicateField(self.fields[0]))
            }
            a = Some(map.nextValue<A>()?)
        }
        match a {
            Some(a) => Ok(a)
            None => Err(Error.missingField(self.fields[0]))
        }
    }
}

const startEnd: &static [&static string] = &["start", "end"]
const startOnly: &static [&static string] = &["start"]
const endOnly: &static [&static string] = &["end"]

implement<de, Idx: Deserialize<de>> Deserialize<de> for Range<Idx> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Range<Idx>, D.Error> {
        let visitor: PairVisitor<Idx, Idx> = PairVisitor { expecting: "struct Range", fields: startEnd, marker: PhantomData }
        let (start, end) = deserializer.deserializeStruct("Range", startEnd, visitor)?
        Ok(Range { start, end })
    }
}

implement<de, Idx: Deserialize<de>> Deserialize<de> for RangeInclusive<Idx> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<RangeInclusive<Idx>, D.Error> {
        let visitor: PairVisitor<Idx, Idx> = PairVisitor { expecting: "struct RangeInclusive", fields: startEnd, marker: PhantomData }
        let (start, end) = deserializer.deserializeStruct("RangeInclusive", startEnd, visitor)?
        Ok(RangeInclusive.new(start, end))
    }
}

implement<de, Idx: Deserialize<de>> Deserialize<de> for RangeFrom<Idx> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<RangeFrom<Idx>, D.Error> {
        let visitor: SingleVisitor<Idx> = SingleVisitor { expecting: "struct RangeFrom", fields: startOnly, marker: PhantomData }
        Ok(RangeFrom { start: deserializer.deserializeStruct("RangeFrom", startOnly, visitor)? })
    }
}

implement<de, Idx: Deserialize<de>> Deserialize<de> for RangeTo<Idx> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<RangeTo<Idx>, D.Error> {
        let visitor: SingleVisitor<Idx> = SingleVisitor { expecting: "struct RangeTo", fields: endOnly, marker: PhantomData }
        Ok(RangeTo { end: deserializer.deserializeStruct("RangeTo", endOnly, visitor)? })
    }
}

struct BoundVisitor<T> {
    marker: PhantomData<T>
}

const boundVariants: &static [&static string] = &["Unbounded", "Included", "Excluded"]

implement<de, T: Deserialize<de>> Visitor<de> for BoundVisitor<T> {
    type Value = Bound<T>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("enum Bound") }
    func visitEnum<A: EnumAccess<de>>(self, data: A) -> Result<Bound<T>, A.Error> {
        let (index, variant) = data.variantSeed(VariantIndex { names: boundVariants })?
        match index {
            0 => {
                variant.unitVariant()?
                Ok(Bound.Unbounded)
            }
            1 => Ok(Bound.Included(variant.newtypeVariant<T>()?))
            _ => Ok(Bound.Excluded(variant.newtypeVariant<T>()?))
        }
    }
}

implement<de, T: Deserialize<de>> Deserialize<de> for Bound<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Bound<T>, D.Error> {
        let visitor: BoundVisitor<T> = BoundVisitor { marker: PhantomData }
        deserializer.deserializeEnum("Bound", boundVariants, visitor)
    }
}

const durationFields: &static [&static string] = &["secs", "nanos"]
const timestampFields: &static [&static string] = &["secs_since_epoch", "nanos_since_epoch"]

/// `nanos` may be a second or more; the rest carries into `secs`.
func duration<E: Error>(secs: uint64, nanos: uint32, what: &static string) -> Result<Duration, E> {
    match secs.checkedAdd((nanos / 1000000000) as uint64) {
        Some(secs) => Ok(Duration.new(secs, nanos % 1000000000))
        None => Err(E.custom(format("overflow deserializing {what}")))
    }
}

implement<de> Deserialize<de> for Duration {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Duration, D.Error> {
        let visitor: PairVisitor<uint64, uint32> = PairVisitor { expecting: "struct Duration", fields: durationFields, marker: PhantomData }
        let (secs, nanos) = deserializer.deserializeStruct("Duration", durationFields, visitor)?
        duration(secs, nanos, "Duration")
    }
}

implement<de> Deserialize<de> for Timestamp {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Timestamp, D.Error> {
        let visitor: PairVisitor<uint64, uint32> = PairVisitor { expecting: "struct SystemTime", fields: timestampFields, marker: PhantomData }
        let (secs, nanos) = deserializer.deserializeStruct("SystemTime", timestampFields, visitor)?
        let since: Duration = duration<D.Error>(secs, nanos, "SystemTime epoch offset")?
        Timestamp.UNIX_EPOCH.checkedAdd(since).okOrElse(func() { Error.custom("overflow deserializing SystemTime") })
    }
}

implement<de> Deserialize<de> for Path {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Path, D.Error> { Ok(Path.fromString(string.deserialize(deserializer)?)) }
}

/// Parses a string with `FromStr`.
struct FromStrVisitor<T> {
    expecting: &static string
    marker: PhantomData<T>
}

implement<de, T: FromStr> Visitor<de> for FromStrVisitor<T> where T.Err: fmt.Display {
    type Value = T
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr(self.expecting) }
    func visitStr<E: Error>(self, v: &string) -> Result<T, E> { T.fromStr(v).mapErr(func(e) { E.custom(e) }) }
}

const addressVariants: &static [&static string] = &["V4", "V6"]

/// An address in a compact format: its variant, then its bytes.
struct AddressVisitor<A, B> {
    expecting: &static string
    marker: PhantomData<(A, B)>
}

enum Either<A, B> {
    First(A)
    Second(B)
}

implement<de, A: Deserialize<de>, B: Deserialize<de>> Visitor<de> for AddressVisitor<A, B> {
    type Value = Either<A, B>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr(self.expecting) }
    func visitEnum<X: EnumAccess<de>>(self, data: X) -> Result<Either<A, B>, X.Error> {
        let (index, variant) = data.variantSeed(VariantIndex { names: addressVariants })?
        if index == 0 { Ok(Either.First(variant.newtypeVariant<A>()?)) } else { Ok(Either.Second(variant.newtypeVariant<B>()?)) }
    }
}

implement<de> Deserialize<de> for Ipv4Address {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Ipv4Address, D.Error> {
        if deserializer.isHumanReadable() {
            let visitor: FromStrVisitor<Ipv4Address> = FromStrVisitor { expecting: "IPv4 address", marker: PhantomData }
            return deserializer.deserializeStr(visitor)
        }
        Ok(Ipv4Address.from(<[uint8; 4]>.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for Ipv6Address {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Ipv6Address, D.Error> {
        if deserializer.isHumanReadable() {
            let visitor: FromStrVisitor<Ipv6Address> = FromStrVisitor { expecting: "IPv6 address", marker: PhantomData }
            return deserializer.deserializeStr(visitor)
        }
        Ok(Ipv6Address.from(<[uint8; 16]>.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for SocketAddressV4 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<SocketAddressV4, D.Error> {
        if deserializer.isHumanReadable() {
            let visitor: FromStrVisitor<SocketAddressV4> = FromStrVisitor { expecting: "IPv4 socket address", marker: PhantomData }
            return deserializer.deserializeStr(visitor)
        }
        let (ip, port) = <(Ipv4Address, uint16)>.deserialize(deserializer)?
        Ok(SocketAddressV4.new(ip, port))
    }
}

implement<de> Deserialize<de> for SocketAddressV6 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<SocketAddressV6, D.Error> {
        if deserializer.isHumanReadable() {
            let visitor: FromStrVisitor<SocketAddressV6> = FromStrVisitor { expecting: "IPv6 socket address", marker: PhantomData }
            return deserializer.deserializeStr(visitor)
        }
        let (ip, port) = <(Ipv6Address, uint16)>.deserialize(deserializer)?
        Ok(SocketAddressV6.new(ip, port, 0, 0))
    }
}

implement<de> Deserialize<de> for IpAddress {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<IpAddress, D.Error> {
        if deserializer.isHumanReadable() {
            let visitor: FromStrVisitor<IpAddress> = FromStrVisitor { expecting: "IP address", marker: PhantomData }
            return deserializer.deserializeStr(visitor)
        }
        let visitor: AddressVisitor<Ipv4Address, Ipv6Address> = AddressVisitor { expecting: "a IpAddress", marker: PhantomData }
        match deserializer.deserializeEnum("IpAddr", addressVariants, visitor)? {
            Either.First(v4) => Ok(IpAddress.V4(v4))
            Either.Second(v6) => Ok(IpAddress.V6(v6))
        }
    }
}

implement<de> Deserialize<de> for SocketAddress {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<SocketAddress, D.Error> {
        if deserializer.isHumanReadable() {
            let visitor: FromStrVisitor<SocketAddress> = FromStrVisitor { expecting: "socket address", marker: PhantomData }
            return deserializer.deserializeStr(visitor)
        }
        let visitor: AddressVisitor<SocketAddressV4, SocketAddressV6> = AddressVisitor { expecting: "a SocketAddress", marker: PhantomData }
        match deserializer.deserializeEnum("SocketAddr", addressVariants, visitor)? {
            Either.First(v4) => Ok(SocketAddress.V4(v4))
            Either.Second(v6) => Ok(SocketAddress.V6(v6))
        }
    }
}

struct CStringVisitor

implement<de> Visitor<de> for CStringVisitor {
    type Value = CString

    func expecting(&self, formatter: &mut fmt.Formatter) -> fmt.Result {
        formatter.writeStr("byte array")
    }

    func visitSeq<V: SeqAccess<de>>(self, var visitor: V) -> Result<CString, V.Error> {
        var bytes: Vec<uint8> = Vec.withCapacity(cautious<uint8>(visitor.sizeHint()))
        while let Some(b) = visitor.nextElement<uint8>()? {
            bytes.push(b)
        }
        CString.new(bytes.asSlice()).mapErr(func(e) { Error.custom(e) })
    }

    func visitBytes<E: Error>(self, v: &[uint8]) -> Result<CString, E> {
        CString.new(v).mapErr(func(e) { Error.custom(e) })
    }

    func visitByteBuf<E: Error>(self, v: Vec<uint8>) -> Result<CString, E> {
        CString.new(v.asSlice()).mapErr(func(e) { Error.custom(e) })
    }

    func visitStr<E: Error>(self, v: &string) -> Result<CString, E> {
        CString.new(v.asBytes()).mapErr(func(e) { Error.custom(e) })
    }
}

implement<de> Deserialize<de> for CString {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<CString, D.Error> {
        deserializer.deserializeByteBuf(CStringVisitor)
    }
}

implement<de> Deserialize<de> for AtomicBool {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicBool, D.Error> {
        Ok(AtomicBool.new(bool.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicInt8 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicInt8, D.Error> {
        Ok(AtomicInt8.new(int8.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicInt16 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicInt16, D.Error> {
        Ok(AtomicInt16.new(int16.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicInt32 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicInt32, D.Error> {
        Ok(AtomicInt32.new(int32.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicInt64 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicInt64, D.Error> {
        Ok(AtomicInt64.new(int64.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicInt {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicInt, D.Error> {
        Ok(AtomicInt.new(int.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicUint8 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicUint8, D.Error> {
        Ok(AtomicUint8.new(uint8.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicUint16 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicUint16, D.Error> {
        Ok(AtomicUint16.new(uint16.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicUint32 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicUint32, D.Error> {
        Ok(AtomicUint32.new(uint32.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicUint64 {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicUint64, D.Error> {
        Ok(AtomicUint64.new(uint64.deserialize(deserializer)?))
    }
}

implement<de> Deserialize<de> for AtomicUint {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<AtomicUint, D.Error> {
        Ok(AtomicUint.new(uint.deserialize(deserializer)?))
    }
}

@cfg(feature = "rc")
implement<de, T: Deserialize<de>> Deserialize<de> for Rc<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Rc<T>, D.Error> {
        Ok(Rc.new(T.deserialize(deserializer)?))
    }
}

@cfg(feature = "rc")
implement<de, T: Deserialize<de>> Deserialize<de> for Arc<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Arc<T>, D.Error> {
        Ok(Arc.new(T.deserialize(deserializer)?))
    }
}

@cfg(feature = "rc")
implement<de, T: Deserialize<de>> Deserialize<de> for Weak<T> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Weak<T>, D.Error> {
        let _: Option<T> = Option<T>.deserialize(deserializer)?
        Ok(Weak.new())
    }
}
