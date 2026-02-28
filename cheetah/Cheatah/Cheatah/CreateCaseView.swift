// CreateCaseView.swift
import SwiftUI
import Combine

struct CreateCaseView: View {
    var onDone: () -> Void
    @State private var title: String = ""
    @State private var consent: Bool = false
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var cancellables = Set<AnyCancellable>()
    @FocusState private var isTitleFocused: Bool

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header Icon
                    ZStack {
                        Circle()
                            .fill(AppColors.primary.opacity(0.1))
                            .frame(width: 80, height: 80)
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 36))
                            .foregroundStyle(AppColors.primary)
                    }
                    .padding(.top, 20)

                    // Title Section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Case Title")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)

                        TextField("Enter case name", text: $title)
                            .textFieldStyle(.plain)
                            .font(.body)
                            .padding()
                            .background(AppColors.groupedBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isTitleFocused ? AppColors.primary : Color.clear, lineWidth: 2)
                            )
                            .focused($isTitleFocused)
                            .autocapitalization(.words)
                    }
                    .padding(.horizontal)

                    // Consent Section
                    VStack(spacing: 16) {
                        Toggle(isOn: $consent) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Image(systemName: consent ? "checkmark.shield.fill" : "shield")
                                        .foregroundStyle(consent ? .green : .secondary)
                                    Text("Consent Obtained")
                                        .font(.body)
                                        .fontWeight(.medium)
                                }

                                Text("Legal consent has been obtained from relevant parties")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(SwitchToggleStyle(tint: AppColors.success))
                        .padding()
                        .background(AppColors.groupedBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.horizontal)

                    // Error Message
                    if let error = errorMessage {
                        HStack(spacing: 12) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(.red)
                            Spacer()
                        }
                        .padding()
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                    }

                    // Create Button
                    Button(action: createCase) {
                        HStack {
                            if isCreating {
                                ProgressView()
                                    .tint(.white)
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "plus.circle.fill")
                                Text("Create Case")
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .foregroundStyle(.white)
                        .background(title.isEmpty || isCreating ? Color.gray : AppColors.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(title.isEmpty || isCreating)
                    .padding(.horizontal)
                    .padding(.top, 8)

                    Spacer()
                }
            }
            .navigationTitle("New Case")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onDone)
                        .disabled(isCreating)
                }
            }
            .onAppear {
                isTitleFocused = true
            }
        }
    }

    func createCase() {
        guard !title.isEmpty else { return }

        isCreating = true
        errorMessage = nil

        struct Payload: Encodable {
            let title: String
            let consent: Bool
            let status: String
        }

        let payload = Payload(title: title, consent: consent, status: "open")

        guard let body = try? JSONEncoder().encode(payload) else {
            errorMessage = "Failed to encode case data"
            isCreating = false
            return
        }

        struct Response: Decodable {
            let data: CaseItem
        }

        let request: AnyPublisher<Response, Error> = API.request("/cases", method: "POST", body: body)

        request
            .receive(on: RunLoop.main)
            .sink(
                receiveCompletion: { completion in
                    isCreating = false
                    switch completion {
                    case .finished:
                        onDone()
                    case .failure(let error):
                        errorMessage = "Failed to create case: \(error.localizedDescription)"
                    }
                },
                receiveValue: { _ in }
            )
            .store(in: &cancellables)
    }
}

#Preview {
    CreateCaseView(onDone: {})
}
