// SettingsView.swift
import SwiftUI
import Combine

struct SettingsView: View {
    @AppStorage("apiBaseURL") private var apiBaseURL = "https://api.prismatic.dev/api"
    @AppStorage("jwt") private var jwtToken = ""

    @State private var tempURL: String = ""
    @State private var tempToken: String = ""
    @State private var isTestingConnection = false
    @State private var connectionStatus: ConnectionStatus?
    @State private var showingResetAlert = false
    @State private var cancellables = Set<AnyCancellable>()
    @Environment(\.dismiss) private var dismiss

    enum ConnectionStatus {
        case success(String)
        case failure(String)
    }

    var body: some View {
        NavigationView {
            Form {
                // API Configuration Section
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "link.circle.fill")
                                .foregroundStyle(AppColors.primary)
                                .font(.title3)
                            Text("API Base URL")
                                .font(.headline)
                        }

                        TextField("https://api.prismatic.dev/api", text: $tempURL)
                            .textFieldStyle(.roundedBorder)
                            .autocapitalization(.none)
                            .keyboardType(.URL)

                        Text("The backend API endpoint for Cheetah services")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Backend Configuration")
                }

                // Authentication Section
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "key.fill")
                                .foregroundStyle(AppColors.warning)
                                .font(.title3)
                            Text("JWT Token")
                                .font(.headline)
                        }

                        SecureField("eyJhbGci...", text: $tempToken)
                            .textFieldStyle(.roundedBorder)
                            .autocapitalization(.none)
                            .font(.system(.caption, design: .monospaced))

                        if !tempToken.isEmpty {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppColors.success)
                                Text("Token configured")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(AppColors.warning)
                                Text("No authentication token")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Authentication")
                } footer: {
                    Text("JWT token obtained from login. Stored securely on device.")
                        .font(.caption2)
                }

                // Connection Test Section
                Section {
                    Button(action: testConnection) {
                        HStack {
                            Image(systemName: isTestingConnection ? "arrow.triangle.2.circlepath" : "network")
                                .foregroundStyle(AppColors.primary)

                            Text(isTestingConnection ? "Testing Connection..." : "Test Connection")
                                .font(.headline)

                            Spacer()

                            if isTestingConnection {
                                ProgressView()
                                    .scaleEffect(0.8)
                            }
                        }
                    }
                    .disabled(isTestingConnection || tempURL.isEmpty)

                    if let status = connectionStatus {
                        switch status {
                        case .success(let message):
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppColors.success)
                                    .font(.title2)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Connected")
                                        .font(.headline)
                                        .foregroundStyle(AppColors.success)
                                    Text(message)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 8)

                        case .failure(let message):
                            HStack(spacing: 12) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(AppColors.danger)
                                    .font(.title2)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Connection Failed")
                                        .font(.headline)
                                        .foregroundStyle(AppColors.danger)
                                    Text(message)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                    }
                } header: {
                    Text("Connectivity")
                }

                // Presets Section
                Section {
                    Button(action: { loadPreset(.production) }) {
                        HStack {
                            Image(systemName: "cloud.fill")
                            Text("Production")
                            Spacer()
                            Text("api.prismatic.dev")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button(action: { loadPreset(.staging) }) {
                        HStack {
                            Image(systemName: "cloud")
                            Text("Staging")
                            Spacer()
                            Text("staging-api.prismatic.dev")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button(action: { loadPreset(.local) }) {
                        HStack {
                            Image(systemName: "laptopcomputer")
                            Text("Local Development")
                            Spacer()
                            Text("localhost:4000")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Server Presets")
                } footer: {
                    Text("Quick access to common server configurations")
                        .font(.caption2)
                }

                // Actions Section
                Section {
                    Button(role: .destructive, action: { showingResetAlert = true }) {
                        HStack {
                            Image(systemName: "arrow.counterclockwise")
                            Text("Reset to Defaults")
                        }
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Current Settings:")
                            .font(.caption)
                            .fontWeight(.semibold)
                        Text("URL: \(apiBaseURL)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("Token: \(jwtToken.isEmpty ? "Not configured" : "Configured (\(jwtToken.prefix(20))...)")")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveSettings()
                    }
                    .fontWeight(.semibold)
                    .disabled(tempURL.isEmpty)
                }
            }
            .alert("Reset Settings", isPresented: $showingResetAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Reset", role: .destructive) {
                    resetToDefaults()
                }
            } message: {
                Text("This will reset all API configuration to default values. You will need to reconfigure your authentication token.")
            }
            .onAppear {
                tempURL = apiBaseURL
                tempToken = jwtToken
            }
        }
    }

    // MARK: - Actions

    func saveSettings() {
        apiBaseURL = tempURL.trimmingCharacters(in: .whitespacesAndNewlines)
        jwtToken = tempToken.trimmingCharacters(in: .whitespacesAndNewlines)

        // Update API configuration
        if let url = URL(string: apiBaseURL) {
            APIConfig.baseURL = url
        }

        dismiss()
    }

    func testConnection() {
        guard let url = URL(string: tempURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            connectionStatus = .failure("Invalid URL format")
            return
        }

        isTestingConnection = true
        connectionStatus = nil

        // Test health endpoint
        let healthURL = url.appendingPathComponent("health")
        var request = URLRequest(url: healthURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 10

        URLSession.shared.dataTaskPublisher(for: request)
            .tryMap { data, response -> (Data, HTTPURLResponse) in
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw URLError(.badServerResponse)
                }
                return (data, httpResponse)
            }
            .receive(on: RunLoop.main)
            .sink(
                receiveCompletion: { [self] completion in
                    isTestingConnection = false

                    switch completion {
                    case .finished:
                        break
                    case .failure(let error):
                        if let urlError = error as? URLError {
                            switch urlError.code {
                            case .cannotConnectToHost:
                                connectionStatus = .failure("Cannot reach server. Check URL and network connection.")
                            case .timedOut:
                                connectionStatus = .failure("Connection timeout. Server may be down.")
                            case .notConnectedToInternet:
                                connectionStatus = .failure("No internet connection.")
                            default:
                                connectionStatus = .failure("Network error: \(urlError.localizedDescription)")
                            }
                        } else {
                            connectionStatus = .failure("Error: \(error.localizedDescription)")
                        }
                    }
                },
                receiveValue: { [self] data, response in
                    if response.statusCode == 200 {
                        // Try to parse health response
                        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                           let status = json["status"] as? String,
                           let version = json["version"] as? String {
                            connectionStatus = .success("Server healthy (v\(version))")
                        } else {
                            connectionStatus = .success("Server responded with status \(response.statusCode)")
                        }
                    } else {
                        connectionStatus = .failure("Server returned status code \(response.statusCode)")
                    }
                }
            )
            .store(in: &cancellables)
    }

    func loadPreset(_ preset: ServerPreset) {
        tempURL = preset.url
        connectionStatus = nil
    }

    func resetToDefaults() {
        tempURL = "https://api.prismatic.dev/api"
        tempToken = ""
        connectionStatus = nil
    }

    enum ServerPreset {
        case production
        case staging
        case local

        var url: String {
            switch self {
            case .production:
                return "https://api.prismatic.dev/api"
            case .staging:
                return "https://staging-api.prismatic.dev/api"
            case .local:
                return "http://localhost:4000/api"
            }
        }
    }
}

#Preview {
    SettingsView()
}
