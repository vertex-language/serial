/// Byte arrays written as bytes.
///
/// `Vec<uint8>` is a sequence of numbers to a `Serializer`, like any other
/// `Vec`. Formats with a compact form for bytes only use it when a type asks,
/// which is what `Bytes` and `ByteBuf` do.
///
/// `serialize` and `deserialize` are for a field that has to keep its own
/// type: `@serial(with = "serial.bytes")` once there is a derive, or a call
/// from a hand-written implementation until then.
package bytes

import { Borrow, BorrowMut, Cow } from "borrow"
import { Box } from "boxed"
import "fmt"
import { Deref, DerefMut } from "ops"
import { Deserialize, Deserializer, Serialize, Serializer } from "serial"
import { Error, SeqAccess, Visitor } from "serial/de"

/// Writes `bytes` as a byte array.
public func serialize<T: ?Sized + AsRef<[uint8]>, S: Serializer>(bytes: &T, serializer: S) -> Result<S.Ok, S.Error> {
    serializer.serializeBytes(bytes.asRef())
}

/// Reads a byte array into any type that can be made from `ByteBuf`.
public func deserialize<de, T: From<ByteBuf>, D: Deserializer<de>>(deserializer: D) -> Result<T, D.Error> {
    let buf: ByteBuf = Deserialize.deserialize(deserializer)?
    Ok(T.from(buf))
}

/// Borrowed bytes. `Bytes(&data)` serializes as a byte array, and reading one
/// borrows from the input.
@derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Default)
public struct Bytes<a>(public &a [uint8])

implement<a> Deref for Bytes<a> {
    type Target = [uint8]
    func deref(&self) -> &[uint8] { self.0 }
}

implement<a> AsRef<[uint8]> for Bytes<a> {
    func asRef(&self) -> &[uint8] { self.0 }
}

implement<a> From<&a [uint8]> for Bytes<a> {
    func from(bytes: &a [uint8]) -> Bytes<a> { Bytes(bytes) }
}

implement<a> fmt.Debug for Bytes<a> {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { fmt.Debug.fmt(self.0, f) }
}

implement<a> Serialize for Bytes<a> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeBytes(self.0) }
}

struct BytesVisitor

implement<de> Visitor<de> for BytesVisitor {
    type Value = Bytes<de>
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("a borrowed byte array") }
    func visitBorrowedBytes<E: Error>(self, v: &de [uint8]) -> Result<Bytes<de>, E> { Ok(Bytes(v)) }
    func visitBorrowedStr<E: Error>(self, v: &de string) -> Result<Bytes<de>, E> { Ok(Bytes(v.asBytes())) }
}

implement<de> Deserialize<de> for Bytes<de> {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<Bytes<de>, D.Error> {
        deserializer.deserializeBytes(BytesVisitor)
    }
}

/// Owned bytes: a `Vec<uint8>` that reads and writes as a byte array.
@derive(Clone, PartialEq, Eq, PartialOrd, Ord, Hash, Default)
public struct ByteBuf {
    bytes: Vec<uint8>
}

implement ByteBuf {
    public func new() -> ByteBuf { ByteBuf { bytes: Vec.new() } }
    public func withCapacity(capacity: uint) -> ByteBuf { ByteBuf { bytes: Vec.withCapacity(capacity) } }
    /// The bytes as a plain `Vec`.
    public func intoVec(self) -> Vec<uint8> { self.bytes }
}

implement Deref for ByteBuf {
    type Target = Vec<uint8>
    func deref(&self) -> &Vec<uint8> { &self.bytes }
}

implement DerefMut for ByteBuf {
    func derefMut(&mut self) -> &mut Vec<uint8> { &mut self.bytes }
}

implement AsRef<[uint8]> for ByteBuf {
    func asRef(&self) -> &[uint8] { &self.bytes }
}

implement From<Vec<uint8>> for ByteBuf {
    func from(bytes: Vec<uint8>) -> ByteBuf { ByteBuf { bytes: bytes } }
}

implement From<ByteBuf> for Vec<uint8> {
    func from(buf: ByteBuf) -> Vec<uint8> { buf.bytes }
}

implement fmt.Debug for ByteBuf {
    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result { fmt.Debug.fmt(&self.bytes, f) }
}

implement Serialize for ByteBuf {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeBytes(&self.bytes) }
}

struct ByteBufVisitor

implement<de> Visitor<de> for ByteBufVisitor {
    type Value = ByteBuf
    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("byte array") }
    // Formats without a form for bytes, such as JSON, give a sequence.
    func visitSeq<A: SeqAccess<de>>(self, seq: A) -> Result<ByteBuf, A.Error> {
        var seq = seq
        let room = seq.sizeHint().unwrapOr(0).min(4096)
        var bytes: Vec<uint8> = Vec.withCapacity(room)
        while let Some(b) = seq.nextElement<uint8>()? {
            bytes.push(b)
        }
        Ok(ByteBuf { bytes: bytes })
    }
    func visitBytes<E: Error>(self, v: &[uint8]) -> Result<ByteBuf, E> { Ok(ByteBuf { bytes: v.toVec() }) }
    func visitByteBuf<E: Error>(self, v: Vec<uint8>) -> Result<ByteBuf, E> { Ok(ByteBuf { bytes: v }) }
    func visitStr<E: Error>(self, v: &string) -> Result<ByteBuf, E> { Ok(ByteBuf { bytes: v.asBytes().toVec() }) }
    func visitString<E: Error>(self, v: string) -> Result<ByteBuf, E> { Ok(ByteBuf { bytes: v.intoBytes() }) }
}

implement<de> Deserialize<de> for ByteBuf {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<ByteBuf, D.Error> {
        deserializer.deserializeByteBuf(ByteBufVisitor)
    }
}
