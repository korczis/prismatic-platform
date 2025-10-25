// LoginView.swift
import SwiftUI
import Combine

struct LoginView: View {
    @AppStorage("jwt") private var jwtToken = ""
    @AppStorage("isAuthenticated") private var isAuthenticated = false

    @State private var email: String = ""
    @State private var password: String = ""
    @State private var isLoggingIn = false
    @State private var errorMessage: String?
    @State private var cancellables = Set<AnyCancellable>()
    @FocusState private var focusedField: Field?

    enum Field {
        case email
        case password
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 32) {
                    // Logo/Header
                    VStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [AppColors.primary, AppColors.secondary],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 120, height: 120)
                                .shadow(color: AppColors.primary.opacity(0.3), radius: 20, x: 0, y: 10)

                            Image(systemName: "shield.checkered")
                                .font(.system(size: 56))
                                .foregroundStyle(.white)
                        }
                        .padding(.top, 40)

                        VStack(spacing: 8) {
                            Text("Cheetah")
                                .font(.largeTitle)
                                .fontWeight(.bold)
                                .foregroundStyle(.primary)

                            Text("Digital Evidence Collection")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Login Form
                    VStack(spacing: 20) {
                        // Email Field
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Email", systemImage: "envelope.fill")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(.secondary)

                            TextField("investigator@prismatic.com", text: $email)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .padding()
                                .background(AppColors.groupedBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(focusedField == .email ? AppColors.primary : Color.clear, lineWidth: 2)
                                )
                                .focused($focusedField, equals: .email)
                                .autocapitalization(.none)
                                .keyboardType(.emailAddress)
                                .textContentType(.emailAddress)
                                .submitLabel(.next)
                                .onSubmit {
                                    focusedField = .password
                                }
                        }

                        // Password Field
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Password", systemImage: "lock.fill")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(.secondary)

                            SecureField("Investigator123", text: $password)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .padding()
                                .background(AppColors.groupedBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(focusedField == .password ? AppColors.primary : Color.clear, lineWidth: 2)
                                )
                                .focused($focusedField, equals: .password)
                                .textContentType(.password)
                                .submitLabel(.go)
                                .onSubmit {
                                    login()
                                }
                        }

                        // Error Message
                        if let error = errorMessage {
                            HStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(AppColors.danger)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Login Failed")
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(AppColors.danger)
                                    Text(error)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding()
                            .background(AppColors.danger.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        // Login Button
                        Button(action: login) {
                            HStack(spacing: 12) {
                                if isLoggingIn {
                                    ProgressView()
                                        .tint(.white)
                                        .scaleEffect(0.9)
                                    Text("Signing In...")
                                        .fontWeight(.semibold)
                                } else {
                                    Image(systemName: "arrow.right.circle.fill")
                                    Text("Sign In")
                                        .fontWeight(.semibold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .foregroundStyle(.white)
                            .background(
                                LinearGradient(
                                    colors: canLogin ? [AppColors.primary, AppColors.secondary] : [.gray, .gray],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .shadow(color: canLogin ? AppColors.primary.opacity(0.3) : .clear, radius: 8, x: 0, y: 4)
                        }
                        .disabled(!canLogin || isLoggingIn)
                        .padding(.top, 8)
                    }
                    .padding(.horizontal)

                    // Additional Options
                    VStack(spacing: 16) {
                        Divider()
                            .padding(.horizontal)

                        HStack(spacing: 20) {
                            Button(action: {}) {
                                Text("Forgot Password?")
                                    .font(.subheadline)
                                    .foregroundStyle(AppColors.primary)
                            }

                            Divider()
                                .frame(height: 20)

                            Button(action: {}) {
                                Text("Need Help?")
                                    .font(.subheadline)
                                    .foregroundStyle(AppColors.primary)
                            }
                        }
                    }
                    .padding(.top, 8)

                    Spacer()

                    // Footer
                    VStack(spacing: 8) {
                        Text("Secure Authentication")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 6) {
                            Image(systemName: "lock.shield.fill")
                                .font(.caption2)
                            Text("256-bit encryption • JWT tokens")
                                .font(.caption2)
                        }
                        .foregroundStyle(.tertiary)
                    }
                    .padding(.bottom, 20)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarHidden(true)
            .onAppear {
                focusedField = .email
            }
        }
    }

    // MARK: - Computed Properties

    var canLogin: Bool {
        !email.isEmpty && !password.isEmpty && !isLoggingIn
    }

    // MARK: - Functions

    func login() {
        guard canLogin else { return }

        isLoggingIn = true
        errorMessage = nil

        struct LoginPayload: Encodable {
            let email: String
            let password: String
        }

        let payload = LoginPayload(email: email, password: password)

        guard let body = try? JSONEncoder().encode(payload) else {
            errorMessage = "Failed to prepare login request"
            isLoggingIn = false
            return
        }

        struct LoginResponse: Decodable {
            let token: String
            let refresh_token: String?
            let user: UserInfo
        }

        struct UserInfo: Decodable {
            let id: String
            let email: String
            let name: String
            let role: String?
        }

        let request: AnyPublisher<LoginResponse, Error> = API.request("/auth/login", method: "POST", body: body, authenticated: false)

        request
            .receive(on: RunLoop.main)
            .sink(
                receiveCompletion: { [self] completion in
                    isLoggingIn = false

                    switch completion {
                    case .finished:
                        break
                    case .failure(let error):
                        // Handle specific error cases
                        if let urlError = error as? URLError {
                            switch urlError.code {
                            case .cannotConnectToHost:
                                errorMessage = "Cannot reach server. Check your network and API settings."
                            case .timedOut:
                                errorMessage = "Connection timeout. Server may be down."
                            default:
                                errorMessage = "Network error. Please try again."
                            }
                        } else {
                            errorMessage = "Invalid credentials. Please check your email and password."
                        }
                    }
                },
                receiveValue: { [self] response in
                    // Save JWT token
                    jwtToken = response.token

                    // Save refresh token if provided
                    if let refreshToken = response.refresh_token {
                        UserDefaults.standard.set(refreshToken, forKey: "refresh_token")
                    }

                    // Update API configuration with new token
                    if !jwtToken.isEmpty {
                        isAuthenticated = true
                    }

                    // Clear password for security
                    password = ""
                }
            )
            .store(in: &cancellables)
    }
}

#Preview {
    LoginView()
}
