## One-pass positional reader over stable bytes. Discard it after failure.
{.feature: "staticContracts".}
import sersir
import sersir/binary
import sersir/wirebits
include boundary

const DefaultPostcardLimits* = DecodeLimits(maxTotalItems: 1_000_000)
  ## Limit each input to one million fields, pairs and elements in total.

type
  InputView = object
    bytes: openArray[byte]
    budget: DecodeLimits
  PostcardReader* = ## Move-only cursor over one stable byte slice.
    object
      view: InputView
      pos, depth, options, width: int
      lend: bool

proc `=copy`(dest: var PostcardReader; src: PostcardReader) {.error.}
proc `=dup`(src: PostcardReader): PostcardReader {.error.}

# Validate the view, not the mutable cursor. An inner template block would
# end the lifetime of an input literal before the cursor's first read.
func checkedInput(input: openArray[byte]; limits: DecodeLimits): InputView {.raises: SerdeFailure.} =
  limits.checkLimits()
  if input.len > limits.maxInputBytes: reject(outOfRange, "input too large")
  result = InputView(bytes: input, budget: limits)

template reader*(input: openArray[byte]): PostcardReader =
  ## Read owned values with the default limits. Use `fromPostcardBorrowed` for spans.
  PostcardReader(view: InputView(bytes: input, budget: DefaultPostcardLimits))

template reader*(input: openArray[byte]; limits: DecodeLimits): PostcardReader =
  ## Apply one budget to the entire slice. Start from `DefaultPostcardLimits` to retain the item cap.
  PostcardReader(view: checkedInput(input, limits))

func position*(d: PostcardReader): int =
  ## Return the number of input bytes consumed.
  d.pos

func octet(d: var PostcardReader): byte {.raises: SerdeFailure.} =
  if d.pos < 0 or d.pos >= d.view.bytes.len: reject(invalidSyntax, "truncated input")
  result = d.view.bytes[d.pos]
  inc d.pos

func flag(d: var PostcardReader): bool {.raises: SerdeFailure.} =
  let n = d.octet()
  if n > 1: reject(invalidValue, "expected a zero or one flag")
  result = n == 1

func readBool*(d: var PostcardReader): bool {.raises: SerdeFailure.} =
  ## Read a single zero or one byte.
  d.options = 0
  result = d.flag()

func readPresence*(d: var PostcardReader): bool {.framedPresence, raises: SerdeFailure.} =
  ## Read one option flag and limit consecutive present flags by the depth budget.
  result = d.flag()
  presence(d.options, result, min(d.view.budget.maxDepth, MaxDepth))

func readUInt*(d: var PostcardReader): uint64 {.raises: SerdeFailure.} =
  ## Read a shortest-form unsigned varint of at most 64 bits.
  d.options = 0
  result = 0
  var shift = 0
  while true:
    let b = d.octet()
    if shift == 63 and b > 1: reject(outOfRange, "varint exceeds 64 bits")
    result = result or (uint64(b and 127) shl shift)
    if b < 128:
      if b == 0 and shift != 0: reject(invalidSyntax, "non-minimal varint")
      return
    shift += 7

func readInt*(d: var PostcardReader): int64 {.raises: SerdeFailure.} =
  ## Read a ZigZag-encoded signed varint.
  let n = d.readUInt()
  let half = int64(n shr 1)
  result = if (n and 1) == 0: half else: not half

func littleEndian(d: var PostcardReader; width: int): uint64 {.raises: SerdeFailure.} =
  d.options = 0
  result = 0
  for i in 0 ..< width:
    result = result or (uint64(d.octet()) shl (i * 8))

func readFloat*[F: SomeFloat](d: var PostcardReader; t: typedesc[F]): F {.raises: SerdeFailure.} =
  ## Read the requested width in little-endian IEEE 754 format.
  when F is float32: result = F(fromBits(uint32(d.littleEndian(4))))
  else: result = F(fromBits(d.littleEndian(8)))

func length(d: var PostcardReader; limit: int): int {.raises: SerdeFailure.} =
  let n = d.readUInt()
  if n > uint64(limit): reject(outOfRange, "length exceeds limit")
  result = int(n)

func binary(d: var PostcardReader): ByteSpan {.raises: SerdeFailure.} =
  let n = d.length(d.view.budget.maxBinaryBytes)
  result = takeBytes(d.view.bytes, d.pos, n)

proc text(d: var PostcardReader): TextSpan {.raises: SerdeFailure.} =
  let n = d.length(d.view.budget.maxStringBytes)
  result = takeUtf8(d.view.bytes, d.pos, n)

func readByteSpan*(d: var PostcardReader): ByteSpan {.raises: SerdeFailure.} =
  ## Read a binary range within a borrowed document.
  if not d.lend: reject(unsupportedValue, "ByteSpan requires fromPostcardBorrowed")
  result = d.binary()

proc readTextSpan*(d: var PostcardReader): TextSpan {.raises: SerdeFailure.} =
  ## Read a validated UTF-8 range within a borrowed document.
  if not d.lend: reject(unsupportedValue, "TextSpan requires fromPostcardBorrowed")
  result = d.text()

proc readBytes*(d: var PostcardReader): seq[byte] {.raises: SerdeFailure.} =
  ## Copy a length-prefixed byte payload.
  let part = d.binary()
  result = @(d.view.bytes.slice(part))

proc readString*(d: var PostcardReader): string {.raises: SerdeFailure.} =
  ## Copy a length-prefixed UTF-8 string after validating it.
  let part = d.text()
  result = ""
  result.add d.view.bytes.chars.slice(part)

proc applyBytes*[R](d: var PostcardReader;
    consume: proc (data: openArray[byte]): R {.raises: SerdeFailure.}): R {.raises: SerdeFailure.} =
  ## Pass a binary payload to the callback without copying it.
  let part = d.binary()
  result = consume(d.view.bytes.slice(part))

proc applyChars*[R](d: var PostcardReader;
    consume: proc (data: openArray[char]): R {.raises: SerdeFailure.}): R {.raises: SerdeFailure.} =
  ## Pass validated UTF-8 to the callback without copying it.
  let part = d.text()
  result = consume(d.view.bytes.chars.slice(part))

type ContainerKind = enum elements, pairsOfValues

func container(d: var PostcardReader; kind: ContainerKind): int {.raises: SerdeFailure.} =
  if d.depth >= d.view.budget.maxDepth or d.depth >= MaxDepth: reject(outOfRange, "container depth exceeded")
  result = d.length(d.view.budget.maxItems)
  if result > d.view.budget.maxTotalItems: reject(outOfRange, "total item limit exceeded")
  # Every value, including an empty record, occupies at least one byte.
  let remaining = d.view.bytes.len - d.pos
  let capacity = if kind == elements: remaining else: remaining div 2
  if result > capacity: reject(invalidSyntax, "truncated container")
  d.view.budget.maxTotalItems -= result
  inc d.depth

func openSeq*(d: var PostcardReader): ContainerSize {.raises: SerdeFailure.} =
  ## Read and charge the exact element count.
  ExactCount(length: d.container(elements))

func nextElement*(d: var PostcardReader; index: ElementPosition;
    count: ContainerSize): bool {.inline, raises: SerdeFailure.} =
  ## Test a zero-based position against the sequence length.
  if int(index) < 0: reject(invalidValue, "negative element position")
  int(index) < count.exactSize()

func closeSeq*(d: var PostcardReader) {.raises: SerdeFailure.} =
  ## Close the sequence after its last element.
  leaveContainer(d.depth)

func openMap*(d: var PostcardReader): ContainerSize {.raises: SerdeFailure.} =
  ## Read and charge the exact pair count.
  ExactCount(length: d.container(pairsOfValues))

func nextKey*(d: var PostcardReader; index: PairPosition; count: ContainerSize): bool {.raises: SerdeFailure.} =
  ## Test a zero-based position against the pair count.
  if int(index) < 0: reject(invalidValue, "negative pair position")
  int(index) < count.exactSize()

func nextValue*(d: var PostcardReader; index: PairPosition) =
  ## The value follows its key without a separator.
  discard

func closeMap*(d: var PostcardReader) {.raises: SerdeFailure.} =
  ## Close the map after its last value.
  leaveContainer(d.depth)

func recordMode*(d: PostcardReader): PositionalLayout =
  ## Read fields in schema order.
  PositionalLayout()

func openRecord*(d: var PostcardReader) {.raises: SerdeFailure.} =
  ## Read and charge the number of active fields.
  d.width = d.container(elements)

func nextField*(d: var PostcardReader; index: RecordPosition; count: int): PositionalField {.raises: SerdeFailure.} =
  ## Check the schema width at position zero and return each slot in order.
  if int(index) < 0: reject(invalidValue, "negative field position")
  # Check the schema before the first child can overwrite the pending width.
  if int(index) == 0 and d.width != count: reject(invalidValue, "unexpected record width")
  if int(index) < count: result = ByIndex(index: index)
  else: result = IndexEnd()

func closeRecord*(d: var PostcardReader) {.raises: SerdeFailure.} =
  ## Close the record after the end probe.
  leaveContainer(d.depth)

func finishRead*(d: var PostcardReader) {.raises: SerdeFailure.} =
  ## Reject incomplete frames and unconsumed input.
  if d.depth != 0 or d.options != 0 or d.pos == 0: reject(invalidSyntax, "incomplete message")
  if d.pos != d.view.bytes.len: reject(trailingData, "trailing Postcard data")

proc fromPostcard*[T: Deserializable[PostcardReader]](input: openArray[byte]; t: typedesc[T];
    limits = DefaultPostcardLimits): T {.raises: SerdeFailure.} =
  ## Decode one complete value with owned strings and byte sequences.
  var d = reader(input, limits)
  let value = deserialize(d, T)
  d.finishRead()
  result = ensureMove(value)

# Select the library constructor before introducing the model's overloads.
type Wrap[T] = proc(input: openArray[byte]; value: sink T): Borrowed[T, byte] {.nimcall.}
func document[T](): Wrap[T] {.inline.} = sersir.borrowed[byte, T]

proc fromPostcardBorrowed*[T: Deserializable[PostcardReader]](input: openArray[byte]; t: typedesc[T];
    limits = DefaultPostcardLimits): Borrowed[T, byte] {.raises: SerdeFailure.} =
  ## Keep the input stable for the lifetime of the returned document.
  var d = reader(input, limits)
  d.lend = true
  let value = deserialize(d, T)
  d.finishRead()
  result = document[T]()(input, ensureMove(value))
