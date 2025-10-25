// NetworkManager.swift
import Foundation
import Combine

/// Centralized network manager with error handling and token refresh
class NetworkManager: ObservableObject {
    static let shared = NetworkManager()

    @Published var isOnline: Bool = true
    @Published var lastSyncTime: Date?

    private var cancellables = Set<AnyCancellable>()

    enum NetworkError: LocalizedError {
        case offline
        case unauthorized
        case serverError(String)
        case invalidResponse
        case timeout
        case unknown(Error)

        var errorDescription: String? {
            switch self {
            case .offline:
                return "No internet connection. Please check your network."
            case .unauthorized:
                return "Session expired. Please login again."
            case .serverError(let message):
                return "Server error: \(message)"
            case .invalidResponse:
                return "Invalid response from server."
            case .timeout:
                return "Request timeout. Please try again."
            case .unknown(let error):
                return error.localizedDescription
            }
        }
    }

    private init() {
        startNetworkMonitoring()
    }

    /// Monitor network connectivity
    private func startNetworkMonitoring() {
        // Simple connectivity check via URLSession
        Timer.publish(every: 30, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.checkConnectivity()
            }
            .store(in: &cancellables)
    }

    func checkConnectivity() {
        guard let url = URL(string: "\(APIConfig.baseURL.absoluteString)/health") else {
            isOnline = false
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 5

        URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            DispatchQueue.main.async {
                if let httpResponse = response as? HTTPURLResponse {
                    self?.isOnline = httpResponse.statusCode == 200
                } else {
                    self?.isOnline = error == nil
                }
            }
        }.resume()
    }

    /// Generic request with automatic error handling and token refresh
    func request<T: Decodable>(
        _ endpoint: String,
        method: String,
        body: Data? = nil,
        authenticated: Bool = true,
        retryCount: Int = 0
    ) -> AnyPublisher<T, Error> {
        guard isOnline else {
            return Fail(error: NetworkError.offline).eraseToAnyPublisher()
        }

        guard let url = URL(string: "\(APIConfig.baseURL.absoluteString)\(endpoint)") else {
            return Fail(error: URLError(.badURL)).eraseToAnyPublisher()
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if authenticated {
            request.setValue("Bearer \(APIConfig.token)", forHTTPHeaderField: "Authorization")
        }

        if let body = body {
            request.httpBody = body
        }

        return URLSession.shared.dataTaskPublisher(for: request)
            .tryMap { data, response -> Data in
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw NetworkError.invalidResponse
                }

                switch httpResponse.statusCode {
                case 200...299:
                    return data
                case 401:
                    throw NetworkError.unauthorized
                case 400...499:
                    let message = String(data: data, encoding: .utf8) ?? "Client error"
                    throw NetworkError.serverError(message)
                case 500...599:
                    throw NetworkError.serverError("Server error (\(httpResponse.statusCode))")
                default:
                    throw NetworkError.invalidResponse
                }
            }
            .decode(type: T.self, decoder: JSONDecoder())
            .catch { [weak self] error -> AnyPublisher<T, Error> in
                guard let self = self else {
                    return Fail(error: error).eraseToAnyPublisher()
                }

                // Handle timeout errors
                if let urlError = error as? URLError, urlError.code == .timedOut {
                    return Fail(error: NetworkError.timeout).eraseToAnyPublisher()
                }

                // Handle 401 with automatic token refresh (retry once)
                if case NetworkError.unauthorized = error, retryCount == 0 {
                    if let refreshToken = UserDefaults.standard.string(forKey: "refresh_token"), !refreshToken.isEmpty {
                        return self.refreshToken(refreshToken: refreshToken)
                            .flatMap { newToken -> AnyPublisher<T, Error> in
                                // Save new token
                                UserDefaults.standard.set(newToken, forKey: "jwt")

                                // Retry original request with new token
                                return self.request(
                                    endpoint,
                                    method: method,
                                    body: body,
                                    authenticated: authenticated,
                                    retryCount: retryCount + 1
                                )
                            }
                            .eraseToAnyPublisher()
                    }
                }

                return Fail(error: NetworkError.unknown(error)).eraseToAnyPublisher()
            }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    /// Refresh JWT token
    func refreshToken(refreshToken: String) -> AnyPublisher<String, Error> {
        struct RefreshPayload: Encodable {
            let refresh_token: String
        }

        struct RefreshResponse: Decodable {
            let token: String
        }

        guard let body = try? JSONEncoder().encode(RefreshPayload(refresh_token: refreshToken)) else {
            return Fail(error: NetworkError.invalidResponse).eraseToAnyPublisher()
        }

        let publisher: AnyPublisher<RefreshResponse, Error> = request(
            "/auth/refresh",
            method: "POST",
            body: body,
            authenticated: false
        )

        return publisher
            .map { $0.token }
            .eraseToAnyPublisher()
    }

    /// Update last sync time
    func markSynced() {
        lastSyncTime = Date()
    }
}
