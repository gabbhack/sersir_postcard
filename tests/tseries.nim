import std/assertions
import sersir, sersir/series
import sersir_postcard/[reader, writer]
import checkcalls

proc firstChar(data: openArray[char]): uint {.raises: SerdeFailure.} =
  if data.len == 0: reject(invalidValue, "empty text")
  result = cast[uint](addr data[0])

proc firstByte(data: openArray[byte]): uint {.raises: SerdeFailure.} =
  if data.len == 0: reject(invalidValue, "empty payload")
  result = cast[uint](addr data[0])

proc produce(n: var int): int {.raises: SerdeFailure.} =
  inc n
  result = n

proc consume(n: var int; item: sink int) {.raises: SerdeFailure.} = n += item

proc run() {.raises: SerdeFailure.} =
  var count = 0
  var s = writer()
  s.writeSeries(1000, count, produce)
  let wire = s.finishWrite()
  assert wire[0] == 232 and wire[1] == 7
  var sum = 0
  var d = reader(wire)
  assert d.readSeries(int, sum, consume) == 1000 and sum == 500500
  d.finishRead()

  let slices = [2'u8, 1, 120, 1, 255]
  var state = reader(slices)
  assert state.openSeq().exactSize() == 2 and state.position == 1
  assert state.nextElement(ElementPosition(0), ExactCount(length: 2))
  assert state.readChars(firstChar) == cast[uint](addr slices[2])
  assert state.nextElement(ElementPosition(1), ExactCount(length: 2))
  assert state.readByteSlice(firstByte) == cast[uint](addr slices[4])
  assert not state.nextElement(ElementPosition(2), ExactCount(length: 2))
  state.closeSeq()
  state.finishRead()

  var nested = writer()
  for i in 0 ..< 128: nested.beginSeq(1)
  try:
    nested.beginSeq(0)
    panic "expected writer depth limit"
  except SerdeFailure as failure: assert diagnostic(failure).kind == outOfRange
  assert rejected(nested.finishWrite()).kind == invalidValue
  var input = newSeq[byte](129)
  for i in 0 ..< 128: input[i] = 1
  var deep = reader(input, DecodeLimits(maxDepth: 1000))
  for i in 0 ..< 128: assert deep.openSeq().exactSize() == 1
  assert rejected(deep.openSeq()).kind == outOfRange

try: run()
except SerdeFailure as failure: panic diagnostic(failure).message
