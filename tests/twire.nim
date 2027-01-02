import std/[assertions, opt]
import sersir, sersir/wirebits, sersir_postcard, checkcalls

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
vector(0x7fff_ffff_ffff_ffff'u64, uint64, [255'u8, 255, 255, 255, 255, 255, 255, 255, 127])
vector(0x8000_0000_0000_0000'u64, uint64, [128'u8, 128, 128, 128, 128, 128, 128, 128, 128, 1])
vector(high(uint64), uint64, [255'u8, 255, 255, 255, 255, 255, 255, 255, 255, 1])
vector(low(int64), int64, [255'u8, 255, 255, 255, 255, 255, 255, 255, 255, 1])
vector(high(int64), int64, [254'u8, 255, 255, 255, 255, 255, 255, 255, 255, 1])
vector(1.25'f32, float32, [0'u8, 0, 160, 63])
vector(-2.5'f64, float64, [0'u8, 0, 0, 0, 0, 0, 4, 192])
vector(Inf, float64, [0'u8, 0, 0, 0, 0, 0, 240, 127])

# Compare IEEE bits so distinct NaN payloads and signed zeros cannot collapse.
template floatVector(T, bits, bytes: untyped) {.untyped.} =
  block:
    assert must(toPostcard(fromBits(bits))) == bytes
    assert floatBits(must(fromPostcard(bytes, T))) == bits

floatVector(float32, 0x7fc0_0001'u32, [1'u8, 0, 192, 127])
floatVector(float32, 0xff80_0000'u32, [0'u8, 0, 128, 255])
floatVector(float32, 0x8000_0000'u32, [0'u8, 0, 0, 128])
floatVector(float64, 0x7ff8_0000_0000_0001'u64, [1'u8, 0, 0, 0, 0, 0, 248, 127])
floatVector(float64, 0xfff0_0000_0000_0000'u64, [0'u8, 0, 0, 0, 0, 0, 240, 255])
floatVector(float64, 0x8000_0000_0000_0000'u64, [0'u8, 0, 0, 0, 0, 0, 0, 128])

type Empty {.serde.} = object
let empty: array[0, int] = []
assert must(toPostcard(Empty())) == [0'u8]
discard must(fromPostcard([0'u8], Empty))
assert must(toPostcard(empty)) == [0'u8]
assert must(fromPostcard([0'u8], array[0, int])).len == 0
vector("\xf4\x8f\xbf\xbf", string, [4'u8, 244, 143, 191, 191])
vector("", string, [0'u8])
vector(newSeq[byte](0), seq[byte], [0'u8])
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
fails([128'u8, 128, 128, 128, 128, 128, 128, 128, 128, 0], uint64, invalidSyntax)
fails([128'u8, 2], byte, outOfRange)
fails([129'u8, 2], int8, outOfRange)
fails([2'u8], bool, invalidValue)
fails([255'u8], Opt[string], invalidValue)
fails([1'u8, 0, 0], Opt[bool], trailingData)
fails([130'u8, 0, 65, 66], string, invalidSyntax)
fails([2'u8, 192, 128], string, invalidSyntax)
fails([3'u8, 237, 160, 128], string, invalidSyntax)
fails([4'u8, 244, 144, 128, 128], string, invalidSyntax)
assert rejected(toPostcard("\xf4\x90\x80\x80")).kind == invalidValue
assert rejected(toPostcard("\xc0\x80")).kind == invalidValue
fails([255'u8, 255, 255, 255, 255, 255, 255, 255, 255, 1], seq[byte], outOfRange)
fails([255'u8, 255, 255, 255, 255, 255, 255, 255, 127], string, invalidSyntax)

# Cross a varint boundary and grow the output while copying a payload.
var data = newSeq[byte](16384)
data[0] = 170
data[16383] = 255
let large = must(toPostcard(data))
assert large.len == 16387 and large.toOpenArray(0, 3) == [128'u8, 128, 1, 170]
assert must(fromPostcard(large, seq[byte])) == data

type Message = tuple[data: seq[byte], tags: seq[string], x: float32, y: float64, n: int, code: uint64]
let sample: Message = (@[0'u8, 255], @["α", "β"], 1.25'f32, -2.5, -32769, high(uint64))
let wire = must(toPostcard(sample))
assert must(fromPostcard(wire, Message)) == sample
for i in 0 ..< wire.len:
  let prefix = wire.toOpenArray(0, i-1)
  fails(prefix, Message, invalidSyntax)

# Reuse a distinct buffer, including the borrowed document path.
var output = newSeqOfCap[byte](128)
let storage = cast[uint](output.rawData)
try:
  toPostcardInto(output, 1'u64)
  assert output == @[1'u8]
  let doc = fromPostcardBorrowed([2'u8, 31, 32], ByteSpan)
  toPostcardInto(output, doc)
  assert output == @[2'u8, 31, 32]
except SerdeFailure: assert false

template failWithBuffer(value: untyped) =
  block:
    try:
      toPostcardInto(output, value)
      panic "expected invalidValue"
    except SerdeFailure as failure:
      assert diagnostic(failure).kind == invalidValue
      assert output.len == 0 and cast[uint](output.rawData) == storage, "output storage was lost"

failWithBuffer(("ok", "\xc0\x80"))
let short = [1'u8]
let raw = must(span([1'u8, 2], 1, 1))
let text = must(span("ab".toOpenArray(), 1, 1))
failWithBuffer(borrowed(short, raw))
failWithBuffer(borrowed(short, text))
