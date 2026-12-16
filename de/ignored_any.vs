package de

import "fmt"
import { Deserialize, Deserializer } from "serial"

/// Reads any value and throws it away: the value of a key nobody asked
/// about. Formats skip it without building anything.
@derive(Clone, Copy, PartialEq, Debug, Default)
public struct IgnoredAny

implement<de> Visitor<de> for IgnoredAny {
    type Value = IgnoredAny

    func expecting(&self, f: &mut fmt.Formatter) -> fmt.Result { f.writeStr("anything at all") }
    func visitBool<E: Error>(self, v: bool) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitI64<E: Error>(self, v: int64) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitI128<E: Error>(self, v: int128) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitU64<E: Error>(self, v: uint64) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitU128<E: Error>(self, v: uint128) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitF64<E: Error>(self, v: float64) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitStr<E: Error>(self, v: &string) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitBytes<E: Error>(self, v: &[uint8]) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitNone<E: Error>(self) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitUnit<E: Error>(self) -> Result<IgnoredAny, E> { Ok(IgnoredAny) }
    func visitSome<D: Deserializer<de>>(self, deserializer: D) -> Result<IgnoredAny, D.Error> {
        IgnoredAny.deserialize(deserializer)
    }
    func visitNewtypeStruct<D: Deserializer<de>>(self, deserializer: D) -> Result<IgnoredAny, D.Error> {
        IgnoredAny.deserialize(deserializer)
    }
    func visitSeq<A: SeqAccess<de>>(self, var seq: A) -> Result<IgnoredAny, A.Error> {
        while let Some(_) = seq.nextElement<IgnoredAny>()? {}
        Ok(IgnoredAny)
    }
    func visitMap<A: MapAccess<de>>(self, var map: A) -> Result<IgnoredAny, A.Error> {
        while let Some(_) = map.nextEntry<IgnoredAny, IgnoredAny>()? {}
        Ok(IgnoredAny)
    }
    func visitEnum<A: EnumAccess<de>>(self, data: A) -> Result<IgnoredAny, A.Error> {
        let (_, variant) = data.variant<IgnoredAny>()?
        variant.newtypeVariant<IgnoredAny>()
    }
}

implement<de> Deserialize<de> for IgnoredAny {
    func deserialize<D: Deserializer<de>>(deserializer: D) -> Result<IgnoredAny, D.Error> {
        deserializer.deserializeIgnoredAny(IgnoredAny)
    }
}
