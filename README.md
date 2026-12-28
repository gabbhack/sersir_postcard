# sersir_postcard

**[1.0.0-rc.1](sersir_postcard.nimble)** · [MIT](LICENSE)

Compact positional binary records for [Sersir](https://github.com/gabbhack/sersir).
The reader uses the target schema to decode each value once. Fields have
no names on the wire. This Sersir dialect borrows ideas from Postcard.
Rust Postcard uses a different wire format.

## Install

With Nimony 0.6.5 (`e5cbbd77`), run in a new project directory:

```sh
echo 'requires "https://github.com/gabbhack/sersir_postcard"' >> app.nimble
pnak fetch
```

[Pnak](https://nimony.org/tools.html#pnak) fetches both `sersir_postcard` and the
[Sersir core](https://github.com/gabbhack/sersir) together. In an existing
project, add the dependency to its `.nimble` file instead. Refresh an existing
`pnak.nif` with `pnak pin` before `pnak fetch`.

Save the first example as `example.nim` and run `nimony c -r example.nim`.

## Send one record

```nim
import std/assertions
import sersir, sersir_postcard

type Reading {.serde.} = object
  channel: uint
  delta: int
  label: string

let wire = [3'u8, 7, 3, 2, 79, 75]
try:
  let row = fromPostcard(wire, Reading)
  assert row.channel == 7 and row.delta == -2 and row.label == "OK"
  assert toPostcard(row) == wire
  var output: seq[byte] = @[]
  toPostcardInto(output, row)
  assert output == wire
except SerdeFailure as failure:
  panic diagnostic(failure).message
```

`toPostcardInto` reuses a separate destination, also for borrowed documents.
A failed write leaves it empty. Never alias it with the input.

The first byte counts three fields. The next two encode channel 7 and
delta −2. The last three carry two bytes of UTF-8. Both peers must agree
on field order, types and variant order. Changing a name preserves bytes.
Changing a field type can silently change the meaning of the same bytes.
Version persistent schemas outside the message.

- `toPostcard(value)` returns a new `seq[byte]`.
- `fromPostcard(input, T, limits)` returns an owned `T`. The last argument
  is optional. Truncated input, trailing data and record width mismatches fail.
- Propagate `{.raises: SerdeFailure.}` or catch at the message boundary.
  `diagnostic(failure)` returns an owned kind, message and path such as
  `/items/2/delta`. Paths use schema names even though the bytes omit them.

## Read without copying payloads

```nim
import std/assertions
import sersir_postcard

type Pair = tuple[label: TextSpan, data: ByteSpan]
let input = [2'u8, 2, 79, 75, 2, 0, 255]
var limits = DefaultPostcardLimits
limits.maxInputBytes = 256
limits.maxStringBytes = 32
limits.maxBinaryBytes = 128
try:
  let doc = fromPostcardBorrowed(input, Pair, limits)
  assert doc[doc.value.label] == "OK"
  assert doc[doc.value.data] == [0'u8, 255]
  assert toPostcard(doc) == input
except SerdeFailure as failure:
  panic diagnostic(failure).message
```

`fromPostcardBorrowed` keeps a single read-only borrow of the input. Keep
the document by value and the buffer stable. Resolve spans only against
their own document. Pass the whole document when writing spans. An ordinary
owned reader rejects span fields. For temporary access in a codec use
`readChars` or `readByteSlice` with a callback. Never retain the slice.
See Sersir's [ownership rules](https://github.com/gabbhack/sersir/blob/main/docs/ownership.md)
for compiler limitations on nested borrows.

## Wire rules

| Type | Encoding |
|---|---|
| Unsigned integers and lengths | Shortest base-128 varint, low groups first. The high bit announces another byte. At most ten bytes, with only bit zero available in byte ten. |
| Signed integers | ZigZag then unsigned varint. The sequence 0, −1, 1, −2 maps to 0, 1, 2, 3. |
| `float32`, `float64` | IEEE 754 bits in little-endian order, including non-finite values. |
| `bool`, `Opt[T]` | One byte, 0 or 1. Only a present option adds a child. Nested options have separate flags. |
| `string`, `TextSpan`, `openArray[char]` | Byte length then valid UTF-8. |
| `seq[byte]`, `ByteSpan`, `openArray[byte]` | Byte length then raw bytes. A standalone `byte` uses an unsigned varint. |
| Other sequences, arrays, tuples | Element count then values. A fixed byte array uses individual varints. |
| `Table[K,V]` via `sersir/maps` | Pair count then alternating keys and values. Duplicate keys fail. Iteration order can vary. |
| Records | Active field count then fields in declaration order, base first. An empty record is one zero byte. |
| Native sums | Zero-based constructor index as a signed integer, then the payload record. |
| Explicit case objects | Active selectors in source order, then the record of remaining active fields. Enums use their UTF-8 names. |

`transparent` forwards a single value. `flatten` adds fields to the enclosing
record. Symmetric skips remove a slot. The compiler rejects layouts requiring
named fields when specializing the codec for Postcard. These include internal
or adjacent tags, untagged inference, directional skips and conditional omission.
A custom codec must consume exactly one complete value.
Every value occupies at least one byte.

## Limits

Both readers default to `DefaultPostcardLimits`. Copy it to tighten one
limit without resetting the rest. An explicit `DecodeLimits()` uses the
core defaults, including an unrestricted total item count.

| Setting | Default | Scope |
|---|---|---|
| `maxDepth` | 128 | Simultaneously open records, maps and sequences. Hard ceiling 128. |
| `maxItems` | `high(int)` | Fields, pairs or elements in one container. |
| `maxTotalItems` | 1,000,000 | Sum of all container counts in the message. |
| `maxInputBytes` | `high(int)` | Complete input slice. |
| `maxStringBytes` | `high(int)` | One UTF-8 string, including a borrowed string. |
| `maxBinaryBytes` | `high(int)` | One binary payload, including a borrowed slice. |

Set byte limits for your transport before decoding untrusted input.
A zero limit permits zero. Negative limits raise `invalidValue`. Exceeding a
limit raises `outOfRange` before traversing the container or copying a payload.
The writer and reader also reject more than 128 consecutive present option
flags, including in recursive transparent wrappers. The writer enforces the
same hard depth ceiling. Decode budgets do not apply to writes.

## Verify

For development, check out the [pinned core](.github/workflows/ci.yml)
beside this repository and run from the adapter root:

```sh
export SERSIR=../sersir NIMONY=../nimony/bin/nimony
"$SERSIR/tools/ci.sh" test .
"$SERSIR/tools/ci.sh" bench .  # manual only, on a stable host
```

The suite runs semantic checks, C and native in debug and release, and
negative borrow probes. [Conformance tests](tests/tconformance.nim)
cover Protocol 4 framing, maps and bytes. The optional cross-signedness
profile assumes a self-describing number. Here `01` means unsigned 1 or
signed −1 depending on the schema. [Wire fixtures](tests/twire.nim)
check both interpretations, numeric bounds, malformed lengths and truncation.
The release benchmark compares owned and borrowed fields and checks zero
allocations for the borrowed record.
