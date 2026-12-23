import Foundation
import Security

public enum SecretStoreError: Error, LocalizedError, Equatable, Sendable {
    case encodingFailed
    case unexpectedData
    case osStatus(Int32)

    public var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "No se pudo codificar la credencial."
        case .unexpectedData:
            return "El formato guardado en el Llavero de macOS no es válido."
        case .osStatus(let status):
            if let message = SecCopyErrorMessageString(OSStatus(status), nil) as String? {
                return "Error de Keychain (\(status)): \(message)"
            }
            return "Error de Keychain (\(status))."
        }
    }
}

public protocol SecretStore: Sendable {
    func readSecret(account: String) throws -> String?
    func saveSecret(_ secret: String, account: String) throws
    func deleteSecret(account: String) throws
}

public extension SecretStore {
    static var geminiAPIKeyAccount: String { "gemini-api-key" }

    func readGeminiAPIKey() throws -> String? {
        try readSecret(account: Self.geminiAPIKeyAccount)
    }

    func saveGeminiAPIKey(_ apiKey: String) throws {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            try deleteSecret(account: Self.geminiAPIKeyAccount)
        } else {
            try saveSecret(trimmed, account: Self.geminiAPIKeyAccount)
        }
    }

    func deleteGeminiAPIKey() throws {
        try deleteSecret(account: Self.geminiAPIKeyAccount)
    }
}

/// Stores sensitive credentials strictly in the macOS Keychain via Security.framework.
public struct KeychainService: SecretStore, CustomDebugStringConvertible {
    public let service: String

    public init(service: String = "com.diegomadariaga.macspeak.gemini") {
        self.service = service
    }

    public var debugDescription: String {
        "KeychainService(service: \(service), secrets: <REDACTED>)"
    }

    public func readSecret(account: String) throws -> String? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw SecretStoreError.osStatus(status)
        }
        guard let data = result as? Data, let value = String(data: data, encoding: .utf8) else {
            throw SecretStoreError.unexpectedData
        }
        return value
    }

    public func saveSecret(_ secret: String, account: String) throws {
        guard let encoded = secret.data(using: .utf8) else {
            throw SecretStoreError.encodingFailed
        }

        let baseQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]

        let updateAttributes: [CFString: Any] = [
            kSecValueData: encoded,
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, updateAttributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        if updateStatus != errSecItemNotFound {
            throw SecretStoreError.osStatus(updateStatus)
        }

        var addQuery = baseQuery
        addQuery[kSecValueData] = encoded
        addQuery[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw SecretStoreError.osStatus(addStatus)
        }
    }

    public func deleteSecret(account: String) throws {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]

        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw SecretStoreError.osStatus(status)
        }
    }
}

/// Thread-safe in-memory secret store for deterministic unit testing without touching the user Keychain.
public final class InMemorySecretStore: SecretStore, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: String] = [:]

    public init(initial: [String: String] = [:]) {
        self.storage = initial
    }

    public func readSecret(account: String) throws -> String? {
        lock.lock()
        defer { lock.unlock() }
        return storage[account]
    }

    public func saveSecret(_ secret: String, account: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[account] = secret
    }

    public func deleteSecret(account: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storage.removeValue(forKey: account)
    }
}
