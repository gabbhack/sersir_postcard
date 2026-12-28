## Schema-directed writer. Container lengths are known before their children.
{.feature: "staticContracts".}
import std/unicode
import sersir, sersir/binary
import sersir/wirebits
include boundary

type PostcardWriter* = object
  buf: seq[byte]
  depth, options: int
  case bound: bool
  of true: input: openArray[byte]
  else: discard

proc `=copy`(dest: var PostcardWriter; src: PostcardWriter) {.error.}
proc `=dup`(src: PostcardWriter): PostcardWriter {.error.}

func writer*(): PostcardWriter = PostcardWriter(bound: false)

template boundWriter(source: openArray[byte]): PostcardWriter = PostcardWriter(bound: true, input: source)

func writeBool*(s: var PostcardWriter; x: bool) =
  s.options = 0
  s.buf.add byte(ord(x))

func writePresence*(s: var PostcardWriter; present: bool) {.raises: SerdeFailure.} =
  presence(s.options, present)
  s.buf.add byte(ord(present))

func writeUInt*(s: var PostcardWriter; x: uint64) =
  s.options = 0
  var n = x
  while n >= 128:
    s.buf.add byte((n and 127) or 128)
    n = n shr 7
  s.buf.add byte(n)

func writeInt*(s: var PostcardWriter; x: int64) =
  # ZigZag in unsigned arithmetic, including low(int64).
  if x < 0: s.writeUInt((uint64(not x) shl 1) or 1'u64)
  else: s.writeUInt(uint64(x) shl 1)

func littleEndian(s: var PostcardWriter; bits: uint64; width: int) =
  s.options = 0
  for i in 0 ..< width:
    s.buf.add byte((bits shr (i * 8)) and 255)

func writeFloat*[F: SomeFloat](s: var PostcardWriter; x: F) =
  when F is float32: s.littleEndian(uint64(floatBits(float32(x))), 4)
  else: s.littleEndian(floatBits(float64(x)), 8)

func writeChars*(s: var PostcardWriter; x: openArray[char]) {.raises: SerdeFailure.} =
  if validateUtf8(x) != -1: reject(invalidValue, "invalid UTF-8")
  s.writeUInt(uint64(x.len))
  for c in x: s.buf.add byte(c)

func writeString*(s: var PostcardWriter; x: string) {.raises: SerdeFailure.} = s.writeChars(x)

func writeBytes*(s: var PostcardWriter; x: openArray[byte]) =
  s.writeUInt(uint64(x.len))
  for b in x: s.buf.add b

proc serialize*(s: var PostcardWriter; x: ByteSpan) {.raises: SerdeFailure.} =
  if not s.bound: reject(unsupportedValue, "ByteSpan requires a document")
  if not x.fits(s.input.len): reject(invalidValue, "span outside document")
  let input = s.input
  s.writeBytes(input.slice(x))

proc serialize*(s: var PostcardWriter; x: TextSpan) {.raises: SerdeFailure.} =
  if not s.bound: reject(unsupportedValue, "TextSpan requires a document")
  if not x.fits(s.input.len): reject(invalidValue, "span outside document")
  let input = s.input
  s.writeChars(input.chars.slice(x))

func beginSeq*(s: var PostcardWriter; count: int) {.raises: SerdeFailure.} =
  if count < 0: reject(outOfRange, "negative count")
  if s.depth >= MaxDepth: reject(outOfRange, "container depth exceeded")
  inc s.depth
  s.writeUInt(uint64(count))
func writeElement*(s: var PostcardWriter; index: ElementPosition) = discard
func endSeq*(s: var PostcardWriter) = dec s.depth
func beginMap*(s: var PostcardWriter; count: int) {.raises: SerdeFailure.} = s.beginSeq(count)
func writeKey*(s: var PostcardWriter; index: PairPosition) = discard
func writeValue*(s: var PostcardWriter; index: PairPosition) = discard
func endMap*(s: var PostcardWriter) = dec s.depth
func recordMode*(s: PostcardWriter): PositionalLayout = PositionalLayout()
func beginRecord*(s: var PostcardWriter; count: int) {.raises: SerdeFailure.} = s.beginSeq(count)
func writeField*(s: var PostcardWriter; index: RecordPosition; name: string) = discard
func endRecord*(s: var PostcardWriter) = dec s.depth

func finishWrite*(s: var PostcardWriter): seq[byte] {.raises: SerdeFailure.} =
  if s.depth != 0 or s.options != 0 or s.buf.len == 0: reject(invalidValue, "incomplete message")
  result = move(s.buf)

proc toPostcard*[T: Serializable[PostcardWriter]](value: T): seq[byte] {.raises: SerdeFailure.} =
  ## Encode an owned value using its schema. Only a complete frame is returned.
  var s = writer()
  serialize(s, value)
  result = s.finishWrite()

proc toPostcard*[T: Serializable[PostcardWriter]](doc: Borrowed[T, byte]): seq[byte] {.raises: SerdeFailure.} =
  ## Resolve text and byte spans against their source document.
  var s = boundWriter(doc.source)
  serialize(s, doc.value)
  result = s.finishWrite()

func reuse(s: var PostcardWriter; output: var seq[byte]) =
  output.setLen(0)
  swap(s.buf, output)

proc toPostcardInto*[T: Serializable[PostcardWriter]](output: var seq[byte]; value: T) {.raises: SerdeFailure.} =
  ## Write a positional message into a separate buffer, leaving it empty on failure.
  var s = writer()
  s.reuse(output)
  serialize(s, value)
  output = s.finishWrite()

proc toPostcardInto*[T: Serializable[PostcardWriter]](output: var seq[byte]; doc: Borrowed[T, byte])
    {.raises: SerdeFailure.} =
  ## Reuse a separate buffer to forward a Postcard document with spans into the original input.
  var s = boundWriter(doc.source)
  s.reuse(output)
  serialize(s, doc.value)
  output = s.finishWrite()
