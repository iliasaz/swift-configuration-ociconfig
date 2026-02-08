/// Errors that can occur during INI parsing.
enum OCIConfigParserError: Error, Sendable {
    /// Invalid syntax encountered at a specific line.
    ///
    /// - Parameters:
    ///   - line: The 1-based line number where the error was found.
    ///   - detail: A description of the syntax error.
    case invalidSyntax(line: Int, detail: String)
}

/// Parses OCI INI-formatted configuration text into sections with key-value pairs.
///
/// This parser handles the standard INI format used by OCI configuration files:
/// - `[section]` headers define named sections
/// - `key = value` pairs within sections
/// - Line comments starting with `;` or `#`
/// - Inline comments after values (not inside quotes)
/// - Single and double quoted values (quotes are stripped)
/// - Whitespace trimming of keys and values
/// - Anonymous section (keys before any `[section]` header)
struct OCIConfigParser {

    /// Parsed named sections: `[sectionName: [key: value]]`.
    let sections: [String: [String: String]]

    /// Key-value pairs before any section header.
    let anonymousSection: [String: String]

    /// Parses the given INI-formatted string.
    ///
    /// - Parameter string: The INI content to parse.
    /// - Throws: ``OCIConfigParserError`` if invalid syntax is encountered.
    init(string: String) throws {
        var sections: [String: [String: String]] = [:]
        var anonymousSection: [String: String] = [:]
        var currentSection: String?
        var lineNumber = 0

        for line in string.split(separator: "\n", omittingEmptySubsequences: false) {
            lineNumber += 1
            let trimmed = line.trimmingWhitespace()

            // Skip empty lines and comment-only lines.
            if trimmed.isEmpty || trimmed.first == ";" || trimmed.first == "#" {
                continue
            }

            // Section header.
            if trimmed.first == "[" {
                guard let closeBracket = trimmed.lastIndex(of: "]") else {
                    throw OCIConfigParserError.invalidSyntax(
                        line: lineNumber,
                        detail: "Missing closing bracket for section header"
                    )
                }
                let sectionName = String(trimmed[trimmed.index(after: trimmed.startIndex)..<closeBracket])
                    .trimmingWhitespace()
                if sectionName.isEmpty {
                    throw OCIConfigParserError.invalidSyntax(
                        line: lineNumber,
                        detail: "Empty section name"
                    )
                }
                currentSection = sectionName
                if sections[sectionName] == nil {
                    sections[sectionName] = [:]
                }
                continue
            }

            // Key-value pair.
            guard let equalsIndex = trimmed.firstIndex(of: "=") else {
                throw OCIConfigParserError.invalidSyntax(
                    line: lineNumber,
                    detail: "Expected key=value pair or section header"
                )
            }

            let key = String(trimmed[trimmed.startIndex..<equalsIndex]).trimmingWhitespace()
            if key.isEmpty {
                throw OCIConfigParserError.invalidSyntax(
                    line: lineNumber,
                    detail: "Empty key"
                )
            }

            let rawValue = String(trimmed[trimmed.index(after: equalsIndex)...]).trimmingWhitespace()
            let value = Self.parseValue(rawValue)

            if let section = currentSection {
                sections[section, default: [:]][key] = value
            } else {
                anonymousSection[key] = value
            }
        }

        self.sections = sections
        self.anonymousSection = anonymousSection
    }

    /// Parses a raw value string, handling quotes and inline comments.
    private static func parseValue(_ raw: String) -> String {
        if raw.isEmpty { return "" }

        let first = raw.first!

        // Quoted value: find matching closing quote.
        if first == "\"" || first == "'" {
            let quote = first
            var result: [Character] = []
            var index = raw.index(after: raw.startIndex)
            while index < raw.endIndex {
                let ch = raw[index]
                if ch == quote {
                    return String(result)
                }
                result.append(ch)
                index = raw.index(after: index)
            }
            // No closing quote found — return content without opening quote.
            return String(result)
        }

        // Unquoted value: strip inline comments.
        var result: [Character] = []
        for ch in raw {
            if ch == ";" || ch == "#" {
                break
            }
            result.append(ch)
        }
        return String(result).trimmingWhitespace()
    }
}

// MARK: - String Helpers

extension StringProtocol {
    /// Trims leading and trailing whitespace characters (space and tab).
    func trimmingWhitespace() -> String {
        var start = startIndex
        var end = endIndex

        while start < end && (self[start] == " " || self[start] == "\t" || self[start] == "\r") {
            start = index(after: start)
        }
        while end > start {
            let prev = index(before: end)
            if self[prev] == " " || self[prev] == "\t" || self[prev] == "\r" {
                end = prev
            } else {
                break
            }
        }
        return String(self[start..<end])
    }
}
