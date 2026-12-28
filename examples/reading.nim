import std/[assertions, syncio]
import sersir, sersir_postcard

type Reading {.serde.} = object
  channel: uint16
  delta: int16
  label: string

let row = Reading(channel: 7, delta: -2, label: "OK")
try:
  let wire = toPostcard(row)
  # Width, channel, ZigZag delta, label length and two UTF-8 bytes.
  assert wire == [3'u8, 7, 3, 2, 79, 75]
  let copy = fromPostcard(wire, Reading)
  assert copy.channel == 7 and copy.delta == -2 and copy.label == "OK"
  echo "Channel ", copy.channel, " changed by ", copy.delta, " (", wire.len, " bytes)"
except SerdeFailure as failure:
  panic diagnostic(failure).message
