/// Runtime helpers called by `@derive(Serialize, Deserialize)` output
/// (Rust's `serde::__private`). Not part of the public API.
package private

import { Box } from "boxed"
import "fmt"
import { PhantomData } from "marker"
import { Serialize, Serializer, Deserialize, Deserializer } from "serial"
import {
    Error as SerError, Impossible,
    SerializeSeq, SerializeTuple, SerializeTupleStruct, SerializeTupleVariant,
    SerializeMap, SerializeStruct, SerializeStructVariant
} from "serial/ser"
import {
    Error as DeError, Expected, MapAccess, SeqAccess, Unexpected, Visitor,
    DeserializeSeed, EnumAccess, VariantAccess, IgnoredAny
} from "serial/de"

/// Default value helper for `@serial(default)`.
public func defaultValue<T: Default>() -> T { T.default() }

/// Converts a `TryFrom` error into a `de.Error`.
public func fromTryError<T, Err: fmt.Display, E: DeError>(r: Result<T, Err>) -> Result<T, E> {
    match r {
        Ok(v) => Ok(v)
        Err(e) => Err(E.custom(e))
    }
}

/// Converts a `TryInto` / `From` error into a `ser.Error`.
public func serCustomError<E: SerError, M: fmt.Display>(msg: M) -> E {
    E.custom(msg)
}

/// Converts a `de.Error` custom message.
public func deCustomError<E: DeError, M: fmt.Display>(msg: M) -> E {
    E.custom(msg)
}

// ---------------------------------------------------------------------------
// Missing field: `Option<T>` becomes `None`; anything else errors.
// ---------------------------------------------------------------------------

struct MissingFieldDeserializer<E> {
    field: &static string
    marker: PhantomData<E>
}

implement<de, E: DeError> Deserializer<de> for MissingFieldDeserializer<E> {
    type Error = E

    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        let _ = visitor
        Err(E.missingField(self.field))
    }

    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        visitor.visitNone()
    }

    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { let _ = name; self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { let _ = name; self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { let _ = len; self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { let _ = (name, len); self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { let _ = (name, fields); self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> { let _ = (name, variants); self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
}

/// Deserializes a missing field: `Option<T>` yields `None`, other types fail
/// with `missing field`.
public func missingField<de, V: Deserialize<de>, E: DeError>(field: &static string) -> Result<V, E> {
    let de: MissingFieldDeserializer<E> = MissingFieldDeserializer { field, marker: PhantomData }
    V.deserialize(de)
}

// ---------------------------------------------------------------------------
// Buffered `Content<de>` for tagged/untagged enums and `@serial(flatten)`.
// ---------------------------------------------------------------------------

@derive(Clone, Debug)
public enum Content<de> {
    Bool(bool)
    U8(uint8)
    U16(uint16)
    U32(uint32)
    U64(uint64)
    I8(int8)
    I16(int16)
    I32(int32)
    I64(int64)
    F32(float32)
    F64(float64)
    Char(char)
    String(String)
    Str(&de string)
    ByteBuf(Vec<uint8>)
    Bytes(&de [uint8])
    None
    Some(Box<Content<de>>)
    Unit
    Newtype(Box<Content<de>>)
    Seq(Vec<Content<de>>)
    Map(Vec<(Content<de>, Content<de>)>)
}

implement<de> Content<de> {
    public func unexpected(&self) -> Unexpected {
        match self {
            Content.Bool(b) => Unexpected.Bool(*b)
            Content.U8(n) => Unexpected.Unsigned(*n as uint64)
            Content.U16(n) => Unexpected.Unsigned(*n as uint64)
            Content.U32(n) => Unexpected.Unsigned(*n as uint64)
            Content.U64(n) => Unexpected.Unsigned(*n)
            Content.I8(n) => Unexpected.Signed(*n as int64)
            Content.I16(n) => Unexpected.Signed(*n as int64)
            Content.I32(n) => Unexpected.Signed(*n as int64)
            Content.I64(n) => Unexpected.Signed(*n)
            Content.F32(f) => Unexpected.Float(*f as float64)
            Content.F64(f) => Unexpected.Float(*f)
            Content.Char(c) => Unexpected.Char(*c)
            Content.String(s) => Unexpected.Str(s.asStr())
            Content.Str(s) => Unexpected.Str(*s)
            Content.ByteBuf(b) => Unexpected.Bytes(b.asSlice())
            Content.Bytes(b) => Unexpected.Bytes(*b)
            Content.None | Content.Some(_) => Unexpected.Option
            Content.Unit => Unexpected.Unit
            Content.Newtype(_) => Unexpected.NewtypeStruct
            Content.Seq(_) => Unexpected.Seq
            Content.Map(_) => Unexpected.Map
        }
    }

    public func asStr(&self) -> Option<&string> {
        match self {
            Content.Str(s) => Some(*s)
            Content.String(s) => Some(s.asStr())
            _ => None
        }
    }
}

public struct ContentVisitor<de> {
    marker: PhantomData<&de ()>
}

implement<de> ContentVisitor<de> {
    public func new() -> ContentVisitor<de> { ContentVisitor { marker: PhantomData } }
}

implement<de> Visitor<de> for ContentVisitor<de> {
    type Value = Content<de>

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.writeStr("any value")
    }

    func visitBool<E: DeError>(self, v: bool) -> Result<Content<de>, E> { Ok(Content.Bool(v)) }
    func visitI8<E: DeError>(self, v: int8) -> Result<Content<de>, E> { Ok(Content.I8(v)) }
    func visitI16<E: DeError>(self, v: int16) -> Result<Content<de>, E> { Ok(Content.I16(v)) }
    func visitI32<E: DeError>(self, v: int32) -> Result<Content<de>, E> { Ok(Content.I32(v)) }
    func visitI64<E: DeError>(self, v: int64) -> Result<Content<de>, E> { Ok(Content.I64(v)) }
    func visitU8<E: DeError>(self, v: uint8) -> Result<Content<de>, E> { Ok(Content.U8(v)) }
    func visitU16<E: DeError>(self, v: uint16) -> Result<Content<de>, E> { Ok(Content.U16(v)) }
    func visitU32<E: DeError>(self, v: uint32) -> Result<Content<de>, E> { Ok(Content.U32(v)) }
    func visitU64<E: DeError>(self, v: uint64) -> Result<Content<de>, E> { Ok(Content.U64(v)) }
    func visitF32<E: DeError>(self, v: float32) -> Result<Content<de>, E> { Ok(Content.F32(v)) }
    func visitF64<E: DeError>(self, v: float64) -> Result<Content<de>, E> { Ok(Content.F64(v)) }
    func visitChar<E: DeError>(self, v: char) -> Result<Content<de>, E> { Ok(Content.Char(v)) }
    func visitStr<E: DeError>(self, v: &string) -> Result<Content<de>, E> { Ok(Content.String(v.toString())) }
    func visitBorrowedStr<E: DeError>(self, v: &de string) -> Result<Content<de>, E> { Ok(Content.Str(v)) }
    func visitString<E: DeError>(self, v: String) -> Result<Content<de>, E> { Ok(Content.String(v)) }
    func visitBytes<E: DeError>(self, v: &[uint8]) -> Result<Content<de>, E> { Ok(Content.ByteBuf(v.toVec())) }
    func visitBorrowedBytes<E: DeError>(self, v: &de [uint8]) -> Result<Content<de>, E> { Ok(Content.Bytes(v)) }
    func visitByteBuf<E: DeError>(self, v: Vec<uint8>) -> Result<Content<de>, E> { Ok(Content.ByteBuf(v)) }
    func visitUnit<E: DeError>(self) -> Result<Content<de>, E> { Ok(Content.Unit) }
    func visitNone<E: DeError>(self) -> Result<Content<de>, E> { Ok(Content.None) }

    func visitSome<D: Deserializer<de>>(self, deserializer: D) -> Result<Content<de>, D.Error> {
        Ok(Content.Some(Box.new(Content.deserialize(deserializer)?)))
    }

    func visitNewtypeStruct<D: Deserializer<de>>(self, deserializer: D) -> Result<Content<de>, D.Error> {
        Ok(Content.Newtype(Box.new(Content.deserialize(deserializer)?)))
    }

    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<Content<de>, A.Error> {
        var out: Vec<Content<de>> = Vec.new()
        while let Some(el) = seq.nextElement()? {
            out.push(el)
        }
        Ok(Content.Seq(out))
    }

    func visitMap<A: MapAccess<de>>(self, var map: A) -> Result<Content<de>, A.Error> {
        var out: Vec<(Content<de>, Content<de>)> = Vec.new()
        while let Some((k, v)) = map.nextEntry()? {
            out.push((k, v))
        }
        Ok(Content.Map(out))
    }

    func visitEnum<A: EnumAccess<de>>(self, data: A) -> Result<Content<de>, A.Error> {
        let (variant, access): (Content<de>, _) = data.variant()?
        let value: Content<de> = access.newtypeVariant()?
        var out: Vec<(Content<de>, Content<de>)> = Vec.new()
        out.push((variant, value))
        Ok(Content.Map(out))
    }
}

implement<de> Deserialize<de> for Content<de> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Content<de>, D.Error> {
        deserializer.deserializeAny(ContentVisitor.new())
    }
}

// ---------------------------------------------------------------------------
// ContentDeserializer: replays a buffered `Content<de>`.
// ---------------------------------------------------------------------------

public struct ContentDeserializer<de, E> {
    content: Content<de>
    err: PhantomData<E>
}

implement<de, E: DeError> ContentDeserializer<de, E> {
    public func new(content: Content<de>) -> ContentDeserializer<de, E> {
        ContentDeserializer { content, err: PhantomData }
    }

    func invalidType(self, exp: &dyn Expected) -> E {
        E.invalidType(self.content.unexpected(), exp)
    }

    func deserializeNumber<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        if let Content.Map(entries) = &self.content
            && entries.len() == 1
            && entries[0].0.asStr() == Some("$serde_json::private::Number")
            && let Some(s) = entries[0].1.asStr()
        {
            if let Ok(u) = s.parse<uint64>() {
                return visitor.visitU64(u)
            }
            if let Ok(i) = s.parse<int64>() {
                return visitor.visitI64(i)
            }
            if let Ok(f) = s.parse<float64>() {
                return visitor.visitF64(f)
            }
        }
        self.deserializeAny(visitor)
    }
}

struct ContentSeqAccess<de, E> {
    items: Vec<Content<de>>
    pos: uint
    err: PhantomData<E>
}

implement<de, E: DeError> SeqAccess<de> for ContentSeqAccess<de, E> {
    type Error = E

    func nextElementSeed<T: DeserializeSeed<de>>(&mut self, seed: T) -> Result<Option<T.Value>, E> {
        if self.pos >= self.items.len() {
            return Ok(None)
        }
        let item = self.items[self.pos].clone()
        self.pos += 1
        let d: ContentDeserializer<de, E> = ContentDeserializer.new(item)
        Ok(Some(seed.deserialize(d)?))
    }

    func sizeHint(&self) -> Option<uint> {
        Some(self.items.len() - self.pos)
    }
}

struct ContentMapAccess<de, E> {
    entries: Vec<(Content<de>, Content<de>)>
    pos: uint
    pending: Option<Content<de>>
    err: PhantomData<E>
}

implement<de, E: DeError> MapAccess<de> for ContentMapAccess<de, E> {
    type Error = E

    func nextKeySeed<K: DeserializeSeed<de>>(&mut self, seed: K) -> Result<Option<K.Value>, E> {
        if self.pos >= self.entries.len() {
            return Ok(None)
        }
        let (k, v) = self.entries[self.pos].clone()
        self.pos += 1
        self.pending = Some(v)
        let d: ContentDeserializer<de, E> = ContentDeserializer.new(k)
        Ok(Some(seed.deserialize(d)?))
    }

    func nextValueSeed<V: DeserializeSeed<de>>(&mut self, seed: V) -> Result<V.Value, E> {
        match self.pending.take() {
            Some(v) => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(v)
                seed.deserialize(d)
            }
            None => panic("nextValue called before nextKey")
        }
    }

    func sizeHint(&self) -> Option<uint> {
        Some(self.entries.len() - self.pos)
    }
}

struct ContentEnumAccess<de, E> {
    variant: Content<de>
    value: Option<Content<de>>
    err: PhantomData<E>
}

implement<de, E: DeError> EnumAccess<de> for ContentEnumAccess<de, E> {
    type Error = E
    type Variant = ContentVariantAccess<de, E>

    func variantSeed<V: DeserializeSeed<de>>(self, seed: V) -> Result<(V.Value, ContentVariantAccess<de, E>), E> {
        let d: ContentDeserializer<de, E> = ContentDeserializer.new(self.variant)
        let v = seed.deserialize(d)?
        Ok((v, ContentVariantAccess { value: self.value, err: PhantomData }))
    }
}

struct ContentVariantAccess<de, E> {
    value: Option<Content<de>>
    err: PhantomData<E>
}

implement<de, E: DeError> VariantAccess<de> for ContentVariantAccess<de, E> {
    type Error = E

    func unitVariant(self) -> Result<(), E> {
        match self.value {
            Some(c) => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(c)
                Deserialize.deserialize(d)
            }
            None => Ok(())
        }
    }

    func newtypeVariantSeed<T: DeserializeSeed<de>>(self, seed: T) -> Result<T.Value, E> {
        match self.value {
            Some(c) => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(c)
                seed.deserialize(d)
            }
            None => Err(E.invalidType(Unexpected.UnitVariant, &"newtype variant"))
        }
    }

    func tupleVariant<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> {
        match self.value {
            Some(Content.Seq(v)) => {
                let access: ContentSeqAccess<de, E> = ContentSeqAccess { items: v, pos: 0, err: PhantomData }
                let _ = len
                visitor.visitSeq(access)
            }
            Some(other) => Err(E.invalidType(other.unexpected(), &"tuple variant"))
            None => Err(E.invalidType(Unexpected.UnitVariant, &"tuple variant"))
        }
    }

    func structVariant<V: Visitor<de>>(self, fields: &static [&static string], visitor: V) -> Result<V.Value, E> {
        match self.value {
            Some(c) => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(c)
                d.deserializeStruct("", fields, visitor)
            }
            None => Err(E.invalidType(Unexpected.UnitVariant, &"struct variant"))
        }
    }
}

implement<de, E: DeError> Deserializer<de> for ContentDeserializer<de, E> {
    type Error = E

    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        match self.content {
            Content.Bool(v) => visitor.visitBool(v)
            Content.U8(v) => visitor.visitU8(v)
            Content.U16(v) => visitor.visitU16(v)
            Content.U32(v) => visitor.visitU32(v)
            Content.U64(v) => visitor.visitU64(v)
            Content.I8(v) => visitor.visitI8(v)
            Content.I16(v) => visitor.visitI16(v)
            Content.I32(v) => visitor.visitI32(v)
            Content.I64(v) => visitor.visitI64(v)
            Content.F32(v) => visitor.visitF32(v)
            Content.F64(v) => visitor.visitF64(v)
            Content.Char(v) => visitor.visitChar(v)
            Content.String(v) => visitor.visitString(v)
            Content.Str(v) => visitor.visitBorrowedStr(v)
            Content.ByteBuf(v) => visitor.visitByteBuf(v)
            Content.Bytes(v) => visitor.visitBorrowedBytes(v)
            Content.Unit => visitor.visitUnit()
            Content.None => visitor.visitNone()
            Content.Some(v) => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(Box.intoInner(v))
                visitor.visitSome(d)
            }
            Content.Newtype(v) => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(Box.intoInner(v))
                visitor.visitNewtypeStruct(d)
            }
            Content.Seq(v) => {
                let access: ContentSeqAccess<de, E> = ContentSeqAccess { items: v, pos: 0, err: PhantomData }
                visitor.visitSeq(access)
            }
            Content.Map(v) => {
                let access: ContentMapAccess<de, E> = ContentMapAccess { entries: v, pos: 0, pending: None, err: PhantomData }
                visitor.visitMap(access)
            }
        }
    }

    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        match self.content {
            Content.None | Content.Unit => visitor.visitNone()
            Content.Some(v) => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(Box.intoInner(v))
                visitor.visitSome(d)
            }
            other => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(other)
                visitor.visitSome(d)
            }
        }
    }

    func deserializeNewtypeStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> {
        let _ = name
        match self.content {
            Content.Newtype(v) => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(Box.intoInner(v))
                visitor.visitNewtypeStruct(d)
            }
            other => {
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(other)
                visitor.visitNewtypeStruct(d)
            }
        }
    }

    func deserializeEnum<V: Visitor<de>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, E> {
        let _ = (name, variants)
        match self.content {
            Content.Map(entries) => {
                if entries.len() != 1 {
                    return Err(E.invalidValue(Unexpected.Map, &"map with a single key"))
                }
                let (k, v) = entries[0].clone()
                let access: ContentEnumAccess<de, E> = ContentEnumAccess { variant: k, value: Some(v), err: PhantomData }
                visitor.visitEnum(access)
            }
            Content.Str(s) => {
                let access: ContentEnumAccess<de, E> = ContentEnumAccess { variant: Content.Str(s), value: None, err: PhantomData }
                visitor.visitEnum(access)
            }
            Content.String(s) => {
                let access: ContentEnumAccess<de, E> = ContentEnumAccess { variant: Content.String(s), value: None, err: PhantomData }
                visitor.visitEnum(access)
            }
            other => Err(E.invalidType(other.unexpected(), &"string or map"))
        }
    }

    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeNumber(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<de>>(self, name: &static string, visitor: V) -> Result<V.Value, E> { let _ = name; self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, len: uint, visitor: V) -> Result<V.Value, E> { let _ = len; self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, E> { let _ = (name, len); self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<de>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> { let _ = (name, fields); self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitUnit() }
}

// ---------------------------------------------------------------------------
// TaggedContentVisitor: extracts the tag field from a map, keeping the rest.
// ---------------------------------------------------------------------------

public struct TaggedContent<de, T> {
    public tag: T
    public content: Content<de>
}

public struct TaggedContentVisitor<de, T> {
    tagName: &static string
    expectingMsg: &static string
    marker: PhantomData<(&de (), T)>
}

implement<de, T> TaggedContentVisitor<de, T> {
    public func new(tagName: &static string, expectingMsg: &static string) -> TaggedContentVisitor<de, T> {
        TaggedContentVisitor { tagName, expectingMsg, marker: PhantomData }
    }
}

implement<de, T: Deserialize<de>> Visitor<de> for TaggedContentVisitor<de, T> {
    type Value = TaggedContent<de, T>

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result {
        f.writeStr(self.expectingMsg)
    }

    func visitMap<A: MapAccess<de>>(self, var map: A) -> Result<TaggedContent<de, T>, A.Error> {
        var tag: Option<T> = None
        var entries: Vec<(Content<de>, Content<de>)> = Vec.new()
        while let Some(k) = map.nextKey()? {
            let k: Content<de> = k
            let isTag = match k.asStr() {
                Some(s) => s == self.tagName
                None => false
            }
            if isTag {
                if tag.isSome() {
                    return Err(DeError.duplicateField(self.tagName))
                }
                tag = Some(map.nextValue()?)
            } else {
                let v: Content<de> = map.nextValue()?
                entries.push((k, v))
            }
        }
        match tag {
            Some(t) => Ok(TaggedContent { tag: t, content: Content.Map(entries) })
            None => Err(DeError.missingField(self.tagName))
        }
    }
}

// ---------------------------------------------------------------------------
// FlatMapSerializer: writes a flattened struct/map into a parent SerializeMap.
// ---------------------------------------------------------------------------

public struct FlatMapSerializer<a, M> {
    public map: &a mut M
}

public struct FlatMapSerializeStruct<a, M> {
    map: &a mut M
}

implement<a, M: SerializeMap> SerializeStruct for FlatMapSerializeStruct<a, M> {
    type Ok = ()
    type Error = M.Error

    func serializeField<T: ?Sized + Serialize>(&mut self, key: &static string, value: &T) -> Result<(), M.Error> {
        self.map.serializeEntry(key, value)
    }

    func end(self) -> Result<(), M.Error> { Ok(()) }
}

public struct FlatMapSerializeMap<a, M> {
    map: &a mut M
}

implement<a, M: SerializeMap> SerializeMap for FlatMapSerializeMap<a, M> {
    type Ok = ()
    type Error = M.Error

    func serializeKey<T: ?Sized + Serialize>(&mut self, key: &T) -> Result<(), M.Error> {
        self.map.serializeKey(key)
    }

    func serializeValue<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), M.Error> {
        self.map.serializeValue(value)
    }

    func serializeEntry<K: ?Sized + Serialize, V: ?Sized + Serialize>(&mut self, key: &K, value: &V) -> Result<(), M.Error> {
        self.map.serializeEntry(key, value)
    }

    func end(self) -> Result<(), M.Error> { Ok(()) }
}

implement<a, M: SerializeMap> FlatMapSerializer<a, M> {
    func badType(what: &static string) -> M.Error {
        SerError.custom(format("can only flatten structs and maps (got {what})"))
    }
}

implement<a, M: SerializeMap> Serializer for FlatMapSerializer<a, M> {
    type Ok = ()
    type Error = M.Error
    type SerializeSeq = Impossible<(), M.Error>
    type SerializeTuple = Impossible<(), M.Error>
    type SerializeTupleStruct = Impossible<(), M.Error>
    type SerializeTupleVariant = Impossible<(), M.Error>
    type SerializeMap = FlatMapSerializeMap<a, M>
    type SerializeStruct = FlatMapSerializeStruct<a, M>
    type SerializeStructVariant = Impossible<(), M.Error>

    func serializeBool(self, _: bool) -> Result<(), M.Error> { Err(Self.badType("a boolean")) }
    func serializeI8(self, _: int8) -> Result<(), M.Error> { Err(Self.badType("an integer")) }
    func serializeI16(self, _: int16) -> Result<(), M.Error> { Err(Self.badType("an integer")) }
    func serializeI32(self, _: int32) -> Result<(), M.Error> { Err(Self.badType("an integer")) }
    func serializeI64(self, _: int64) -> Result<(), M.Error> { Err(Self.badType("an integer")) }
    func serializeU8(self, _: uint8) -> Result<(), M.Error> { Err(Self.badType("an integer")) }
    func serializeU16(self, _: uint16) -> Result<(), M.Error> { Err(Self.badType("an integer")) }
    func serializeU32(self, _: uint32) -> Result<(), M.Error> { Err(Self.badType("an integer")) }
    func serializeU64(self, _: uint64) -> Result<(), M.Error> { Err(Self.badType("an integer")) }
    func serializeF32(self, _: float32) -> Result<(), M.Error> { Err(Self.badType("a float")) }
    func serializeF64(self, _: float64) -> Result<(), M.Error> { Err(Self.badType("a float")) }
    func serializeChar(self, _: char) -> Result<(), M.Error> { Err(Self.badType("a character")) }
    func serializeStr(self, _: &string) -> Result<(), M.Error> { Err(Self.badType("a string")) }
    func serializeBytes(self, _: &[uint8]) -> Result<(), M.Error> { Err(Self.badType("bytes")) }
    func serializeNone(self) -> Result<(), M.Error> { Ok(()) }
    func serializeSome<T: ?Sized + Serialize>(self, value: &T) -> Result<(), M.Error> { value.serialize(self) }
    func serializeUnit(self) -> Result<(), M.Error> { Ok(()) }
    func serializeUnitStruct(self, _: &static string) -> Result<(), M.Error> { Ok(()) }
    func serializeUnitVariant(self, _: &static string, _: uint32, _: &static string) -> Result<(), M.Error> {
        Err(Self.badType("a unit variant"))
    }
    func serializeNewtypeStruct<T: ?Sized + Serialize>(self, _: &static string, value: &T) -> Result<(), M.Error> {
        value.serialize(self)
    }
    func serializeNewtypeVariant<T: ?Sized + Serialize>(self, _: &static string, _: uint32, variant: &static string, value: &T) -> Result<(), M.Error> {
        self.map.serializeEntry(variant, value)
    }
    func serializeSeq(self, _: Option<uint>) -> Result<Impossible<(), M.Error>, M.Error> { Err(Self.badType("a sequence")) }
    func serializeTuple(self, _: uint) -> Result<Impossible<(), M.Error>, M.Error> { Err(Self.badType("a tuple")) }
    func serializeTupleStruct(self, _: &static string, _: uint) -> Result<Impossible<(), M.Error>, M.Error> { Err(Self.badType("a tuple struct")) }
    func serializeTupleVariant(self, _: &static string, _: uint32, _: &static string, _: uint) -> Result<Impossible<(), M.Error>, M.Error> { Err(Self.badType("a tuple variant")) }
    func serializeMap(self, _: Option<uint>) -> Result<FlatMapSerializeMap<a, M>, M.Error> {
        Ok(FlatMapSerializeMap { map: self.map })
    }
    func serializeStruct(self, _: &static string, _: uint) -> Result<FlatMapSerializeStruct<a, M>, M.Error> {
        Ok(FlatMapSerializeStruct { map: self.map })
    }
    func serializeStructVariant(self, _: &static string, _: uint32, _: &static string, _: uint) -> Result<Impossible<(), M.Error>, M.Error> {
        Err(Self.badType("a struct variant"))
    }
}

// ---------------------------------------------------------------------------
// FlatMapDeserializer: feeds buffered map entries to a `@serial(flatten)` field.
// ---------------------------------------------------------------------------

public struct FlatMapDeserializer<de, a, E> {
    entries: &a mut Vec<Option<(Content<de>, Content<de>)>>
    err: PhantomData<E>
}

implement<de, a, E: DeError> FlatMapDeserializer<de, a, E> {
    public func new(entries: &a mut Vec<Option<(Content<de>, Content<de>)>>) -> FlatMapDeserializer<de, a, E> {
        FlatMapDeserializer { entries, err: PhantomData }
    }
}

struct FlatMapAccess<de, a, E> {
    entries: &a mut Vec<Option<(Content<de>, Content<de>)>>
    pos: uint
    pending: Option<uint>
    err: PhantomData<E>
}

implement<de, a, E: DeError> MapAccess<de> for FlatMapAccess<de, a, E> {
    type Error = E

    func nextKeySeed<K: DeserializeSeed<de>>(&mut self, seed: K) -> Result<Option<K.Value>, E> {
        while self.pos < self.entries.len() {
            let idx = self.pos
            self.pos += 1
            if let Some((k, _)) = &self.entries[idx] {
                self.pending = Some(idx)
                let d: ContentDeserializer<de, E> = ContentDeserializer.new(k.clone())
                return Ok(Some(seed.deserialize(d)?))
            }
        }
        Ok(None)
    }

    func nextValueSeed<V: DeserializeSeed<de>>(&mut self, seed: V) -> Result<V.Value, E> {
        let idx = self.pending.take().unwrap()
        let (_, v) = self.entries[idx].take().unwrap()
        let d: ContentDeserializer<de, E> = ContentDeserializer.new(v)
        seed.deserialize(d)
    }
}

implement<de, a, E: DeError> Deserializer<de> for FlatMapDeserializer<de, a, E> {
    type Error = E

    func deserializeAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        let access: FlatMapAccess<de, a, E> = FlatMapAccess { entries: self.entries, pos: 0, pending: None, err: PhantomData }
        visitor.visitMap(access)
    }

    func deserializeOption<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> {
        var any = false
        for e in self.entries.iter() {
            if e.isSome() {
                any = true
                break
            }
        }
        if any {
            visitor.visitSome(self)
        } else {
            visitor.visitNone()
        }
    }

    func deserializeStruct<V: Visitor<de>>(self, _: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, E> {
        // Only expose entries matching `fields`, leaving the rest for sibling flattened fields.
        var matching: Vec<(Content<de>, Content<de>)> = Vec.new()
        for slot in self.entries.iterMut() {
            let matches = match slot {
                Some((k, _)) => match k.asStr() {
                    Some(s) => fields.iter().any(func(f) { *f == s })
                    None => false
                }
                None => false
            }
            if matches {
                if let Some(pair) = slot.take() {
                    matching.push(pair)
                }
            }
        }
        let access: ContentMapAccess<de, E> = ContentMapAccess { entries: matching, pos: 0, pending: None, err: PhantomData }
        visitor.visitMap(access)
    }

    func deserializeNewtypeStruct<V: Visitor<de>>(self, _: &static string, visitor: V) -> Result<V.Value, E> {
        visitor.visitNewtypeStruct(self)
    }

    func deserializeMap<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBool<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitUnit() }
    func deserializeUnitStruct<V: Visitor<de>>(self, _: &static string, visitor: V) -> Result<V.Value, E> { visitor.visitUnit() }
    func deserializeSeq<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<de>>(self, _: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<de>>(self, _: &static string, _: uint, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<de>>(self, _: &static string, _: &static [&static string], visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<de>>(self, visitor: V) -> Result<V.Value, E> { visitor.visitUnit() }
}

// ---------------------------------------------------------------------------
// Helpers for adjacently tagged enums (`tag = "t", content = "c"`).
// ---------------------------------------------------------------------------

public enum TagOrContentField {
    Tag
    Content
    Ignore
}

public struct TagOrContentFieldVisitor {
    tag: &static string
    content: &static string
    denyUnknown: bool
}

implement TagOrContentFieldVisitor {
    public func new(tag: &static string, content: &static string, denyUnknown: bool) -> TagOrContentFieldVisitor {
        TagOrContentFieldVisitor { tag, content, denyUnknown }
    }
}

implement<de> Visitor<de> for TagOrContentFieldVisitor {
    type Value = TagOrContentField

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result {
        write(f, "`{}` or `{}`", self.tag, self.content)
    }

    func visitStr<E: DeError>(self, v: &string) -> Result<TagOrContentField, E> {
        if v == self.tag {
            return Ok(TagOrContentField.Tag)
        }
        if v == self.content {
            return Ok(TagOrContentField.Content)
        }
        if self.denyUnknown {
            return Err(E.custom(format("unknown field `{v}`, expected `{}` or `{}`", self.tag, self.content)))
        }
        Ok(TagOrContentField.Ignore)
    }
}

implement<de> DeserializeSeed<de> for TagOrContentFieldVisitor {
    type Value = TagOrContentField

    func deserialize<D: Deserializer<de>>(self, deserializer: D) -> Result<TagOrContentField, D.Error> {
        deserializer.deserializeIdentifier(self)
    }
}
