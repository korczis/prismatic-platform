// CaseDetailView.swift
import SwiftUI
import Combine

struct CaseDetailView: View {
    let caseId: String
    let title: String
    @State private var evidences: [EvidenceItem] = []
    @State private var cancellables = Set<AnyCancellable>()
    @State private var showAdd = false
    @State private var showChat = false
    @State private var isLoading = false
    @State private var currentStatus: String = "open"
    @State private var isUpdatingStatus = false
    @State private var showStatusPicker = false

    var body: some View {
        ZStack {
            if isLoading && evidences.isEmpty {
                LoadingView()
            } else {
                ScrollView {
                    VStack(spacing: 20) {
                        // Status Selector
                        statusSelector

                        // Stats Card
                        statsCard

                        // Evidence Section
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Evidence")
                                    .font(.title3)
                                    .fontWeight(.semibold)
                                Spacer()
                                Text("\(evidences.count)")
                                    .font(.title3)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal)

                            if evidences.isEmpty {
                                EmptyStateView(
                                    icon: "paperclip.circle",
                                    title: "No Evidence Yet",
                                    message: "Add photos, documents, or other evidence to this case",
                                    action: { showAdd = true },
                                    actionLabel: "Add Evidence"
                                )
                                .padding(.vertical, 40)
                            } else {
                                ForEach(evidences) { evidence in
                                    EvidenceCardView(evidence: evidence)
                                        .padding(.horizontal)
                                }
                            }
                        }
                    }
                    .padding(.vertical)
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showChat = true }) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.headline)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showAdd = true }) {
                    Image(systemName: "plus.circle.fill")
                        .font(.headline)
                }
            }
        }
        .onAppear(perform: load)
        .sheet(isPresented: $showAdd) {
            AddEvidenceView(caseId: caseId, onDone: {
                load()
                showAdd = false
            })
        }
        .sheet(isPresented: $showChat) {
            RAGChatView(caseId: caseId)
        }
    }

    var statsCard: some View {
        HStack(spacing: 20) {
            StatItemView(
                icon: "doc.text.fill",
                value: "\(evidences.count)",
                label: "Evidence"
            )

            Divider()
                .frame(height: 40)

            StatItemView(
                icon: "photo.fill",
                value: "\(evidences.filter { $0.type == "image" }.count)",
                label: "Photos"
            )

            Divider()
                .frame(height: 40)

            StatItemView(
                icon: "link",
                value: "\(evidences.filter { $0.source_url != nil }.count)",
                label: "Links"
            )
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        .padding(.horizontal)
    }

    var statusSelector: some View {
        Menu {
            Button(action: { updateStatus("open") }) {
                Label("Open", systemImage: currentStatus == "open" ? "checkmark" : "folder.badge.plus")
            }

            Button(action: { updateStatus("active") }) {
                Label("Active", systemImage: currentStatus == "active" ? "checkmark" : "folder.badge.gearshape")
            }

            Button(action: { updateStatus("closed") }) {
                Label("Closed", systemImage: currentStatus == "closed" ? "checkmark" : "folder.badge.checkmark")
            }
        } label: {
            HStack {
                StatusBadge(status: currentStatus)

                if isUpdatingStatus {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.systemGray6))
            .clipShape(Capsule())
        }
        .padding(.horizontal)
    }

    func load() {
        guard !isLoading else { return }
        isLoading = true

        struct Resp: Decodable { let data: [EvidenceItem] }
        API.request("/cases/\(caseId)/evidence", method: "GET")
            .map { (r: Resp) in r.data }
            .replaceError(with: [])
            .receive(on: RunLoop.main)
            .sink { loadedItems in
                evidences = loadedItems
                isLoading = false
            }
            .store(in: &cancellables)
    }

    func updateStatus(_ newStatus: String) {
        guard currentStatus != newStatus else { return }

        isUpdatingStatus = true

        struct Payload: Encodable {
            let status: String
        }

        let payload = Payload(status: newStatus)
        guard let body = try? JSONEncoder().encode(payload) else {
            isUpdatingStatus = false
            return
        }

        struct Response: Decodable {
            let data: CaseItem
        }

        let request: AnyPublisher<Response, Error> = API.request(
            "/cases/\(caseId)",
            method: "PATCH",
            body: body
        )

        request
            .receive(on: RunLoop.main)
            .sink(
                receiveCompletion: { [self] completion in
                    isUpdatingStatus = false
                    if case .failure(let error) = completion {
                        print("Status update failed: \(error)")
                    }
                },
                receiveValue: { [self] response in
                    currentStatus = response.data.status
                }
            )
            .store(in: &cancellables)
    }
}

struct StatItemView: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(AppColors.primary)

            Text(value)
                .font(.title2)
                .fontWeight(.bold)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct EvidenceCardView: View {
    let evidence: EvidenceItem

    var body: some View {
        HStack(spacing: 12) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(typeColor.opacity(0.1))
                    .frame(width: 50, height: 50)
                Image(systemName: typeIcon)
                    .font(.title3)
                    .foregroundStyle(typeColor)
            }

            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(evidence.type.capitalized)
                    .font(.headline)

                if let url = evidence.source_url {
                    Text(url)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let meta = evidence.meta, !meta.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "info.circle.fill")
                            .font(.caption2)
                        Text("\(meta.count) metadata")
                            .font(.caption2)
                    }
                    .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
    }

    var typeIcon: String {
        switch evidence.type.lowercased() {
        case "image": return "photo.fill"
        case "video": return "video.fill"
        case "document": return "doc.text.fill"
        case "audio": return "waveform"
        default: return "doc.fill"
        }
    }

    var typeColor: Color {
        switch evidence.type.lowercased() {
        case "image": return .blue
        case "video": return .purple
        case "document": return .orange
        case "audio": return .green
        default: return .gray
        }
    }
}

#Preview {
    NavigationView {
        CaseDetailView(caseId: "123", title: "Sample Case")
    }
}
