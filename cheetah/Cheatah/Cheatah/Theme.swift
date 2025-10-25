// Theme.swift
import SwiftUI

enum AppColors {
    static let primary = Color.blue
    static let secondary = Color.cyan
    static let accent = Color.indigo
    static let success = Color.green
    static let warning = Color.orange
    static let danger = Color.red

    // Case status colors
    static let statusOpen = Color.blue
    static let statusActive = Color.green
    static let statusClosed = Color.gray

    // Backgrounds
    static let cardBackground = Color(.systemBackground)
    static let groupedBackground = Color(.systemGroupedBackground)
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var action: (() -> Void)? = nil
    var actionLabel: String? = nil

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                Text(title)
                    .font(.title2)
                    .fontWeight(.semibold)

                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            if let action = action, let actionLabel = actionLabel {
                Button(action: action) {
                    Label(actionLabel, systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(AppColors.primary)
                        .clipShape(Capsule())
                }
                .padding(.top, 8)
            }
        }
        .padding()
    }
}

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .scaleEffect(1.2)
            Text("Loading...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

struct StatusBadge: View {
    let status: String

    var body: some View {
        Text(status.uppercased())
            .font(.caption)
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(statusColor)
            .clipShape(Capsule())
    }

    var statusColor: Color {
        switch status.lowercased() {
        case "open": return AppColors.statusOpen
        case "active": return AppColors.statusActive
        case "closed": return AppColors.statusClosed
        default: return .gray
        }
    }
}

#Preview {
    VStack(spacing: 40) {
        EmptyStateView(
            icon: "folder.badge.plus",
            title: "No Cases Yet",
            message: "Create your first case to get started with evidence collection",
            action: {},
            actionLabel: "Create Case"
        )

        StatusBadge(status: "open")
        StatusBadge(status: "active")
        StatusBadge(status: "closed")
    }
}
