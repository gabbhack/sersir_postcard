# Postcard guide

Sersir Postcard is a compact positional format. Use it when both peers
share a schema. **Rust Postcard uses a different wire format.**

Import `sersir` for model annotations and `sersir_postcard` for complete
messages. [Run the examples](../examples/README.md) from this repository.

## Read and write a record

In [reading.nim](../examples/reading.nim), `toPostcard(row)` returns a
`seq[byte]`. The entire reading occupies six bytes.

| Bytes in hex | Meaning |
| --- | --- |
| `03` | Three active fields |
| `07` | Channel 7 as `uint16` |
| `03` | Delta −2 as `int16` after ZigZag encoding |
| `02 4f 4b` | Two UTF-8 bytes spelling `OK` |

`fromPostcard(input, Reading)` uses the target type to interpret each
field. It requires exactly one complete value. Truncation, a mismatched
field count and trailing bytes all fail.

## Schema compatibility

**Version persisted data and network messages outside the record.** Put a
version in the transport header or file format. Select the corresponding
reader before decoding the payload, then convert the result to your current
model. Keep a byte fixture for each supported version.

| Change | Effect on existing data |
| --- | --- |
| Rename a record field | The bytes stay the same. Diagnostic paths can change. |
| Add or remove a field, even one with a default | The record width changes. An old message cannot fill a new slot. |
| Reorder fields or change a type | Decoding may succeed with different values. Width alone cannot detect this. |
| Reorder native sum constructors | The same index can select a different constructor. |
| Rename an enum member | Its encoded string changes unless you keep an explicit, stable wire name. |

[compatibility.nim](../examples/compatibility.nim) demonstrates a silent
change. The byte `03` means `-2` in a signed slot and `3` in an unsigned
one. Choose the signedness and field order when designing the schema.

## Wire format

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

[variants.nim](../examples/variants.nim) shows the bytes of a unit
constructor and a constructor with a payload. A `transparent` wrapper
forwards its one value. A `flatten` field contributes its children to the
parent record. A symmetric skip removes the slot. The compiler rejects
layouts that need field names, including internal or adjacent tags,
untagged inference, directional skips and conditional omission.

Custom codecs must consume or produce one complete value. Every value
occupies at least one byte, even an empty record. The reader uses that
minimum to reject impossible container lengths before decoding children.

## Borrow payloads and reuse output

[borrowed.nim](../examples/borrowed.nim) uses `fromPostcardBorrowed`
with `TextSpan` and `ByteSpan`. Keep the document by value and the input
stable. Resolve each span with its original document. Ordinary
`fromPostcard` expects owned fields. For temporary access in a
[custom codec](https://github.com/gabbhack/sersir/blob/f0f46962ba827d66211ffaa6cdc7bfa21dc7229b/docs/codecs.md), use
`readChars` or `readByteSlice` and consume the slice inside the callback.

Pass a whole borrowed document or an owned value to `toPostcardInto`.
Use a separate `seq[byte]` and consume the result before the next write.
A `SerdeFailure` leaves the output empty and reusable.

## Decode limits

Both readers use `DefaultPostcardLimits`. **Copy this value before tightening
a byte limit.** Starting with `DecodeLimits()` removes Postcard's default
ceiling of 1,000,000 total items.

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

Catch `SerdeFailure` and inspect `diagnostic(failure)` for the kind,
message and path. A path such as `/items/2/delta` uses schema names even
though the record carries only positions. See the [wire fixtures](../tests/twire.nim)
and [limit tests](../tests/tlimits.nim) for boundary cases.
