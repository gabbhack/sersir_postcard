# Changelog

## 1.0.0-rc.1 · Protocol 4

- Add [the Postcard guide](docs/guide.md), [llms.txt](llms.txt) and
  [runnable examples](examples/README.md) for byte layouts, borrowed
  payloads, schema compatibility and variants.
- Require Sersir Protocol 4 (`PositionalLayout`, `PositionalField`, `{.framedPresence.}`).
  Named-only schemas (`tag`/`content`, `untagged`, `omitNone`, `skipSerializeIf`) and
  `KindReader` codecs are statically rejected at specialization time.
- Adopt shared `sersir/binary.takeBytes` length-check helper while keeping Postcard
  cursor, varint decoding and `DefaultPostcardLimits` separate.
- Add standalone Pnak verification (`tests/pnak.sh`, `tests/installed.nim`) and
  pinned CI step.

## Historical pre-1.0 · Protocol 3 (superseded)

- Require Sersir Protocol 3. Upgrade the core and adapter together. Live
  cursors and writers are move-only. The wire representation is unchanged.
- Add `toPostcardInto` for owned and borrowed values. Use explicit
  ZigZag arithmetic and checked container sizes.

## Historical 1.0.0-rc · Protocol 2 (superseded)

- Add an MIT license and a Pnak manifest that pulls in Sersir.

- Add a Protocol 2 positional adapter for Nimony with dense records, sums,
  native maps, canonical varints and explicit option flags.
- Support owned and borrowed decoding with checked UTF-8, strict message
  framing, structured errors and configurable resource limits.
