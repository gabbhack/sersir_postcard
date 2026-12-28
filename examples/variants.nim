import std/syncio
import sersir, sersir_postcard

type Command {.serde.} = object
  case
  of Stop: discard
  of SetSpeed: rpm: uint16

proc receive(data: openArray[byte]) {.raises: SerdeFailure.} =
  case fromPostcard(data, Command)
  of Stop():
    echo "Stop the fan"
  of SetSpeed(rpm):
    echo "Run the fan at ", rpm, " rpm"

try:
  receive(toPostcard(Command.SetSpeed(rpm: 1200)))
  receive(toPostcard(Command.Stop()))
except SerdeFailure as failure:
  panic diagnostic(failure).message
