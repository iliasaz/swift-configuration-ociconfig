import Configuration
import Foundation

/// A snapshot of configuration values parsed from OCI INI-formatted data.
///
/// This structure represents a point-in-time view of configuration values from a single
/// profile in an OCI INI configuration file. It handles the conversion from string values
/// to configuration value types.
///
/// ## Usage
///
/// Use with ``FileProvider``:
///
/// ```swift
/// let provider = try await FileProvider<OCIConfigSnapshot>(
///     parsingOptions: .init(profile: "myprofile"),
///     filePath: "~/.oci/config"
/// )
/// let config = ConfigReader(provider: provider)
/// ```
public struct OCIConfigSnapshot {
    /// Errors that can occur when converting an INI value to a configuration value.
    public enum Error: Swift.Error, Sendable, CustomStringConvertible {
        /// The underlying string value can't be converted to the requested ``ConfigType``.
        case configValueNotConvertible(name: String, type: ConfigType)

        public var description: String {
            switch self {
            case .configValueNotConvertible(let name, let type):
                return "Config value not convertible: \(name) as \(type)"
            }
        }
    }

    /// Parsing options for OCI config snapshot creation.
    ///
    /// Use this type to customize how OCI INI values are parsed, including the profile
    /// to read from, byte decoding strategy, and secrets specification.
    public struct ParsingOptions: FileParsingOptions {
        /// The INI section name to scope to (e.g., `"DEFAULT"`, `"myprofile"`).
        public var profile: String

        /// A decoder of bytes from a string.
        public var bytesDecoder: any ConfigBytesFromStringDecoder

        /// A specifier for determining which configuration values should be treated as secrets.
        public var secretsSpecifier: SecretsSpecifier<String, String>

        /// Creates parsing options for OCI config snapshots.
        ///
        /// - Parameters:
        ///   - profile: The INI section name to scope to.
        ///   - bytesDecoder: The decoder to use for converting string values to byte arrays.
        ///   - secretsSpecifier: The specifier for identifying secret values.
        public init(
            profile: String = "DEFAULT",
            bytesDecoder: some ConfigBytesFromStringDecoder = .base64,
            secretsSpecifier: SecretsSpecifier<String, String> = .none
        ) {
            self.profile = profile
            self.bytesDecoder = bytesDecoder
            self.secretsSpecifier = secretsSpecifier
        }

        /// The default parsing options.
        ///
        /// Uses the `DEFAULT` profile, base64 byte decoding, and treats no values as secrets.
        public static var `default`: Self { .init() }
    }

    private struct ValueWrapper: CustomStringConvertible {
        let value: String
        let isSecret: Bool

        var description: String {
            if isSecret { return "<REDACTED>" }
            return value
        }
    }

    private static func encodeKey(_ key: AbsoluteConfigKey) -> String {
        key.components.joined(separator: ".")
    }

    private static func dataFromRawSpan(_ data: RawSpan) -> Data {
        data.withUnsafeBytes { Data($0) }
    }

    private let values: [String: ValueWrapper]
    public let providerName: String
    private let bytesDecoder: any ConfigBytesFromStringDecoder

    private init(
        values: [String: ValueWrapper],
        providerName: String,
        bytesDecoder: any ConfigBytesFromStringDecoder
    ) {
        self.values = values
        self.providerName = providerName
        self.bytesDecoder = bytesDecoder
    }

    internal init(
        string: String,
        providerName: String,
        parsingOptions: ParsingOptions = .default
    ) throws {
        let parsed = try OCIConfigParser(string: string)
        let profile = parsingOptions.profile

        // Determine the selected section's values.
        let selectedValues: [String: String]
        if profile.isEmpty {
            // Empty profile means anonymous section.
            selectedValues = parsed.anonymousSection
        } else if let section = parsed.sections[profile] {
            selectedValues = section
        } else {
            throw OCIConfigProviderError.profileNotFound(profile)
        }

        // Apply DEFAULT inheritance: start with DEFAULT values, overlay selected profile.
        let mergedValues: [String: String]
        if profile != "DEFAULT", let defaultSection = parsed.sections["DEFAULT"] {
            var merged = defaultSection
            for (key, value) in selectedValues {
                merged[key] = value
            }
            mergedValues = merged
        } else {
            mergedValues = selectedValues
        }

        // Flatten into ValueWrappers with secret handling.
        var values: [String: ValueWrapper] = [:]
        for (key, value) in mergedValues {
            let isSecret = parsingOptions.secretsSpecifier.isSecret(key: key, value: value)
            values[key] = ValueWrapper(value: value, isSecret: isSecret)
        }

        self.init(values: values, providerName: providerName, bytesDecoder: parsingOptions.bytesDecoder)
    }

    /// Decodes a bool from a string, supporting case-insensitive `true`/`yes`/`1` and `false`/`no`/`0`.
    private static func decodeBool(from string: String) -> Bool? {
        let lowercased = string.lowercased()
        return switch lowercased {
        case "yes", "1": true
        case "no", "0": false
        default: Bool(lowercased)
        }
    }

    private func parseValue(
        _ valueWrapper: ValueWrapper,
        key: AbsoluteConfigKey,
        type: ConfigType
    ) throws -> ConfigValue {
        func throwMismatch() throws -> Never {
            throw Error.configValueNotConvertible(name: key.description, type: type)
        }

        let stringValue = valueWrapper.value
        let content: ConfigContent

        func splitArray() -> [String] {
            stringValue.split(separator: ",", omittingEmptySubsequences: false).map {
                $0.trimmingWhitespace()
            }
        }

        switch type {
        case .string:
            content = .string(stringValue)
        case .int:
            guard let intValue = Int(stringValue) else { try throwMismatch() }
            content = .int(intValue)
        case .double:
            guard let doubleValue = Double(stringValue) else { try throwMismatch() }
            content = .double(doubleValue)
        case .bool:
            guard let boolValue = Self.decodeBool(from: stringValue) else { try throwMismatch() }
            content = .bool(boolValue)
        case .bytes:
            guard let bytes = bytesDecoder.decode(stringValue) else { try throwMismatch() }
            content = .bytes(bytes)
        case .stringArray:
            content = .stringArray(splitArray())
        case .intArray:
            let elements = splitArray()
            let ints = try elements.map { element -> Int in
                guard let intValue = Int(element) else { try throwMismatch() }
                return intValue
            }
            content = .intArray(ints)
        case .doubleArray:
            let elements = splitArray()
            let doubles = try elements.map { element -> Double in
                guard let doubleValue = Double(element) else { try throwMismatch() }
                return doubleValue
            }
            content = .doubleArray(doubles)
        case .boolArray:
            let elements = splitArray()
            let bools = try elements.map { element -> Bool in
                guard let boolValue = Self.decodeBool(from: element) else { try throwMismatch() }
                return boolValue
            }
            content = .boolArray(bools)
        case .byteChunkArray:
            let elements = splitArray()
            let chunks = try elements.map { element -> [UInt8] in
                guard let bytes = bytesDecoder.decode(element) else { try throwMismatch() }
                return bytes
            }
            content = .byteChunkArray(chunks)
        }

        return ConfigValue(content, isSecret: valueWrapper.isSecret)
    }
}

// MARK: - CustomStringConvertible

extension OCIConfigSnapshot: CustomStringConvertible {
    public var description: String {
        "\(providerName)[\(values.count) values]"
    }
}

// MARK: - CustomDebugStringConvertible

extension OCIConfigSnapshot: CustomDebugStringConvertible {
    public var debugDescription: String {
        let prettyValues =
            values
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: ", ")
        return "\(providerName)[\(values.count) values: \(prettyValues)]"
    }
}

// MARK: - ConfigSnapshot

extension OCIConfigSnapshot: ConfigSnapshot {
    public func value(forKey key: AbsoluteConfigKey, type: ConfigType) throws -> LookupResult {
        let encodedKey = Self.encodeKey(key)
        guard let value = values[encodedKey] else {
            return .init(encodedKey: encodedKey, value: nil)
        }
        return .init(encodedKey: encodedKey, value: try parseValue(value, key: key, type: type))
    }
}

// MARK: - FileConfigSnapshot

extension OCIConfigSnapshot: FileConfigSnapshot {
    public init(data: RawSpan, providerName: String, parsingOptions: ParsingOptions) throws {
        let fileData = Self.dataFromRawSpan(data)
        guard let string = String(data: fileData, encoding: .utf8) else {
            throw OCIConfigProviderError.invalidData("Unable to decode data as UTF-8")
        }
        try self.init(string: string, providerName: providerName, parsingOptions: parsingOptions)
    }
}
