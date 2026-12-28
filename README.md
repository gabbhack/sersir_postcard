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

Use [Nimony 0.6.5](https://github.com/nim-lang/nimony/commit/e5cbbd7794d574cfa4be22057ba1f9c851d80b74) on Linux x86-64.
[Pnak](https://nimony.org/tools.html#pnak) fetches the matching [Sersir core](https://github.com/gabbhack/sersir) for you.
Until 1.0 reaches `main`, run these commands in a new directory.

```sh
echo 'requires "https://github.com/gabbhack/sersir_postcard#release/1.0-work"' >> app.nimble
pnak fetch
```

Once 1.0 is on `main`, use this in a new project instead.

```sh
echo 'requires "https://github.com/gabbhack/sersir_postcard"' >> app.nimble
pnak fetch
```

In an existing project, replace the previous requirement. If you have a
`pnak.nif` lockfile, run `pnak pin` before `pnak fetch`.

## Save a device setting

A controller and a device can share a compact record when they agree on field
order and types. **Rust Postcard uses a different wire format.**
Save this as `example.nim` and run `nimony c -r example.nim`.

```nim
import std/syncio
import sersir, sersir_postcard

type Schedule {.serde.} = object
  sensor: uint16
  intervalSec: uint16

try:
  let saved = toPostcard(Schedule(sensor: 7, intervalSec: 30))
  let plan = fromPostcard(saved, Schedule)
  echo "Poll sensor ", plan.sensor, " every ", plan.intervalSec, " seconds"
except SerdeFailure as failure:
  let err = diagnostic(failure)
  echo err.path, ": ", err.message
```

Output: `Poll sensor 7 every 30 seconds`

Postcard writes the fields in order. Swapping them here would silently
select sensor 30 and poll it every 7 seconds. [Keep a schema version](docs/guide.md#schema-compatibility)
in the file or transport header so the receiver can choose the right model.

## Go further

- [Send a command](docs/guide.md#read-and-write-a-record) · [Dispatch different commands](examples/variants.nim)
- [Forward a payload](examples/borrowed.nim) · [Set limits](docs/guide.md#decode-limits) · [Wire format](docs/guide.md#wire-format)
- [Write a codec](https://github.com/gabbhack/sersir/blob/66d8889b1f894bfc6b1b4cf3a4d27782850db401/docs/codecs.md) · [Contributing](CONTRIBUTING.md)

[1.0.0-rc.1](CHANGELOG.md) · [Protocol 4](sersir_postcard.nimble) · [MIT](LICENSE)
