import std/[assertions, syncio]
import sersir, sersir_postcard

type Update[Name, Data] {.serde.} = object
  model: Name
  payload: Data

# Keep Postcard's default item budget while limiting each update.
var limits = DefaultPostcardLimits
limits.maxInputBytes = 8192
limits.maxStringBytes = 32
limits.maxBinaryBytes = 4096

try:
  let update = Update[string, seq[byte]](model: "fan-v2", payload: @[1'u8, 4, 2])
  let input = toPostcard(update)
  let doc = fromPostcardBorrowed(input, Update[TextSpan, ByteSpan], limits)

  # The gateway forwards updates only to devices of the matching model.
  if doc[doc.value.model] == "fan-v2":
    var output = newSeqOfCap[byte](8192)
    toPostcardInto(output, doc)
    assert output == input
    echo "Forwarded the fan-v2 update"
except SerdeFailure as failure:
  panic diagnostic(failure).message
