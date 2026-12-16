/// Deserializers over values already in memory.
///
/// `intoDeserializer` turns a value into one of these, which helps when only
/// part of a type comes from a format. It also reads an enum from its
/// variant's name:
///
/// ```vertex
/// implement FromStr for Setting {
///     type Err = value.Error
///     func fromStr(s: &string) -> Result<Setting, value.Error> {
///         Setting.deserialize(s.intoDeserializer())
///     }
/// }
/// ```
package value

import { Cow } from "borrow"
import { HashMap, HashSet, SortedMap, SortedSet } from "collections"
import { Error as StdError } from "error"
import "fmt"
import { BuildHasher, Hash } from "hash"
import { Fuse } from "iter"
import { PhantomData } from "marker"
import {
    DeserializeSeed, EnumAccess, Error as DeError, Expected, IntoDeserializer, MapAccess, SeqAccess,
    Unexpected, VariantAccess, Visitor
} from "serial/de"
import { Error as SerError } from "serial/ser"
import { Deserialize, Deserializer } from "serial"
import { Str } from "str"

/// The plainest error type: a message.
@derive(Clone, PartialEq, Eq)
public struct Error {
    message: string
}

implement DeError for Error {
    func custom<T: fmt.Display>(msg: T) -> Error { Error { message: format("{msg}") } }
}

implement SerError for Error {
    func custom<T: fmt.Display>(msg: T) -> Error { Error { message: format("{msg}") } }
}

implement fmt.Display for Error {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr(&self.message) }
}

implement fmt.Debug for Error {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { write(f, "Error({:?})", self.message) }
}

implement StdError for Error {}

/// How many elements an iterator has left, if it's sure.
internal func exactSize(hint: (uint, Option<uint>)) -> Option<uint> {
    match hint {
        (low, Some(high)) if low == high => Some(low)
        _ => None
    }
}

/// A number of parts, to finish an "invalid length" message.
struct ExpectedParts {
    count: uint
    of: &static string
}

implement Expected for ExpectedParts {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        if self.count == 1 {
            write(f, "1 element in {}", self.of)
        } else {
            write(f, "{} elements in {}", self.count, self.of)
        }
    }
}

// ---------------------------------------------------------------------------
// Numbers, booleans, characters
// ---------------------------------------------------------------------------

/// A deserializer holding a `bool`.
public struct BoolDeserializer<E> {
    value: bool
    marker: PhantomData<E>
}

implement<E> BoolDeserializer<E> {
    public func new(value: bool) -> BoolDeserializer<E> { BoolDeserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for BoolDeserializer<E> {
    func clone(&self) -> BoolDeserializer<E> { *self }
}

implement<E> Copy for BoolDeserializer<E> {}

implement<E> fmt.Debug for BoolDeserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("BoolDeserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for BoolDeserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitBool(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for BoolDeserializer<E> {
    type Deserializer = BoolDeserializer<E>
    func intoDeserializer(self) -> BoolDeserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for bool {
    type Deserializer = BoolDeserializer<E>
    func intoDeserializer(self) -> BoolDeserializer<E> { BoolDeserializer.new(self) }
}

/// A deserializer holding an `int8`.
public struct I8Deserializer<E> {
    value: int8
    marker: PhantomData<E>
}

implement<E> I8Deserializer<E> {
    public func new(value: int8) -> I8Deserializer<E> { I8Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for I8Deserializer<E> {
    func clone(&self) -> I8Deserializer<E> { *self }
}

implement<E> Copy for I8Deserializer<E> {}

implement<E> fmt.Debug for I8Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("I8Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for I8Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitI8(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for I8Deserializer<E> {
    type Deserializer = I8Deserializer<E>
    func intoDeserializer(self) -> I8Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for int8 {
    type Deserializer = I8Deserializer<E>
    func intoDeserializer(self) -> I8Deserializer<E> { I8Deserializer.new(self) }
}

/// A deserializer holding an `int16`.
public struct I16Deserializer<E> {
    value: int16
    marker: PhantomData<E>
}

implement<E> I16Deserializer<E> {
    public func new(value: int16) -> I16Deserializer<E> { I16Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for I16Deserializer<E> {
    func clone(&self) -> I16Deserializer<E> { *self }
}

implement<E> Copy for I16Deserializer<E> {}

implement<E> fmt.Debug for I16Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("I16Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for I16Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitI16(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for I16Deserializer<E> {
    type Deserializer = I16Deserializer<E>
    func intoDeserializer(self) -> I16Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for int16 {
    type Deserializer = I16Deserializer<E>
    func intoDeserializer(self) -> I16Deserializer<E> { I16Deserializer.new(self) }
}

/// A deserializer holding an `int32`.
public struct I32Deserializer<E> {
    value: int32
    marker: PhantomData<E>
}

implement<E> I32Deserializer<E> {
    public func new(value: int32) -> I32Deserializer<E> { I32Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for I32Deserializer<E> {
    func clone(&self) -> I32Deserializer<E> { *self }
}

implement<E> Copy for I32Deserializer<E> {}

implement<E> fmt.Debug for I32Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("I32Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for I32Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitI32(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for I32Deserializer<E> {
    type Deserializer = I32Deserializer<E>
    func intoDeserializer(self) -> I32Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for int32 {
    type Deserializer = I32Deserializer<E>
    func intoDeserializer(self) -> I32Deserializer<E> { I32Deserializer.new(self) }
}

/// A deserializer holding an `int64`.
public struct I64Deserializer<E> {
    value: int64
    marker: PhantomData<E>
}

implement<E> I64Deserializer<E> {
    public func new(value: int64) -> I64Deserializer<E> { I64Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for I64Deserializer<E> {
    func clone(&self) -> I64Deserializer<E> { *self }
}

implement<E> Copy for I64Deserializer<E> {}

implement<E> fmt.Debug for I64Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("I64Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for I64Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitI64(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for I64Deserializer<E> {
    type Deserializer = I64Deserializer<E>
    func intoDeserializer(self) -> I64Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for int64 {
    type Deserializer = I64Deserializer<E>
    func intoDeserializer(self) -> I64Deserializer<E> { I64Deserializer.new(self) }
}

/// A deserializer holding an `int128`.
public struct I128Deserializer<E> {
    value: int128
    marker: PhantomData<E>
}

implement<E> I128Deserializer<E> {
    public func new(value: int128) -> I128Deserializer<E> { I128Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for I128Deserializer<E> {
    func clone(&self) -> I128Deserializer<E> { *self }
}

implement<E> Copy for I128Deserializer<E> {}

implement<E> fmt.Debug for I128Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("I128Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for I128Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitI128(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for I128Deserializer<E> {
    type Deserializer = I128Deserializer<E>
    func intoDeserializer(self) -> I128Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for int128 {
    type Deserializer = I128Deserializer<E>
    func intoDeserializer(self) -> I128Deserializer<E> { I128Deserializer.new(self) }
}

/// A deserializer holding a `uint8`.
public struct U8Deserializer<E> {
    value: uint8
    marker: PhantomData<E>
}

implement<E> U8Deserializer<E> {
    public func new(value: uint8) -> U8Deserializer<E> { U8Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for U8Deserializer<E> {
    func clone(&self) -> U8Deserializer<E> { *self }
}

implement<E> Copy for U8Deserializer<E> {}

implement<E> fmt.Debug for U8Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("U8Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for U8Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitU8(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for U8Deserializer<E> {
    type Deserializer = U8Deserializer<E>
    func intoDeserializer(self) -> U8Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for uint8 {
    type Deserializer = U8Deserializer<E>
    func intoDeserializer(self) -> U8Deserializer<E> { U8Deserializer.new(self) }
}

/// A deserializer holding a `uint16`.
public struct U16Deserializer<E> {
    value: uint16
    marker: PhantomData<E>
}

implement<E> U16Deserializer<E> {
    public func new(value: uint16) -> U16Deserializer<E> { U16Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for U16Deserializer<E> {
    func clone(&self) -> U16Deserializer<E> { *self }
}

implement<E> Copy for U16Deserializer<E> {}

implement<E> fmt.Debug for U16Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("U16Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for U16Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitU16(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for U16Deserializer<E> {
    type Deserializer = U16Deserializer<E>
    func intoDeserializer(self) -> U16Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for uint16 {
    type Deserializer = U16Deserializer<E>
    func intoDeserializer(self) -> U16Deserializer<E> { U16Deserializer.new(self) }
}

/// A deserializer holding a `uint32`.
public struct U32Deserializer<E> {
    value: uint32
    marker: PhantomData<E>
}

implement<E> U32Deserializer<E> {
    public func new(value: uint32) -> U32Deserializer<E> { U32Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for U32Deserializer<E> {
    func clone(&self) -> U32Deserializer<E> { *self }
}

implement<E> Copy for U32Deserializer<E> {}

implement<E> fmt.Debug for U32Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("U32Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for U32Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitU32(self.value) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { visitor.visitEnum(self) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for U32Deserializer<E> {
    type Deserializer = U32Deserializer<E>
    func intoDeserializer(self) -> U32Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for uint32 {
    type Deserializer = U32Deserializer<E>
    func intoDeserializer(self) -> U32Deserializer<E> { U32Deserializer.new(self) }
}

implement<de, E: DeError> EnumAccess<de> for U32Deserializer<E> {
    type Error = E
    type Variant = UnitOnly<E>
    func variantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<(T.Value, UnitOnly<E>), E> {
        Ok((seed.deserialize(self)?, UnitOnly { marker: PhantomData }))
    }
}

/// A deserializer holding a `uint64`.
public struct U64Deserializer<E> {
    value: uint64
    marker: PhantomData<E>
}

implement<E> U64Deserializer<E> {
    public func new(value: uint64) -> U64Deserializer<E> { U64Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for U64Deserializer<E> {
    func clone(&self) -> U64Deserializer<E> { *self }
}

implement<E> Copy for U64Deserializer<E> {}

implement<E> fmt.Debug for U64Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("U64Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for U64Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitU64(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for U64Deserializer<E> {
    type Deserializer = U64Deserializer<E>
    func intoDeserializer(self) -> U64Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for uint64 {
    type Deserializer = U64Deserializer<E>
    func intoDeserializer(self) -> U64Deserializer<E> { U64Deserializer.new(self) }
}

/// A deserializer holding a `uint128`.
public struct U128Deserializer<E> {
    value: uint128
    marker: PhantomData<E>
}

implement<E> U128Deserializer<E> {
    public func new(value: uint128) -> U128Deserializer<E> { U128Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for U128Deserializer<E> {
    func clone(&self) -> U128Deserializer<E> { *self }
}

implement<E> Copy for U128Deserializer<E> {}

implement<E> fmt.Debug for U128Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("U128Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for U128Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitU128(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for U128Deserializer<E> {
    type Deserializer = U128Deserializer<E>
    func intoDeserializer(self) -> U128Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for uint128 {
    type Deserializer = U128Deserializer<E>
    func intoDeserializer(self) -> U128Deserializer<E> { U128Deserializer.new(self) }
}

/// A deserializer holding a `float32`.
public struct F32Deserializer<E> {
    value: float32
    marker: PhantomData<E>
}

implement<E> F32Deserializer<E> {
    public func new(value: float32) -> F32Deserializer<E> { F32Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for F32Deserializer<E> {
    func clone(&self) -> F32Deserializer<E> { *self }
}

implement<E> Copy for F32Deserializer<E> {}

implement<E> fmt.Debug for F32Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("F32Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for F32Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitF32(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for F32Deserializer<E> {
    type Deserializer = F32Deserializer<E>
    func intoDeserializer(self) -> F32Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for float32 {
    type Deserializer = F32Deserializer<E>
    func intoDeserializer(self) -> F32Deserializer<E> { F32Deserializer.new(self) }
}

/// A deserializer holding a `float64`.
public struct F64Deserializer<E> {
    value: float64
    marker: PhantomData<E>
}

implement<E> F64Deserializer<E> {
    public func new(value: float64) -> F64Deserializer<E> { F64Deserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for F64Deserializer<E> {
    func clone(&self) -> F64Deserializer<E> { *self }
}

implement<E> Copy for F64Deserializer<E> {}

implement<E> fmt.Debug for F64Deserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("F64Deserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for F64Deserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitF64(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for F64Deserializer<E> {
    type Deserializer = F64Deserializer<E>
    func intoDeserializer(self) -> F64Deserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for float64 {
    type Deserializer = F64Deserializer<E>
    func intoDeserializer(self) -> F64Deserializer<E> { F64Deserializer.new(self) }
}

/// A deserializer holding a `char`.
public struct CharDeserializer<E> {
    value: char
    marker: PhantomData<E>
}

implement<E> CharDeserializer<E> {
    public func new(value: char) -> CharDeserializer<E> { CharDeserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for CharDeserializer<E> {
    func clone(&self) -> CharDeserializer<E> { *self }
}

implement<E> Copy for CharDeserializer<E> {}

implement<E> fmt.Debug for CharDeserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("CharDeserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for CharDeserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitChar(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for CharDeserializer<E> {
    type Deserializer = CharDeserializer<E>
    func intoDeserializer(self) -> CharDeserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for char {
    type Deserializer = CharDeserializer<E>
    func intoDeserializer(self) -> CharDeserializer<E> { CharDeserializer.new(self) }
}

/// A deserializer holding an `int`.
public struct IntDeserializer<E> {
    value: int
    marker: PhantomData<E>
}

implement<E> IntDeserializer<E> {
    public func new(value: int) -> IntDeserializer<E> { IntDeserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for IntDeserializer<E> {
    func clone(&self) -> IntDeserializer<E> { *self }
}

implement<E> Copy for IntDeserializer<E> {}

implement<E> fmt.Debug for IntDeserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("IntDeserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for IntDeserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitI64(self.value as int64) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for IntDeserializer<E> {
    type Deserializer = IntDeserializer<E>
    func intoDeserializer(self) -> IntDeserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for int {
    type Deserializer = IntDeserializer<E>
    func intoDeserializer(self) -> IntDeserializer<E> { IntDeserializer.new(self) }
}

/// A deserializer holding a `uint`.
public struct UintDeserializer<E> {
    value: uint
    marker: PhantomData<E>
}

implement<E> UintDeserializer<E> {
    public func new(value: uint) -> UintDeserializer<E> { UintDeserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for UintDeserializer<E> {
    func clone(&self) -> UintDeserializer<E> { *self }
}

implement<E> Copy for UintDeserializer<E> {}

implement<E> fmt.Debug for UintDeserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("UintDeserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for UintDeserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitU64(self.value as uint64) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for UintDeserializer<E> {
    type Deserializer = UintDeserializer<E>
    func intoDeserializer(self) -> UintDeserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for uint {
    type Deserializer = UintDeserializer<E>
    func intoDeserializer(self) -> UintDeserializer<E> { UintDeserializer.new(self) }
}

// ---------------------------------------------------------------------------
// Text and bytes
// ---------------------------------------------------------------------------

/// A deserializer holding a string that may not outlive the call.
public struct StrDeserializer<a, E> {
    value: &a string
    marker: PhantomData<E>
}

implement<a, E> StrDeserializer<a, E> {
    public func new(value: &a string) -> StrDeserializer<a, E> { StrDeserializer { value: value, marker: PhantomData } }
}

implement<a, E> Clone for StrDeserializer<a, E> {
    func clone(&self) -> StrDeserializer<a, E> { *self }
}

implement<a, E> Copy for StrDeserializer<a, E> {}

implement<a, E> fmt.Debug for StrDeserializer<a, E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("StrDeserializer").field("value", &self.value).finish()
    }
}

implement<de, a, E: DeError> Deserializer<de> for StrDeserializer<a, E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitStr(self.value) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { visitor.visitEnum(self) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, a, E: DeError> IntoDeserializer<de, E> for StrDeserializer<a, E> {
    type Deserializer = StrDeserializer<a, E>
    func intoDeserializer(self) -> StrDeserializer<a, E> { self }
}

implement<de, a, E: DeError> IntoDeserializer<de, E> for &a string {
    type Deserializer = StrDeserializer<a, E>
    func intoDeserializer(self) -> StrDeserializer<a, E> { StrDeserializer.new(self) }
}

implement<de, a, E: DeError> EnumAccess<de> for StrDeserializer<a, E> {
    type Error = E
    type Variant = UnitOnly<E>
    func variantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<(T.Value, UnitOnly<E>), E> {
        Ok((seed.deserialize(self)?, UnitOnly { marker: PhantomData }))
    }
}

/// A deserializer holding a string the visitor can keep without a copy.
public struct BorrowedStrDeserializer<de, E> {
    value: &de string
    marker: PhantomData<E>
}

implement<de, E> BorrowedStrDeserializer<de, E> {
    public func new(value: &de string) -> BorrowedStrDeserializer<de, E> { BorrowedStrDeserializer { value: value, marker: PhantomData } }
}

implement<de, E> Clone for BorrowedStrDeserializer<de, E> {
    func clone(&self) -> BorrowedStrDeserializer<de, E> { *self }
}

implement<de, E> Copy for BorrowedStrDeserializer<de, E> {}

implement<de, E> fmt.Debug for BorrowedStrDeserializer<de, E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("BorrowedStrDeserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for BorrowedStrDeserializer<de, E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitBorrowedStr(self.value) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { visitor.visitEnum(self) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for BorrowedStrDeserializer<de, E> {
    type Deserializer = BorrowedStrDeserializer<de, E>
    func intoDeserializer(self) -> BorrowedStrDeserializer<de, E> { self }
}

implement<de, E: DeError> EnumAccess<de> for BorrowedStrDeserializer<de, E> {
    type Error = E
    type Variant = UnitOnly<E>
    func variantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<(T.Value, UnitOnly<E>), E> {
        Ok((seed.deserialize(self)?, UnitOnly { marker: PhantomData }))
    }
}

/// A deserializer holding a string the visitor can have.
public struct StringDeserializer<E> {
    value: string
    marker: PhantomData<E>
}

implement<E> StringDeserializer<E> {
    public func new(value: string) -> StringDeserializer<E> { StringDeserializer { value: value, marker: PhantomData } }
}

implement<E> Clone for StringDeserializer<E> {
    func clone(&self) -> StringDeserializer<E> { StringDeserializer { value: self.value.clone(), marker: PhantomData } }
}

implement<E> fmt.Debug for StringDeserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("StringDeserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for StringDeserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitString(self.value) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { visitor.visitEnum(self) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for StringDeserializer<E> {
    type Deserializer = StringDeserializer<E>
    func intoDeserializer(self) -> StringDeserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for string {
    type Deserializer = StringDeserializer<E>
    func intoDeserializer(self) -> StringDeserializer<E> { StringDeserializer.new(self) }
}

implement<de, E: DeError> EnumAccess<de> for StringDeserializer<E> {
    type Error = E
    type Variant = UnitOnly<E>
    func variantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<(T.Value, UnitOnly<E>), E> {
        Ok((seed.deserialize(self)?, UnitOnly { marker: PhantomData }))
    }
}

/// A deserializer holding a string that may be borrowed or owned.
public struct CowStrDeserializer<a, E> {
    value: Cow<a, Str>
    marker: PhantomData<E>
}

implement<a, E> CowStrDeserializer<a, E> {
    public func new(value: Cow<a, Str>) -> CowStrDeserializer<a, E> { CowStrDeserializer { value: value, marker: PhantomData } }
}

implement<a, E> Clone for CowStrDeserializer<a, E> {
    func clone(&self) -> CowStrDeserializer<a, E> { CowStrDeserializer { value: self.value.clone(), marker: PhantomData } }
}

implement<a, E> fmt.Debug for CowStrDeserializer<a, E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("CowStrDeserializer").field("value", &self.value).finish()
    }
}

implement<de, a, E: DeError> Deserializer<de> for CowStrDeserializer<a, E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { match self.value { Cow.Borrowed(s) => visitor.visitStr(s); Cow.Owned(s) => visitor.visitString(s) } }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { visitor.visitEnum(self) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, a, E: DeError> IntoDeserializer<de, E> for CowStrDeserializer<a, E> {
    type Deserializer = CowStrDeserializer<a, E>
    func intoDeserializer(self) -> CowStrDeserializer<a, E> { self }
}

implement<de, a, E: DeError> IntoDeserializer<de, E> for Cow<a, Str> {
    type Deserializer = CowStrDeserializer<a, E>
    func intoDeserializer(self) -> CowStrDeserializer<a, E> { CowStrDeserializer.new(self) }
}

implement<de, a, E: DeError> EnumAccess<de> for CowStrDeserializer<a, E> {
    type Error = E
    type Variant = UnitOnly<E>
    func variantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<(T.Value, UnitOnly<E>), E> {
        Ok((seed.deserialize(self)?, UnitOnly { marker: PhantomData }))
    }
}

/// A deserializer holding bytes that may not outlive the call.
public struct BytesDeserializer<a, E> {
    value: &a [uint8]
    marker: PhantomData<E>
}

implement<a, E> BytesDeserializer<a, E> {
    public func new(value: &a [uint8]) -> BytesDeserializer<a, E> { BytesDeserializer { value: value, marker: PhantomData } }
}

implement<a, E> Clone for BytesDeserializer<a, E> {
    func clone(&self) -> BytesDeserializer<a, E> { *self }
}

implement<a, E> Copy for BytesDeserializer<a, E> {}

implement<a, E> fmt.Debug for BytesDeserializer<a, E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("BytesDeserializer").field("value", &self.value).finish()
    }
}

implement<de, a, E: DeError> Deserializer<de> for BytesDeserializer<a, E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitBytes(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, a, E: DeError> IntoDeserializer<de, E> for BytesDeserializer<a, E> {
    type Deserializer = BytesDeserializer<a, E>
    func intoDeserializer(self) -> BytesDeserializer<a, E> { self }
}

implement<de, a, E: DeError> IntoDeserializer<de, E> for &a [uint8] {
    type Deserializer = BytesDeserializer<a, E>
    func intoDeserializer(self) -> BytesDeserializer<a, E> { BytesDeserializer.new(self) }
}

/// A deserializer holding bytes the visitor can keep without a copy.
public struct BorrowedBytesDeserializer<de, E> {
    value: &de [uint8]
    marker: PhantomData<E>
}

implement<de, E> BorrowedBytesDeserializer<de, E> {
    public func new(value: &de [uint8]) -> BorrowedBytesDeserializer<de, E> { BorrowedBytesDeserializer { value: value, marker: PhantomData } }
}

implement<de, E> Clone for BorrowedBytesDeserializer<de, E> {
    func clone(&self) -> BorrowedBytesDeserializer<de, E> { *self }
}

implement<de, E> Copy for BorrowedBytesDeserializer<de, E> {}

implement<de, E> fmt.Debug for BorrowedBytesDeserializer<de, E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.debugStruct("BorrowedBytesDeserializer").field("value", &self.value).finish()
    }
}

implement<de, E: DeError> Deserializer<de> for BorrowedBytesDeserializer<de, E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitBorrowedBytes(self.value) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for BorrowedBytesDeserializer<de, E> {
    type Deserializer = BorrowedBytesDeserializer<de, E>
    func intoDeserializer(self) -> BorrowedBytesDeserializer<de, E> { self }
}

// ---------------------------------------------------------------------------
// Unit
// ---------------------------------------------------------------------------

/// A deserializer holding `()`, which is also an empty option.
public struct UnitDeserializer<E> {
    marker: PhantomData<E>
}

implement<E> UnitDeserializer<E> {
    public func new() -> UnitDeserializer<E> { UnitDeserializer { marker: PhantomData } }
}

implement<E> Clone for UnitDeserializer<E> {
    func clone(&self) -> UnitDeserializer<E> { *self }
}

implement<E> Copy for UnitDeserializer<E> {}

implement<E> fmt.Debug for UnitDeserializer<E> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("UnitDeserializer") }
}

implement<de, E: DeError> Deserializer<de> for UnitDeserializer<E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitUnit() }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitNone() }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, E: DeError> IntoDeserializer<de, E> for UnitDeserializer<E> {
    type Deserializer = UnitDeserializer<E>
    func intoDeserializer(self) -> UnitDeserializer<E> { self }
}

implement<de, E: DeError> IntoDeserializer<de, E> for () {
    type Deserializer = UnitDeserializer<E>
    func intoDeserializer(self) -> UnitDeserializer<E> { UnitDeserializer.new() }
}

// ---------------------------------------------------------------------------
// Sequences
// ---------------------------------------------------------------------------

/// A deserializer over the items of an iterator.
public struct SeqDeserializer<I, E> {
    iter: Fuse<I>
    count: uint
    marker: PhantomData<E>
}

implement<I: Iterator, E> SeqDeserializer<I, E> {
    public func new(iter: I) -> SeqDeserializer<I, E> {
        SeqDeserializer { iter: iter.fuse(), count: 0, marker: PhantomData }
    }
}

implement<I: Iterator, E: DeError> SeqDeserializer<I, E> {
    /// Checks that nothing is left, after driving this as a `SeqAccess`.
    public func end(self) -> Result<(), E> {
        let remaining = self.iter.count()
        if remaining == 0 {
            Ok(())
        } else {
            Err(E.invalidLength(self.count + remaining, &ExpectedParts { count: self.count, of: "sequence" }))
        }
    }
}

implement<de, T: IntoDeserializer<de, E>, I: Iterator<Item = T>, E: DeError> Deserializer<de> for SeqDeserializer<I, E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        var access = self
        let value = visitor.visitSeq(&mut access)?
        access.end()?
        Ok(value)
    }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

implement<de, T: IntoDeserializer<de, E>, I: Iterator<Item = T>, E: DeError> SeqAccess<de> for SeqDeserializer<I, E> {
    type Error = E
    func nextElementSeed<S: DeserializeSeed<de>>(&mut self, seed: S) -> Result<Option<S.Value>, E> {
        match self.iter.next() {
            Some(value) => {
                self.count += 1
                Ok(Some(seed.deserialize(value.intoDeserializer())?))
            }
            None => Ok(None)
        }
    }
    func sizeHint(&self) -> Option<uint> { exactSize(self.iter.sizeHint()) }
}

implement<de, T: IntoDeserializer<de, E>, I: Iterator<Item = T>, E: DeError> IntoDeserializer<de, E> for SeqDeserializer<I, E> {
    type Deserializer = SeqDeserializer<I, E>
    func intoDeserializer(self) -> SeqDeserializer<I, E> { self }
}

implement<de, T: IntoDeserializer<de, E>, E: DeError> IntoDeserializer<de, E> for Vec<T> {
    type Deserializer = SeqDeserializer<<Vec<T> as IntoIterator>.IntoIter, E>
    func intoDeserializer(self) -> Self.Deserializer { SeqDeserializer.new(self.intoIter()) }
}

implement<de, T: IntoDeserializer<de, E> + Ord, E: DeError> IntoDeserializer<de, E> for SortedSet<T> {
    type Deserializer = SeqDeserializer<<SortedSet<T> as IntoIterator>.IntoIter, E>
    func intoDeserializer(self) -> Self.Deserializer { SeqDeserializer.new(self.intoIter()) }
}

implement<de, T: IntoDeserializer<de, E> + Eq + Hash, S: BuildHasher, E: DeError> IntoDeserializer<de, E> for HashSet<T, S> {
    type Deserializer = SeqDeserializer<<HashSet<T, S> as IntoIterator>.IntoIter, E>
    func intoDeserializer(self) -> Self.Deserializer { SeqDeserializer.new(self.intoIter()) }
}

// ---------------------------------------------------------------------------
// Maps
// ---------------------------------------------------------------------------

/// A deserializer over an iterator of pairs. It reads as a map, or as a
/// sequence of pairs if that's what the type asks for.
public struct MapDeserializer<I, K, V, E> {
    iter: Fuse<I>
    value: Option<V>
    count: uint
    key: PhantomData<K>
    marker: PhantomData<E>
}

implement<K, V, I: Iterator<Item = (K, V)>, E> MapDeserializer<I, K, V, E> {
    public func new(iter: I) -> MapDeserializer<I, K, V, E> {
        MapDeserializer { iter: iter.fuse(), value: None, count: 0, key: PhantomData, marker: PhantomData }
    }
    func nextPair(&mut self) -> Option<(K, V)> {
        let pair = self.iter.next()?
        self.count += 1
        Some(pair)
    }
}

implement<K, V, I: Iterator<Item = (K, V)>, E: DeError> MapDeserializer<I, K, V, E> {
    /// Checks that nothing is left, after driving this as a `MapAccess`.
    public func end(self) -> Result<(), E> {
        let remaining = self.iter.count()
        if remaining == 0 {
            Ok(())
        } else {
            Err(E.invalidLength(self.count + remaining, &ExpectedParts { count: self.count, of: "map" }))
        }
    }
}

implement<de, K: IntoDeserializer<de, E>, V: IntoDeserializer<de, E>, I: Iterator<Item = (K, V)>, E: DeError> Deserializer<de> for MapDeserializer<I, K, V, E> {
    type Error = E
    func deserializeAny<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> {
        var access = self
        let value = visitor.visitMap(&mut access)?
        access.end()?
        Ok(value)
    }
    func deserializeSeq<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> {
        var access = self
        let value = visitor.visitSeq(&mut access)?
        access.end()?
        Ok(value)
    }
    func deserializeTuple<W: Visitor<de>>(self, len: uint, visitor: W) -> Result<W.Value, E> { self.deserializeSeq(visitor) }
    func deserializeBool<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<W: Visitor<de>>(self, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<W: Visitor<de>>(self, name: &static string, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<W: Visitor<de>>(self, name: &static string, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<W: Visitor<de>>(self, name: &static string, len: uint, visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<W: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<W: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: W) -> Result<W.Value, E> { self.deserializeAny(visitor) }
}

implement<de, K: IntoDeserializer<de, E>, V: IntoDeserializer<de, E>, I: Iterator<Item = (K, V)>, E: DeError> MapAccess<de> for MapDeserializer<I, K, V, E> {
    type Error = E
    func nextKeySeed<S: DeserializeSeed<de>>(&mut self, seed: S) -> Result<Option<S.Value>, E> {
        match self.nextPair() {
            Some((key, value)) => {
                self.value = Some(value)
                Ok(Some(seed.deserialize(key.intoDeserializer())?))
            }
            None => Ok(None)
        }
    }
    func nextValueSeed<S: DeserializeSeed<de>>(&mut self, seed: S) -> Result<S.Value, E> {
        let value = self.value.take().expect("MapAccess.nextValue called before nextKey")
        seed.deserialize(value.intoDeserializer())
    }
    func nextEntrySeed<A: DeserializeSeed<de>, B: DeserializeSeed<de>>(&mut self, keySeed: A, valueSeed: B) -> Result<Option<(A.Value, B.Value)>, E> {
        match self.nextPair() {
            Some((key, value)) => {
                let key = keySeed.deserialize(key.intoDeserializer())?
                let value = valueSeed.deserialize(value.intoDeserializer())?
                Ok(Some((key, value)))
            }
            None => Ok(None)
        }
    }
    func sizeHint(&self) -> Option<uint> { exactSize(self.iter.sizeHint()) }
}

implement<de, K: IntoDeserializer<de, E>, V: IntoDeserializer<de, E>, I: Iterator<Item = (K, V)>, E: DeError> SeqAccess<de> for MapDeserializer<I, K, V, E> {
    type Error = E
    func nextElementSeed<S: DeserializeSeed<de>>(&mut self, seed: S) -> Result<Option<S.Value>, E> {
        match self.nextPair() {
            Some((key, value)) => {
                let marker: PhantomData<E> = PhantomData
                Ok(Some(seed.deserialize(PairDeserializer { first: key, second: value, marker: marker })?))
            }
            None => Ok(None)
        }
    }
    func sizeHint(&self) -> Option<uint> { exactSize(self.iter.sizeHint()) }
}

implement<de, K: IntoDeserializer<de, E>, V: IntoDeserializer<de, E>, I: Iterator<Item = (K, V)>, E: DeError> IntoDeserializer<de, E> for MapDeserializer<I, K, V, E> {
    type Deserializer = MapDeserializer<I, K, V, E>
    func intoDeserializer(self) -> MapDeserializer<I, K, V, E> { self }
}

implement<de, K: IntoDeserializer<de, E> + Ord, V: IntoDeserializer<de, E>, E: DeError> IntoDeserializer<de, E> for SortedMap<K, V> {
    type Deserializer = MapDeserializer<<SortedMap<K, V> as IntoIterator>.IntoIter, K, V, E>
    func intoDeserializer(self) -> Self.Deserializer { MapDeserializer.new(self.intoIter()) }
}

implement<de, K: IntoDeserializer<de, E> + Eq + Hash, V: IntoDeserializer<de, E>, S: BuildHasher, E: DeError> IntoDeserializer<de, E> for HashMap<K, V, S> {
    type Deserializer = MapDeserializer<<HashMap<K, V, S> as IntoIterator>.IntoIter, K, V, E>
    func intoDeserializer(self) -> Self.Deserializer { MapDeserializer.new(self.intoIter()) }
}

/// One entry of a map read as a sequence of pairs.
struct PairDeserializer<A, B, E> {
    first: A
    second: B
    marker: PhantomData<E>
}

implement<de, A: IntoDeserializer<de, E>, B: IntoDeserializer<de, E>, E: DeError> Deserializer<de> for PairDeserializer<A, B, E> {
    type Error = E
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeSeq(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        var access: PairAccess<A, B, E> = PairAccess { first: Some(self.first), second: Some(self.second), marker: PhantomData }
        let pair = visitor.visitSeq(&mut access)?
        if access.second.isNone() {
            return Ok(pair)
        }
        let read = if access.first.isSome() { 0 as uint } else { 1 }
        Err(E.invalidLength(2, &ExpectedParts { count: read, of: "sequence" }))
    }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> {
        if len == 2 {
            self.deserializeSeq(visitor)
        } else {
            Err(E.invalidLength(2, &ExpectedParts { count: len, of: "sequence" }))
        }
    }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

struct PairAccess<A, B, E> {
    first: Option<A>
    second: Option<B>
    marker: PhantomData<E>
}

implement<de, A: IntoDeserializer<de, E>, B: IntoDeserializer<de, E>, E: DeError> SeqAccess<de> for PairAccess<A, B, E> {
    type Error = E
    func nextElementSeed<T: DeserializeSeed<de>>(&mut self, seed: T) -> Result<Option<T.Value>, E> {
        if let Some(a) = self.first.take() {
            Ok(Some(seed.deserialize(a.intoDeserializer())?))
        } else if let Some(b) = self.second.take() {
            Ok(Some(seed.deserialize(b.intoDeserializer())?))
        } else {
            Ok(None)
        }
    }
    func sizeHint(&self) -> Option<uint> {
        Some(if self.first.isSome() { 2 } else if self.second.isSome() { 1 } else { 0 })
    }
}

// ---------------------------------------------------------------------------
// Access objects
// ---------------------------------------------------------------------------

/// A deserializer over a `SeqAccess`, for a visitor that was handed one and wants to
/// read another type from it.
@derive(Clone, Debug)
public struct SeqAccessDeserializer<A> {
    access: A
}

implement<A> SeqAccessDeserializer<A> {
    public func new(access: A) -> SeqAccessDeserializer<A> { SeqAccessDeserializer { access: access } }
}

implement<de, A: SeqAccess<de>> Deserializer<de> for SeqAccessDeserializer<A> {
    type Error = A.Error
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { visitor.visitSeq(self.access) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
}

implement<de, A: SeqAccess<de>> IntoDeserializer<de, A.Error> for SeqAccessDeserializer<A> {
    type Deserializer = SeqAccessDeserializer<A>
    func intoDeserializer(self) -> SeqAccessDeserializer<A> { self }
}

/// A deserializer over a `MapAccess`, for a visitor that was handed one and wants to
/// read another type from it.
@derive(Clone, Debug)
public struct MapAccessDeserializer<A> {
    access: A
}

implement<A> MapAccessDeserializer<A> {
    public func new(access: A) -> MapAccessDeserializer<A> { MapAccessDeserializer { access: access } }
}

implement<de, A: MapAccess<de>> Deserializer<de> for MapAccessDeserializer<A> {
    type Error = A.Error
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { visitor.visitMap(self.access) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, A.Error> { visitor.visitEnum(self) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
}

implement<de, A: MapAccess<de>> IntoDeserializer<de, A.Error> for MapAccessDeserializer<A> {
    type Deserializer = MapAccessDeserializer<A>
    func intoDeserializer(self) -> MapAccessDeserializer<A> { self }
}

/// A deserializer over an `EnumAccess`, for a visitor that was handed one and wants to
/// read another type from it.
@derive(Clone, Debug)
public struct EnumAccessDeserializer<A> {
    access: A
}

implement<A> EnumAccessDeserializer<A> {
    public func new(access: A) -> EnumAccessDeserializer<A> { EnumAccessDeserializer { access: access } }
}

implement<de, A: EnumAccess<de>> Deserializer<de> for EnumAccessDeserializer<A> {
    type Error = A.Error
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { visitor.visitEnum(self.access) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, A.Error> { self.deserializeAny(visitor) }
}

implement<de, A: EnumAccess<de>> IntoDeserializer<de, A.Error> for EnumAccessDeserializer<A> {
    type Deserializer = EnumAccessDeserializer<A>
    func intoDeserializer(self) -> EnumAccessDeserializer<A> { self }
}

/// An enum written as a map of one entry: the variant's name, then its data.
implement<de, A: MapAccess<de>> EnumAccess<de> for MapAccessDeserializer<A> {
    type Error = A.Error
    type Variant = MapAsEnum<A>
    func variantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<(T.Value, MapAsEnum<A>), A.Error> {
        var map = self.access
        match map.nextKeySeed(seed)? {
            Some(key) => Ok((key, MapAsEnum { map: map }))
            None => Err(DeError.invalidType(Unexpected.Map, &"enum"))
        }
    }
}

/// The data of a variant given only by name.
public struct UnitOnly<E> {
    marker: PhantomData<E>
}

implement<de, E: DeError> VariantAccess<de> for UnitOnly<E> {
    type Error = E
    func unitVariant(self) -> Result<(), E> { Ok(()) }
    func newtypeVariantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<T.Value, E> {
        Err(E.invalidType(Unexpected.UnitVariant, &"newtype variant"))
    }
    func tupleVariant<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> {
        Err(E.invalidType(Unexpected.UnitVariant, &"tuple variant"))
    }
    func structVariant<V: Visitor<de>>(self, fields: &static [&static string], visitor: V) -> Result<V.Value, E> {
        Err(E.invalidType(Unexpected.UnitVariant, &"struct variant"))
    }
}

/// The data of a variant written as a map entry's value.
public struct MapAsEnum<A> {
    map: A
}

implement<de, A: MapAccess<de>> VariantAccess<de> for MapAsEnum<A> {
    type Error = A.Error
    func unitVariant(self) -> Result<(), A.Error> {
        var map = self.map
        map.nextValue()
    }
    func newtypeVariantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<T.Value, A.Error> {
        var map = self.map
        map.nextValueSeed(seed)
    }
    func tupleVariant<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, A.Error> {
        var map = self.map
        map.nextValueSeed(SeedTupleVariant { len: len, visitor: visitor })
    }
    func structVariant<V: Visitor<de>>(self, fields: &static [&static string], visitor: V) -> Result<V.Value, A.Error> {
        var map = self.map
        map.nextValueSeed(SeedStructVariant { visitor: visitor })
    }
}

struct SeedTupleVariant<V> {
    len: uint
    visitor: V
}

implement<de, V: Visitor<de>> DeserializeSeed<de> for SeedTupleVariant<V> {
    type Value = V.Value
    func deserialize<D: Deserializer<de>>(self, deserializer: D) -> Result<V.Value, D.Error> {
        deserializer.deserializeTuple(self.len, self.visitor)
    }
}

struct SeedStructVariant<V> {
    visitor: V
}

implement<de, V: Visitor<de>> DeserializeSeed<de> for SeedStructVariant<V> {
    type Value = V.Value
    func deserialize<D: Deserializer<de>>(self, deserializer: D) -> Result<V.Value, D.Error> {
        deserializer.deserializeMap(self.visitor)
    }
}
