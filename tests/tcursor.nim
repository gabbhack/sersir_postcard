## Keep both cursors live before reading: a template-local temporary would
## be gone (or overwritten by the second constructor) at the first access.
import std/assertions
import sersir, sersir_postcard/reader
import checkcalls

func makeBytes(): seq[byte] = @[4'u8]

proc check() {.raises: SerdeFailure.} =
  var first = reader([1'u8], DefaultPostcardLimits)
  var second = reader([2'u8], DefaultPostcardLimits)
  var literal = reader(@[3'u8])
  var returned = reader(makeBytes())
  var limited = reader(makeBytes(), DecodeLimits(maxInputBytes: 1))
  assert first.readUInt() == 1
  assert second.readUInt() == 2
  assert literal.readUInt() == 3
  assert returned.readUInt() == 4
  assert limited.readUInt() == 4

  # Two one-element sequences share the same item budget.
  let batch = [1'u8, 2, 1, 4]
  var limits = DefaultPostcardLimits
  limits.maxTotalItems = 2
  var exact = reader(batch, limits)
  assert deserialize(exact, seq[int]) == @[1]
  assert deserialize(exact, seq[int]) == @[2]
  exact.finishRead()

  limits.maxTotalItems = 1
  var short = reader(batch, limits)
  assert deserialize(short, seq[int]) == @[1]
  assert rejected(deserialize(short, seq[int])).kind == outOfRange
  assert rejected(fromPostcard(batch, seq[int])).kind == trailingData

try: check()
except SerdeFailure as failure: panic diagnostic(failure).message
