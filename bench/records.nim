import sersir, sersir_postcard, measure

type Packet[T, B] {.serde.} = object
  id: int
  label: T
  data: B

const input = [3'u8, 14, 16, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112,
  16, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]

proc owned(): int =
  try:
    let row = fromPostcard(input, Packet[string, seq[byte]])
    result = row.id + row.label.len + row.data.len
  except SerdeFailure as failure: panic diagnostic(failure).message

proc borrowed(): int =
  try:
    let doc = fromPostcardBorrowed(input, Packet[TextSpan, ByteSpan])
    result = doc.value.id + doc[doc.value.label].len + doc[doc.value.data].len
  except SerdeFailure as failure: panic diagnostic(failure).message

if owned() != 39 or borrowed() != 39: panic "incorrect input"
measure("owned", 10000, owned)
measure("borrowed", 10000, borrowed, noAlloc = true)
