## Compact, schema-driven records for Sersir. Both peers must agree on field order.
from sersir import serialize, deserialize, diagnostic, SerdeError, SerdeFailure,
  ByteSpan, TextSpan, Borrowed, `[]`
from sersir/binary import `[]`
from sersir/protocol import DecodeLimits
from sersir_postcard/reader import fromPostcard, fromPostcardBorrowed, DefaultPostcardLimits
from sersir_postcard/writer import toPostcard, toPostcardInto, serialize
export serialize, deserialize, diagnostic, SerdeError, SerdeFailure, ByteSpan, TextSpan, Borrowed, `[]`,
  DecodeLimits, DefaultPostcardLimits, toPostcard, toPostcardInto, fromPostcard, fromPostcardBorrowed
