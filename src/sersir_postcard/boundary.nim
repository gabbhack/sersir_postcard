when SersirProtocolVersion != 3:
  {.error: "sersir_postcard requires Sersir Protocol 3".}

const MaxDepth = 128

# Transparent recursive options can consume flags without opening a record.
func presence(chain: var int; present: bool) {.raises: SerdeFailure.} =
  if present:
    if chain >= MaxDepth: reject(outOfRange, "too many consecutive option flags")
    inc chain
  else: chain = 0
