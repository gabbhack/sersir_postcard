import std/[assertions, syncio]
import sersir, sersir_postcard

type Event {.serde.} = object
  case
  of Idle: discard
  of Change: delta: int16

try:
  # Each constructor has a signed index followed by a record of active fields.
  let idle = toPostcard(Event.Idle())
  let change = toPostcard(Event.Change(delta: -2))
  assert idle == [0'u8, 0]
  assert change == [2'u8, 1, 3]
  case fromPostcard(change, Event)
  of Change(delta):
    assert delta == -2
    echo "Change carries delta ", delta
  of Idle(): panic "expected a change"
except SerdeFailure as failure:
  panic diagnostic(failure).message
