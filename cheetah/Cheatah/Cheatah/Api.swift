// Api.swift
import Foundation
import Combine

struct APIConfig {
    static var baseURL = URL(string: "http://localhost:4000/api")!
    static var token: String { UserDefaults.standard.string(forKey: "jwt") ?? "" }
}

enum API {
    /// Request with centralized error handling via NetworkManager
    static func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        body: Data? = nil,
        authenticated: Bool = true
    ) -> AnyPublisher<T, Error> {
        return NetworkManager.shared.request(
            path,
            method: method,
            body: body,
            authenticated: authenticated
        )
    }
}

struct CaseItem: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let status: String
    let consent: Bool
    let inserted_at: String
}

struct EvidenceItem: Decodable, Identifiable, Hashable {
    let id: String
    let type: String
    let source_url: String?
    let meta: [String:String]?
}

