/// Serialization: the traits between Vertex values and data formats.
///
/// A type implements `Serialize` and `Deserialize` once, and every format
/// (`json`, and others to come) works with it. A format implements
/// `Serializer` and `Deserializer` once, and works with every type. The two
/// meet in a fixed data model of 29 kinds of value: booleans, integers,
/// floats, strings, bytes, options, sequences, maps, structs and enums.
///
/// This is Rust's `serde`, with Vertex's names:
///
/// - `"serial"` has the four main traits.
/// - `"serial/ser"` has what a serializer is made of.
/// - `"serial/de"` has what a deserializer is made of, `Visitor` first.
/// - `"serial/de/value"` deserializes from values already in memory.
/// - `"serial/bytes"` stores byte arrays as bytes, not lists of numbers.
/// - `"serial/test"` checks implementations without choosing a format.
package serial

import "fmt"
import {
    Error as SerError, SerializeSeq, SerializeTuple, SerializeTupleStruct, SerializeTupleVariant,
    SerializeMap, SerializeStruct, SerializeStructVariant
} from "./ser"
import { Error as DeError, Visitor } from "./de"
@cfg(feature = "derive")
public import { Serialize, Deserialize } from "serial_derive"

/// A value that can be written in any format.
///
/// ```vertex
/// implement Serialize for Point {
///     func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
///         var state = serializer.serializeStruct("Point", 2)?
///         state.serializeField("x", &self.x)?
///         state.serializeField("y", &self.y)?
///         state.end()
///     }
/// }
/// ```
public trait Serialize {
    /// Writes this value with `serializer`.
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error>
}

/// A data format that values can be written in.
///
/// Each method takes one kind of value in the data model. The compound kinds
/// return a value that takes the parts one at a time, then `end`s.
public trait Serializer: Sized {
    /// What a finished value gives back: `()` for a serializer that writes
    /// to a stream, or the value built in memory.
    type Ok
    /// What can go wrong.
    type Error: SerError
    /// Takes the elements of a sequence.
    type SerializeSeq: SerializeSeq<Ok = Self.Ok, Error = Self.Error>
    /// Takes the elements of a tuple.
    type SerializeTuple: SerializeTuple<Ok = Self.Ok, Error = Self.Error>
    /// Takes the fields of a tuple struct.
    type SerializeTupleStruct: SerializeTupleStruct<Ok = Self.Ok, Error = Self.Error>
    /// Takes the fields of a tuple variant.
    type SerializeTupleVariant: SerializeTupleVariant<Ok = Self.Ok, Error = Self.Error>
    /// Takes the entries of a map.
    type SerializeMap: SerializeMap<Ok = Self.Ok, Error = Self.Error>
    /// Takes the fields of a struct.
    type SerializeStruct: SerializeStruct<Ok = Self.Ok, Error = Self.Error>
    /// Takes the fields of a struct variant.
    type SerializeStructVariant: SerializeStructVariant<Ok = Self.Ok, Error = Self.Error>

    func serializeBool(self, v: bool) -> Result<Self.Ok, Self.Error>
    func serializeI8(self, v: int8) -> Result<Self.Ok, Self.Error>
    func serializeI16(self, v: int16) -> Result<Self.Ok, Self.Error>
    func serializeI32(self, v: int32) -> Result<Self.Ok, Self.Error>
    func serializeI64(self, v: int64) -> Result<Self.Ok, Self.Error>
    func serializeU8(self, v: uint8) -> Result<Self.Ok, Self.Error>
    func serializeU16(self, v: uint16) -> Result<Self.Ok, Self.Error>
    func serializeU32(self, v: uint32) -> Result<Self.Ok, Self.Error>
    func serializeU64(self, v: uint64) -> Result<Self.Ok, Self.Error>
    func serializeF32(self, v: float32) -> Result<Self.Ok, Self.Error>
    func serializeF64(self, v: float64) -> Result<Self.Ok, Self.Error>
    func serializeChar(self, v: char) -> Result<Self.Ok, Self.Error>
    func serializeStr(self, v: &string) -> Result<Self.Ok, Self.Error>
    func serializeBytes(self, v: &[uint8]) -> Result<Self.Ok, Self.Error>
    /// `None`.
    func serializeNone(self) -> Result<Self.Ok, Self.Error>
    /// `Some(value)`.
    func serializeSome<T: ?Sized + Serialize>(self, value: &T) -> Result<Self.Ok, Self.Error>
    /// `()`.
    func serializeUnit(self) -> Result<Self.Ok, Self.Error>
    /// `struct Name`.
    func serializeUnitStruct(self, name: &static string) -> Result<Self.Ok, Self.Error>
    /// `Name.Variant`, a variant with no data.
    func serializeUnitVariant(self, name: &static string, variantIndex: uint32, variant: &static string) -> Result<Self.Ok, Self.Error>
    /// `struct Name(value)`.
    func serializeNewtypeStruct<T: ?Sized + Serialize>(self, name: &static string, value: &T) -> Result<Self.Ok, Self.Error>
    /// `Name.Variant(value)`.
    func serializeNewtypeVariant<T: ?Sized + Serialize>(self, name: &static string, variantIndex: uint32, variant: &static string, value: &T) -> Result<Self.Ok, Self.Error>
    /// Starts a sequence. `len` is its length, when that's known up front.
    func serializeSeq(self, len: Option<uint>) -> Result<Self.SerializeSeq, Self.Error>
    /// Starts a tuple or array, whose length the reader already knows.
    func serializeTuple(self, len: uint) -> Result<Self.SerializeTuple, Self.Error>
    /// Starts `struct Name(a, b)`.
    func serializeTupleStruct(self, name: &static string, len: uint) -> Result<Self.SerializeTupleStruct, Self.Error>
    /// Starts `Name.Variant(a, b)`.
    func serializeTupleVariant(self, name: &static string, variantIndex: uint32, variant: &static string, len: uint) -> Result<Self.SerializeTupleVariant, Self.Error>
    /// Starts a map. `len` is its length, when that's known up front.
    func serializeMap(self, len: Option<uint>) -> Result<Self.SerializeMap, Self.Error>
    /// Starts `struct Name { … }` with `len` fields.
    func serializeStruct(self, name: &static string, len: uint) -> Result<Self.SerializeStruct, Self.Error>
    /// Starts `Name.Variant { … }` with `len` fields.
    func serializeStructVariant(self, name: &static string, variantIndex: uint32, variant: &static string, len: uint) -> Result<Self.SerializeStructVariant, Self.Error>

    /// A 128-bit integer. Formats that can't hold one fail, as by default.
    func serializeI128(self, v: int128) -> Result<Self.Ok, Self.Error> {
        let _ = v
        Err(SerError.custom("int128 is not supported"))
    }

    /// A 128-bit integer. Formats that can't hold one fail, as by default.
    func serializeU128(self, v: uint128) -> Result<Self.Ok, Self.Error> {
        let _ = v
        Err(SerError.custom("uint128 is not supported"))
    }

    /// Writes the items of an iterator as a sequence.
    func collectSeq<I: IntoIterator>(self, iter: I) -> Result<Self.Ok, Self.Error> where I.Item: Serialize {
        var iter = iter.intoIter()
        var state = self.serializeSeq(exactLen(iter.sizeHint()))?
        while let Some(item) = iter.next() {
            state.serializeElement(&item)?
        }
        state.end()
    }

    /// Writes the pairs of an iterator as a map.
    func collectMap<K: Serialize, V: Serialize, I: IntoIterator<Item = (K, V)>>(self, iter: I) -> Result<Self.Ok, Self.Error> {
        var iter = iter.intoIter()
        var state = self.serializeMap(exactLen(iter.sizeHint()))?
        while let Some((key, value)) = iter.next() {
            state.serializeEntry(&key, &value)?
        }
        state.end()
    }

    /// Writes what `value` displays as a string.
    func collectStr<T: ?Sized + fmt.Display>(self, value: &T) -> Result<Self.Ok, Self.Error> {
        self.serializeStr(&format("{value}"))
    }

    /// Whether people read this format. Types with a readable form (an IP
    /// address) use it when this is true, and a compact form when it's not.
    func isHumanReadable(&self) -> bool { true }
}

/// The length an iterator promises, if it promises one.
func exactLen(hint: (uint, Option<uint>)) -> Option<uint> {
    match hint {
        (lo, Some(hi)) if lo == hi => Some(lo)
        _ => None
    }
}

/// A value that can be read from any format.
///
/// `de` is how long data borrowed from the input lives. A type that borrows
/// nothing implements `Deserialize<de>` for every `de`, which is what
/// `DeserializeOwned` asks for.
public trait Deserialize<de>: Sized {
    /// Reads a value from `deserializer`.
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Self, D.Error>
}

/// A value that borrows nothing from the input it's read from, so it can
/// outlive it. Use it as a bound where the input is temporary.
public trait DeserializeOwned: for<de> Deserialize<de> {}

implement<T> DeserializeOwned for T where T: for<de> Deserialize<de> {}

/// A data format that values can be read from.
///
/// Each method is a hint of what the type expects; the format answers by
/// calling the `Visitor` method for what it found. A format that describes
/// itself, as JSON does, can implement most of them with `deserializeAny`.
public trait Deserializer<de>: Sized {
    /// What can go wrong.
    type Error: DeError

    /// Whatever the input says comes next. Formats that don't describe
    /// themselves can't support it.
    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    /// A string the visitor won't keep.
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    /// A string the visitor will keep, so an owned one saves a copy.
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    /// Bytes the visitor won't keep.
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    /// Bytes the visitor will keep, so an owned buffer saves a copy.
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, Self.Error>
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, Self.Error>
    /// The name of a field or variant.
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>
    /// A value nobody wants. Formats skip it as cheaply as they can.
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error>

    /// A 128-bit integer. Formats that can't hold one fail, as by default.
    func deserializeI128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error> {
        let _ = visitor
        Err(DeError.custom("int128 is not supported"))
    }

    /// A 128-bit integer. Formats that can't hold one fail, as by default.
    func deserializeU128<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, Self.Error> {
        let _ = visitor
        Err(DeError.custom("uint128 is not supported"))
    }

    /// Whether people read this format; see `Serializer.isHumanReadable`.
    func isHumanReadable(&self) -> bool { true }
}
