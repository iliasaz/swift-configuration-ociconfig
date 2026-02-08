import Configuration
import ConfigurationTesting
import Foundation
import SystemPackage
import Testing

@testable import ConfigurationOCIConfig

private let resourcesPath = FilePath(try! #require(Bundle.module.path(forResource: "Resources", ofType: nil)))
let iniConfigFile = resourcesPath.appending("config.ini")

@Suite("OCIConfigProvider Tests")
struct OCIConfigProviderTests {
    let provider: OCIConfigProvider

    init() async throws {
        provider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "compat"),
            filePath: iniConfigFile
        )
    }

    @Test func printingDescription() throws {
        let expectedDescription = #"""
            FileProvider<OCIConfigSnapshot>[22 values]
            """#
        #expect(provider.description == expectedDescription)
    }

    @Test func printingDebugDescription() throws {
        #expect(provider.debugDescription.hasPrefix("FileProvider<OCIConfigSnapshot>["))
        #expect(provider.debugDescription.contains("values:"))
        #expect(provider.debugDescription.contains("string=Hello"))
        #expect(provider.debugDescription.contains("int=42"))
    }

    @Test func compat() async throws {
        try await ProviderCompatTest(provider: provider).runTest()
    }

    @Test func profileSelection() async throws {
        let myProfileProvider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "myprofile"),
            filePath: iniConfigFile
        )
        let config = ConfigReader(provider: myProfileProvider)
        #expect(config.string(forKey: "user") == "ocid1.user.oc1..example")
        #expect(config.string(forKey: "fingerprint") == "aa:bb:cc:dd")
        #expect(config.string(forKey: "key_file") == "~/.oci/key.pem")
        #expect(config.string(forKey: "region") == "us-phoenix-1")
    }

    @Test func defaultProfile() async throws {
        let defaultProvider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "DEFAULT"),
            filePath: iniConfigFile
        )
        let config = ConfigReader(provider: defaultProvider)
        #expect(config.string(forKey: "region") == "us-ashburn-1")
        #expect(config.string(forKey: "tenancy") == "ocid1.tenancy.oc1..example")
    }

    @Test func defaultInheritance() async throws {
        let myProfileProvider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "myprofile"),
            filePath: iniConfigFile
        )
        let config = ConfigReader(provider: myProfileProvider)

        // Profile-specific value overrides DEFAULT.
        #expect(config.string(forKey: "region") == "us-phoenix-1")

        // Inherited from DEFAULT (not defined in myprofile).
        #expect(config.string(forKey: "tenancy") == "ocid1.tenancy.oc1..example")
    }

    @Test func missingProfile() async throws {
        await #expect(throws: OCIConfigProviderError.self) {
            _ = try await OCIConfigProvider(
                parsingOptions: .init(profile: "nonexistent"),
                filePath: iniConfigFile
            )
        }
    }

    @Test func ociConfigFormat() async throws {
        let myProfileProvider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "myprofile"),
            filePath: iniConfigFile
        )
        let config = ConfigReader(provider: myProfileProvider)
        #expect(config.string(forKey: "user") == "ocid1.user.oc1..example")
        #expect(config.string(forKey: "fingerprint") == "aa:bb:cc:dd")
        #expect(config.string(forKey: "tenancy") == "ocid1.tenancy.oc1..example")
        #expect(config.string(forKey: "region") == "us-phoenix-1")
        #expect(config.string(forKey: "key_file") == "~/.oci/key.pem")
    }

    @Test func inlineComments() async throws {
        let provider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "comments_test"),
            filePath: iniConfigFile
        )
        let config = ConfigReader(provider: provider)
        #expect(config.string(forKey: "key1") == "value1")
        #expect(config.string(forKey: "key2") == "value2")
        #expect(config.string(forKey: "key3") == "value with ; semicolon")
        #expect(config.string(forKey: "key4") == "value with # hash")
    }

    @Test func quotedValues() async throws {
        let provider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "quotes_test"),
            filePath: iniConfigFile
        )
        let config = ConfigReader(provider: provider)
        #expect(config.string(forKey: "double_quoted") == "hello world")
        #expect(config.string(forKey: "single_quoted") == "hello world")
        #expect(config.string(forKey: "unquoted") == "hello world")
    }

    @Test func typeConversion() async throws {
        let provider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "myprofile"),
            filePath: iniConfigFile
        )
        let config = ConfigReader(provider: provider)
        #expect(config.int(forKey: "port") == 443)
        #expect(config.double(forKey: "rate") == 0.75)
        #expect(config.bool(forKey: "enabled") == true)
    }

    @Test func arrayParsing() async throws {
        let provider = try await OCIConfigProvider(
            parsingOptions: .init(profile: "compat"),
            filePath: iniConfigFile
        )
        let config = ConfigReader(provider: provider)
        #expect(config.stringArray(forKey: "stringy.array") == ["Hello", "World"])
        #expect(config.intArray(forKey: "inty.array") == [42, 24])
        #expect(config.doubleArray(forKey: "doubly.array") == [3.14, 2.72])
        #expect(config.boolArray(forKey: "booly.array") == [true, false])
    }
}

#if Reloading
    @Suite("ReloadingOCIConfigProvider Tests")
    struct ReloadingOCIConfigProviderTests {
        @Test func typealiasIsDefined() {
            let _: ReloadingOCIConfigProvider.Type = ReloadingOCIConfigProvider.self
            #expect(ReloadingOCIConfigProvider.self == ReloadingFileProvider<OCIConfigSnapshot>.self)
        }
    }
#endif
