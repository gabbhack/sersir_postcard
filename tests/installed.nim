## Standalone Postcard consumer compiled by pnak.sh without --path overrides.
import std/syncio
import sersir, sersir_postcard

when SersirProtocolVersion != 4:
  {.error: "Expected Sersir Protocol 4".}

type Record {.serde.} = object
  id: int
  ok: bool

# Independent Postcard wire: width=2, zigzag(42) = 84 (0x54), true = 0x01
let input = [2'u8, 84, 1]
try:
  let record = fromPostcard(input, Record)
  if record.id != 42 or not record.ok or toPostcard(record) != @[2'u8, 84, 1]:
    panic "unexpected record"
except SerdeFailure as failure: panic diagnostic(failure).message
echo "installed sersir_postcard OK"
