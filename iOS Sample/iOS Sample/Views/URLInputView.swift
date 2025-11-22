import SwiftUI

/// A simple view to input a firmware URL
struct URLInputView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var urlString: String
    let onSubmit: () -> Void

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Firmware URL")) {
                    TextField("https://example.com/file.zip", text: $urlString)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                }
            }
            .navigationTitle("Enter URL")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") {
                        onSubmit()
                        dismiss()
                    }
                    .disabled(urlString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
