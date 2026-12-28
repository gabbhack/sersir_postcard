import std/[assertions, syncio]
import sersir, sersir_postcard

type
  Sample {.serde.} = object
    channel: uint16
    delta: int16
  Renamed {.serde.} = object
    sensor: uint16
    offset: int16
  Unsigned {.serde.} = object
    channel: uint16
    delta: uint16

let sample = Sample(channel: 7, delta: -2)
try:
  let wire = [2'u8, 7, 3]
  assert toPostcard(sample) == wire
  let renamed = fromPostcard(wire, Renamed)
  assert renamed.sensor == 7 and renamed.offset == -2
  assert toPostcard(renamed) == wire

  # The width still matches. Only the schema tells us how to read byte 3.
  let changed = fromPostcard(wire, Unsigned)
  assert changed.delta == 3
  echo "The same bytes decode as ", sample.delta, " signed or ", changed.delta, " unsigned"
except SerdeFailure as failure:
  panic diagnostic(failure).message
