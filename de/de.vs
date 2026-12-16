/// What a `Deserializer` is made of.
///
/// Reading a value takes two sides. The type describes what it wants and
/// makes a `Visitor`; the format calls the visitor's method for what it
/// found. A visitor for a sequence, map or enum is handed an access object
/// and pulls the parts out of it.
package de

import { Error as StdError } from "error"
import "fmt"
import { PhantomData } from "marker"
import { Str } from "str"
import { Deserialize, Deserializer } from "serial"
import { Error as ValueError } from "./value"

/// What a deserializer's error type can do: say what was wrong with a value
/// that the format itself had no trouble reading.
public trait Error: Sized + StdError {
    /// An error that says `msg`. It starts in lowercase and has no period,
    /// since formats add to it.
    func custom<T: fmt.Display>(msg: T) -> Self

    /// The input has another type: a string where a number was wanted.
    func invalidType(unexp: Unexpected, exp: &dyn Expected) -> Self {
        Self.custom(format("invalid type: {unexp}, expected {exp}"))
    }

    /// The input has the right type but an unacceptable value.
    func invalidValue(unexp: Unexpected, exp: &dyn Expected) -> Self {
        Self.custom(format("invalid value: {unexp}, expected {exp}"))
    }

    /// A sequence or map has too many or too few elements.
    func invalidLength(len: uint, exp: &dyn Expected) -> Self {
        Self.custom(format("invalid length {len}, expected {exp}"))
    }

    /// An enum has no variant of this name.
    func unknownVariant(variant: &string, expected: &static [&static string]) -> Self {
        if expected.isEmpty() {
            Self.custom(format("unknown variant `{variant}`, there are no variants"))
        } else {
            Self.custom(format("unknown variant `{variant}`, expected {}", OneOf { names: expected }))
        }
    }

    /// A struct has no field of this name, and doesn't ignore others.
    func unknownField(field: &string, expected: &static [&static string]) -> Self {
        if expected.isEmpty() {
            Self.custom(format("unknown field `{field}`, there are no fields"))
        } else {
            Self.custom(format("unknown field `{field}`, expected {}", OneOf { names: expected }))
        }
    }

    /// A required field isn't there.
    func missingField(field: &static string) -> Self {
        Self.custom(format("missing field `{field}`"))
    }

    /// A field is there more than once.
    func duplicateField(field: &static string) -> Self {
        Self.custom(format("duplicate field `{field}`"))
    }
}

/// A list of names, as English: `a`, `a` or `b`, one of `a`, `b`, `c`.
struct OneOf {
    names: &static [&static string]
}

implement fmt.Display for OneOf {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        match self.names.len() {
            0 => Ok(())
            1 => write(f, "`{}`", self.names[0])
            2 => write(f, "`{}` or `{}`", self.names[0], self.names[1])
            _ => {
                f.writeStr("one of ")?
                for (i, name) in self.names.iter().enumerate() {
                    if i > 0 {
                        f.writeStr(", ")?
                    }
                    write(f, "`{}`", name)?
                }
                Ok(())
            }
        }
    }
}

/// What the input had, for an error message.
@derive(Clone, Copy, PartialEq, Debug)
public enum Unexpected<a> {
    Bool(bool)
    Unsigned(uint64)
    Signed(int64)
    Float(float64)
    Char(char)
    Str(&a string)
    Bytes(&a [uint8])
    Unit
    Option
    NewtypeStruct
    Seq
    Map
    Enum
    UnitVariant
    NewtypeVariant
    TupleVariant
    StructVariant
    /// Anything else, described in a few words without an article.
    Other(&a string)
}

implement<a> fmt.Display for Unexpected<a> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        match *self {
            Unexpected.Bool(b) => write(f, "boolean `{}`", b)
            Unexpected.Unsigned(n) => write(f, "integer `{}`", n)
            Unexpected.Signed(n) => write(f, "integer `{}`", n)
            Unexpected.Float(n) => write(f, "floating point `{}`", WithDecimalPoint(n))
            Unexpected.Char(c) => write(f, "character `{}`", c)
            Unexpected.Str(s) => write(f, "string {:?}", s)
            Unexpected.Bytes(_) => f.writeStr("byte array")
            Unexpected.Unit => f.writeStr("unit value")
            Unexpected.Option => f.writeStr("Option value")
            Unexpected.NewtypeStruct => f.writeStr("newtype struct")
            Unexpected.Seq => f.writeStr("sequence")
            Unexpected.Map => f.writeStr("map")
            Unexpected.Enum => f.writeStr("enum")
            Unexpected.UnitVariant => f.writeStr("unit variant")
            Unexpected.NewtypeVariant => f.writeStr("newtype variant")
            Unexpected.TupleVariant => f.writeStr("tuple variant")
            Unexpected.StructVariant => f.writeStr("struct variant")
            Unexpected.Other(s) => f.writeStr(s)
        }
    }
}

/// A float that always shows as one: `1.0`, not `1`.
struct WithDecimalPoint(float64)

implement fmt.Display for WithDecimalPoint {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {
        let text = format("{}", self.0)
        f.writeStr(&text)?
        if self.0.isFinite() && !text.contains('.') {
            f.writeStr(".0")?
        }
        Ok(())
    }
}

/// What a visitor wanted, for an error message. Every `Visitor` is one,
/// through `expecting`, and so is a plain string.
public trait Expected {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result
}

implement<de, T: Visitor<de>> Expected for T {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { self.expecting(f) }
}

implement<a> Expected for &a string {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr(self) }
}

implement<a> fmt.Display for dyn Expected + a {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { Expected.fmt(self, f) }
}

/// `Deserialize` for a value that needs something to start from, such as a
/// buffer to add to. `PhantomData<T>` is the seed that needs nothing.
public trait DeserializeSeed<de>: Sized {
    type Value
    func deserialize<D: Deserializer<de>>(self, deserializer: D) -> Result<Self.Value, D.Error>
}

implement<de, T: Deserialize<de>> DeserializeSeed<de> for PhantomData<T> {
    type Value = T
    @inline
    func deserialize<D: Deserializer<de>>(self, deserializer: D) -> Result<T, D.Error> {
        T.deserialize(deserializer)
    }
}

/// Builds a value from what a deserializer finds.
///
/// Implement `expecting` and the methods for what the type accepts. The rest
/// fail with "invalid type: …, expected …".
public trait Visitor<de>: Sized {
    /// What gets built.
    type Value

    /// Says what this visitor accepts, to finish "expected …": "an integer
    /// between 0 and 64".
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result

    func visitBool<E: Error>(self, v: bool) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Bool(v), &self))
    }

    /// Goes to `visitI64` by default, as do the other small integers.
    func visitI8<E: Error>(self, v: int8) -> Result<Self.Value, E> { self.visitI64(v as int64) }
    func visitI16<E: Error>(self, v: int16) -> Result<Self.Value, E> { self.visitI64(v as int64) }
    func visitI32<E: Error>(self, v: int32) -> Result<Self.Value, E> { self.visitI64(v as int64) }

    func visitI64<E: Error>(self, v: int64) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Signed(v), &self))
    }

    func visitI128<E: Error>(self, v: int128) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Other(&format("integer `{v}` as int128")), &self))
    }

    /// Goes to `visitU64` by default, as do the other small integers.
    func visitU8<E: Error>(self, v: uint8) -> Result<Self.Value, E> { self.visitU64(v as uint64) }
    func visitU16<E: Error>(self, v: uint16) -> Result<Self.Value, E> { self.visitU64(v as uint64) }
    func visitU32<E: Error>(self, v: uint32) -> Result<Self.Value, E> { self.visitU64(v as uint64) }

    func visitU64<E: Error>(self, v: uint64) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Unsigned(v), &self))
    }

    func visitU128<E: Error>(self, v: uint128) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Other(&format("integer `{v}` as uint128")), &self))
    }

    func visitF32<E: Error>(self, v: float32) -> Result<Self.Value, E> { self.visitF64(v as float64) }

    func visitF64<E: Error>(self, v: float64) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Float(v), &self))
    }

    /// Goes to `visitStr` by default.
    func visitChar<E: Error>(self, v: char) -> Result<Self.Value, E> {
        var buf: [uint8; 4] = [0; 4]
        self.visitStr(v.encodeUtf8(&mut buf))
    }

    /// A string that won't outlive this call.
    func visitStr<E: Error>(self, v: &string) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Str(v), &self))
    }

    /// A string in the input itself, which can be kept without a copy.
    func visitBorrowedStr<E: Error>(self, v: &de string) -> Result<Self.Value, E> { self.visitStr(v) }

    /// A string the visitor can have.
    func visitString<E: Error>(self, v: string) -> Result<Self.Value, E> { self.visitStr(&v) }

    /// Bytes that won't outlive this call.
    func visitBytes<E: Error>(self, v: &[uint8]) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Bytes(v), &self))
    }

    /// Bytes in the input itself, which can be kept without a copy.
    func visitBorrowedBytes<E: Error>(self, v: &de [uint8]) -> Result<Self.Value, E> { self.visitBytes(v) }

    /// Bytes the visitor can have.
    func visitByteBuf<E: Error>(self, v: Vec<uint8>) -> Result<Self.Value, E> { self.visitBytes(&v) }

    /// An option with nothing in it.
    func visitNone<E: Error>(self) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Option, &self))
    }

    /// An option with a value, to be read from `deserializer`.
    func visitSome<D: Deserializer<de>>(self, deserializer: D) -> Result<Self.Value, D.Error> {
        let _ = deserializer
        Err(Error.invalidType(Unexpected.Option, &self))
    }

    func visitUnit<E: Error>(self) -> Result<Self.Value, E> {
        Err(E.invalidType(Unexpected.Unit, &self))
    }

    /// A struct around one value, to be read from `deserializer`.
    func visitNewtypeStruct<D: Deserializer<de>>(self, deserializer: D) -> Result<Self.Value, D.Error> {
        let _ = deserializer
        Err(Error.invalidType(Unexpected.NewtypeStruct, &self))
    }

    func visitSeq<A: SeqAccess<de>>(self, seq: A) -> Result<Self.Value, A.Error> {
        let _ = seq
        Err(Error.invalidType(Unexpected.Seq, &self))
    }

    func visitMap<A: MapAccess<de>>(self, map: A) -> Result<Self.Value, A.Error> {
        let _ = map
        Err(Error.invalidType(Unexpected.Map, &self))
    }

    func visitEnum<A: EnumAccess<de>>(self, data: A) -> Result<Self.Value, A.Error> {
        let _ = data
        Err(Error.invalidType(Unexpected.Enum, &self))
    }
}

/// The elements of a sequence, one at a time.
public trait SeqAccess<de> {
    type Error: Error

    /// The next element, or `None` at the end.
    func nextElementSeed<T: DeserializeSeed<de>>(&mut self, seed: T) -> Result<Option<T.Value>, Self.Error>

    /// The next element, or `None` at the end.
    func nextElement<T: Deserialize<de>>(&mut self) -> Result<Option<T>, Self.Error> {
        let seed: PhantomData<T> = PhantomData
        self.nextElementSeed(seed)
    }

    /// How many elements are left, if known. It may come from the input, so
    /// don't allocate this much without a limit.
    func sizeHint(&self) -> Option<uint> { None }
}

implement<a, de, A: ?Sized + SeqAccess<de>> SeqAccess<de> for &a mut A {
    type Error = A.Error
    func nextElementSeed<T: DeserializeSeed<de>>(&mut self, seed: T) -> Result<Option<T.Value>, A.Error> {
        (**self).nextElementSeed(seed)
    }
    func sizeHint(&self) -> Option<uint> { (**self).sizeHint() }
}

/// The entries of a map, one at a time.
public trait MapAccess<de> {
    type Error: Error

    /// The next key, or `None` at the end.
    func nextKeySeed<K: DeserializeSeed<de>>(&mut self, seed: K) -> Result<Option<K.Value>, Self.Error>

    /// The value of the key just read. Panics if there was none.
    func nextValueSeed<V: DeserializeSeed<de>>(&mut self, seed: V) -> Result<V.Value, Self.Error>

    /// The next key and value, or `None` at the end.
    func nextEntrySeed<K: DeserializeSeed<de>, V: DeserializeSeed<de>>(&mut self, keySeed: K, valueSeed: V) -> Result<Option<(K.Value, V.Value)>, Self.Error> {
        match self.nextKeySeed(keySeed)? {
            Some(key) => {
                let value = self.nextValueSeed(valueSeed)?
                Ok(Some((key, value)))
            }
            None => Ok(None)
        }
    }

    /// The next key, or `None` at the end.
    func nextKey<K: Deserialize<de>>(&mut self) -> Result<Option<K>, Self.Error> {
        let seed: PhantomData<K> = PhantomData
        self.nextKeySeed(seed)
    }

    /// The value of the key just read. Panics if there was none.
    func nextValue<V: Deserialize<de>>(&mut self) -> Result<V, Self.Error> {
        let seed: PhantomData<V> = PhantomData
        self.nextValueSeed(seed)
    }

    /// The next key and value, or `None` at the end.
    func nextEntry<K: Deserialize<de>, V: Deserialize<de>>(&mut self) -> Result<Option<(K, V)>, Self.Error> {
        let keySeed: PhantomData<K> = PhantomData
        let valueSeed: PhantomData<V> = PhantomData
        self.nextEntrySeed(keySeed, valueSeed)
    }

    /// How many entries are left, if known; see `SeqAccess.sizeHint`.
    func sizeHint(&self) -> Option<uint> { None }
}

implement<a, de, A: ?Sized + MapAccess<de>> MapAccess<de> for &a mut A {
    type Error = A.Error
    func nextKeySeed<K: DeserializeSeed<de>>(&mut self, seed: K) -> Result<Option<K.Value>, A.Error> {
        (**self).nextKeySeed(seed)
    }
    func nextValueSeed<V: DeserializeSeed<de>>(&mut self, seed: V) -> Result<V.Value, A.Error> {
        (**self).nextValueSeed(seed)
    }
    func nextEntrySeed<K: DeserializeSeed<de>, V: DeserializeSeed<de>>(&mut self, keySeed: K, valueSeed: V) -> Result<Option<(K.Value, V.Value)>, A.Error> {
        (**self).nextEntrySeed(keySeed, valueSeed)
    }
    func sizeHint(&self) -> Option<uint> { (**self).sizeHint() }
}

/// An enum value: first which variant it is, then what's in it.
public trait EnumAccess<de>: Sized {
    type Error: Error
    type Variant: VariantAccess<de, Error = Self.Error>

    /// Which variant this is, and access to its data.
    func variantSeed<V: DeserializeSeed<de>>(self, seed: V) -> Result<(V.Value, Self.Variant), Self.Error>

    /// Which variant this is, and access to its data.
    func variant<V: Deserialize<de>>(self) -> Result<(V, Self.Variant), Self.Error> {
        let seed: PhantomData<V> = PhantomData
        self.variantSeed(seed)
    }
}

/// What's in an enum variant. Call the method for the variant's shape.
public trait VariantAccess<de>: Sized {
    type Error: Error

    /// A variant with no data.
    func unitVariant(self) -> Result<(), Self.Error>

    /// A variant with one value.
    func newtypeVariantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<T.Value, Self.Error>

    /// A variant with one value.
    func newtypeVariant<T: Deserialize<de>>(self) -> Result<T, Self.Error> {
        let seed: PhantomData<T> = PhantomData
        self.newtypeVariantSeed(seed)
    }

    /// A variant with `len` values.
    func tupleVariant<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, Self.Error>

    /// A variant with named fields.
    func structVariant<V: Visitor<de>>(self, fields: &static [&static string], visitor: V) -> Result<V.Value, Self.Error>
}

/// A value that can be deserialized from directly, such as a string holding
/// the name of a variant:
///
/// ```vertex
/// implement FromStr for Color {
///     type Err = value.Error
///     func fromStr(s: &string) -> Result<Color, value.Error> {
///         Color.deserialize(s.intoDeserializer())
///     }
/// }
/// ```
public trait IntoDeserializer<de, E: Error = ValueError> {
    type Deserializer: Deserializer<de, Error = E>
    func intoDeserializer(self) -> Self.Deserializer
}
