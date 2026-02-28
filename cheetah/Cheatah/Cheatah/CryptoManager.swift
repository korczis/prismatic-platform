// CryptoManager.swift
import Foundation
import CryptoKit

enum CryptoManager {
    /// Generate a random 256-bit symmetric key
    static func generateRandomKey() -> Data {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
    }

    /// Generate a symmetric key (for backwards compatibility)
    static func generateSymmetricKey(tag: String) throws -> SymmetricKey {
        // For MVP: random key; production: Secure Enclave key wrap
        return SymmetricKey(size: .bits256)
    }

    /// Encrypt data using ChaCha20-Poly1305
    static func encrypt(data: Data, key: Data) throws -> Data {
        let symmetricKey = SymmetricKey(data: key)
        let sealed = try ChaChaPoly.seal(data, using: symmetricKey)
        return sealed.combined
    }

    /// Decrypt data using ChaCha20-Poly1305
    static func decrypt(data: Data, key: Data) throws -> Data {
        let symmetricKey = SymmetricKey(data: key)
        let sealedBox = try ChaChaPoly.SealedBox(combined: data)
        return try ChaChaPoly.open(sealedBox, using: symmetricKey)
    }

    /// Calculate SHA-256 hash
    static func hash(data: Data) -> String {
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }

    /// SHA-256 hash (backwards compatibility)
    static func sha256(_ data: Data) -> String {
        return hash(data: data)
    }
}
