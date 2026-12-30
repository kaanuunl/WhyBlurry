/// Turns the numbers the display hardware reports into a signal. They differ from the ones macOS uses elsewhere.
extension Link {
    public init?(hardware element: [String: Any]) {
        guard let depth = element["Depth"] as? Int, let range = element["DynamicRange"] as? Int,
              let eotf = element["EOTF"] as? Int, let pixels = element["PixelEncoding"] as? Int else { return nil }
        let encoding: Encoding
        switch pixels {
        case 0: encoding = .rgb
        case 1: encoding = .ycbcr420
        case 2: encoding = .ycbcr422
        case 3: encoding = .ycbcr444
        default: return nil
        }
        self.init(bits: depth, fullRange: range == 0, eotf: eotf, encoding: encoding)
    }
}
