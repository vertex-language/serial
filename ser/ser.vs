/// What a `Serializer` is made of.
package ser

import { Error as StdError } from "error"
import "fmt"
import { Serialize } from "serial"

/// What a serializer's error type can do: carry a message from a type whose
/// value can't be written, such as a path that isn't text.
public trait Error: Sized + StdError {
    /// An error that says `msg`. It starts in lowercase and has no period,
    /// since formats add to it.
    func custom<T: fmt.Display>(msg: T) -> Self
}

/// Takes the elements of a sequence, from `Serializer.serializeSeq`.
public trait SerializeSeq {
    type Ok
    type Error: Error
    func serializeElement<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Self.Error>
    func end(self) -> Result<Self.Ok, Self.Error>
}

/// Takes the elements of a tuple, from `Serializer.serializeTuple`.
public trait SerializeTuple {
    type Ok
    type Error: Error
    func serializeElement<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Self.Error>
    func end(self) -> Result<Self.Ok, Self.Error>
}

/// Takes the fields of a tuple struct, from `Serializer.serializeTupleStruct`.
public trait SerializeTupleStruct {
    type Ok
    type Error: Error
    func serializeField<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Self.Error>
    func end(self) -> Result<Self.Ok, Self.Error>
}

/// Takes the fields of a tuple variant, from `Serializer.serializeTupleVariant`.
public trait SerializeTupleVariant {
    type Ok
    type Error: Error
    func serializeField<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Self.Error>
    func end(self) -> Result<Self.Ok, Self.Error>
}

/// Takes the entries of a map, from `Serializer.serializeMap`.
public trait SerializeMap {
    type Ok
    type Error: Error
    /// Writes a key. A `serializeValue` must follow.
    func serializeKey<T: ?Sized + Serialize>(&mut self, key: &T) -> Result<(), Self.Error>
    /// Writes the value of the key just written.
    func serializeValue<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), Self.Error>
    /// Writes a key and its value.
    func serializeEntry<K: ?Sized + Serialize, V: ?Sized + Serialize>(&mut self, key: &K, value: &V) -> Result<(), Self.Error> {
        self.serializeKey(key)?
        self.serializeValue(value)
    }
    func end(self) -> Result<Self.Ok, Self.Error>
}

/// Takes the fields of a struct, from `Serializer.serializeStruct`.
public trait SerializeStruct {
    type Ok
    type Error: Error
    func serializeField<T: ?Sized + Serialize>(&mut self, key: &static string, value: &T) -> Result<(), Self.Error>
    /// Says that a field was left out, for formats that need to know.
    func skipField(&mut self, key: &static string) -> Result<(), Self.Error> {
        let _ = key
        Ok(())
    }
    func end(self) -> Result<Self.Ok, Self.Error>
}

/// Takes the fields of a struct variant, from `Serializer.serializeStructVariant`.
public trait SerializeStructVariant {
    type Ok
    type Error: Error
    func serializeField<T: ?Sized + Serialize>(&mut self, key: &static string, value: &T) -> Result<(), Self.Error>
    /// Says that a field was left out, for formats that need to know.
    func skipField(&mut self, key: &static string) -> Result<(), Self.Error> {
        let _ = key
        Ok(())
    }
    func end(self) -> Result<Self.Ok, Self.Error>
}
