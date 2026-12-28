<h1 align="center">
  <img src="assets/logo.svg" width="112" height="112" alt=""><br>
  Sersir Postcard
</h1>

<p align="center">Compact positional records for Nimony applications that share a schema.</p>
<p align="center">
  <a href="docs/guide.md">Get started</a> ·
  <a href="examples/README.md">Examples</a> ·
  <a href="https://gabbhack.github.io/sersir/postcard/">Documentation</a> ·
  <a href="https://gabbhack.github.io/sersir/api/sersir_postcard.html">API</a> ·
  <a href="llms.txt">llms.txt</a>
</p>

## Install

[Pnak](https://nimony.org/tools.html#pnak) installs the matching [Sersir core](https://github.com/gabbhack/sersir) with the adapter.
Use [Nimony 0.6.5](https://github.com/nim-lang/nimony/commit/e5cbbd7794d574cfa4be22057ba1f9c851d80b74) on Linux x86-64. In a new directory, run

```sh
echo 'requires "https://github.com/gabbhack/sersir_postcard"' >> app.nimble
pnak fetch
```

To try the 1.0 candidate before it reaches `main`, append `#release/1.0-work`
to the URL inside the quotes. If the project has a `pnak.nif` lockfile,
refresh it with `pnak pin` before `pnak fetch`.

## Try Postcard

Both peers must agree on field order and types. Rust Postcard uses a different wire format.
Save this as `example.nim` and run `nimony c -r example.nim`.

```nim
import std/syncio
import sersir, sersir_postcard

type Reading {.serde.} = object
  channel: uint16
  delta: int16
  label: string

let row = Reading(channel: 7, delta: -2, label: "OK")
try:
  let wire = toPostcard(row)
  let copy = fromPostcard(wire, Reading)
  echo copy.label, " (", wire.len, " bytes)"
except SerdeFailure as failure:
  let e = diagnostic(failure)
  echo e.path, ": ", e.message
```

Output: `OK (6 bytes)`

The bytes `03 07 03 02 4f 4b` encode the field count, channel, ZigZag delta, label length and `OK`. Version the schema outside the message.

## Go further

- [Borrowed fields](examples/borrowed.nim) · [Schema changes](examples/compatibility.nim) · [Variants](examples/variants.nim)
- [Wire format](docs/guide.md#wire-format) · [Schema compatibility](docs/guide.md#schema-compatibility) · [Decode limits](docs/guide.md#decode-limits)
- [Write a codec](https://github.com/gabbhack/sersir/blob/6b1db1d52961f87d4263f279b19a931cc18e9d8e/docs/codecs.md) · [Contributing](CONTRIBUTING.md)

[1.0.0-rc.1](CHANGELOG.md) · [Protocol 4](sersir_postcard.nimble) · [MIT](LICENSE)
