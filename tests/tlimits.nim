import std/[assertions, tables]
import sersir, sersir/maps, sersir_postcard, checkcalls

type Record {.serde.} = object
  title: string
  values: seq[int]
  data: seq[byte]

let input = [3'u8, 2, 206, 187, 2, 0, 1, 1, 255]
let exact = DecodeLimits(maxDepth: 2, maxItems: 3, maxTotalItems: 5, maxStringBytes: 2,
    maxBinaryBytes: 1, maxInputBytes: input.len)
assert must(fromPostcard(input, Record, exact)).title == "λ"
assert rejected(fromPostcard(input, Record, DecodeLimits(maxItems: -1))).kind == invalidValue

template limit(policy, expectedPath: untyped) {.untyped.} =
  block:
    let error = rejected(fromPostcard(input, Record, policy))
    assert error.kind == outOfRange and error.path == expectedPath

limit(DecodeLimits(maxDepth: 1), "/values")
limit(DecodeLimits(maxItems: 2), "")
limit(DecodeLimits(maxTotalItems: 4), "/values")
limit(DecodeLimits(maxStringBytes: 1), "/title")
limit(DecodeLimits(maxBinaryBytes: 0), "/data")
limit(DecodeLimits(maxInputBytes: input.len-1), "")

let zero = DecodeLimits(maxItems: 0, maxBinaryBytes: 0, maxStringBytes: 0)
assert must(fromPostcard([0'u8], seq[byte], zero)).len == 0
assert must(fromPostcard([0'u8], seq[int], zero)).len == 0
assert must(fromPostcard([0'u8], string, zero)).len == 0
assert rejected(fromPostcard([1'u8, 0], seq[int], zero)).kind == outOfRange
assert rejected(fromPostcard([1'u8, 0, 0], Table[int, int], zero)).kind == outOfRange
assert rejected(fromPostcardBorrowed([1'u8, 0], TextSpan, zero)).kind == outOfRange
assert rejected(fromPostcardBorrowed([1'u8, 0], ByteSpan, zero)).kind == outOfRange
assert rejected(fromPostcard([193'u8, 132, 61], seq[int])).kind == outOfRange
assert rejected(fromPostcard([193'u8, 132, 61], seq[int], DecodeLimits())).kind == invalidSyntax
