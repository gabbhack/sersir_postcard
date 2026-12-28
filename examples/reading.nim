import std/[assertions, syncio]
import sersir, sersir_postcard

type Reading {.serde.} = object
  sensor: uint16
  celsius: int16

try:
  let data = toPostcard(Reading(sensor: 7, celsius: -12))
  let reading = fromPostcard(data, Reading)
  assert reading.sensor == 7 and reading.celsius == -12
  if reading.celsius > -18:
    echo "Freezer ", reading.sensor, " is too warm at ", reading.celsius, " C"
except SerdeFailure as failure:
  panic diagnostic(failure).message
