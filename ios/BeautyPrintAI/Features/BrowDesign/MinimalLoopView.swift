import SwiftUI
import PhotosUI

struct MinimalLoopView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var log: [String] = []
    @State private var busy = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var selectedImageData: Data?
    @State private var showServerSettings = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Minimal loop (Laravel only)")
                    .font(.headline)
                Text("Upload → create task → poll result. AI output from MockProvider is not a real model result.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label(selectedImageData == nil ? "Pick a photo" : "Photo selected", systemImage: "photo")
                }
                .onChange(of: pickerItem) { item in
                    Task {
                        if let item, let data = try? await item.loadTransferable(type: Data.self) {
                            selectedImageData = data
                        }
                    }
                }

                Button(busy ? "Running…" : "Run minimal loop") {
                    Task { await runLoop() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(busy || selectedImageData == nil)

                Button("Sign out", role: .destructive) {
                    environment.authStore.clear()
                }

                ScrollView {
                    LazyVStack(alignment: .leading) {
                        ForEach(Array(log.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.system(.footnote, design: .monospaced))
                        }
                    }
                }
            }
            .padding()
            .navigationTitle("Loop")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("接口地址") {
                        showServerSettings = true
                    }
                }
            }
            .sheet(isPresented: $showServerSettings) {
                NavigationStack {
                    Form {
                        APIAddressEditor()
                    }
                    .navigationTitle("接口地址")
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("完成") {
                                showServerSettings = false
                            }
                        }
                    }
                }
            }
        }
    }

    private func append(_ line: String) {
        log.append(line)
    }

    private func runLoop() async {
        guard let imageData = selectedImageData else { return }
        busy = true
        log.removeAll()
        defer { busy = false }

        let useCase = MinimalLoopUseCase(api: environment.apiClient)
        do {
            append("1. create customer")
            let customer = try await useCase.createCustomer(name: "Loop Client")
            append("   customer_id=\(customer.id)")

            append("2. upload photo")
            let photo = try await useCase.uploadPhoto(customerId: customer.id, jpegData: imageData)
            append("   photo_id=\(photo.id)")

            append("3. create design")
            let design = try await useCase.createDesign(customerId: customer.id, photoId: photo.id, title: "Loop Design")
            append("   design_id=\(design.id)")

            append("4. create AI task")
            let task = try await useCase.startAiGenerate(designId: design.id, idempotencyKey: UUID().uuidString)
            append("   task_id=\(task.id) status=\(task.status)")

            append("5. poll Laravel for result")
            var current = task
            for _ in 0..<40 {
                if current.status == "succeeded" || current.status == "failed" || current.status == "cancelled" {
                    break
                }
                try await Task.sleep(nanoseconds: 500_000_000)
                current = try await useCase.fetchTask(id: task.id)
                append("   status=\(current.status)")
            }

            if current.status == "succeeded" {
                let mock = current.result?.isMock == true
                append("DONE status=succeeded provider=\(current.result?.provider ?? "?") is_mock=\(mock)")
                if mock {
                    append("NOTE: MockProvider result — not a real AI brow design.")
                }
            } else {
                append("DONE status=\(current.status) error=\(current.errorMessage ?? "-")")
            }
        } catch {
            append("ERROR \(error.localizedDescription)")
        }
    }
}
