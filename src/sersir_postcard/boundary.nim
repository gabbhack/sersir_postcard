when SersirProtocolVersion != 4:
  {.error: "sersir_postcard requires Sersir Protocol 4".}

const MaxDepth = 128

# Transparent recursive options can consume flags without opening a record.
func presence(chain: var int; present: bool; limit = MaxDepth) {.raises: SerdeFailure.} =
  if present:
    if chain >= limit: reject(outOfRange, "too many consecutive option flags")
    inc chain
  else: chain = 0

func leaveContainer(depth: var int) {.raises: SerdeFailure.} =
  if depth <= 0: reject(invalidValue, "no open container")
  dec depth
