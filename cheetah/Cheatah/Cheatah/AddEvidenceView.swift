// AddEvidenceView.swift
import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

enum EvidenceType: String, CaseIterable, Identifiable {
    case photo = "Photo"
    case video = "Video"
    case document = "Document"
    case audio = "Audio"
    case link = "Link"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .photo: return "photo"
        case .video: return "video"
        case .document: return "doc.text"
        case .audio: return "waveform"
        case .link: return "link"
        }
    }

    var color: Color {
        switch self {
        case .photo: return AppColors.primary
        case .video: return Color.purple
        case .document: return AppColors.warning
        case .audio: return AppColors.success
        case .link: return AppColors.secondary
        }
    }
}

struct AddEvidenceView: View {
    let caseId: String
    var onDone: () -> Void
    @State private var evidenceType: EvidenceType = .photo
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: Image?
    @State private var selectedFileName: String?
    @State private var linkURL: String = ""
    @State private var linkDescription: String = ""
    @State private var isUploading = false
    @State private var uploadProgress: Double = 0
    @State private var errorMessage: String?
    @State private var showingDocumentPicker = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Evidence Type Picker
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Evidence Type")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(EvidenceType.allCases) { type in
                                    Button(action: { evidenceType = type }) {
                                        VStack(spacing: 8) {
                                            ZStack {
                                                Circle()
                                                    .fill(evidenceType == type ? type.color.opacity(0.2) : Color.gray.opacity(0.1))
                                                    .frame(width: 60, height: 60)
                                                Image(systemName: type.icon)
                                                    .font(.title2)
                                                    .foregroundStyle(evidenceType == type ? type.color : .secondary)
                                            }
                                            Text(type.rawValue)
                                                .font(.caption)
                                                .fontWeight(evidenceType == type ? .semibold : .regular)
                                                .foregroundStyle(evidenceType == type ? type.color : .secondary)
                                        }
                                        .frame(width: 80)
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    .padding(.top, 12)

                    // Header Icon
                    if selectedImage == nil && selectedFileName == nil && linkURL.isEmpty {
                        ZStack {
                            Circle()
                                .fill(evidenceType.color.opacity(0.1))
                                .frame(width: 100, height: 100)
                            Image(systemName: "\(evidenceType.icon).badge.plus")
                                .font(.system(size: 44))
                                .foregroundStyle(evidenceType.color)
                        }
                        .padding(.top, 8)
                    }

                    // Content based on evidence type
                    VStack(spacing: 16) {
                        switch evidenceType {
                        case .photo:
                            if let image = selectedImage {
                                // Photo Preview
                                VStack(spacing: 12) {
                                    Text("Selected Photo")
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(.secondary)

                                    image
                                        .resizable()
                                        .scaledToFill()
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 300)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)

                                    PhotosPicker(selection: $selectedItem, matching: .images) {
                                        HStack {
                                            Image(systemName: "arrow.triangle.2.circlepath")
                                            Text("Change Photo")
                                        }
                                        .font(.subheadline)
                                        .foregroundStyle(AppColors.primary)
                                    }
                                }
                                .padding(.horizontal)
                            } else {
                                PhotosPicker(selection: $selectedItem, matching: .images) {
                                    pickerPlaceholder(icon: "photo.on.rectangle.angled", title: "Select Photo", subtitle: "Choose evidence from your photo library", color: AppColors.primary)
                                }
                                .padding(.horizontal)
                            }

                        case .video:
                            if selectedFileName != nil {
                                filePreview(icon: "video.fill", fileName: selectedFileName ?? "video.mp4", color: .purple)
                                    .padding(.horizontal)
                            } else {
                                PhotosPicker(selection: $selectedItem, matching: .videos) {
                                    pickerPlaceholder(icon: "video.badge.plus", title: "Select Video", subtitle: "Choose video evidence from your library", color: .purple)
                                }
                                .padding(.horizontal)
                            }

                        case .document:
                            if let fileName = selectedFileName {
                                filePreview(icon: "doc.text.fill", fileName: fileName, color: AppColors.warning)
                                    .padding(.horizontal)
                            } else {
                                Button(action: { showingDocumentPicker = true }) {
                                    pickerPlaceholder(icon: "doc.badge.plus", title: "Select Document", subtitle: "Choose PDF, Word, or other document file", color: AppColors.warning)
                                }
                                .padding(.horizontal)
                            }

                        case .audio:
                            if selectedFileName != nil {
                                filePreview(icon: "waveform", fileName: selectedFileName ?? "audio.m4a", color: AppColors.success)
                                    .padding(.horizontal)
                            } else {
                                Button(action: { showingDocumentPicker = true }) {
                                    pickerPlaceholder(icon: "waveform.badge.plus", title: "Select Audio", subtitle: "Choose audio recording or file", color: AppColors.success)
                                }
                                .padding(.horizontal)
                            }

                        case .link:
                            linkInputForm()
                                .padding(.horizontal)
                        }
                    }

                    // Upload Progress
                    if isUploading {
                        VStack(spacing: 12) {
                            ProgressView(value: uploadProgress)
                                .tint(AppColors.primary)

                            HStack {
                                ProgressView()
                                    .scaleEffect(0.8)
                                Text("Encrypting and uploading...")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding()
                        .background(AppColors.groupedBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                    }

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

                    // Upload Button
                    if canUpload && !isUploading {
                        Button(action: { Task { await upload() } }) {
                            HStack {
                                Image(systemName: "arrow.up.circle.fill")
                                Text("Upload Evidence")
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .foregroundStyle(.white)
                            .background(evidenceType.color)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .padding(.horizontal)
                    }

                    Spacer()
                }
            }
            .navigationTitle("Add Evidence")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onDone)
                        .disabled(isUploading)
                }
            }
            .onChange(of: selectedItem) { _ in
                Task {
                    await loadImage()
                }
            }
        }
    }

    // MARK: - Computed Properties

    var canUpload: Bool {
        switch evidenceType {
        case .photo, .video, .audio, .document:
            return selectedItem != nil || selectedFileName != nil
        case .link:
            return !linkURL.isEmpty
        }
    }

    // MARK: - Helper Views

    func pickerPlaceholder(icon: String, title: String, subtitle: String, color: Color) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundStyle(color)

            VStack(spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
        .background(AppColors.groupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(color.opacity(0.3), style: StrokeStyle(lineWidth: 2, dash: [10, 5]))
        )
    }

    func filePreview(icon: String, fileName: String, color: Color) -> some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.1))
                    .frame(width: 60, height: 60)
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(fileName)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text("Ready to upload")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: {
                selectedItem = nil
                selectedFileName = nil
            }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.gray)
            }
        }
        .padding()
        .background(AppColors.groupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    func linkInputForm() -> some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("URL")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)

                TextField("https://example.com/evidence", text: $linkURL)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .padding()
                    .background(AppColors.groupedBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .autocapitalization(.none)
                    .keyboardType(.URL)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Description (Optional)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)

                TextField("Brief description of the link", text: $linkDescription)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .padding()
                    .background(AppColors.groupedBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Functions

    func loadImage() async {
        guard let item = selectedItem else { return }

        switch evidenceType {
        case .photo:
            guard let data = try? await item.loadTransferable(type: Data.self) else { return }
            guard let uiImage = UIImage(data: data) else { return }
            selectedImage = Image(uiImage: uiImage)
            selectedFileName = nil

        case .video:
            // For video, we just get the filename
            selectedImage = nil
            selectedFileName = "video.mp4"

        case .audio:
            // For audio, we just get the filename
            selectedImage = nil
            selectedFileName = "audio.m4a"

        case .document:
            // This won't be called for documents as they use a different picker
            break

        case .link:
            // Links don't use PhotosPicker
            break
        }
    }

    func upload() async {
        isUploading = true
        errorMessage = nil
        uploadProgress = 0

        do {
            switch evidenceType {
            case .photo, .video, .audio, .document:
                try await uploadFile()

            case .link:
                try await uploadLink()
            }

            uploadProgress = 1.0
            try? await Task.sleep(nanoseconds: 200_000_000)

            isUploading = false
            onDone()
        } catch {
            errorMessage = "Upload failed: \(error.localizedDescription)"
            isUploading = false
            uploadProgress = 0
        }
    }

    func uploadFile() async throws {
        guard let item = selectedItem else {
            throw NSError(domain: "AddEvidence", code: 1, userInfo: [NSLocalizedDescriptionKey: "No file selected"])
        }

        guard let data = try? await item.loadTransferable(type: Data.self) else {
            throw NSError(domain: "AddEvidence", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to load file"])
        }

        // Simulate progress
        uploadProgress = 0.3
        try? await Task.sleep(nanoseconds: 300_000_000)

        let key = CryptoManager.generateRandomKey()
        let cipher = try CryptoManager.encrypt(data: data, key: key)
        let sha = CryptoManager.hash(data: data)

        uploadProgress = 0.6
        try? await Task.sleep(nanoseconds: 300_000_000)

        let typeString: String = {
            switch evidenceType {
            case .photo: return "image"
            case .video: return "video"
            case .audio: return "audio"
            case .document: return "document"
            case .link: return "link"
            }
        }()

        let fileName: String = {
            switch evidenceType {
            case .photo: return "photo.jpg"
            case .video: return selectedFileName ?? "video.mp4"
            case .audio: return selectedFileName ?? "audio.m4a"
            case .document: return selectedFileName ?? "document.pdf"
            case .link: return "link.txt"
            }
        }()

        struct Payload: Encodable {
            let type: String
            let file_base64: String
            let sha256: String
            let meta: [String: String]
        }

        let p = Payload(
            type: typeString,
            file_base64: cipher.base64EncodedString(),
            sha256: sha,
            meta: ["filename": fileName]
        )

        let body = try JSONEncoder().encode(p)
        uploadProgress = 0.8

        let _: [String: String] = try await API.request("/cases/\(caseId)/evidence", method: "POST", body: body).async()
    }

    func uploadLink() async throws {
        guard !linkURL.isEmpty else {
            throw NSError(domain: "AddEvidence", code: 3, userInfo: [NSLocalizedDescriptionKey: "URL is empty"])
        }

        uploadProgress = 0.5

        struct Payload: Encodable {
            let type = "link"
            let url: String
            let description: String
        }

        let p = Payload(url: linkURL, description: linkDescription.isEmpty ? linkURL : linkDescription)
        let body = try JSONEncoder().encode(p)

        uploadProgress = 0.8

        let _: [String: String] = try await API.request("/cases/\(caseId)/evidence", method: "POST", body: body).async()
    }
}

#Preview {
    AddEvidenceView(caseId: "123", onDone: {})
}
