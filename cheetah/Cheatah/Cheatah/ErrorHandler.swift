// ErrorHandler.swift
import SwiftUI
import Combine

/// Global error handling and alert presentation
class ErrorHandler: ObservableObject {
    static let shared = ErrorHandler()

    @Published var currentError: ErrorAlert?

    private init() {}

    /// Show an error alert
    func show(error: Error, title: String = "Error") {
        let alert = ErrorAlert(
            id: UUID(),
            title: title,
            message: error.localizedDescription,
            primaryAction: AlertAction(title: "OK", action: {})
        )
        DispatchQueue.main.async {
            self.currentError = alert
        }
    }

    /// Show a custom error message
    func show(title: String, message: String, primaryAction: AlertAction? = nil) {
        let alert = ErrorAlert(
            id: UUID(),
            title: title,
            message: message,
            primaryAction: primaryAction ?? AlertAction(title: "OK", action: {})
        )
        DispatchQueue.main.async {
            self.currentError = alert
        }
    }

    /// Dismiss current error
    func dismiss() {
        DispatchQueue.main.async {
            self.currentError = nil
        }
    }
}

/// Error alert model
struct ErrorAlert: Identifiable {
    let id: UUID
    let title: String
    let message: String
    let primaryAction: AlertAction
    var secondaryAction: AlertAction?
}

/// Alert action model
struct AlertAction {
    let title: String
    let action: () -> Void
}

/// SwiftUI modifier for global error handling
struct ErrorHandlerModifier: ViewModifier {
    @ObservedObject var errorHandler = ErrorHandler.shared

    func body(content: Content) -> some View {
        content
            .alert(item: $errorHandler.currentError) { errorAlert in
                if let secondaryAction = errorAlert.secondaryAction {
                    return Alert(
                        title: Text(errorAlert.title),
                        message: Text(errorAlert.message),
                        primaryButton: .default(Text(errorAlert.primaryAction.title)) {
                            errorAlert.primaryAction.action()
                        },
                        secondaryButton: .cancel(Text(secondaryAction.title)) {
                            secondaryAction.action()
                        }
                    )
                } else {
                    return Alert(
                        title: Text(errorAlert.title),
                        message: Text(errorAlert.message),
                        dismissButton: .default(Text(errorAlert.primaryAction.title)) {
                            errorAlert.primaryAction.action()
                        }
                    )
                }
            }
    }
}

extension View {
    /// Apply global error handling
    func withErrorHandler() -> some View {
        modifier(ErrorHandlerModifier())
    }
}

/// Network status indicator view
struct NetworkStatusIndicator: View {
    @ObservedObject var networkManager = NetworkManager.shared

    var body: some View {
        if !networkManager.isOnline {
            HStack(spacing: 8) {
                Image(systemName: "wifi.slash")
                    .font(.caption)
                Text("Offline")
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(AppColors.danger)
            .clipShape(Capsule())
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

/// Loading overlay with optional message
struct LoadingOverlay: View {
    let message: String?

    init(message: String? = nil) {
        self.message = message
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.5)
                    .tint(.white)

                if let message = message {
                    Text(message)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.white)
                }
            }
            .padding(24)
            .background(Color(.systemGray5))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.2), radius: 16, x: 0, y: 8)
        }
    }
}
