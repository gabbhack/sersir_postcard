#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
compiler=${NIMONY:-nimony}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
run() { "$compiler" --silentMake --path:"$PWD/src" --path:"${SERSIR:-../sersir}/src" --nimcache:"$tmp/cache" "$@"; }
case ${1:-} in
  --check-only|'') ;;
  *) echo "usage: $0 [--check-only]" >&2; exit 2 ;;
esac
for test in tests/t*.nim; do
  echo "$test"
  run check "$test"
  if [ "${1:-}" = --check-only ]; then continue; fi
  for backend in c n; do
    run "$backend" -r "$test"
    run "$backend" -d:release -r "$test"
  done
done

if [ "${1:-}" != --check-only ]; then
  echo tests/writerheap.nim
  for backend in c n; do
    "$compiler" --silentMake --path:"$PWD/src" --path:"${SERSIR:-../sersir}/src" \
      --nimcache:"$tmp/capped" "$backend" -d:nimMaxHeap=1 -d:nimHardenOutOfMem -r tests/writerheap.nim
  done
fi

reject() {
  file="$tmp/$1.nim"
  cat > "$file"
  if run check "$file" > "$tmp/log" 2>&1 || ! grep -Fq "$2" "$tmp/log"; then
    echo "Expected diagnostic for $1: $2" >&2
    cat "$tmp/log" >&2
    exit 1
  fi
  echo "rejected $1"
}
reject escapeDocument "borrow of 'input' escapes the proc" <<'NIM'
import sersir_postcard
proc parse(): Borrowed[TextSpan, byte] {.raises: SerdeFailure.} =
  var input = @[1'u8, 120]
  result = fromPostcardBorrowed(input, TextSpan)
try: discard parse()
except SerdeFailure: discard
NIM
reject changeInput "'input' is borrowed and cannot be mutated" <<'NIM'
import sersir_postcard
proc change() =
  var input = @[1'u8, 120]
  try:
    let doc = fromPostcardBorrowed(input, ByteSpan)
    input.add 0'u8
    discard doc[doc.value]
  except SerdeFailure: discard
change()
NIM
reject changeText 'cannot mutate text' <<'NIM'
import sersir_postcard
let input = [1'u8, 120]
try:
  let doc = fromPostcardBorrowed(input, TextSpan)
  var text = doc[doc.value]
  text[0] = 'a'
except SerdeFailure: discard
NIM
reject changeBytes 'cannot mutate data' <<'NIM'
import sersir_postcard
let input = [1'u8, 120]
try:
  let doc = fromPostcardBorrowed(input, ByteSpan)
  var data = doc[doc.value]
  data[0] = 9
except SerdeFailure: discard
NIM
reject escapeText "borrow of 'doc' escapes the proc" <<'NIM'
import sersir_postcard
proc parse(): openArray[char] =
  let input = [1'u8, 120]
  try:
    let doc = fromPostcardBorrowed(input, TextSpan)
    result = doc[doc.value]
  except SerdeFailure: panic "invalid"
try: discard parse()
except SerdeFailure: discard
NIM
reject untaggedWrite 'sersir: this schema requires a named record format' <<'NIM'
import sersir, sersir_postcard
type Inferred {.serde.} = object
  case ok {.untagged.}: bool
  of true: message: string
  else: discard
discard toPostcard(Inferred(ok: false))
NIM
reject untaggedRead 'sersir: this schema requires a named record format' <<'NIM'
import sersir, sersir_postcard
type Inferred {.serde.} = object
  case ok {.untagged.}: bool
  of true: message: string
  else: discard
discard fromPostcard([0'u8], Inferred)
NIM
reject kindReaderUnsupported 'does not match constraint Deserializable[PostcardReader]' <<'NIM'
import sersir, sersir_postcard
type Recipient = object
  case
  of ChatNumber: number: int64
  of Channel: username: string
proc deserialize*[D: KindReader](d: var D; t: typedesc[Recipient]): Recipient {.raises: SerdeFailure.} =
  case d.peekKind()
  of vkNumber: result = Recipient.ChatNumber(number: deserialize(d, int64))
  of vkString: result = Recipient.Channel(username: deserialize(d, string))
  else: reject(wrongType, "expected chat ID or username")
discard fromPostcard([1'u8], Recipient)
NIM
reject kindReaderDirectUnsupported 'does not match constraint KindReader' <<'NIM'
import sersir, sersir_postcard/reader
type Recipient = object
  case
  of ChatNumber: number: int64
  of Channel: username: string
proc deserialize*[D: KindReader](d: var D; t: typedesc[Recipient]): Recipient {.raises: SerdeFailure.} =
  case d.peekKind()
  of vkNumber: result = Recipient.ChatNumber(number: deserialize(d, int64))
  of vkString: result = Recipient.Channel(username: deserialize(d, string))
  else: reject(wrongType, "expected chat ID or username")
var d = reader([1'u8])
discard deserialize(d, Recipient)
NIM
reject overwriteInput "'input' is borrowed and cannot be mutated" <<'NIM'
import sersir_postcard
proc overwrite() =
  var input = @[1'u8, 120]
  try:
    let doc = fromPostcardBorrowed(input, ByteSpan)
    toPostcardInto(input, doc)
  except SerdeFailure: discard
overwrite()
NIM
