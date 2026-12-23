import sersir/conformance
import sersir_postcard

let wire = @[4'u8, 1, 2, 65, 10, 3, 1, 14, 0, 1, 22, 0]
checkWriter(toPostcard, wire)
checkReader(fromPostcard, wire, [1'u8], [1'u8, 0], [1'u8, 2, 2, 128, 2])
checkRoundTrips(toPostcard, fromPostcard)
let pair = @[1'u8, 10, 2, 2, 4]
checkMapWriter(toPostcard, pair)
checkMapReader(fromPostcard, pair, [2'u8, 10, 0, 10, 0])
let data = @[3'u8, 0, 128, 255]
checkBytesWriter(toPostcard, data)
checkBytesReader(fromPostcard, data)
