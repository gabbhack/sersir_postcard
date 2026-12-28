import std/[assertions, syncio]
import sersir, sersir_postcard

type
  Reading {.serde.} = object
    sensor: uint16
    celsius: int16
  Renamed {.serde.} = object
    device: uint16
    temperature: int16
  Unsigned {.serde.} = object
    sensor: uint16
    celsius: uint16

try:
  let data = toPostcard(Reading(sensor: 7, celsius: -12))

  # A rename leaves the positions and types intact.
  let same = fromPostcard(data, Renamed)
  assert same.device == 7 and same.temperature == -12
  assert toPostcard(same) == data

  # The field count still matches, so a change of signedness goes undetected.
  let wrong = fromPostcard(data, Unsigned)
  assert wrong.celsius == 23
  echo "Freezer ", same.device, ": ", same.temperature, " C read as ", wrong.celsius, " C"
except SerdeFailure as failure:
  panic diagnostic(failure).message
