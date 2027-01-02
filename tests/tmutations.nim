## Mutate a canonical frame. Owned and borrowed reads must agree, and
## accepted frames must have exactly one encoding under this schema.
import std/assertions
import sersir, sersir_postcard, checkcalls

type
  Owned = tuple[key: string, data: seq[byte], counts: seq[uint64], ready: bool]
  View = tuple[key: TextSpan, data: ByteSpan, counts: seq[uint64], ready: bool]

proc check(input: openArray[byte]): bool =
  try:
    let value = fromPostcard(input, Owned)
    let doc = must(fromPostcardBorrowed(input, View))
    assert must(toPostcard(value)) == input
    assert must(toPostcard(doc)) == input
    result = true
  except SerdeFailure as failure:
    let owned = diagnostic(failure)
    let view = rejected(fromPostcardBorrowed(input, View))
    assert view.kind == owned.kind and view.path == owned.path
    result = false

let seed = [4'u8, 2, 206, 187, 2, 0, 255, 2, 127, 128, 1, 1]
assert check(seed)
var accepted, rejectedInputs = 0
for i in 0 ..< seed.len:
  for b in 0 .. 255:
    if byte(b) == seed[i]: continue
    var input = seed
    input[i] = byte(b)
    if check(input): inc accepted
    else: inc rejectedInputs
assert accepted > 0 and rejectedInputs > 0
