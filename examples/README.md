# Postcard examples

Copy [reading.nim](reading.nim) into an empty directory. With
[Nimony 0.6.5](https://github.com/nim-lang/nimony/commit/e5cbbd7794d574cfa4be22057ba1f9c851d80b74)
and Pnak on your path, run the following there.

```sh
echo 'requires "https://github.com/gabbhack/sersir_postcard#release/1.0-work"' >> app.nimble
pnak fetch
nimony c -r reading.nim
```

Each file runs on its own. Copy another example into the same directory
and replace `reading.nim` in the last command. Use `nimony n -r` for the
native backend. See [installation](../README.md#install) once 1.0 is on `main`.

| Example | What you'll do |
| --- | --- |
| [reading.nim](reading.nim) | Raise an alert when a temperature exceeds a threshold. |
| [variants.nim](variants.nim) | Handle a stop command and a speed change on one channel. |
| [compatibility.nim](compatibility.nim) | See which model changes silently alter a sensor reading. |
| [borrowed.nim](borrowed.nim) | Limit the size of an update and forward it to a device. |

[Postcard guide](../docs/guide.md) · [Schema compatibility](../docs/guide.md#schema-compatibility) · [Wire format](../docs/guide.md#wire-format)
