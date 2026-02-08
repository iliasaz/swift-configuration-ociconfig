import Configuration
import Foundation

/// A configuration provider that reads values from OCI INI-formatted configuration data.
///
/// Use `OCIConfigProvider` with `ConfigReader` to read configuration values from OCI-style
/// INI configuration files. A profile name is specified at initialization time, scoping all
/// key lookups to that profile's section. Keys not found in the named profile fall back to
/// the `[DEFAULT]` section, per OCI SDK convention.
///
/// ## Usage
///
/// Create a provider from an OCI config file:
///
/// ```swift
/// let provider = try await OCIConfigProvider(
///     parsingOptions: .init(profile: "myprofile"),
///     filePath: "~/.oci/config"
/// )
/// let config = ConfigReader(provider: provider)
/// ```
///
/// ## Supported types
///
/// All INI values are strings. This provider converts to the requested type at lookup time:
/// - `.string`
/// - `.int`
/// - `.double`
/// - `.bool` (case-insensitive: `true`/`yes`/`1` and `false`/`no`/`0`)
/// - `.bytes` (base64-encoded by default)
/// - `.stringArray`, `.intArray`, `.doubleArray`, `.boolArray`, `.byteChunkArray`
///   (comma-separated values)
public typealias OCIConfigProvider = FileProvider<OCIConfigSnapshot>

#if Reloading
    /// A configuration provider that reads values from an OCI INI config file with automatic reloading.
    ///
    /// Use `ReloadingOCIConfigProvider` when you want to watch an OCI configuration file on disk and
    /// automatically reload it when it changes.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// let provider = try await ReloadingOCIConfigProvider(
    ///     parsingOptions: .init(profile: "myprofile"),
    ///     filePath: "~/.oci/config"
    /// )
    /// let config = ConfigReader(provider: provider)
    /// ```
    ///
    /// - Note: This provider is available only when the `Reloading` trait is enabled
    ///   for the `swift-configuration` and `swift-configuration-ociconfig` packages.
    /// - SeeAlso: ``OCIConfigProvider``
    public typealias ReloadingOCIConfigProvider = ReloadingFileProvider<OCIConfigSnapshot>
#endif

/// Errors that can occur when creating or using an OCI config provider.
public enum OCIConfigProviderError: Error, Sendable {
    /// The provided data is invalid.
    ///
    /// - Parameter message: A description of what was invalid.
    case invalidData(_ message: String)

    /// The requested profile was not found in the configuration file.
    ///
    /// - Parameter profile: The name of the profile that was not found.
    case profileNotFound(_ profile: String)
}
