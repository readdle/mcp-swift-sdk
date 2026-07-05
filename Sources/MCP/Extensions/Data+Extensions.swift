import Foundation

extension Data {
    /// Regex pattern for data URLs (RFC 2397): `data:[<mediatype>][;charset=<charset>][;base64],<data>`
    ///
    /// Implemented with `NSRegularExpression` instead of `RegexBuilder` so the module
    /// can deploy to macOS 12 / iOS 15 (Swift `Regex` requires macOS 13 / iOS 16).
    private static let dataURLRegex: NSRegularExpression = {
        // Capture groups: 1 = mediatype, 2 = charset (optional), 3 = encoded data
        let pattern = "^data:([^,;]*?)(?:;charset=([^,;]+?))?(?:;base64)?,(.*)$"
        // swiftlint:disable:next force_try
        return try! NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators])
    }()

    private static func wholeMatchDataURL(_ string: String)
        -> (mediatype: String, charset: String?, encodedData: String)?
    {
        let range = NSRange(string.startIndex..<string.endIndex, in: string)
        guard let match = dataURLRegex.firstMatch(in: string, options: [], range: range),
            match.range == range
        else {
            return nil
        }

        func group(_ index: Int) -> String? {
            let nsRange = match.range(at: index)
            guard nsRange.location != NSNotFound, let r = Range(nsRange, in: string) else {
                return nil
            }
            return String(string[r])
        }

        return (
            mediatype: group(1) ?? "",
            charset: group(2),
            encodedData: group(3) ?? ""
        )
    }

    /// Checks if a given string is a valid data URL.
    ///
    /// - Parameter string: The string to check.
    /// - Returns: `true` if the string is a valid data URL, otherwise `false`.
    /// - SeeAlso: [RFC 2397](https://www.rfc-editor.org/rfc/rfc2397.html)
    public static func isDataURL(string: String) -> Bool {
        return wholeMatchDataURL(string) != nil
    }

    /// Parses a data URL string into its MIME type and data components.
    ///
    /// - Parameter string: The data URL string to parse.
    /// - Returns: A tuple containing the MIME type and decoded data, or `nil` if parsing fails.
    /// - SeeAlso: [RFC 2397](https://www.rfc-editor.org/rfc/rfc2397.html)
    public static func parseDataURL(_ string: String) -> (mimeType: String, data: Data)? {
        guard let match = wholeMatchDataURL(string) else {
            return nil
        }

        let isBase64 = string.contains(";base64,")

        // Process MIME type
        var mimeType = match.mediatype.isEmpty ? "text/plain" : match.mediatype
        if let charset = match.charset, !charset.isEmpty, mimeType.starts(with: "text/") {
            mimeType += ";charset=\(charset)"
        }

        // Decode data
        let decodedData: Data
        if isBase64 {
            guard let base64Data = Data(base64Encoded: match.encodedData) else { return nil }
            decodedData = base64Data
        } else {
            guard
                let percentDecodedData = match.encodedData.removingPercentEncoding?.data(
                    using: .utf8)
            else { return nil }
            decodedData = percentDecodedData
        }

        return (mimeType: mimeType, data: decodedData)
    }

    /// Encodes the data as a data URL string with an optional MIME type.
    ///
    /// - Parameter mimeType: The MIME type of the data. If `nil`, "text/plain" will be used.
    /// - Returns: A data URL string representation of the data.
    /// - SeeAlso: [RFC 2397](https://www.rfc-editor.org/rfc/rfc2397.html)
    public func dataURLEncoded(mimeType: String? = nil) -> String {
        let base64Data = self.base64EncodedString()
        return "data:\(mimeType ?? "text/plain");base64,\(base64Data)"
    }
}
