// RAGChatView.swift
import SwiftUI
import Combine

struct ChatMessage: Identifiable, Decodable {
    let id: String
    let role: String // "user" or "assistant"
    let content: String
    let timestamp: String?
}

struct RAGChatView: View {
    let caseId: String
    @State private var messages: [ChatMessage] = []
    @State private var inputText: String = ""
    @State private var isSending = false
    @State private var cancellables = Set<AnyCancellable>()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Messages list
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            ForEach(messages) { message in
                                MessageBubble(message: message)
                                    .id(message.id)
                            }
                        }
                        .padding()
                    }
                    .onChange(of: messages.count) { _ in
                        if let lastMessage = messages.last {
                            withAnimation {
                                proxy.scrollTo(lastMessage.id, anchor: .bottom)
                            }
                        }
                    }
                }

                Divider()

                // Input field
                HStack(spacing: 12) {
                    TextField("Ask about this case...", text: $inputText, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(1...5)
                        .disabled(isSending)

                    Button(action: sendMessage) {
                        Image(systemName: isSending ? "hourglass" : "arrow.up.circle.fill")
                            .font(.title2)
                            .foregroundStyle(canSend ? .blue : .gray)
                    }
                    .disabled(!canSend)
                }
                .padding()
            }
            .navigationTitle("Case Chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear(perform: loadMessages)
        }
    }

    var canSend: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSending
    }

    func loadMessages() {
        struct Response: Decodable {
            let data: [ChatMessage]
        }

        let request: AnyPublisher<Response, Error> = API.request("/cases/\(caseId)/chat", method: "GET")

        request
            .map { $0.data }
            .replaceError(with: [])
            .receive(on: RunLoop.main)
            .sink { messages = $0 }
            .store(in: &cancellables)
    }

    func sendMessage() {
        let trimmedText = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        isSending = true
        let userMessage = trimmedText
        inputText = ""

        // Optimistically add user message
        let tempUserMessage = ChatMessage(
            id: UUID().uuidString,
            role: "user",
            content: userMessage,
            timestamp: ISO8601DateFormatter().string(from: Date())
        )
        messages.append(tempUserMessage)

        struct Payload: Encodable {
            let message: String
        }

        let payload = Payload(message: userMessage)

        guard let body = try? JSONEncoder().encode(payload) else {
            isSending = false
            return
        }

        struct Response: Decodable {
            let data: ChatMessage
        }

        let request: AnyPublisher<Response, Error> = API.request("/cases/\(caseId)/chat", method: "POST", body: body)

        request
            .receive(on: RunLoop.main)
            .sink(
                receiveCompletion: { completion in
                    isSending = false
                    if case .failure = completion {
                        // Remove optimistic message on failure
                        messages.removeAll { $0.id == tempUserMessage.id }
                    }
                },
                receiveValue: { response in
                    // Add assistant response
                    messages.append(response.data)
                }
            )
            .store(in: &cancellables)
    }
}

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.role == "user" {
                Spacer(minLength: 60)
            } else {
                // Assistant avatar
                ZStack {
                    Circle()
                        .fill(AppColors.primary.opacity(0.1))
                        .frame(width: 32, height: 32)
                    Image(systemName: "brain")
                        .font(.caption)
                        .foregroundStyle(AppColors.primary)
                }
            }

            VStack(alignment: message.role == "user" ? .trailing : .leading, spacing: 6) {
                Text(message.content)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(bubbleBackground)
                    .foregroundStyle(message.role == "user" ? .white : .primary)
                    .clipShape(BubbleShape(isFromUser: message.role == "user"))
                    .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)

                if let timestamp = message.timestamp {
                    Text(formatTimestamp(timestamp))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if message.role == "user" {
                // User avatar
                ZStack {
                    Circle()
                        .fill(AppColors.primary)
                        .frame(width: 32, height: 32)
                    Image(systemName: "person.fill")
                        .font(.caption)
                        .foregroundStyle(.white)
                }
            } else {
                Spacer(minLength: 60)
            }
        }
        .transition(.asymmetric(
            insertion: .scale.combined(with: .opacity),
            removal: .opacity
        ))
    }

    var bubbleBackground: some ShapeStyle {
        if message.role == "user" {
            return AnyShapeStyle(AppColors.primary)
        } else {
            return AnyShapeStyle(Color(.systemGray6))
        }
    }

    func formatTimestamp(_ iso8601: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: iso8601) else { return "" }

        let displayFormatter = DateFormatter()
        displayFormatter.timeStyle = .short
        return displayFormatter.string(from: date)
    }
}

// Custom bubble shape
struct BubbleShape: Shape {
    let isFromUser: Bool

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: isFromUser ?
                [.topLeft, .topRight, .bottomLeft] :
                [.topLeft, .topRight, .bottomRight],
            cornerRadii: CGSize(width: 16, height: 16)
        )
        return Path(path.cgPath)
    }
}

#Preview {
    RAGChatView(caseId: "123")
}
