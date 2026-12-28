# Postcard examples

Run from the `sersir_postcard` repository root with Nimony 0.6.5 and the
Sersir core checked out at `../sersir`.

```sh
nimony c -r --path:src --path:../sersir/src examples/reading.nim
```

Each file runs independently. Replace `reading.nim` with any file below.
Use `n` in place of `c` for the native backend.

| Example | What it shows |
| --- | --- |
| [reading.nim](reading.nim) | Check the exact six bytes of a sensor reading. |
| [borrowed.nim](borrowed.nim) | Read text and binary spans with limits, then reuse a separate output buffer. |
| [compatibility.nim](compatibility.nim) | See how a rename preserves the bytes and signedness changes their meaning. |
| [variants.nim](variants.nim) | Inspect the constructor index and payload width of a native sum. |

[Postcard guide](../docs/guide.md) · [Package overview](../README.md)
