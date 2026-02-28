// PrismaticCatchApp.swift
import SwiftUI

@main
struct PrismaticCatchApp: App {
    @AppStorage("isAuthenticated") private var isAuthenticated = false

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .top) {
                if isAuthenticated {
                    CasesListView()
                } else {
                    LoginView()
                }

                // Network status indicator
                VStack {
                    NetworkStatusIndicator()
                        .padding(.top, 8)
                    Spacer()
                }
            }
            .withErrorHandler()
        }
    }
}

#Preview {
    CasesListView()
}