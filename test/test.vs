/// Checks `Serialize` and `Deserialize` implementations without a format.
///
/// A value is compared with the list of tokens it should turn into, which is
/// the data model itself:
///
/// ```vertex
/// assertTokens(&Point { x: 1, y: 2 }, &[
///     Token.Struct { name: "Point", len: 2 },
///     Token.Str("x"),
///     Token.I32(1),
///     Token.Str("y"),
///     Token.I32(2),
///     Token.StructEnd
/// ])
/// ```
///
/// The assertions panic with the first difference.
package test

import "fmt"
import { Error as StdError } from "error"
import { Deserialize, Deserializer, Serialize, Serializer } from "serial"
import { DeserializeSeed, EnumAccess, Error as DeError, MapAccess, SeqAccess, VariantAccess, Visitor } from "serial/de"
import {
    Error as SerError, SerializeMap, SerializeSeq, SerializeStruct, SerializeStructVariant, SerializeTuple,
    SerializeTupleStruct, SerializeTupleVariant
} from "serial/ser"

/// One step of serializing or deserializing a value.
@derive(Clone, Copy, PartialEq, Debug)
public enum Token {
    Bool(bool)
    I8(int8)
    I16(int16)
    I32(int32)
    I64(int64)
    I128(int128)
    U8(uint8)
    U16(uint16)
    U32(uint32)
    U64(uint64)
    U128(uint128)
    F32(float32)
    F64(float64)
    Char(char)
    /// A string. Reading calls `visitStr`.
    Str(&static string)
    /// A string in the input. Reading calls `visitBorrowedStr`.
    BorrowedStr(&static string)
    /// An owned string. Reading calls `visitString`.
    String(&static string)
    Bytes(&static [uint8])
    BorrowedBytes(&static [uint8])
    ByteBuf(&static [uint8])
    None
    /// `Some`, followed by the value.
    Some
    Unit
    UnitStruct { name: &static string }
    /// `Name.variant`, with no data.
    UnitVariant { name: &static string; variant: &static string }
    /// `struct Name(value)`, followed by the value.
    NewtypeStruct { name: &static string }
    /// `Name.variant(value)`, followed by the value.
    NewtypeVariant { name: &static string; variant: &static string }
    Seq { len: Option<uint> }
    SeqEnd
    Tuple { len: uint }
    TupleEnd
    TupleStruct { name: &static string; len: uint }
    TupleStructEnd
    TupleVariant { name: &static string; variant: &static string; len: uint }
    TupleVariantEnd
    Map { len: Option<uint> }
    MapEnd
    Struct { name: &static string; len: uint }
    StructEnd
    StructVariant { name: &static string; variant: &static string; len: uint }
    StructVariantEnd
    /// An enum whose variant comes next, as its own value: only for reading.
    Enum { name: &static string }
}

implement fmt.Display for Token {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { fmt.Debug.fmt(self, f) }
}

/// What went wrong while going through the tokens.
@derive(Clone, PartialEq, Eq, Debug)
public struct Error {
    message: string
}

implement SerError for Error {
    func custom<T: fmt.Display>(msg: T) -> Error { Error { message: format("{msg}") } }
}

implement DeError for Error {
    func custom<T: fmt.Display>(msg: T) -> Error { Error { message: format("{msg}") } }
}

implement fmt.Display for Error {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr(&self.message) }
}

implement StdError for Error {}

// ---------------------------------------------------------------------------
// Assertions
// ---------------------------------------------------------------------------

/// Checks that `value` writes as `tokens` and reads back from them.
@trackCaller
public func assertTokens<T: Serialize + for<de> Deserialize<de> + PartialEq + fmt.Debug>(value: &T, tokens: &static [Token]) {
    assertSerTokens(value, tokens)
    assertDeTokens(value, tokens)
}

/// Checks that `value` writes as `tokens`.
@trackCaller
public func assertSerTokens<T: ?Sized + Serialize>(value: &T, tokens: &static [Token]) {
    checkSer(value, tokens, true)
}

/// `assertSerTokens` for a format people don't read, where types with a
/// compact form use it.
@trackCaller
public func assertCompactSerTokens<T: ?Sized + Serialize>(value: &T, tokens: &static [Token]) {
    checkSer(value, tokens, false)
}

@trackCaller
func checkSer<T: ?Sized + Serialize>(value: &T, tokens: &static [Token], readable: bool) {
    var ser = TokenSerializer { tokens: tokens, readable: readable }
    if let Err(e) = value.serialize(&mut ser) {
        panic("value failed to serialize: {e}")
    }
    if !ser.tokens.isEmpty() {
        panic("{} remaining tokens, starting with {}", ser.tokens.len(), ser.tokens[0])
    }
}

/// Checks that writing `value` gives `tokens` and then fails with `error`.
@trackCaller
public func assertSerTokensError<T: ?Sized + Serialize>(value: &T, tokens: &static [Token], error: &string) {
    var ser = TokenSerializer { tokens: tokens, readable: true }
    match value.serialize(&mut ser) {
        Ok(()) => panic("value serialized successfully")
        Err(e) => assertEq(e.message.asStr(), error)
    }
    if !ser.tokens.isEmpty() {
        panic("{} remaining tokens, starting with {}", ser.tokens.len(), ser.tokens[0])
    }
}

/// Checks that `tokens` read as `value`.
@trackCaller
public func assertDeTokens<T: Deserialize<static> + PartialEq + fmt.Debug>(value: &T, tokens: &static [Token]) {
    checkDe(value, tokens, true)
}

/// `assertDeTokens` for a format people don't read.
@trackCaller
public func assertCompactDeTokens<T: Deserialize<static> + PartialEq + fmt.Debug>(value: &T, tokens: &static [Token]) {
    checkDe(value, tokens, false)
}

@trackCaller
func checkDe<T: Deserialize<static> + PartialEq + fmt.Debug>(value: &T, tokens: &static [Token], readable: bool) {
    var de = TokenDeserializer { tokens: tokens, readable: readable }
    let result: Result<T, Error> = T.deserialize(&mut de)
    match result {
        Ok(v) => assertEq(&v, value)
        Err(e) => panic("tokens failed to deserialize: {e}")
    }
    if !de.tokens.isEmpty() {
        panic("{} remaining tokens, starting with {}", de.tokens.len(), de.tokens[0])
    }
}

/// Checks that reading a `T` from `tokens` fails with `error`.
@trackCaller
public func assertDeTokensError<T: Deserialize<static>>(tokens: &static [Token], error: &string) {
    var de = TokenDeserializer { tokens: tokens, readable: true }
    let result: Result<T, Error> = T.deserialize(&mut de)
    match result {
        Ok(_) => panic("tokens deserialized successfully")
        Err(e) => assertEq(e.message.asStr(), error)
    }
    // An error can come after looking at a token that was never taken.
    if de.tokens.len() > 1 {
        panic("{} remaining tokens, starting with {}", de.tokens.len(), de.tokens[0])
    }
}

// ---------------------------------------------------------------------------
// Serializer
// ---------------------------------------------------------------------------

/// Compares each step with the next token.
public struct TokenSerializer {
    tokens: &static [Token]
    readable: bool
}

implement TokenSerializer {
    func expect(&mut self, got: Token) -> Result<(), Error> {
        match self.tokens.splitFirst() {
            None => Err(SerError.custom(format("expected end of tokens, but serialized as {got}")))
            Some((want, rest)) if *want == got => {
                self.tokens = rest
                Ok(())
            }
            Some((want, _)) => Err(SerError.custom(format("expected Token.{want} but serialized as {got}")))
        }
    }

    /// Strings and bytes have three tokens each, which write the same.
    func expectText(&mut self, v: &string) -> Result<(), Error> {
        match self.tokens.splitFirst() {
            Some((Token.Str(s) | Token.BorrowedStr(s) | Token.String(s), rest)) if *s == v => {
                self.tokens = rest
                Ok(())
            }
            Some((want, _)) => Err(SerError.custom(format("expected Token.{want} but serialized as Str({v:?})")))
            None => Err(SerError.custom(format("expected end of tokens, but serialized as Str({v:?})")))
        }
    }

    func expectBytes(&mut self, v: &[uint8]) -> Result<(), Error> {
        match self.tokens.splitFirst() {
            Some((Token.Bytes(b) | Token.BorrowedBytes(b) | Token.ByteBuf(b), rest)) if *b == v => {
                self.tokens = rest
                Ok(())
            }
            Some((want, _)) => Err(SerError.custom(format("expected Token.{want} but serialized as Bytes({v:?})")))
            None => Err(SerError.custom(format("expected end of tokens, but serialized as Bytes({v:?})")))
        }
    }

    /// Whether an enum is written as `Enum` and then its variant's name.
    func expectEnum(&mut self, name: &static string) -> Result<bool, Error> {
        if let Some(Token.Enum { name: _ }) = self.tokens.first() {
            self.expect(Token.Enum { name: name })?
            return Ok(true)
        }
        Ok(false)
    }
}

implement<a> Serializer for &a mut TokenSerializer {
    type Ok = ()
    type Error = Error
    type SerializeSeq = Compound<a>
    type SerializeTuple = Compound<a>
    type SerializeTupleStruct = Compound<a>
    type SerializeTupleVariant = Compound<a>
    type SerializeMap = Compound<a>
    type SerializeStruct = Compound<a>
    type SerializeStructVariant = Compound<a>

    func serializeBool(self, v: bool) -> Result<(), Error> { self.expect(Token.Bool(v)) }
    func serializeI8(self, v: int8) -> Result<(), Error> { self.expect(Token.I8(v)) }
    func serializeI16(self, v: int16) -> Result<(), Error> { self.expect(Token.I16(v)) }
    func serializeI32(self, v: int32) -> Result<(), Error> { self.expect(Token.I32(v)) }
    func serializeI64(self, v: int64) -> Result<(), Error> { self.expect(Token.I64(v)) }
    func serializeI128(self, v: int128) -> Result<(), Error> { self.expect(Token.I128(v)) }
    func serializeU8(self, v: uint8) -> Result<(), Error> { self.expect(Token.U8(v)) }
    func serializeU16(self, v: uint16) -> Result<(), Error> { self.expect(Token.U16(v)) }
    func serializeU32(self, v: uint32) -> Result<(), Error> { self.expect(Token.U32(v)) }
    func serializeU64(self, v: uint64) -> Result<(), Error> { self.expect(Token.U64(v)) }
    func serializeU128(self, v: uint128) -> Result<(), Error> { self.expect(Token.U128(v)) }
    func serializeF32(self, v: float32) -> Result<(), Error> { self.expect(Token.F32(v)) }
    func serializeF64(self, v: float64) -> Result<(), Error> { self.expect(Token.F64(v)) }
    func serializeChar(self, v: char) -> Result<(), Error> { self.expect(Token.Char(v)) }
    func serializeStr(self, v: &string) -> Result<(), Error> { self.expectText(v) }
    func serializeBytes(self, v: &[uint8]) -> Result<(), Error> { self.expectBytes(v) }
    func serializeNone(self) -> Result<(), Error> { self.expect(Token.None) }
    func serializeSome<T: ?Sized + Serialize>(self, value: &T) -> Result<(), Error> {
        self.expect(Token.Some)?
        value.serialize(self)
    }
    func serializeUnit(self) -> Result<(), Error> { self.expect(Token.Unit) }
    func serializeUnitStruct(self, name: &static string) -> Result<(), Error> { self.expect(Token.UnitStruct { name: name }) }
    func serializeUnitVariant(self, name: &static string, variantIndex: uint32, variant: &static string) -> Result<(), Error> {
        if self.expectEnum(name)? {
            self.expectText(variant)?
            self.expect(Token.Unit)
        } else {
            self.expect(Token.UnitVariant { name: name, variant: variant })
        }
    }
    func serializeNewtypeStruct<T: ?Sized + Serialize>(self, name: &static string, value: &T) -> Result<(), Error> {
        self.expect(Token.NewtypeStruct { name: name })?
        value.serialize(self)
    }
    func serializeNewtypeVariant<T: ?Sized + Serialize>(self, name: &static string, variantIndex: uint32, variant: &static string, value: &T) -> Result<(), Error> {
        if self.expectEnum(name)? {
            self.expectText(variant)?
        } else {
            self.expect(Token.NewtypeVariant { name: name, variant: variant })?
        }
        value.serialize(self)
    }
    func serializeSeq(self, len: Option<uint>) -> Result<Compound<a>, Error> {
        self.expect(Token.Seq { len: len })?
        Ok(Compound { ser: self, end: Token.SeqEnd })
    }
    func serializeTuple(self, len: uint) -> Result<Compound<a>, Error> {
        self.expect(Token.Tuple { len: len })?
        Ok(Compound { ser: self, end: Token.TupleEnd })
    }
    func serializeTupleStruct(self, name: &static string, len: uint) -> Result<Compound<a>, Error> {
        self.expect(Token.TupleStruct { name: name, len: len })?
        Ok(Compound { ser: self, end: Token.TupleStructEnd })
    }
    func serializeTupleVariant(self, name: &static string, variantIndex: uint32, variant: &static string, len: uint) -> Result<Compound<a>, Error> {
        if self.expectEnum(name)? {
            self.expectText(variant)?
            self.expect(Token.Seq { len: Some(len) })?
            Ok(Compound { ser: self, end: Token.SeqEnd })
        } else {
            self.expect(Token.TupleVariant { name: name, variant: variant, len: len })?
            Ok(Compound { ser: self, end: Token.TupleVariantEnd })
        }
    }
    func serializeMap(self, len: Option<uint>) -> Result<Compound<a>, Error> {
        self.expect(Token.Map { len: len })?
        Ok(Compound { ser: self, end: Token.MapEnd })
    }
    func serializeStruct(self, name: &static string, len: uint) -> Result<Compound<a>, Error> {
        self.expect(Token.Struct { name: name, len: len })?
        Ok(Compound { ser: self, end: Token.StructEnd })
    }
    func serializeStructVariant(self, name: &static string, variantIndex: uint32, variant: &static string, len: uint) -> Result<Compound<a>, Error> {
        if self.expectEnum(name)? {
            self.expectText(variant)?
            self.expect(Token.Map { len: Some(len) })?
            Ok(Compound { ser: self, end: Token.MapEnd })
        } else {
            self.expect(Token.StructVariant { name: name, variant: variant, len: len })?
            Ok(Compound { ser: self, end: Token.StructVariantEnd })
        }
    }
    func isHumanReadable(&self) -> bool { self.readable }
}

/// The parts of a compound value, and the token that ends it.
public struct Compound<a> {
    ser: &a mut TokenSerializer
    end: Token
}

implement<a> SerializeSeq for Compound<a> {
    type Ok = ()
    type Error = Error
    func serializeElement<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Error> { value.serialize(&mut *self.ser) }
    func end(self) -> Result<(), Error> { self.ser.expect(self.end) }
}

implement<a> SerializeTuple for Compound<a> {
    type Ok = ()
    type Error = Error
    func serializeElement<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Error> { value.serialize(&mut *self.ser) }
    func end(self) -> Result<(), Error> { self.ser.expect(self.end) }
}

implement<a> SerializeTupleStruct for Compound<a> {
    type Ok = ()
    type Error = Error
    func serializeField<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Error> { value.serialize(&mut *self.ser) }
    func end(self) -> Result<(), Error> { self.ser.expect(self.end) }
}

implement<a> SerializeTupleVariant for Compound<a> {
    type Ok = ()
    type Error = Error
    func serializeField<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Error> { value.serialize(&mut *self.ser) }
    func end(self) -> Result<(), Error> { self.ser.expect(self.end) }
}

implement<a> SerializeMap for Compound<a> {
    type Ok = ()
    type Error = Error
    func serializeKey<T: ?Sized + Serialize>(&mut self, key: &T) -> Result<(), Error> { key.serialize(&mut *self.ser) }
    func serializeValue<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Error> { value.serialize(&mut *self.ser) }
    func end(self) -> Result<(), Error> { self.ser.expect(self.end) }
}

implement<a> SerializeStruct for Compound<a> {
    type Ok = ()
    type Error = Error
    func serializeField<T: ?Sized + Serialize>(&mut self, key: &static string, value: &T) -> Result<(), Error> {
        self.ser.expectText(key)?
        value.serialize(&mut *self.ser)
    }
    func end(self) -> Result<(), Error> { self.ser.expect(self.end) }
}

implement<a> SerializeStructVariant for Compound<a> {
    type Ok = ()
    type Error = Error
    func serializeField<T: ?Sized + Serialize>(&mut self, key: &static string, value: &T) -> Result<(), Error> {
        self.ser.expectText(key)?
        value.serialize(&mut *self.ser)
    }
    func end(self) -> Result<(), Error> { self.ser.expect(self.end) }
}

// ---------------------------------------------------------------------------
// Deserializer
// ---------------------------------------------------------------------------

/// Gives a visitor each token in turn.
public struct TokenDeserializer {
    tokens: &static [Token]
    readable: bool
}

func unexpected(token: Token) -> Error { DeError.custom(format("deserialization did not expect this token: {token}")) }

func endOfTokens() -> Error { DeError.custom("ran out of tokens to deserialize") }

implement TokenDeserializer {
    func peek(&self) -> Result<Token, Error> {
        match self.tokens.first() {
            Some(t) => Ok(*t)
            None => Err(endOfTokens())
        }
    }
    func next(&mut self) -> Result<Token, Error> {
        let token = self.peek()?
        self.tokens = &self.tokens[1..]
        Ok(token)
    }
    func end(&mut self, want: Token) -> Result<(), Error> {
        let token = self.next()?
        if token == want {
            return Ok(())
        }
        Err(DeError.custom(format("expected Token.{want} but deserialization wants Token.{token}")))
    }
    func seq<V: Visitor<static>>(&mut self, len: Option<uint>, end: Token, visitor: V) -> Result<V.Value, Error> {
        let value = visitor.visitSeq(Parts { de: &mut *self, len: len, end: end })?
        self.end(end)?
        Ok(value)
    }
    func map<V: Visitor<static>>(&mut self, len: Option<uint>, end: Token, visitor: V) -> Result<V.Value, Error> {
        let value = visitor.visitMap(Parts { de: &mut *self, len: len, end: end })?
        self.end(end)?
        Ok(value)
    }
}

implement<a> Deserializer<static> for &a mut TokenDeserializer {
    type Error = Error

    func deserializeAny<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> {
        let token = self.peek()?
        match token {
            // The variant access reads these, name and all.
            Token.UnitVariant { name: _, variant: _ } | Token.NewtypeVariant { name: _, variant: _ } => return visitor.visitEnum(Variants { de: self })
            Token.TupleVariant { name: _, variant: _, len: _ } | Token.StructVariant { name: _, variant: _, len: _ } => return visitor.visitEnum(Variants { de: self })
            _ => {}
        }
        self.next()?
        match token {
            Token.Bool(v) => visitor.visitBool(v)
            Token.I8(v) => visitor.visitI8(v)
            Token.I16(v) => visitor.visitI16(v)
            Token.I32(v) => visitor.visitI32(v)
            Token.I64(v) => visitor.visitI64(v)
            Token.I128(v) => visitor.visitI128(v)
            Token.U8(v) => visitor.visitU8(v)
            Token.U16(v) => visitor.visitU16(v)
            Token.U32(v) => visitor.visitU32(v)
            Token.U64(v) => visitor.visitU64(v)
            Token.U128(v) => visitor.visitU128(v)
            Token.F32(v) => visitor.visitF32(v)
            Token.F64(v) => visitor.visitF64(v)
            Token.Char(v) => visitor.visitChar(v)
            Token.Str(v) => visitor.visitStr(v)
            Token.BorrowedStr(v) => visitor.visitBorrowedStr(v)
            Token.String(v) => visitor.visitString(v.toString())
            Token.Bytes(v) => visitor.visitBytes(v)
            Token.BorrowedBytes(v) => visitor.visitBorrowedBytes(v)
            Token.ByteBuf(v) => visitor.visitByteBuf(v.toVec())
            Token.None => visitor.visitNone()
            Token.Some => visitor.visitSome(self)
            Token.Unit | Token.UnitStruct { name: _ } => visitor.visitUnit()
            Token.NewtypeStruct { name: _ } => visitor.visitNewtypeStruct(self)
            Token.Seq { len } => self.seq(len, Token.SeqEnd, visitor)
            Token.Tuple { len } => self.seq(Some(len), Token.TupleEnd, visitor)
            Token.TupleStruct { name: _, len } => self.seq(Some(len), Token.TupleStructEnd, visitor)
            Token.Map { len } => self.map(len, Token.MapEnd, visitor)
            Token.Struct { name: _, len } => self.map(Some(len), Token.StructEnd, visitor)
            Token.Enum { name: _ } => {
                let variant = self.next()?
                match (variant, self.peek()?) {
                    (Token.Str(s), Token.Unit) => {
                        self.next()?
                        visitor.visitStr(s)
                    }
                    _ => Err(unexpected(variant))
                }
            }
            _ => Err(unexpected(token))
        }
    }

    func deserializeOption<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> {
        match self.peek()? {
            Token.Unit | Token.None => {
                self.next()?
                visitor.visitNone()
            }
            Token.Some => {
                self.next()?
                visitor.visitSome(self)
            }
            _ => self.deserializeAny(visitor)
        }
    }

    func deserializeEnum<V: Visitor<static>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, Error> {
        match self.peek()? {
            Token.Enum { name: n } if n == name => {
                self.next()?
                visitor.visitEnum(Variants { de: self })
            }
            Token.UnitVariant { name: n, variant: _ } | Token.NewtypeVariant { name: n, variant: _ } if n == name => visitor.visitEnum(Variants { de: self })
            Token.TupleVariant { name: n, variant: _, len: _ } | Token.StructVariant { name: n, variant: _, len: _ } if n == name => {
                visitor.visitEnum(Variants { de: self })
            }
            _ => self.deserializeAny(visitor)
        }
    }

    func deserializeUnitStruct<V: Visitor<static>>(self, name: &static string, visitor: V) -> Result<V.Value, Error> {
        if let Token.UnitStruct { name: _ } = self.peek()? {
            self.end(Token.UnitStruct { name: name })?
            return visitor.visitUnit()
        }
        self.deserializeAny(visitor)
    }

    func deserializeNewtypeStruct<V: Visitor<static>>(self, name: &static string, visitor: V) -> Result<V.Value, Error> {
        if let Token.NewtypeStruct { name: _ } = self.peek()? {
            self.end(Token.NewtypeStruct { name: name })?
            return visitor.visitNewtypeStruct(self)
        }
        self.deserializeAny(visitor)
    }

    func deserializeTuple<V: Visitor<static>>(self, len: uint, visitor: V) -> Result<V.Value, Error> {
        match self.peek()? {
            Token.Unit | Token.UnitStruct { name: _ } => {
                self.next()?
                visitor.visitUnit()
            }
            Token.Seq { len: _ } => {
                self.next()?
                self.seq(Some(len), Token.SeqEnd, visitor)
            }
            Token.Tuple { len: _ } => {
                self.next()?
                self.seq(Some(len), Token.TupleEnd, visitor)
            }
            _ => self.deserializeAny(visitor)
        }
    }

    func deserializeTupleStruct<V: Visitor<static>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, Error> {
        if let Token.TupleStruct { name: _, len: n } = self.peek()? {
            self.end(Token.TupleStruct { name: name, len: n })?
            return self.seq(Some(len), Token.TupleStructEnd, visitor)
        }
        self.deserializeTuple(len, visitor)
    }

    func deserializeStruct<V: Visitor<static>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, Error> {
        if let Token.Struct { name: _, len: n } = self.peek()? {
            self.end(Token.Struct { name: name, len: n })?
            return self.map(Some(fields.len()), Token.StructEnd, visitor)
        }
        self.deserializeAny(visitor)
    }


    func deserializeBool<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }

    func isHumanReadable(&self) -> bool { self.readable }
}

/// The elements or entries of a compound value.
struct Parts<a> {
    de: &a mut TokenDeserializer
    len: Option<uint>
    end: Token
}

implement<a> Parts<a> {
    func next<T: DeserializeSeed<static>>(&mut self, seed: T) -> Result<Option<T.Value>, Error> {
        if self.de.peek()? == self.end {
            return Ok(None)
        }
        self.len = self.len.map(func(n) { n.saturatingSub(1) })
        Ok(Some(seed.deserialize(&mut *self.de)?))
    }
}

implement<a> SeqAccess<static> for Parts<a> {
    type Error = Error
    func nextElementSeed<T: DeserializeSeed<static>>(&mut self, seed: T) -> Result<Option<T.Value>, Error> { self.next(seed) }
    func sizeHint(&self) -> Option<uint> { self.len }
}

implement<a> MapAccess<static> for Parts<a> {
    type Error = Error
    func nextKeySeed<K: DeserializeSeed<static>>(&mut self, seed: K) -> Result<Option<K.Value>, Error> { self.next(seed) }
    func nextValueSeed<V: DeserializeSeed<static>>(&mut self, seed: V) -> Result<V.Value, Error> { seed.deserialize(&mut *self.de) }
    func sizeHint(&self) -> Option<uint> { self.len }
}

/// An enum's variant and its data.
struct Variants<a> {
    de: &a mut TokenDeserializer
}

implement<a> EnumAccess<static> for Variants<a> {
    type Error = Error
    type Variant = Variants<a>
    func variantSeed<V: DeserializeSeed<static>>(self, seed: V) -> Result<(V.Value, Variants<a>), Error> {
        match self.de.peek()? {
            Token.UnitVariant { name: _, variant } | Token.NewtypeVariant { name: _, variant } => {
                let value = seed.deserialize(NameDeserializer { name: variant })?
                Ok((value, self))
            }
            Token.TupleVariant { name: _, variant, len: _ } | Token.StructVariant { name: _, variant, len: _ } => {
                let value = seed.deserialize(NameDeserializer { name: variant })?
                Ok((value, self))
            }
            _ => {
                let value = seed.deserialize(&mut *self.de)?
                Ok((value, self))
            }
        }
    }
}

implement<a> VariantAccess<static> for Variants<a> {
    type Error = Error
    func unitVariant(self) -> Result<(), Error> {
        match self.de.peek()? {
            Token.UnitVariant { name: _, variant: _ } => {
                self.de.next()?
                Ok(())
            }
            _ => Deserialize.deserialize(self.de)
        }
    }
    func newtypeVariantSeed<T: DeserializeSeed<static>>(self, seed: T) -> Result<T.Value, Error> {
        if let Token.NewtypeVariant { name: _, variant: _ } = self.de.peek()? {
            self.de.next()?
        }
        seed.deserialize(self.de)
    }
    func tupleVariant<V: Visitor<static>>(self, len: uint, visitor: V) -> Result<V.Value, Error> {
        let token = self.de.peek()?
        match token {
            Token.TupleVariant { name: _, variant: _, len: n } => {
                self.de.next()?
                if n != len {
                    return Err(unexpected(token))
                }
                self.de.seq(Some(len), Token.TupleVariantEnd, visitor)
            }
            Token.Seq { len: Some(n) } => {
                self.de.next()?
                if n != len {
                    return Err(unexpected(token))
                }
                self.de.seq(Some(len), Token.SeqEnd, visitor)
            }
            _ => self.de.deserializeAny(visitor)
        }
    }
    func structVariant<V: Visitor<static>>(self, fields: &static [&static string], visitor: V) -> Result<V.Value, Error> {
        let token = self.de.peek()?
        match token {
            Token.StructVariant { name: _, variant: _, len: n } => {
                self.de.next()?
                if n != fields.len() {
                    return Err(unexpected(token))
                }
                self.de.map(Some(n), Token.StructVariantEnd, visitor)
            }
            Token.Map { len: Some(n) } => {
                self.de.next()?
                if n != fields.len() {
                    return Err(unexpected(token))
                }
                self.de.map(Some(n), Token.MapEnd, visitor)
            }
            _ => self.de.deserializeAny(visitor)
        }
    }
}

/// A variant's name.
struct NameDeserializer {
    name: &static string
}

implement Deserializer<static> for NameDeserializer {
    type Error = Error
    func deserializeAny<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { visitor.visitStr(self.name) }
    func deserializeBool<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI8<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI16<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI32<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI64<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeI128<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU8<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU16<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU32<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU64<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeU128<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeF32<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeF64<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeChar<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeStr<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeString<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeBytes<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeByteBuf<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeUnit<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeSeq<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeMap<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeIdentifier<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeIgnoredAny<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeOption<V: Visitor<static>>(self, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeUnitStruct<V: Visitor<static>>(self, name: &static string, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeNewtypeStruct<V: Visitor<static>>(self, name: &static string, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeTuple<V: Visitor<static>>(self, len: uint, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeTupleStruct<V: Visitor<static>>(self, name: &static string, len: uint, visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeStruct<V: Visitor<static>>(self, name: &static string, fields: &static [&static string], visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
    func deserializeEnum<V: Visitor<static>>(self, name: &static string, variants: &static [&static string], visitor: V) -> Result<V.Value, Error> { self.deserializeAny(visitor) }
}
