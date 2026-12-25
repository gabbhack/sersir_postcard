## S14 / A39 Postcard boundary tests: exact length boundary, 1-byte truncation,
## budget exhaustion, and borrowed slice lifetime preservation.
import std/[assertions, opt, tables]
import sersir, sersir/[binary, maps], sersir_postcard

template expectErr(body: untyped; expectedKind: ErrorKind; expectedPath, expectedMsg: string) =
  var failed = false
  try:
    discard body
  except SerdeFailure as e:
    let d = diagnostic(e)
    assert d.kind == expectedKind, "kind=" & $d.kind & " msg=" & d.message
    assert d.path == expectedPath, "path=" & d.path
    assert d.message == expectedMsg, "msg=" & d.message
    failed = true
  assert failed, "expected error: " & expectedMsg

type
  BorrowedPair {.serde.} = object
    text: TextSpan
    raw: ByteSpan
  OwnedPair {.serde.} = object
    text: string
    raw: seq[byte]

# 1. Exact boundary: owned & borrowed bytes/strings/containers.
try:
  let binExact = [4'u8, 1, 2, 3, 4]
  assert fromPostcard(binExact, seq[byte], DecodeLimits(maxBinaryBytes: 4)) == @[1'u8, 2, 3, 4]
  let binDoc = fromPostcardBorrowed(binExact, ByteSpan, DecodeLimits(maxBinaryBytes: 4))
  assert binDoc[binDoc.value] == [1'u8, 2, 3, 4]

  let strExact = [4'u8, byte('a'), byte('b'), byte('c'), byte('d')]
  assert fromPostcard(strExact, string, DecodeLimits(maxStringBytes: 4)) == "abcd"
  let strDoc = fromPostcardBorrowed(strExact, TextSpan, DecodeLimits(maxStringBytes: 4))
  assert strDoc[strDoc.value] == ['a', 'b', 'c', 'd']

  let emptyBin = [0'u8]
  assert fromPostcard(emptyBin, seq[byte], DecodeLimits(maxBinaryBytes: 0)).len == 0
  let emptyDoc = fromPostcardBorrowed(emptyBin, ByteSpan, DecodeLimits(maxBinaryBytes: 0))
  assert emptyDoc[emptyDoc.value].len == 0

  let pairWire = toPostcard(OwnedPair(text: "ok", raw: @[0xaa'u8, 0xbb]))
  let pairDoc = fromPostcardBorrowed(pairWire, BorrowedPair, DecodeLimits(maxInputBytes: pairWire.len))
  assert pairDoc[pairDoc.value.text] == ['o', 'k']
  assert pairDoc[pairDoc.value.raw] == [0xaa'u8, 0xbb]

  let arrExact = [3'u8, 2, 4, 6]
  assert fromPostcard(arrExact, seq[int], DecodeLimits(maxItems: 3, maxTotalItems: 3)) == @[1, 2, 3]
  let mapExact = [2'u8, 1, byte('a'), 2, 1, byte('b'), 4]
  let tab = fromPostcard(mapExact, Table[string, int], DecodeLimits(maxItems: 2, maxTotalItems: 2))
  assert tab.getOrDefault("a") == 1 and tab.getOrDefault("b") == 2
except SerdeFailure as e:
  panic diagnostic(e).message

# 2. Truncation by 1 byte on every binary/text/container/scalar boundary.
expectErr(fromPostcard([4'u8, 1, 2, 3], seq[byte]), invalidSyntax, "", "range outside input")
expectErr(fromPostcardBorrowed([4'u8, 1, 2, 3], ByteSpan), invalidSyntax, "", "range outside input")
expectErr(fromPostcard([4'u8, byte('a'), byte('b'), byte('c')], string), invalidSyntax, "", "range outside input")
expectErr(fromPostcardBorrowed([4'u8, byte('a'), byte('b'), byte('c')], TextSpan), invalidSyntax, "", "range outside input")
expectErr(fromPostcard([3'u8, 2, 4], seq[int]), invalidSyntax, "", "truncated container")
expectErr(fromPostcard([2'u8, 1, byte('a'), 2], Table[string, int]), invalidSyntax, "", "truncated container")
expectErr(fromPostcard(newSeq[byte](0), int), invalidSyntax, "", "truncated input")

# 3. Invalid UTF-8 at exact boundary.
expectErr(fromPostcard([2'u8, byte('a'), 0xff'u8], string), invalidSyntax, "", "invalid UTF-8")
expectErr(fromPostcardBorrowed([2'u8, byte('a'), 0xff'u8], TextSpan), invalidSyntax, "", "invalid UTF-8")

# 4. Budget exhaustion preserves exact outOfRange diagnostics.
expectErr(fromPostcard([4'u8, 1, 2, 3, 4], seq[byte], DecodeLimits(maxInputBytes: 4)),
    outOfRange, "", "input too large")
expectErr(fromPostcard([4'u8, 1, 2, 3, 4], seq[byte], DecodeLimits(maxBinaryBytes: 3)),
    outOfRange, "", "length exceeds limit")
expectErr(fromPostcard([4'u8, byte('a'), byte('b'), byte('c'), byte('d')], string, DecodeLimits(maxStringBytes: 3)),
    outOfRange, "", "length exceeds limit")
expectErr(fromPostcard([3'u8, 2, 4, 6], seq[int], DecodeLimits(maxItems: 2)),
    outOfRange, "", "length exceeds limit")
expectErr(fromPostcard([2'u8, 2, 2, 4, 2, 6, 8], seq[seq[int]], DecodeLimits(maxTotalItems: 5)),
    outOfRange, "/1", "total item limit exceeded")
expectErr(fromPostcard([1'u8, 1, 2], seq[seq[int]], DecodeLimits(maxDepth: 1)),
    outOfRange, "/0", "container depth exceeded")

# 5. Consecutive transparent option flag chain (>128) rejected by Postcard's presence guard.
type Chain {.serde(transparent).} = ref object
  next: Opt[Chain]
var deepFlags: seq[byte] = @[]
for i in 0 .. 128: deepFlags.add 1'u8
deepFlags.add 0'u8
expectErr(fromPostcard(deepFlags, Chain), outOfRange, "", "too many consecutive option flags")
