import SwiftUI

struct ServerConfigSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var serverURL: String = NetworkManager.shared.baseURLString
    @State private var testStatusText: String? = nil
    @State private var isTesting = false
    @State private var isSuccess = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("SERVER HOST / CLOUDFLARE URL").font(.caption.bold())) {
                    TextField("http://127.0.0.1:8000 or https://...trycloudflare.com", text: $serverURL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .font(.subheadline)
                    
                    Button {
                        testConnection()
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView()
                                    .padding(.trailing, 4)
                            } else if let _ = testStatusText {
                                Image(systemName: isSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundColor(isSuccess ? .green : .red)
                            }
                            Text(isTesting ? "Testing Connection..." : "Test Connection")
                                .font(.subheadline.bold())
                        }
                    }
                    .disabled(isTesting || serverURL.trimmingCharacters(in: .whitespaces).isEmpty)
                    
                    if let status = testStatusText {
                        Text(status)
                            .font(.caption)
                            .foregroundColor(isSuccess ? .green : .red)
                    }
                }
                
                Section(header: Text("QUICK PRESETS").font(.caption.bold())) {
                    Button {
                        serverURL = "http://127.0.0.1:8000"
                        testConnection()
                    } label: {
                        HStack {
                            Image(systemName: "laptopcomputer")
                            Text("Simulator (127.0.0.1:8000)")
                        }
                    }
                    
                    Button {
                        serverURL = "https://ios-app-backend-qjc7.vercel.app"
                        testConnection()
                    } label: {
                        HStack {
                            Image(systemName: "cloud.fill")
                            Text("Vercel Cloud (Live HTTPS)")
                        }
                    }
                    
                    Button {
                        serverURL = "http://172.20.10.5:8000"
                        testConnection()
                    } label: {
                        HStack {
                            Image(systemName: "iphone.gen3")
                            Text("Physical iPhone Wi-Fi (172.20.10.5:8000)")
                        }
                    }
                }
                
                Section(header: Text("TIPS").font(.caption.bold())) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• On iOS Simulator: Use 127.0.0.1:8000")
                            .font(.caption)
                        Text("• On Real iPhone (Same Wi-Fi): Use your Mac's IP (e.g. 172.20.10.5:8000)")
                            .font(.caption)
                        Text("• On 4G/Cellular: Use your Cloudflare Tunnel URL (https://...trycloudflare.com)")
                            .font(.caption)
                    }
                    .foregroundColor(OutingTheme.secondaryText)
                }
            }
            .navigationTitle("Server Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        NetworkManager.shared.baseURLString = serverURL.trimmingCharacters(in: .whitespaces)
                        dismiss()
                    }
                    .font(.headline.bold())
                    .foregroundColor(OutingTheme.brandOrange)
                }
            }
        }
    }
    
    private func testConnection() {
        let clean = serverURL.trimmingCharacters(in: .whitespaces)
        guard let url = URL(string: clean) else {
            testStatusText = "Invalid URL syntax"
            isSuccess = false
            return
        }
        
        isTesting = true
        testStatusText = nil
        
        Task {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 2.5
            config.timeoutIntervalForResource = 2.5
            config.waitsForConnectivity = false
            let session = URLSession(configuration: config)
            
            do {
                var request = URLRequest(url: url)
                request.timeoutInterval = 2.5
                let (_, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                    await MainActor.run {
                        isTesting = false
                        isSuccess = true
                        testStatusText = "Connected successfully to Outing Server!"
                        NetworkManager.shared.baseURLString = clean
                    }
                } else {
                    await MainActor.run {
                        isTesting = false
                        isSuccess = false
                        testStatusText = "Server responded with status \((response as? HTTPURLResponse)?.statusCode ?? 0)"
                    }
                }
            } catch {
                await MainActor.run {
                    isTesting = false
                    isSuccess = false
                    testStatusText = "Offline (Local Cache Active)"
                }
            }
        }
    }
}
