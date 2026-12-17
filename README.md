# serial

Format-agnostic serialization and deserialization framework for [Vertex](https://github.com/vertex-language/vertex), with `@derive(Serialize, Deserialize)` support and pluggable wire formats.

## Installation

Install [Vertex](https://github.com/vertex-language/vertex) if you haven't yet:

```bash
# Linux and macOS
curl -fsSL https://vertex-language.github.io/install.sh | sh
```

```powershell
# Windows (PowerShell)
irm https://vertex-language.github.io/install.ps1 | iex
```

Then add `serial` to your module:

```bash
vertex add serial -F derive
```

## Usage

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

Or add `serial` manually in `vs.mod`:

```pkl
deps {
    serial { features { "derive" } }
}
```

### Features

- `std` *(default)* — implementations for `std` types (`HashMap`, `HashSet`, `SortedMap`, `SortedSet`, `Path`, `Duration`, `SystemTime`, `IpAddr`, `SocketAddr`, `CString`, `CStr`, atomics, boxed slices/strings, and I/O helpers).
- `derive` — re-exports `@derive(Serialize, Deserialize)` and `@serial(...)` attributes from `serial_derive`.
- `rc` — `Serialize` and `Deserialize` implementations for `Rc<T>` and `Arc<T>`.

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

### Testing Implementations with `serial/test`

Verify a type's serialization and deserialization directly against data-model tokens without a concrete wire format:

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

## Packages

- `serial` — `Serialize`, `Deserialize`, `DeserializeOwned`, `Serializer`, `Deserializer`, and (with `derive`) `@derive(Serialize, Deserialize)`.
- `serial/ser` — serializer traits (`Error`, `SerializeSeq`, `SerializeTuple`, `SerializeMap`, `SerializeStruct`, etc.).
- `serial/de` — deserializer traits (`Error`, `Visitor`, `SeqAccess`, `MapAccess`, `EnumAccess`, `IgnoredAny`).
- `serial/de/value` — deserializers over in-memory values.
- `serial/bytes` — `Bytes` and `ByteBuf` wrappers for binary byte sequences.
- `serial/test` — token-stream test helpers (`Token`, `assertTokens`, `assertSerTokens`, `assertDeTokens`).

## Testing

```bash
vertex test
```

## License

MIT — see [LICENSE](LICENSE).
