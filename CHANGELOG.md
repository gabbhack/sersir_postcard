# Changelog

## 1.0.0-rc.2

- Document how to [read consecutive messages with one cursor](docs/guide.md#limit-device-messages).
  `maxInputBytes` applies to the entire input slice. All messages share
  the same `maxTotalItems` budget. The wire format is unchanged.

## 1.0.0-rc.1

- [Read and write positional records](docs/guide.md) with a shared schema.
- [Check compatibility](docs/guide.md#schema-compatibility) before exchanging
  messages. Sersir Postcard and Rust Postcard use different wire formats.
- [Try the examples](examples/README.md) for variants and borrowed payloads.
