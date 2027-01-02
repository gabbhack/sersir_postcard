# Postcard guide

<!-- cover -->

Set the speed of a fan on a remote device.

```nim
import std/syncio
import sersir, sersir_postcard

type SetFan {.serde.} = object
  fan: uint8
  rpm: uint16

try:
  let sent = SetFan(fan: 2, rpm: 1200)
  let data = toPostcard(sent)
  let cmd = fromPostcard(data, SetFan)
  echo "Fan ", cmd.fan, " set to ", cmd.rpm, " rpm"
except SerdeFailure as failure:
  panic diagnostic(failure).message
```

Output: `Fan 2 set to 1200 rpm`

<!-- cover -->

## Set the fan speed

[Install Sersir Postcard](https://github.com/gabbhack/sersir/blob/5b3984ab14894e2879903ced3c46c3feb0b72852/docs/start.md#install)
to run the controller above. Both ends share the `SetFan` definition.
The receiver reads `fan` first and `rpm` second. Truncation, a mismatched
field count or extra input fails the read. **Rust Postcard uses a different
wire format.**

To support more than one command, [dispatch by constructor](../examples/README.md).

## Schema compatibility

A new controller can select a fan. Older controllers always meant fan 1.
Keep the version in the transport header and use it to pick the model
before decoding.

```nim
import std/syncio
import sersir, sersir_postcard

type
  OldSpeed {.serde.} = object
    rpm: uint16
  SetFan {.serde.} = object
    fan: uint8
    rpm: uint16

proc command(version: int, data: openArray[byte]): SetFan {.raises: SerdeFailure.} =
  case version
  of 1:
    let old = fromPostcard(data, OldSpeed)
    result = SetFan(fan: 1, rpm: old.rpm)
  of 2:
    result = fromPostcard(data, SetFan)
  else:
    reject(invalidValue, "unknown command version")

try:
  let data = toPostcard(OldSpeed(rpm: 900))
  let cmd = command(1, data)
  echo "Fan ", cmd.fan, " set to ", cmd.rpm, " rpm"
except SerdeFailure as failure:
  panic diagnostic(failure).message
```

Output: `Fan 1 set to 900 rpm`

Use the same approach for saved files. Keep a known message for each
supported version. The field count detects some changes, but a value can
decode successfully with the wrong meaning. In [compatibility.nim](../examples/compatibility.nim),
a freezer reading of −12 °C becomes 23 °C when read as unsigned.

| Change | Effect on existing data |
| --- | --- |
| A field name | Bytes stay the same. Diagnostic paths can change. |
| The number of active fields | The receiver rejects the record, even when the new field has a default. |
| Field order or types | The receiver can silently interpret an old value as a different one. |
| Native sum constructor order | The same index can select a different constructor. |
| An enum member name | Its encoded string changes unless you keep a stable wire name. |

## Wire format

Check the device's sample frame in both directions. The first two values
are the field count and fan number. The final two bytes store 1200 as
`48 + 9 × 128`.

```nim
import std/assertions
import sersir, sersir_postcard

type SetFan {.serde.} = object
  fan: uint8
  rpm: uint16

let frame = [0x02'u8, 0x02, 0xb0, 0x09]
try:
  let cmd = fromPostcard(frame, SetFan)
  assert cmd.fan == 2 and cmd.rpm == 1200
  assert toPostcard(cmd) == frame
except SerdeFailure as failure:
  panic diagnostic(failure).message
```

| Type | Encoding |
| --- | --- |
| Unsigned integers and lengths | Shortest base-128 varint, low groups first. The high bit signals another byte. Only bit zero may be set in the tenth byte of a `uint64`. |
| Signed integers | ZigZag, then an unsigned varint. The values `0, -1, 1, -2` map to `0, 1, 2, 3`. |
| `float32` and `float64` | Little-endian IEEE 754 bits, including non-finite values. |
| `bool` and `Opt[T]` | One flag byte, `0` or `1`. Each present option adds a child. Nested options have separate flags. |
| `string`, `TextSpan` and write-only `openArray[char]` | Byte length followed by valid UTF-8. |
| `seq[byte]`, `ByteSpan` and write-only `openArray[byte]` | Byte length followed by raw bytes. A standalone `byte` uses an unsigned varint. |
| Other sequences, arrays and tuples | Element count followed by values. A fixed byte array uses individual varints. |
| `Table[K, V]` with `sersir/maps` | Pair count followed by alternating keys and values. Duplicate keys fail. Iteration order can vary. |
| Records | Active field count followed by fields in declaration order, base first. An empty record is one zero byte. |
| Native sums | Zero-based constructor index encoded as a signed integer, then the payload record. |
| Explicit `case` objects | Active selectors in source order, then a record of the remaining active fields. Enum selectors use their wire strings. |

[Flattened fields](https://github.com/gabbhack/sersir/blob/5b3984ab14894e2879903ced3c46c3feb0b72852/docs/annotations.md#transparent-wrappers-and-flat-records)
occupy positions in the parent record. A symmetric skip removes the slot.
[Options that require names](https://github.com/gabbhack/sersir/blob/5b3984ab14894e2879903ced3c46c3feb0b72852/docs/annotations.md#boundaries)
fail at compile time. The reader relies on a minimum of one byte per
value to reject impossible container lengths.

### Differences from Rust Postcard

The same schema can produce different bytes. For example, Rust Postcard
encodes the `SetFan` value above as `02 b0 09`. Sersir adds the leading
field count, producing `02 02 b0 09`. The table compares the default
[Postcard wire format](https://postcard.jamesmunns.com/wire-format)
and [Serde's fixed-size arrays](https://serde.rs/impl-serialize.html)
with this adapter.

| Schema | Sersir Postcard | Rust Postcard |
| --- | --- | --- |
| Record / struct | Active field count, then field values | Field values only |
| Fixed `array[N, T]` or tuple | Element count, then elements | Elements only |
| Scalar `uint8` or `byte` | Unsigned varint, e.g. 255 is `ff 01` | One byte, `ff` |
| Scalar `int8` | ZigZag varint, e.g. −1 is `01` | One two's complement byte, `ff` |
| Enum without payloads | Length-prefixed UTF-8 wire name | Unsigned `u32` varint variant index |
| Native sum | ZigZag constructor index, then a record with its field count, even for an empty payload | Unsigned `u32` varint index, then the variant payload without a field count |
| Varint decoding | Requires the shortest encoding | Accepts redundant groups within the type's byte and value limits |

## Borrow payloads and reuse output

A gateway can read an update's target and payload size without copying
the firmware. Resolve each span on the original document.

```nim
import std/syncio
import sersir_postcard

type Chunk = tuple[model: TextSpan, payload: ByteSpan]

try:
  let input = toPostcard((model: "fan-v2", payload: @[1'u8, 4, 2]))
  let doc = fromPostcardBorrowed(input, Chunk)
  if doc[doc.value.model] == "fan-v2":
    echo "Update size: ", doc[doc.value.payload].len
except SerdeFailure as failure:
  panic diagnostic(failure).message
```

Output: `Update size: 3`

The [borrowing API](https://github.com/gabbhack/sersir/blob/5b3984ab14894e2879903ced3c46c3feb0b72852/docs/ownership.md#borrow-a-document)
is unstable. Keep `input` alive and unchanged. Use `fromPostcardBorrowed`
for `TextSpan` and `ByteSpan`. A public `reader(input)` does not enable
span reads, so `sersir.decodeBorrowed` with that cursor raises
`unsupportedValue` when it encounters a span.

To forward a matching update, pass the entire document to `toPostcardInto`
with a separate buffer. If encoding fails, the buffer is empty and keeps
its allocation for the next call. If the buffer cannot grow, even a
single-byte write raises `SerdeFailure` with kind `outOfRange`.
[borrowed.nim](../examples/borrowed.nim) shows the full transfer with size limits.

## Limit device messages

Allow one record, one option flag and at most eight UTF-8 bytes in
the device name. The diagnostic can still name the failing field even
though the frame carries only positions.

```nim
import std/[opt, syncio]
import sersir, sersir_postcard

type Device {.serde.} = object
  name: Opt[string]

var limits = DefaultPostcardLimits
limits.maxDepth = 1
limits.maxInputBytes = 256
limits.maxStringBytes = 8

try:
  let data = toPostcard(Device(name: some("fan-upstairs")))
  discard fromPostcard(data, Device, limits)
except SerdeFailure as failure:
  let err = diagnostic(failure)
  echo err.path, ": ", err.message
```

Output: `/name: length exceeds limit`

Start from `DefaultPostcardLimits` to retain the cap of 1,000,000
total items. A fresh `DecodeLimits()` removes that cap. Both the reader
and the writer enforce hard ceilings of 128 open containers and 128
consecutive present option flags. On reads, `maxDepth` can lower each
ceiling independently. A limit of two allows two nested containers and
a run of two present options inside them. A limit of zero still permits
scalars and absent options.

`fromPostcard` expects one value and rejects trailing data. For a known
sequence of messages, import `sersir_postcard/reader`, create a single
`reader(data, limits)`, and call `deserialize` with each message's schema
in order. Call `finishRead()` after the last value. `maxInputBytes` applies
to the entire slice and all messages share `maxTotalItems`. Discard the
cursor on failure.

[Compare the limits](https://github.com/gabbhack/sersir/blob/5b3984ab14894e2879903ced3c46c3feb0b72852/docs/limits.md#bound-a-decode)
or [look up a diagnostic](https://github.com/gabbhack/sersir/blob/5b3984ab14894e2879903ced3c46c3feb0b72852/docs/limits.md#find-the-failing-field).
