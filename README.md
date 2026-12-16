# serial

Serialization for Vertex, after Rust's [serde](https://serde.rs). A type says
once how it's made of values, and any format can then read and write it.

```vertex
import { Serialize, Deserialize } from "serial"

@derive(Serialize, Deserialize, Debug)
@serial(renameAll = "snake_case")
struct ModelInfo {
    id: string
    @serial(rename = "sha")
    commit: string
    @serial(default)
    gated: bool
    @serial(skipSerializingIf = "Option.isNone")
    pipelineTag: Option<string>
}
```

- `serial` has the four main traits (`Serialize`, `Deserialize`, `Serializer`,
  `Deserializer`) and, with `features derive`, re-exports the `Serialize` and
  `Deserialize` derive macros from `serial_derive`.
- `serial/ser` and `serial/de` have the rest of each side: errors, visitors,
  access to sequences and maps, and `serial/de/value` for reading from values
  already in memory.
- `serial/bytes` has `Bytes` and `ByteBuf`, for bytes that aren't lists of
  numbers.
- `serial/test` checks an implementation against a list of tokens.

## Features

- `std` (default): standard library types.
- `derive`: enables `@derive(Serialize, Deserialize)` and all `@serial(…)`
  attributes (container, variant, and field attributes, and all four enum
  tagging forms).
- `rc`: `Serialize` and `Deserialize` for `Rc<T>`, `Arc<T>`, and `Weak<T>`.

For JSON, see [json](https://github.com/vertex-language/json).

## Names

They're serde's, in Vertex's case: `serialize_struct` is `serializeStruct`,
`rename_all` is `renameAll`. Names that end up in data are the same as serde's,
so either can read what the other wrote.

## License

[MIT](LICENSE). It's ported from serde, by Erick Tryzelaar, David Tolnay and its
contributors, which is offered under MIT or Apache 2.0 and used here under MIT.
