import std/assertions
import sersir_postcard, checkcalls
from boundarymodel import Reading
from sersir/protocol import invalidValue, trailingData, unsupportedValue, invalidSyntax

# Keep the adapter's initial state independent of the client module.
template default(t: typedesc[int]): int = 1
func default(t: typedesc[bool]): bool = true
func default(t: typedesc[seq[byte]]): seq[byte] = @[9'u8]

let input = [14'u8]
assert int(must(fromPostcard(input, Reading))) == 8
assert must(toPostcard(Reading(8))) == input
assert rejected(fromPostcard([128'u8], Reading)).kind == invalidSyntax
assert rejected(fromPostcard([14'u8, 8], Reading)).kind == trailingData
assert rejected(fromPostcardBorrowed([14'u8, 8], Reading)).kind == trailingData
try:
  let doc = fromPostcardBorrowed(input, Reading)
  assert int(doc.value) == 8 and toPostcard(doc) == input
except SerdeFailure as failure: panic diagnostic(failure).message

let read = rejected(fromPostcard([2'u8, 14, 0], seq[Reading]))
assert read.kind == invalidValue and read.path == "/1" and read.message == "zero on wire"
let write = rejected(toPostcard(@[Reading(8), Reading(0)]))
assert write.kind == invalidValue and write.path == "/1" and write.message == "empty reading"

let framed = @[99'u8, 2, 2, 195, 169, 3, 0, 193, 255, 99]
let wire = framed.toOpenArray(1, framed.len-2)
assert must(toPostcard(("é", @[0'u8, 193, 255]))) == wire
assert must(fromPostcard(wire, (string, seq[byte])))[0] == "é"
type Pair = tuple[name: TextSpan, payload: ByteSpan]
assert rejected(fromPostcard(wire, Pair)).kind == unsupportedValue
try:
  let doc = fromPostcardBorrowed(wire, Pair)
  let text = doc[doc.value.name]
  let data = doc[doc.value.payload]
  assert cast[uint](addr text[0]) == cast[uint](addr framed[3])
  assert cast[uint](addr data[0]) == cast[uint](addr framed[6])
  assert text == "é" and data == [0'u8, 193, 255]
  assert must(toPostcard(doc)) == wire
  assert rejected(toPostcard(doc.value)).kind == unsupportedValue
except SerdeFailure as failure: panic diagnostic(failure).message

when declared(PostcardReader) or declared(PostcardWriter) or declared(serde) or declared(beginSeq) or
    declared(closed) or declared(ssWriteFlag):
  {.error: "unexpected export from sersir_postcard".}
