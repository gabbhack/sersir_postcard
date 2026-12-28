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

## Read and write a record

Save the example above as `example.nim`. With [Nimony and Pnak](https://github.com/gabbhack/sersir/blob/96204f2361a50448ca4532f968c076cedda4f55a/docs/compiler.md)
installed, run these commands in a new directory for the 1.0 release candidate.

```sh
echo 'requires "https://github.com/gabbhack/sersir_postcard#release/1.0-work"' >> app.nimble
pnak fetch
nimony c -r example.nim
```

Once 1.0 reaches `main`, omit `#release/1.0-work`. See [installation](../README.md#install)
for an existing project.

The controller and device share the `SetFan` definition.
**Rust Postcard uses a different wire format.**

`toPostcard` writes the active field count followed by `fan` and `rpm`.
The receiver uses the field order and types in `SetFan`. `fromPostcard`
requires one complete value. Truncation, a mismatched field count and
trailing data all fail.

To handle different commands on one channel, see how
[variants.nim](../examples/variants.nim) distinguishes `Stop` from `SetSpeed`.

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

A `transparent` wrapper forwards its one value. A `flatten` field
contributes its children to the parent record. A symmetric skip removes
the slot. The compiler rejects layouts that need field names, including
internal or adjacent tags, untagged inference, directional skips and
conditional omission.

A [custom codec](https://github.com/gabbhack/sersir/blob/96204f2361a50448ca4532f968c076cedda4f55a/docs/codecs.md) must read or write one complete
value. Even an empty record occupies one byte. The reader uses that
minimum to reject impossible container lengths before decoding children.

## Borrow payloads and reuse output

A gateway can read the target model and forward a matching update without
copying the payload into a new object.

```nim
import std/syncio
import sersir_postcard

type Chunk = tuple[model: TextSpan, payload: ByteSpan]
var output = newSeqOfCap[byte](4096)

try:
  let input = toPostcard((model: "fan-v2", payload: @[1'u8, 4, 2]))
  let doc = fromPostcardBorrowed(input, Chunk)
  if doc[doc.value.model] == "fan-v2":
    toPostcardInto(output, doc)
    echo "Queued fan-v2 update"
except SerdeFailure as failure:
  panic diagnostic(failure).message
```

Output: `Queued fan-v2 update`

Borrowing is experimental. Keep the input stable and the document by
value. Resolve each `TextSpan` or `ByteSpan` on its original document.
For a result that outlives the input, use `fromPostcard` with owned fields.
Inside a codec, `readChars` and `readByteSlice` offer temporary access
within a callback.

Pass a whole document or an owned value to `toPostcardInto`. Use a
separate `seq[byte]` and send its contents before the next write.
A `SerdeFailure` leaves the output empty and reusable.
[borrowed.nim](../examples/borrowed.nim) also caps the size of each update.

## Decode limits

Limit device names to eight UTF-8 bytes. The message carries positions,
but the diagnostic can still tell you which field failed.

```nim
import std/syncio
import sersir, sersir_postcard

type Device {.serde.} = object
  name: string

var limits = DefaultPostcardLimits
limits.maxInputBytes = 256
limits.maxStringBytes = 8

try:
  let data = toPostcard(Device(name: "fan-upstairs"))
  discard fromPostcard(data, Device, limits)
except SerdeFailure as failure:
  let err = diagnostic(failure)
  echo err.path, ": ", err.message
```

Output: `/name: length exceeds limit`

Both readers use `DefaultPostcardLimits`. **Copy it before tightening a
limit.** A fresh `DecodeLimits()` removes the default ceiling of 1,000,000
total items.

| Limit | Default | Scope |
| --- | --- | --- |
| `maxDepth` | 128 | Simultaneously open records, maps and sequences |
| `maxItems` | `high(int)` | Fields, pairs or elements per container |
| `maxTotalItems` | 1,000,000 | Sum of all container counts |
| `maxInputBytes` | `high(int)` | Entire message |
| `maxStringBytes` | `high(int)` | Each UTF-8 string, including a borrowed one |
| `maxBinaryBytes` | `high(int)` | Each raw binary payload, including a borrowed one |

Limits are inclusive. Zero permits zero. Negative limits raise `invalidValue`
and exceeding a budget raises `outOfRange`. Both reader and writer enforce
hard ceilings of 128 open containers and 128 consecutive present option flags.

Use `diagnostic(failure).kind` to decide which errors to handle. Keep the
path and message for logs. [Run more examples](../examples/README.md).
