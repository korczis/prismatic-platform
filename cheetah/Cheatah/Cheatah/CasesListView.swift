// CasesListView.swift
import SwiftUI
import Combine

struct CasesListView: View {
    @AppStorage("isAuthenticated") private var isAuthenticated = false
    @AppStorage("jwt") private var jwtToken = ""

    @State private var items: [CaseItem] = []
    @State private var cancellables = Set<AnyCancellable>()
    @State private var showingCreate = false
    @State private var showingSettings = false
    @State private var showingLogoutAlert = false
    @State private var isLoading = false
    @State private var isRefreshing = false
    @State private var searchText = ""
    @State private var selectedStatusFilter: StatusFilter = .all

    enum StatusFilter: String, CaseIterable {
        case all = "All"
        case open = "Open"
        case active = "Active"
        case closed = "Closed"

        var icon: String {
            switch self {
            case .all: return "folder.fill"
            case .open: return "folder.badge.plus"
            case .active: return "folder.badge.gearshape"
            case .closed: return "folder.badge.checkmark"
            }
        }
    }

    var filteredItems: [CaseItem] {
        var filtered = items

        // Filter by status
        if selectedStatusFilter != .all {
            filtered = filtered.filter { $0.status.lowercased() == selectedStatusFilter.rawValue.lowercased() }
        }

        // Filter by search text
        if !searchText.isEmpty {
            filtered = filtered.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
        }

        return filtered
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Filter Picker
                if !items.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(StatusFilter.allCases, id: \.self) { filter in
                                FilterChip(
                                    title: filter.rawValue,
                                    icon: filter.icon,
                                    isSelected: selectedStatusFilter == filter,
                                    count: countForFilter(filter),
                                    action: { selectedStatusFilter = filter }
                                )
                            }
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 12)
                    }
                    .background(Color(.systemGroupedBackground))

                    Divider()
                }

                // Cases List
                ZStack {
                    if isLoading && items.isEmpty {
                        LoadingView()
                    } else if items.isEmpty {
                        EmptyStateView(
                            icon: "folder.badge.plus",
                            title: "No Cases Yet",
                            message: "Create your first case to begin collecting and managing evidence securely",
                            action: { showingCreate = true },
                            actionLabel: "Create First Case"
                        )
                    } else if filteredItems.isEmpty {
                        EmptyStateView(
                            icon: "magnifyingglass",
                            title: "No Results",
                            message: searchText.isEmpty ? "No cases match the selected filter" : "No cases match '\(searchText)'",
                            action: {
                                searchText = ""
                                selectedStatusFilter = .all
                            },
                            actionLabel: "Clear Filters"
                        )
                    } else {
                        List {
                            ForEach(filteredItems) { caseItem in
                                NavigationLink(destination: CaseDetailView(caseId: caseItem.id, title: caseItem.title)) {
                                    CaseRowView(caseItem: caseItem)
                                }
                                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                            }
                        }
                        .listStyle(.insetGrouped)
                        .refreshable {
                            await refreshCases()
                        }
                    }
                }
            }
            .navigationTitle("Cases")
            .searchable(text: $searchText, prompt: "Search cases...")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        Button(action: { showingSettings = true }) {
                            Label("Settings", systemImage: "gear")
                        }

                        Divider()

                        Button(role: .destructive, action: { showingLogoutAlert = true }) {
                            Label("Logout", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    } label: {
                        Image(systemName: "person.circle.fill")
                            .font(.title3)
                            .foregroundStyle(AppColors.primary)
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingCreate = true }) {
                        Image(systemName: "plus")
                            .font(.headline)
                    }
                }
            }
            .onAppear(perform: load)
            .sheet(isPresented: $showingCreate) {
                CreateCaseView(onDone: {
                    load()
                    showingCreate = false
                })
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .alert("Logout", isPresented: $showingLogoutAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Logout", role: .destructive) {
                    logout()
                }
            } message: {
                Text("Are you sure you want to logout? You will need to sign in again to access your cases.")
            }
        }
    }

    // MARK: - Functions

    func load() {
        guard !isLoading else { return }
        isLoading = true

        struct Resp: Decodable { let data: [CaseItem] }
        API.request("/cases", method: "GET")
            .map { (r: Resp) in r.data }
            .replaceError(with: [])
            .receive(on: RunLoop.main)
            .sink { loadedItems in
                items = loadedItems
                isLoading = false
            }
            .store(in: &cancellables)
    }

    func refreshCases() async {
        isRefreshing = true
        load()
        try? await Task.sleep(nanoseconds: 500_000_000)
        isRefreshing = false
    }

    func logout() {
        // Clear authentication data
        jwtToken = ""
        isAuthenticated = false

        // Clear any cached data
        items = []
        cancellables.removeAll()
    }

    func countForFilter(_ filter: StatusFilter) -> Int {
        if filter == .all {
            return items.count
        }
        return items.filter { $0.status.lowercased() == filter.rawValue.lowercased() }.count
    }
}

// MARK: - FilterChip Component

struct FilterChip: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.subheadline)
                Text(title)
                    .font(.subheadline)
                    .fontWeight(isSelected ? .semibold : .regular)

                if count > 0 {
                    Text("\(count)")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(isSelected ? .white.opacity(0.3) : Color(.systemGray5))
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? AppColors.primary : Color(.systemGray6))
            .foregroundStyle(isSelected ? .white : .primary)
            .clipShape(Capsule())
        }
    }
}

struct CaseRowView: View {
    let caseItem: CaseItem

    var body: some View {
        HStack(spacing: 12) {
            // Icon
            ZStack {
                Circle()
                    .fill(AppColors.primary.opacity(0.1))
                    .frame(width: 50, height: 50)
                Image(systemName: "folder.fill")
                    .font(.title3)
                    .foregroundStyle(AppColors.primary)
            }

            // Content
            VStack(alignment: .leading, spacing: 6) {
                Text(caseItem.title)
                    .font(.headline)
                    .foregroundStyle(.primary)

                HStack(spacing: 8) {
                    StatusBadge(status: caseItem.status)

                    if caseItem.consent {
                        Label("Consent", systemImage: "checkmark.shield.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    CasesListView()
}
