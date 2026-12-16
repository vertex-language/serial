# serial

Serialization for Vertex, after Rust's [serde](https://serde.rs). A type says
once how it's made of values, and any format can then read and write it.

- `serial` has the two traits types implement, `Serialize` and `Deserialize`,
  and the two formats implement, `Serializer` and `Deserializer`.
- `serial/ser` and `serial/de` have the rest of each side: errors, visitors,
  access to sequences and maps, and `serial/de/value` for reading from values
  already in memory.
- `serial/bytes` has `Bytes` and `ByteBuf`, for bytes that aren't lists of
  numbers.
- `serial/test` checks an implementation against a list of tokens.

The library's own types are done, but for `Rc` and `Arc`. There's no derive
yet: Vertex has no procedural macros. Until then, write the two
implementations by hand, as [tests/types.vs](tests/types.vs) does.

For JSON, see [json](https://github.com/vertex-language/json).

## Names

They're serde's, in Vertex's case: `serialize_struct` is `serializeStruct`.
Names that end up in data are the same as serde's, so either can read what the
other wrote.

## License

[MIT](LICENSE). It's ported from serde, by Erick Tryzelaar, David Tolnay and its
contributors, which is offered under MIT or Apache 2.0 and used here under MIT.
