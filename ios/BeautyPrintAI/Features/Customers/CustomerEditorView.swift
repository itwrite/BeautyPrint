import SwiftUI

enum CustomerEditorMode {
    case create
    case edit(CustomerDTO)
}

struct CustomerEditorView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.dismiss) private var dismiss

    let mode: CustomerEditorMode
    var onSaved: (CustomerDTO) -> Void

    @State private var name = ""
    @State private var phone = ""
    @State private var notes = ""
    @State private var errorText: String?
    @State private var busy = false

    var body: some View {
        Form {
            Section("基本信息") {
                TextField("姓名", text: $name)
                TextField("手机", text: $phone)
                    .keyboardType(.phonePad)
                TextField("备注", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
            }
            if let errorText {
                Text(errorText).foregroundStyle(.red)
            }
        }
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(busy ? "保存中…" : "保存") {
                    Task { await save() }
                }
                .disabled(busy || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear {
            if case .edit(let customer) = mode {
                name = customer.name
                phone = customer.phone ?? ""
                notes = customer.notes ?? ""
            }
        }
    }

    private var title: String {
        switch mode {
        case .create: return "新增客户"
        case .edit: return "编辑客户"
        }
    }

    private func save() async {
        busy = true
        errorText = nil
        defer { busy = false }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            let saved: CustomerDTO
            switch mode {
            case .create:
                saved = try await useCase.createCustomer(
                    name: trimmedName,
                    phone: trimmedPhone.isEmpty ? nil : trimmedPhone,
                    notes: trimmedNotes.isEmpty ? nil : trimmedNotes
                )
            case .edit(let customer):
                saved = try await useCase.updateCustomer(
                    id: customer.id,
                    name: trimmedName,
                    phone: trimmedPhone.isEmpty ? nil : trimmedPhone,
                    notes: trimmedNotes.isEmpty ? nil : trimmedNotes
                )
            }
            onSaved(saved)
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
