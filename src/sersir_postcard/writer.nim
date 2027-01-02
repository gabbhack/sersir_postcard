## Schema-directed writer. Container lengths are known before their children.
{.feature: "staticContracts".}
import std/unicode
import sersir, sersir/binary
import sersir/wirebits
include boundary

type PostcardWriter* = ## Move-only cursor that builds a positional message.
  object
    buf: seq[byte]
    depth, options: int
    case bound: bool
    of true: input: openArray[byte]
    else: discard

proc `=copy`(dest: var PostcardWriter; src: PostcardWriter) {.error.}
proc `=dup`(src: PostcardWriter): PostcardWriter {.error.}

func writer*(): PostcardWriter =
  ## Start an empty message for owned values.
  PostcardWriter(bound: false)

template boundWriter(source: openArray[byte]): PostcardWriter = PostcardWriter(bound: true, input: source)

func put(s: var PostcardWriter; b: byte) {.inline, raises: SerdeFailure.} =
  let before = s.buf.len
  s.buf.add b
  if s.buf.len == before: reject(outOfRange, "cannot grow output buffer")

func writeBool*(s: var PostcardWriter; x: bool) {.raises: SerdeFailure.} =
  ## Write zero for false or one for true.
  s.options = 0
  s.put byte(ord(x))

func writePresence*(s: var PostcardWriter; present: bool) {.raises: SerdeFailure.} =
  ## Write an option flag and limit consecutive present flags to 128.
  presence(s.options, present)
  s.put byte(ord(present))

func writeUInt*(s: var PostcardWriter; x: uint64) {.raises: SerdeFailure.} =
  ## Write the shortest unsigned base-128 varint.
  s.options = 0
  var n = x
  while n >= 128:
    s.put byte((n and 127) or 128)
    n = n shr 7
  s.put byte(n)

func writeInt*(s: var PostcardWriter; x: int64) {.raises: SerdeFailure.} =
  ## Write a ZigZag-encoded signed varint.
  # ZigZag in unsigned arithmetic, including low(int64).
  if x < 0: s.writeUInt((uint64(not x) shl 1) or 1'u64)
  else: s.writeUInt(uint64(x) shl 1)

func littleEndian(s: var PostcardWriter; bits: uint64; width: int) {.raises: SerdeFailure.} =
  s.options = 0
  for i in 0 ..< width:
    s.put byte((bits shr (i * 8)) and 255)

func writeFloat*[F: SomeFloat](s: var PostcardWriter; x: F) {.raises: SerdeFailure.} =
  ## Write the original IEEE 754 bits in little-endian order.
  when F is float32: s.littleEndian(uint64(floatBits(float32(x))), 4)
  else: s.littleEndian(floatBits(float64(x)), 8)

func writePayload[E: byte | char](s: var PostcardWriter; x: openArray[E]) {.raises: SerdeFailure.} =
  s.writeUInt(uint64(x.len))
  if x.len == 0: return
  let start = s.buf.len
  if x.len > MaxContainerLen - start: reject(outOfRange, "payload too large")
  let size = start + x.len
  s.buf.growUnsafe(size)
  if s.buf.len != size: reject(outOfRange, "cannot grow output buffer")
  copyMem(addr s.buf[start], addr x[0], x.len)

func writeChars*(s: var PostcardWriter; x: openArray[char]) {.raises: SerdeFailure.} =
  ## Validate UTF-8 before writing the byte count and text.
  if validateUtf8(x) != -1: reject(invalidValue, "invalid UTF-8")
  s.writePayload(x)

func writeString*(s: var PostcardWriter; x: string) {.raises: SerdeFailure.} =
  ## Write a length-prefixed UTF-8 string.
  s.writeChars(x)

func writeBytes*(s: var PostcardWriter; x: openArray[byte]) {.raises: SerdeFailure.} =
  ## Write the byte count and raw payload.
  s.writePayload(x)

proc serialize*(s: var PostcardWriter; x: ByteSpan) {.raises: SerdeFailure.} =
  ## Resolve a checked binary range against the source document.
  if not s.bound: reject(unsupportedValue, "ByteSpan requires a document")
  if not x.fits(s.input.len): reject(invalidValue, "span outside document")
  let input = s.input
  s.writeBytes(input.slice(x))

proc serialize*(s: var PostcardWriter; x: TextSpan) {.raises: SerdeFailure.} =
  ## Resolve a checked text range and validate its UTF-8.
  if not s.bound: reject(unsupportedValue, "TextSpan requires a document")
  if not x.fits(s.input.len): reject(invalidValue, "span outside document")
  let input = s.input
  s.writeChars(input.chars.slice(x))

func beginSeq*(s: var PostcardWriter; count: int) {.raises: SerdeFailure.} =
  ## Write the exact element count and enter the sequence.
  if count < 0: reject(invalidValue, "negative count")
  if s.depth >= MaxDepth: reject(outOfRange, "container depth exceeded")
  inc s.depth
  s.writeUInt(uint64(count))

func writeElement*(s: var PostcardWriter; index: ElementPosition) =
  ## Elements follow one another without separators.
  discard

func endSeq*(s: var PostcardWriter) {.raises: SerdeFailure.} =
  ## Close a sequence without writing a terminator.
  leaveContainer(s.depth)

func beginMap*(s: var PostcardWriter; count: int) {.raises: SerdeFailure.} =
  ## Write the exact number of key-value pairs.
  s.beginSeq(count)

func writeKey*(s: var PostcardWriter; index: PairPosition) =
  ## Each pair starts directly with the key.
  discard

func writeValue*(s: var PostcardWriter; index: PairPosition) =
  ## The value follows its key without a separator.
  discard

func endMap*(s: var PostcardWriter) {.raises: SerdeFailure.} =
  ## Close a map without writing a terminator.
  leaveContainer(s.depth)

func recordMode*(s: PostcardWriter): PositionalLayout =
  ## Write fields in schema order.
  PositionalLayout()

func beginRecord*(s: var PostcardWriter; count: int) {.raises: SerdeFailure.} =
  ## Write the number of active fields.
  s.beginSeq(count)

func writeField*(s: var PostcardWriter; index: RecordPosition; name: string) =
  ## Positional fields omit their names and indices.
  discard

func endRecord*(s: var PostcardWriter) {.raises: SerdeFailure.} =
  ## Close a record without writing a terminator.
  leaveContainer(s.depth)

func finishWrite*(s: var PostcardWriter): seq[byte] {.raises: SerdeFailure.} =
  ## Reject an incomplete frame or return its bytes by move.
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

template withBuffer(s: var PostcardWriter; output: var seq[byte]; body: void) =
  output.setLen(0)
  swap(s.buf, output)
  try:
    body
    output = s.finishWrite()
  except SerdeFailure as failure:
    s.buf.setLen(0)
    swap(s.buf, output)
    raise failure

proc toPostcardInto*[T: Serializable[PostcardWriter]](output: var seq[byte]; value: T) {.raises: SerdeFailure.} =
  ## Write into a separate buffer. On failure it stays empty and reusable.
  var s = writer()
  withBuffer(s, output): serialize(s, value)

proc toPostcardInto*[T: Serializable[PostcardWriter]](output: var seq[byte]; doc: Borrowed[T, byte])
    {.raises: SerdeFailure.} =
  ## Reuse a separate buffer to forward a document. On failure the buffer stays empty and reusable.
  var s = boundWriter(doc.source)
  withBuffer(s, output): serialize(s, doc.value)
