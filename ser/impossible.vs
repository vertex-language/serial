package ser

import { PhantomData } from "marker"
import { Serialize } from "serial"

/// A type with no values.
enum Void {}

/// The compound type of a serializer that can't write that compound, such as
/// one for map keys, which must be strings:
///
/// ```vertex
/// implement Serializer for KeySerializer {
///     type Ok = string
///     type Error = Error
///     type SerializeSeq = Impossible<string, Error>
///     func serializeSeq(self, len: Option<uint>) -> Result<Self.SerializeSeq, Error> { Err(keyMustBeAString()) }
///     // …
/// }
/// ```
///
/// No `Impossible` can exist, so its methods can't be called.
public struct Impossible<O, E> {
    void: Void
    marker: PhantomData<(O, E)>
}

implement<O, E: Error> SerializeSeq for Impossible<O, E> {
    type Ok = O
    type Error = E
    func serializeElement<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), E> { match self.void {} }
    func end(self) -> Result<O, E> { match self.void {} }
}

implement<O, E: Error> SerializeTuple for Impossible<O, E> {
    type Ok = O
    type Error = E
    func serializeElement<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), E> { match self.void {} }
    func end(self) -> Result<O, E> { match self.void {} }
}

implement<O, E: Error> SerializeTupleStruct for Impossible<O, E> {
    type Ok = O
    type Error = E
    func serializeField<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), E> { match self.void {} }
    func end(self) -> Result<O, E> { match self.void {} }
}

implement<O, E: Error> SerializeTupleVariant for Impossible<O, E> {
    type Ok = O
    type Error = E
    func serializeField<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), E> { match self.void {} }
    func end(self) -> Result<O, E> { match self.void {} }
}

implement<O, E: Error> SerializeMap for Impossible<O, E> {
    type Ok = O
    type Error = E
    func serializeKey<T: ?Sized + Serialize>(&mut self, key: &T) -> Result<(), E> { match self.void {} }
    func serializeValue<T: ?Sized + Serialize>(&mut self, value: &T) -> Result<(), E> { match self.void {} }
    func end(self) -> Result<O, E> { match self.void {} }
}

implement<O, E: Error> SerializeStruct for Impossible<O, E> {
    type Ok = O
    type Error = E
    func serializeField<T: ?Sized + Serialize>(&mut self, key: &static string, value: &T) -> Result<(), E> { match self.void {} }
    func end(self) -> Result<O, E> { match self.void {} }
}

implement<O, E: Error> SerializeStructVariant for Impossible<O, E> {
    type Ok = O
    type Error = E
    func serializeField<T: ?Sized + Serialize>(&mut self, key: &static string, value: &T) -> Result<(), E> { match self.void {} }
    func end(self) -> Result<O, E> { match self.void {} }
}
