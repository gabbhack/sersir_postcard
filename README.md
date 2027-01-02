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

Create a controller project in a new directory with
[Nimony and Pnak](https://github.com/gabbhack/sersir/blob/3df11abb53214a7825e2b059308e8761a2c6d20c/docs/compiler.md).

```sh
echo 'requires "https://github.com/gabbhack/sersir_postcard"' >> app.nimble
pnak fetch
```

## Save a device setting

The controller and sensor must agree on field order and types.
**Sersir Postcard cannot exchange messages with Rust Postcard.**

Save the polling schedule below as `example.nim`, then run `nimony c -r example.nim`.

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

- [Send a command](docs/guide.md#set-the-fan-speed) · [Dispatch different commands](examples/variants.nim)
- [Forward a payload](examples/borrowed.nim) · [Set limits](docs/guide.md#limit-device-messages) · [Wire format](docs/guide.md#wire-format)
- [Write a codec](https://github.com/gabbhack/sersir/blob/3df11abb53214a7825e2b059308e8761a2c6d20c/docs/codecs.md) · [Contributing](CONTRIBUTING.md)

[1.0.0-rc.3](CHANGELOG.md) · [Protocol 4](sersir_postcard.nimble) · [MIT](LICENSE)
