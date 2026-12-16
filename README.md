# serial

Format-agnostic serialization and deserialization for Vertex. Types implement `Serialize` and `Deserialize` once (by hand or with `@derive(Serialize, Deserialize)`), and any data format implements `Serializer` and `Deserializer` once to work with every type.

## Installation

Add `serial` to your `vs.mod`:

```text
require serial git https://github.com/vertex-language/serial
```

To enable `@derive(Serialize, Deserialize)`, turn on the `derive` feature:

```text
require serial git https://github.com/vertex-language/serial features derive
```

Or with the CLI:

```bash
vertex add serial --git https://github.com/vertex-language/serial
```

### Features

- `std` *(default)* — implementations for `std` types (`HashMap`, `HashSet`, `SortedMap`, `SortedSet`, `Path`, `Duration`, `SystemTime`, `IpAddr`, `SocketAddr`, `CString`, `CStr`, atomics, boxed slices/strings, and I/O helpers).
- `derive` — re-exports `@derive(Serialize, Deserialize)` and `@serial(...)` attributes from the nested `serial_derive` macro module.
- `rc` — `Serialize` and `Deserialize` implementations for `Rc<T>` and `Arc<T>`.

## Package Layout

- `"serial"` — `Serialize`, `Deserialize`, `DeserializeOwned`, `Serializer`, `Deserializer`, and (with `derive`) `@derive(Serialize, Deserialize)`.
- `"serial/ser"` — serializer traits (`Error`, `SerializeSeq`, `SerializeTuple`, `SerializeMap`, `SerializeStruct`, etc.).
- `"serial/de"` — deserializer traits (`Error`, `Visitor`, `SeqAccess`, `MapAccess`, `EnumAccess`, `IgnoredAny`).
- `"serial/de/value"` — deserializers over in-memory values.
- `"serial/bytes"` — `Bytes` and `ByteBuf` wrappers for binary byte sequences.
- `"serial/test"` — token-stream test helpers (`Token`, `assertTokens`, `assertSerTokens`, `assertDeTokens`).

## Examples

### Deriving `Serialize` and `Deserialize`

Use `@derive(Serialize, Deserialize)` with `@serial(...)` attributes to control field naming, defaults, skipping, and enum tagging:

```vertex
import { Serialize, Deserialize } from "serial"

@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(renameAll = "snake_case")
struct ModelConfig {
    modelType: string
    @serial(rename = "hidden_size", alias = "d_model")
    hiddenSize: uint32
    @serial(default)
    useCache: bool
    @serial(skipSerializingIf = "Option.isNone")
    vocabPath: Option<string>
}
```

### Tagged and Untagged Enums

Control enum representations with `tag`, `content`, `untagged`, and `other`:

```vertex
import { Serialize, Deserialize } from "serial"

@derive(Serialize, Deserialize, PartialEq, Debug)
@serial(tag = "type", renameAll = "snake_case")
enum Event {
    Message { role: string, text: string }
    ToolCall { name: string }
    @serial(other)
    Unknown
}
```

### Testing Custom Implementations with `serial/test`

Verify a type's serialization and deserialization directly against a sequence of data-model tokens without needing a concrete wire format:

```vertex
import { Serialize, Deserialize } from "serial"
import { Token, assertTokens } from "serial/test"

@derive(Serialize, Deserialize, PartialEq, Debug)
struct Point {
    x: int32
    y: int32
}

@test
func pointRoundTrip() {
    let p = Point { x: 3, y: 4 }
    assertTokens(&p, &[
        Token.Struct { name: "Point", len: 2 },
        Token.Str("x"), Token.I32(3),
        Token.Str("y"), Token.I32(4),
        Token.StructEnd,
    ])
}
```

## License

MIT — see [LICENSE](LICENSE).
