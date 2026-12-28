# Contributing to Sersir Postcard

Start with [the common checks](https://github.com/gabbhack/sersir/blob/64c126ab8d16b4ae1adf5ace8e842cd4d8725036/CONTRIBUTING.md#test-one-adapter).
For schema changes, exercise both the previous layout and the new layout
against the same frame.

[Conformance tests](tests/tconformance.nim) cover Protocol 4 framing, maps and bytes. The optional cross-signedness
profile assumes a self-describing number. Here `01` means unsigned 1 or
signed −1 depending on the schema. [Wire fixtures](tests/twire.nim)
check both interpretations, numeric bounds, malformed lengths and truncation.
The release benchmark compares owned and borrowed fields and checks zero
allocations for the borrowed record.
