package ser

import { Cow, ToOwned } from "borrow"
import { Box } from "boxed"
import { Cell, RefCell } from "cell"
import { Reverse } from "cmp"
import { HashMap, HashSet, SortedMap, SortedSet, Deque, PriorityQueue } from "collections"
import { CStr, CString } from "ffi"
import "fmt"
import { BuildHasher, Hash } from "hash"
import { PhantomData } from "marker"
import { IpAddress, Ipv4Address, Ipv6Address, SocketAddress, SocketAddressV4, SocketAddressV6 } from "net"
import {
    NonZeroUint8, NonZeroUint16, NonZeroUint32, NonZeroUint64, NonZeroUint,
    NonZeroInt32, NonZeroInt64, NonZeroInt, Wrapping, Saturating
} from "num"
import { Bound, Range, RangeFrom, RangeInclusive, RangeTo } from "ops"
import { Path } from "path"
@cfg(feature = "rc")
import { Rc, Weak } from "rc"
import { Str } from "str"
import { Mutex, RwLock } from "sync"
@cfg(feature = "rc")
import { Arc } from "sync"
import {
    AtomicBool, AtomicInt8, AtomicInt16, AtomicInt32, AtomicInt64, AtomicInt,
    AtomicUint8, AtomicUint16, AtomicUint32, AtomicUint64, AtomicUint, Ordering
} from "sync/atomic"
import { Duration, Timestamp } from "time"
import { Serialize, Serializer } from "serial"

// `Serialize` for the standard library's types. `Rc`, `Arc` and `Weak` are
// behind the `rc` feature, as in Rust, since a shared value is written once
// for each reference to it.

// ---------------------------------------------------------------------------
// Numbers, booleans, text
// ---------------------------------------------------------------------------

implement Serialize for bool {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeBool(*self) }
}

implement Serialize for int8 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeI8(*self) }
}

implement Serialize for int16 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeI16(*self) }
}

implement Serialize for int32 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeI32(*self) }
}

implement Serialize for int64 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeI64(*self) }
}

implement Serialize for int128 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeI128(*self) }
}

implement Serialize for uint8 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeU8(*self) }
}

implement Serialize for uint16 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeU16(*self) }
}

implement Serialize for uint32 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeU32(*self) }
}

implement Serialize for uint64 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeU64(*self) }
}

implement Serialize for uint128 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeU128(*self) }
}

implement Serialize for float32 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeF32(*self) }
}

implement Serialize for float64 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeF64(*self) }
}

implement Serialize for int {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeI64(*self as int64) }
}

implement Serialize for uint {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeU64(*self as uint64) }
}

implement Serialize for float16 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeF32(*self as float32) }
}

implement Serialize for bfloat16 {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeF32(*self as float32) }
}

implement Serialize for char {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeChar(*self) }
}

implement Serialize for Str {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeStr(self) }
}

implement Serialize for string {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeStr(self) }
}

implement Serialize for NonZeroUint8 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

implement Serialize for NonZeroUint16 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

implement Serialize for NonZeroUint32 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

implement Serialize for NonZeroUint64 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

implement Serialize for NonZeroUint {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

implement Serialize for NonZeroInt32 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

implement Serialize for NonZeroInt64 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

implement Serialize for NonZeroInt {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

// ---------------------------------------------------------------------------
// Types that write what they hold
// ---------------------------------------------------------------------------

implement<a, T: ?Sized + Serialize> Serialize for &a T {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { (**self).serialize(serializer) }
}

implement<a, T: ?Sized + Serialize> Serialize for &a mut T {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { (**self).serialize(serializer) }
}

implement<T: ?Sized + Serialize> Serialize for Box<T> {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { (**self).serialize(serializer) }
}

implement<T: Serialize> Serialize for Wrapping<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.value.serialize(serializer) }
}

implement<T: Serialize> Serialize for Saturating<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.value.serialize(serializer) }
}

implement<T: Serialize> Serialize for Reverse<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.value.serialize(serializer) }
}

implement<a, T: ?Sized + Serialize + ToOwned> Serialize for Cow<a, T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { (**self).serialize(serializer) }
}

implement<T: Serialize + Copy> Serialize for Cell<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { self.get().serialize(serializer) }
}

implement<T: Serialize> Serialize for RefCell<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        match self.tryBorrow() {
            Ok(value) => (*value).serialize(serializer)
            Err(_) => Err(Error.custom("already mutably borrowed"))
        }
    }
}

implement<T: Serialize> Serialize for Mutex<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { (*self.lock()).serialize(serializer) }
}

implement<T: Serialize> Serialize for RwLock<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { (*self.read()).serialize(serializer) }
}

// ---------------------------------------------------------------------------
// Options, units, results
// ---------------------------------------------------------------------------

implement<T: Serialize> Serialize for Option<T> {
    @inline
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        match self {
            Some(value) => serializer.serializeSome(value)
            None => serializer.serializeNone()
        }
    }
}

implement Serialize for () {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeUnit() }
}

implement<T> Serialize for PhantomData<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeUnitStruct("PhantomData") }
}

implement<T: Serialize, E: Serialize> Serialize for Result<T, E> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        match self {
            Ok(value) => serializer.serializeNewtypeVariant("Result", 0, "Ok", value)
            Err(value) => serializer.serializeNewtypeVariant("Result", 1, "Err", value)
        }
    }
}

// ---------------------------------------------------------------------------
// Sequences and maps
// ---------------------------------------------------------------------------

implement<T: Serialize> Serialize for [T] {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeSeq(Some(self.len()))?
        for item in self.iter() {
            state.serializeElement(item)?
        }
        state.end()
    }
}

implement<T: Serialize> Serialize for Vec<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeSeq(Some(self.len()))?
        for item in self.iter() {
            state.serializeElement(item)?
        }
        state.end()
    }
}

implement<T: Serialize> Serialize for Deque<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeSeq(Some(self.len()))?
        for item in self.iter() {
            state.serializeElement(item)?
        }
        state.end()
    }
}

implement<T: Serialize> Serialize for SortedSet<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeSeq(Some(self.len()))?
        for item in self.iter() {
            state.serializeElement(item)?
        }
        state.end()
    }
}

implement<T: Serialize + Hash + Eq, H: BuildHasher> Serialize for HashSet<T, H> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeSeq(Some(self.len()))?
        for item in self.iter() {
            state.serializeElement(item)?
        }
        state.end()
    }
}

implement<K: Serialize, V: Serialize> Serialize for SortedMap<K, V> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeMap(Some(self.len()))?
        for (key, value) in self.iter() {
            state.serializeEntry(key, value)?
        }
        state.end()
    }
}

implement<K: Serialize + Hash + Eq, V: Serialize, H: BuildHasher> Serialize for HashMap<K, V, H> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeMap(Some(self.len()))?
        for (key, value) in self.iter() {
            state.serializeEntry(key, value)?
        }
        state.end()
    }
}

/// Arrays are tuples, whose length is part of the type and isn't written.
implement<T: Serialize, const N: uint> Serialize for [T; N] {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(N)?
        for item in self.iter() {
            state.serializeElement(item)?
        }
        state.end()
    }
}

implement<T0: Serialize> Serialize for (T0,) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(1)?
        state.serializeElement(&self.0)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize> Serialize for (T0, T1) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(2)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize> Serialize for (T0, T1, T2) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(3)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize> Serialize for (T0, T1, T2, T3) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(4)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize> Serialize for (T0, T1, T2, T3, T4) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(5)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize> Serialize for (T0, T1, T2, T3, T4, T5) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(6)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(7)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(8)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize, T8: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7, T8) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(9)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.serializeElement(&self.8)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize, T8: Serialize, T9: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(10)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.serializeElement(&self.8)?
        state.serializeElement(&self.9)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize, T8: Serialize, T9: Serialize, T10: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(11)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.serializeElement(&self.8)?
        state.serializeElement(&self.9)?
        state.serializeElement(&self.10)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize, T8: Serialize, T9: Serialize, T10: Serialize, T11: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(12)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.serializeElement(&self.8)?
        state.serializeElement(&self.9)?
        state.serializeElement(&self.10)?
        state.serializeElement(&self.11)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize, T8: Serialize, T9: Serialize, T10: Serialize, T11: Serialize, T12: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(13)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.serializeElement(&self.8)?
        state.serializeElement(&self.9)?
        state.serializeElement(&self.10)?
        state.serializeElement(&self.11)?
        state.serializeElement(&self.12)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize, T8: Serialize, T9: Serialize, T10: Serialize, T11: Serialize, T12: Serialize, T13: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(14)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.serializeElement(&self.8)?
        state.serializeElement(&self.9)?
        state.serializeElement(&self.10)?
        state.serializeElement(&self.11)?
        state.serializeElement(&self.12)?
        state.serializeElement(&self.13)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize, T8: Serialize, T9: Serialize, T10: Serialize, T11: Serialize, T12: Serialize, T13: Serialize, T14: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(15)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.serializeElement(&self.8)?
        state.serializeElement(&self.9)?
        state.serializeElement(&self.10)?
        state.serializeElement(&self.11)?
        state.serializeElement(&self.12)?
        state.serializeElement(&self.13)?
        state.serializeElement(&self.14)?
        state.end()
    }
}

implement<T0: Serialize, T1: Serialize, T2: Serialize, T3: Serialize, T4: Serialize, T5: Serialize, T6: Serialize, T7: Serialize, T8: Serialize, T9: Serialize, T10: Serialize, T11: Serialize, T12: Serialize, T13: Serialize, T14: Serialize, T15: Serialize> Serialize for (T0, T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15) {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeTuple(16)?
        state.serializeElement(&self.0)?
        state.serializeElement(&self.1)?
        state.serializeElement(&self.2)?
        state.serializeElement(&self.3)?
        state.serializeElement(&self.4)?
        state.serializeElement(&self.5)?
        state.serializeElement(&self.6)?
        state.serializeElement(&self.7)?
        state.serializeElement(&self.8)?
        state.serializeElement(&self.9)?
        state.serializeElement(&self.10)?
        state.serializeElement(&self.11)?
        state.serializeElement(&self.12)?
        state.serializeElement(&self.13)?
        state.serializeElement(&self.14)?
        state.serializeElement(&self.15)?
        state.end()
    }
}

// ---------------------------------------------------------------------------
// Ranges, times, paths, addresses
// ---------------------------------------------------------------------------

implement<Idx: Serialize> Serialize for Range<Idx> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeStruct("Range", 2)?
        state.serializeField("start", &self.start)?
        state.serializeField("end", &self.end)?
        state.end()
    }
}

implement<Idx: Serialize> Serialize for RangeInclusive<Idx> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeStruct("RangeInclusive", 2)?
        state.serializeField("start", self.start())?
        state.serializeField("end", self.end())?
        state.end()
    }
}

implement<Idx: Serialize> Serialize for RangeFrom<Idx> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeStruct("RangeFrom", 1)?
        state.serializeField("start", &self.start)?
        state.end()
    }
}

implement<Idx: Serialize> Serialize for RangeTo<Idx> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeStruct("RangeTo", 1)?
        state.serializeField("end", &self.end)?
        state.end()
    }
}

implement<T: Serialize> Serialize for Bound<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        match self {
            Bound.Unbounded => serializer.serializeUnitVariant("Bound", 0, "Unbounded")
            Bound.Included(value) => serializer.serializeNewtypeVariant("Bound", 1, "Included", value)
            Bound.Excluded(value) => serializer.serializeNewtypeVariant("Bound", 2, "Excluded", value)
        }
    }
}

implement Serialize for Duration {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        var state = serializer.serializeStruct("Duration", 2)?
        state.serializeField("secs", &self.asSecs())?
        state.serializeField("nanos", &self.subsecNanos())?
        state.end()
    }
}

/// Time since 1970. The field names are the ones Rust's `serde` writes, so
/// the two can read each other.
implement Serialize for Timestamp {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        if self.asSecs() < 0 {
            return Err(Error.custom("Timestamp must be later than UNIX_EPOCH"))
        }
        let since = self.durationSinceUnixEpoch()
        var state = serializer.serializeStruct("SystemTime", 2)?
        state.serializeField("secs_since_epoch", &since.asSecs())?
        state.serializeField("nanos_since_epoch", &since.subsecNanos())?
        state.end()
    }
}

implement Serialize for Path {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> { serializer.serializeStr(self.asStr()) }
}

implement Serialize for Ipv4Address {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        if serializer.isHumanReadable() { serializer.collectStr(self) } else { self.octets().serialize(serializer) }
    }
}

implement Serialize for Ipv6Address {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        if serializer.isHumanReadable() { serializer.collectStr(self) } else { self.octets().serialize(serializer) }
    }
}

implement Serialize for IpAddress {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        if serializer.isHumanReadable() {
            return serializer.collectStr(self)
        }
        match self {
            IpAddress.V4(a) => serializer.serializeNewtypeVariant("IpAddr", 0, "V4", a)
            IpAddress.V6(a) => serializer.serializeNewtypeVariant("IpAddr", 1, "V6", a)
        }
    }
}

implement Serialize for SocketAddressV4 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        if serializer.isHumanReadable() { serializer.collectStr(self) } else { (self.ip(), self.port()).serialize(serializer) }
    }
}

implement Serialize for SocketAddressV6 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        if serializer.isHumanReadable() { serializer.collectStr(self) } else { (self.ip(), self.port()).serialize(serializer) }
    }
}

implement Serialize for SocketAddress {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        if serializer.isHumanReadable() {
            return serializer.collectStr(self)
        }
        match self {
            SocketAddress.V4(a) => serializer.serializeNewtypeVariant("SocketAddr", 0, "V4", a)
            SocketAddress.V6(a) => serializer.serializeNewtypeVariant("SocketAddr", 1, "V6", a)
        }
    }
}

implement Serialize for CStr {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        serializer.serializeBytes(self.toBytes())
    }
}

implement Serialize for CString {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        serializer.serializeBytes(self.asBytes())
    }
}

implement Serialize for AtomicBool {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicInt8 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicInt16 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicInt32 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicInt64 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicInt {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicUint8 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicUint16 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicUint32 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicUint64 {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

implement Serialize for AtomicUint {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.load(Ordering.Relaxed).serialize(serializer)
    }
}

@cfg(feature = "rc")
implement<T: ?Sized + Serialize> Serialize for Rc<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        (**self).serialize(serializer)
    }
}

@cfg(feature = "rc")
implement<T: ?Sized + Serialize> Serialize for Arc<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        (**self).serialize(serializer)
    }
}

@cfg(feature = "rc")
implement<T: Serialize> Serialize for Weak<T> {
    func serialize<S: Serializer>(&self, serializer: S) -> Result<S.Ok, S.Error> {
        self.upgrade().serialize(serializer)
    }
}
