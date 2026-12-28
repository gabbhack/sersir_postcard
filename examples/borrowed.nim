import std/[assertions, syncio]
import sersir_postcard

type Packet = tuple[label: TextSpan, samples: ByteSpan]
let input = [2'u8, 2, 79, 75, 3, 0, 255, 13]

# Keep Postcard's total item limit when narrowing the byte limits.
var limits = DefaultPostcardLimits
limits.maxInputBytes = 64
limits.maxStringBytes = 8
limits.maxBinaryBytes = 32
try:
  let doc = fromPostcardBorrowed(input, Packet, limits)
  assert doc[doc.value.label] == "OK"
  assert doc[doc.value.samples] == [0'u8, 255, 13]
  var output = newSeqOfCap[byte](64)
  toPostcardInto(output, doc)
  assert output == input
  echo "Forwarded ", doc[doc.value.samples].len, " sample bytes"
except SerdeFailure as failure:
  panic diagnostic(failure).message
