# Changelog

## Unreleased

- Require Sersir Protocol 3. Upgrade the core and adapter together. Live
  cursors and writers are move-only. The wire representation is unchanged.
- Add `toPostcardInto` for owned and borrowed values. Use explicit
  ZigZag arithmetic and checked container sizes.

## 1.0.0-rc

- Add an MIT license and a Pnak manifest that pulls in Sersir.

- Add a Protocol 2 positional adapter for Nimony with dense records, sums,
  native maps, canonical varints and explicit option flags.
- Support owned and borrowed decoding with checked UTF-8, strict message
  framing, structured errors and configurable resource limits.
