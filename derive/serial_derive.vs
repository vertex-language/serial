/// Procedural derive macros for `serial` (`@derive(Serialize, Deserialize)`),
/// ported from Rust's `serde_derive`.
package serial_derive

import { TokenStream } from "macros"
import { DeriveInput, parse } from "syntax"

/// Derives `serial.Serialize` for a `struct`, `class`, or `enum`.
@deriveMacro(Serialize, attributes(serial))
public func deriveSerialize(input: TokenStream) -> TokenStream {
    let parsed: DeriveInput = match parse(input) {
        Ok(v) => v
        Err(e) => return e.toCompileError()
    }
    match expandSerialize(&parsed) {
        Ok(tokens) => tokens
        Err(e) => e.toCompileError()
    }
}

/// Derives `serial.Deserialize` for a `struct`, `class`, or `enum`.
@deriveMacro(Deserialize, attributes(serial))
public func deriveDeserialize(input: TokenStream) -> TokenStream {
    let parsed: DeriveInput = match parse(input) {
        Ok(v) => v
        Err(e) => return e.toCompileError()
    }
    match expandDeserialize(&parsed) {
        Ok(tokens) => tokens
        Err(e) => e.toCompileError()
    }
}
