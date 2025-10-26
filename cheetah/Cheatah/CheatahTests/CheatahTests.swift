//
//  CheatahTests.swift
//  CheatahTests
//
//  Created by Tomas Korcak on 22.10.2025.
//

import Foundation
import Testing
import Combine
@testable import Cheatah

// MARK: - NetworkManager Tests

@Suite("NetworkManager Tests")
struct NetworkManagerTests {

    @Test("NetworkManager singleton exists")
    func singletonExists() {
        #expect(NetworkManager.shared != nil)
    }

    @Test("NetworkManager initializes with online state")
    func initialOnlineState() {
        let manager = NetworkManager.shared
        #expect(manager.isOnline == true)
    }

    @Test("NetworkError descriptions are meaningful")
    func errorDescriptions() {
        let offlineError = NetworkManager.NetworkError.offline
        #expect(offlineError.errorDescription?.contains("internet") == true)

        let unauthorizedError = NetworkManager.NetworkError.unauthorized
        #expect(unauthorizedError.errorDescription?.contains("Session") == true)

        let serverError = NetworkManager.NetworkError.serverError("Test")
        #expect(serverError.errorDescription?.contains("Server") == true)
    }
}

// MARK: - CryptoManager Tests

@Suite("CryptoManager Tests")
struct CryptoManagerTests {

    @Test("Generate random key creates 32-byte key")
    func generateRandomKey() throws {
        let key = CryptoManager.generateRandomKey()
        #expect(key.count == 32)
    }

    @Test("Encrypt and decrypt roundtrip preserves data")
    func encryptDecryptRoundtrip() throws {
        let originalData = "Test sensitive data".data(using: .utf8)!
        let key = CryptoManager.generateRandomKey()

        let encrypted = try CryptoManager.encrypt(data: originalData, key: key)
        #expect(encrypted.count > 0)
        #expect(encrypted != originalData)

        let decrypted = try CryptoManager.decrypt(data: encrypted, key: key)
        #expect(decrypted == originalData)
    }

    @Test("Different keys produce different ciphertexts")
    func differentKeysProduceDifferentCiphertexts() throws {
        let originalData = "Test data".data(using: .utf8)!
        let key1 = CryptoManager.generateRandomKey()
        let key2 = CryptoManager.generateRandomKey()

        let encrypted1 = try CryptoManager.encrypt(data: originalData, key: key1)
        let encrypted2 = try CryptoManager.encrypt(data: originalData, key: key2)

        #expect(encrypted1 != encrypted2)
    }

    @Test("Hash produces consistent SHA-256 digest")
    func hashProducesConsistentDigest() {
        let data = "Test data".data(using: .utf8)!
        let hash1 = CryptoManager.hash(data: data)
        let hash2 = CryptoManager.hash(data: data)

        #expect(hash1 == hash2)
        #expect(hash1.count == 64) // SHA-256 hex string is 64 chars
    }

    @Test("Different data produces different hashes")
    func differentDataProducesDifferentHashes() {
        let data1 = "Test data 1".data(using: .utf8)!
        let data2 = "Test data 2".data(using: .utf8)!

        let hash1 = CryptoManager.hash(data: data1)
        let hash2 = CryptoManager.hash(data: data2)

        #expect(hash1 != hash2)
    }

    @Test("Decrypt with wrong key fails")
    func decryptWithWrongKeyFails() throws {
        let originalData = "Test data".data(using: .utf8)!
        let encryptKey = CryptoManager.generateRandomKey()
        let wrongKey = CryptoManager.generateRandomKey()

        let encrypted = try CryptoManager.encrypt(data: originalData, key: encryptKey)

        do {
            _ = try CryptoManager.decrypt(data: encrypted, key: wrongKey)
            Issue.record("Decryption should have failed with wrong key")
        } catch {
            // Expected to fail
            #expect(true)
        }
    }
}

// MARK: - Model Tests

@Suite("Model Tests")
struct ModelTests {

    @Test("CaseItem decodes from JSON")
    func caseItemDecoding() throws {
        let json = """
        {
            "id": "123",
            "title": "Test Case",
            "status": "open",
            "consent": true,
            "inserted_at": "2025-10-22T10:00:00Z"
        }
        """

        let data = json.data(using: .utf8)!
        let decoder = JSONDecoder()
        let caseItem = try decoder.decode(CaseItem.self, from: data)

        #expect(caseItem.id == "123")
        #expect(caseItem.title == "Test Case")
        #expect(caseItem.status == "open")
        #expect(caseItem.consent == true)
    }

    @Test("CaseItem conforms to Hashable")
    func caseItemHashable() throws {
        let case1 = CaseItem(id: "1", title: "Case 1", status: "open", consent: true, inserted_at: "2025-10-22T10:00:00Z")
        let case2 = CaseItem(id: "1", title: "Case 1", status: "open", consent: true, inserted_at: "2025-10-22T10:00:00Z")
        let case3 = CaseItem(id: "2", title: "Case 2", status: "open", consent: true, inserted_at: "2025-10-22T10:00:00Z")

        #expect(case1 == case2)
        #expect(case1 != case3)
        #expect(case1.hashValue == case2.hashValue)
    }

    @Test("EvidenceItem decodes from JSON")
    func evidenceItemDecoding() throws {
        let json = """
        {
            "id": "456",
            "type": "image",
            "source_url": "https://example.com/image.jpg",
            "meta": {"size": "1024", "format": "jpg"}
        }
        """

        let data = json.data(using: .utf8)!
        let decoder = JSONDecoder()
        let evidence = try decoder.decode(EvidenceItem.self, from: data)

        #expect(evidence.id == "456")
        #expect(evidence.type == "image")
        #expect(evidence.source_url == "https://example.com/image.jpg")
        #expect(evidence.meta?["size"] == "1024")
    }

    @Test("EvidenceItem handles optional fields")
    func evidenceItemOptionalFields() throws {
        let json = """
        {
            "id": "789",
            "type": "document"
        }
        """

        let data = json.data(using: .utf8)!
        let decoder = JSONDecoder()
        let evidence = try decoder.decode(EvidenceItem.self, from: data)

        #expect(evidence.id == "789")
        #expect(evidence.type == "document")
        #expect(evidence.source_url == nil)
        #expect(evidence.meta == nil)
    }
}

// MARK: - API Configuration Tests

@Suite("API Configuration Tests")
struct APIConfigTests {

    @Test("APIConfig has valid base URL")
    func baseURLIsValid() {
        #expect(APIConfig.baseURL.absoluteString.count > 0)
    }

    @Test("APIConfig token reads from UserDefaults")
    func tokenReadsFromUserDefaults() {
        // Save test token
        UserDefaults.standard.set("test_token_12345", forKey: "jwt")

        #expect(APIConfig.token == "test_token_12345")

        // Cleanup
        UserDefaults.standard.removeObject(forKey: "jwt")
    }

    @Test("APIConfig token returns empty string when not set")
    func tokenReturnsEmptyWhenNotSet() {
        UserDefaults.standard.removeObject(forKey: "jwt")
        #expect(APIConfig.token == "")
    }
}

// MARK: - Integration Tests

@Suite("Integration Tests")
struct IntegrationTests {

    @Test("CryptoManager and NetworkManager can work together")
    func cryptoAndNetworkIntegration() throws {
        let testData = "Sensitive evidence data".data(using: .utf8)!
        let key = CryptoManager.generateRandomKey()

        // Encrypt data
        let encrypted = try CryptoManager.encrypt(data: testData, key: key)

        // Generate hash for integrity
        let hash = CryptoManager.hash(data: encrypted)

        // Verify hash is valid
        #expect(hash.count == 64)

        // Verify NetworkManager is available
        #expect(NetworkManager.shared.isOnline == true)
    }

    @Test("Complete evidence upload flow simulation")
    func evidenceUploadFlowSimulation() throws {
        // 1. Create evidence data
        let evidenceData = "Test evidence content".data(using: .utf8)!

        // 2. Generate encryption key
        let encryptionKey = CryptoManager.generateRandomKey()

        // 3. Encrypt the data
        let encryptedData = try CryptoManager.encrypt(data: evidenceData, key: encryptionKey)

        // 4. Calculate integrity hash
        let integrityHash = CryptoManager.hash(data: encryptedData)

        // 5. Prepare upload payload
        struct EvidencePayload: Encodable {
            let encrypted_data: Data
            let integrity_hash: String
            let encryption_key: Data
        }

        let payload = EvidencePayload(
            encrypted_data: encryptedData,
            integrity_hash: integrityHash,
            encryption_key: encryptionKey
        )

        // 6. Verify payload can be encoded
        let encoder = JSONEncoder()
        let encodedPayload = try encoder.encode(payload)

        #expect(encodedPayload.count > 0)
    }
}

// MARK: - Performance Tests

@Suite("Performance Tests")
struct PerformanceTests {

    @Test("Encryption performance is acceptable")
    func encryptionPerformance() throws {
        let testData = String(repeating: "x", count: 10000).data(using: .utf8)!
        let key = CryptoManager.generateRandomKey()

        let startTime = Date()
        _ = try CryptoManager.encrypt(data: testData, key: key)
        let duration = Date().timeIntervalSince(startTime)

        // Encryption should complete in less than 100ms for 10KB
        #expect(duration < 0.1)
    }

    @Test("Hash performance is acceptable")
    func hashPerformance() {
        let testData = String(repeating: "x", count: 10000).data(using: .utf8)!

        let startTime = Date()
        _ = CryptoManager.hash(data: testData)
        let duration = Date().timeIntervalSince(startTime)

        // Hashing should complete in less than 50ms for 10KB
        #expect(duration < 0.05)
    }
}
