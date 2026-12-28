# Contributing to Sersir Postcard

Use Nimony 0.6.5 at `e5cbbd77` and Nim 2.4.4 `nimpretty` on Linux x86-64.
Add a regression test for behavior changes. Each [example](examples/README.md)
and every `nim` code block in the docs runs on C and native.

## Verify

Check out the [pinned core](.github/workflows/ci.yml)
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
