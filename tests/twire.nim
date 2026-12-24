import std/[assertions, opt]
import sersir, sersir_postcard, checkcalls

template vector(x, T, bytes: untyped) {.untyped.} =
  block:
    assert must(toPostcard(x)) == bytes
    assert must(fromPostcard(bytes, T)) == x

# Signedness is supplied by the schema. Identical bytes can name different values.
vector(0, int, [0'u8])
vector(-1, int, [1'u8])
vector(1'u64, uint64, [1'u8])
vector(-64, int, [127'u8])
vector(64, int, [128'u8, 1])
vector(-65, int, [129'u8, 1])
vector(300'u16, uint16, [172'u8, 2])
vector(255'u8, byte, [255'u8, 1])
vector(high(uint64), uint64, [255'u8, 255, 255, 255, 255, 255, 255, 255, 255, 1])
vector(low(int64), int64, [255'u8, 255, 255, 255, 255, 255, 255, 255, 255, 1])
vector(high(int64), int64, [254'u8, 255, 255, 255, 255, 255, 255, 255, 255, 1])
vector(1.25'f32, float32, [0'u8, 0, 160, 63])
vector(-2.5'f64, float64, [0'u8, 0, 0, 0, 0, 0, 4, 192])
vector(Inf, float64, [0'u8, 0, 0, 0, 0, 0, 240, 127])
vector("λ\0", string, [3'u8, 206, 187, 0])
vector([0'u8, 255], array[2, byte], [2'u8, 0, 255, 1])
vector(@[0'u8, 255], seq[byte], [2'u8, 0, 255])
vector(true, bool, [1'u8])
vector(false, bool, [0'u8])
assert must(toPostcard(some(none[int]()))) == @[1'u8, 0]
assert must(fromPostcard([1'u8, 0], Opt[Opt[int]])).get(some(0)).isNone

template fails(bytes, T, kindExpected: untyped) {.untyped.} =
  block:
    let error = rejected(fromPostcard(bytes, T))
    assert error.kind == kindExpected, error.message

fails([128'u8], uint64, invalidSyntax)
fails([128'u8, 0], uint64, invalidSyntax)
fails([255'u8, 128, 0], uint64, invalidSyntax)
fails([255'u8, 255, 255, 255, 255, 255, 255, 255, 255, 2], uint64, outOfRange)
fails([128'u8, 128, 128, 128, 128, 128, 128, 128, 128, 128, 1], uint64, outOfRange)
fails([128'u8, 2], byte, outOfRange)
fails([129'u8, 2], int8, outOfRange)
fails([2'u8], bool, invalidValue)
fails([255'u8], Opt[string], invalidValue)
fails([1'u8, 0, 0], Opt[bool], trailingData)
fails([130'u8, 0, 65, 66], string, invalidSyntax)
fails([2'u8, 192, 128], string, invalidSyntax)
fails([3'u8, 237, 160, 128], string, invalidSyntax)
assert rejected(toPostcard("\xc0\x80")).kind == invalidValue
fails([255'u8, 255, 255, 255, 255, 255, 255, 255, 255, 1], seq[byte], outOfRange)
fails([255'u8, 255, 255, 255, 255, 255, 255, 255, 127], string, invalidSyntax)

type Message = tuple[data: seq[byte], tags: seq[string], x: float32, y: float64, n: int, code: uint64]
let sample: Message = (@[0'u8, 255], @["α", "β"], 1.25'f32, -2.5, -32769, high(uint64))
let wire = must(toPostcard(sample))
assert must(fromPostcard(wire, Message)) == sample
for i in 0 ..< wire.len:
  let prefix = wire.toOpenArray(0, i-1)
  fails(prefix, Message, invalidSyntax)

# Reuse a distinct buffer, including the borrowed document path.
var output = @[13'u8, 24, 27]
try:
  toPostcardInto(output, 1'u64)
  assert output == @[1'u8]
  let doc = fromPostcardBorrowed([2'u8, 31, 32], ByteSpan)
  toPostcardInto(output, doc)
  assert output == @[2'u8, 31, 32]
except SerdeFailure: assert false
try:
  toPostcardInto(output, "\xc0\x80")
  assert false
except SerdeFailure:
  assert output.len == 0
