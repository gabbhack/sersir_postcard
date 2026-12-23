# Private to each direction. Bind the complete-message routine before passing
# a model, leaving nested codecs and protocol operations open.
when SersirProtocolVersion != 2:
  {.error: "sersir_postcard requires Sersir Protocol 2".}

template closed(operation: untyped): untyped {.untyped.} = operation

const MaxDepth = 128

# Transparent recursive options can consume flags without opening a record.
proc presence(chain: var int; present: bool) {.raises: SerdeFailure.} =
  if present:
    if chain >= MaxDepth: reject(outOfRange, "too many consecutive option flags")
    inc chain
  else: chain = 0
