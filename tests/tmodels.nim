import std/[assertions, opt, tables]
import sersir, sersir/maps, sersir_postcard, checkcalls

type
  Id {.serde(transparent).} = object
    raw: uint
  Header = object
    id: Id
  Event[T] {.serde.} = object
    case
    of Pending: discard
    of Ready: data: T
  Envelope[T] {.serde.} = object
    header {.flatten.}: Header
    event: Event[T]
    note {.renamed("a/~").}: string

let wire = @[3'u8, 7, 2, 1, 83, 1, 120]
try:
  let row = fromPostcard(wire, Envelope[int])
  assert row.header.id.raw == 7 and row.note == "x"
  case row.event
  of Ready(data): assert data == -42
  else: assert false
  assert toPostcard(row) == wire
except SerdeFailure as failure: panic diagnostic(failure).message
assert must(toPostcard(Event[int].Pending())) == @[0'u8, 0]
assert rejected(fromPostcard([0'u8], Envelope[int])).kind == invalidValue
let badTag = rejected(fromPostcard([3'u8, 7, 4, 0, 0], Envelope[int]))
assert badTag.kind == invalidValue and badTag.path == "/event"
let badField = rejected(fromPostcard([3'u8, 7, 2, 1, 128, 2, 0], Envelope[int8]))
assert badField.kind == outOfRange and badField.path == "/event/Ready/data"
let badText = rejected(fromPostcard([3'u8, 7, 0, 0, 1, 255], Envelope[int]))
assert badText.kind == invalidSyntax and badText.path == "/a~1~0"

type
  Job = object
    id: uint
    case ok: bool
    of true: message: string
    else: discard
  Inferred {.serde.} = object
    case ok {.untagged.}: bool
    of true: message: string
    else: discard

deriveSerde(Job)
let job = Job(id: 5, ok: true, message: "x")
assert must(toPostcard(job)) == @[1'u8, 2, 5, 1, 120]
assert must(fromPostcard([1'u8, 2, 5, 1, 120], Job)).message == "x"
assert must(toPostcard(Job(id: 1, ok: false))) == @[0'u8, 1, 1]
assert rejected(toPostcard(Inferred(ok: false))).kind == unsupportedValue
assert rejected(fromPostcard([0'u8], Inferred)).kind == unsupportedValue

let stringKeys = rejected(fromPostcard([2'u8, 1, 65, 0, 1, 65, 1], Table[string, bool]))
assert stringKeys.kind == duplicateField and stringKeys.path == "/1/key"
let badValue = rejected(fromPostcard([1'u8, 1, 65, 2], Table[string, bool]))
assert badValue.kind == invalidValue and badValue.path == "/0/value"

# Recursive transparent wrappers rely on readPresence consuming a real flag.
type Chain {.serde(transparent).} = ref object
  next: Opt[Chain]

var chain = newSeq[byte](129)
for i in 0 ..< 128: chain[i] = 1
assert must(toPostcard(must(fromPostcard(chain, Chain)))) == chain
chain[128] = 1
chain.add 0'u8
assert rejected(fromPostcard(chain, Chain)).kind == outOfRange
