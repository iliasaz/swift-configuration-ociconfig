# swift-configuration-ociconfig

An [OCI (Oracle Cloud Infrastructure)](https://docs.oracle.com/en-us/iaas/Content/API/Concepts/sdkconfig.htm) INI configuration provider for [swift-configuration](https://github.com/apple/swift-configuration).

## Requirements

- Swift 6.2+
- macOS 15+, iOS 18+, watchOS 11+, tvOS 18+, visionOS 2+

## Installation

Add the dependency to your `Package.swift`:

```swift
.package(url: "https://github.com/<org>/swift-configuration-ociconfig.git", from: "1.0.0")
```

Then add `ConfigurationOCIConfig` to your target dependencies:

```swift
.target(
    name: "MyApp",
    dependencies: [
        .product(name: "ConfigurationOCIConfig", package: "swift-configuration-ociconfig"),
    ]
)
```

## Usage

### Basic usage

```swift
import Configuration
import ConfigurationOCIConfig

// Read from the DEFAULT profile
let provider = try await OCIConfigProvider(filePath: "~/.oci/config")
let config = ConfigReader(provider: provider)

let region = config.string(forKey: "region")
let tenancy = config.string(forKey: "tenancy")
```

### Profile selection

```swift
// Read from a named profile
let provider = try await OCIConfigProvider(
    parsingOptions: .init(profile: "myprofile"),
    filePath: "~/.oci/config"
)
let config = ConfigReader(provider: provider)

let user = config.string(forKey: "user")
let region = config.string(forKey: "region")
```

Keys not found in the named profile automatically fall back to the `[DEFAULT]` section, following the OCI SDK convention.

### Type conversion

All INI values are stored as strings. The provider converts to the requested type at lookup time:

```swift
let port = config.integer(forKey: "port")       // String -> Int
let rate = config.double(forKey: "rate")         // String -> Double
let enabled = config.bool(forKey: "enabled")     // String -> Bool (true/yes/1, false/no/0)
```

### Array values

Comma-separated values are parsed as arrays:

```ini
[myprofile]
tags = web,api,backend
ports = 80,443,8080
```

```swift
let tags = config.stringArray(forKey: "tags")       // ["web", "api", "backend"]
let ports = config.integerArray(forKey: "ports")     // [80, 443, 8080]
```

### Reloading support

Enable the `Reloading` trait on both `swift-configuration` and `swift-configuration-ociconfig` to use `ReloadingOCIConfigProvider`, which automatically reloads the file when it changes:

```swift
let provider = try await ReloadingOCIConfigProvider(
    parsingOptions: .init(profile: "myprofile"),
    filePath: "~/.oci/config"
)
```

## License

Apache License v2.0. See [LICENSE.md](LICENSE.md).
