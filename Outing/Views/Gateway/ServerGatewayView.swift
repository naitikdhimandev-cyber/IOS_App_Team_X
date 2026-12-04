import SwiftUI

struct ServerGatewayView: View {
    var onContinue: () -> Void
    
    @State private var serverURL: String = NetworkManager.shared.baseURLString
    @State private var isTesting: Bool = false
    @State private var testStatusText: String? = nil
    @State private var isSuccess: Bool = false
    
    var body: some View {
        ZStack {
            OutingTheme.background
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 28) {
                        // MARK: - Header & Brand Badge
                        VStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [OutingTheme.brandOrange.opacity(0.25), Color.purple.opacity(0.15)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 84, height: 84)
                                
                                Image(systemName: "antenna.radiowaves.left.and.right")
                                    .font(.system(size: 38, weight: .bold))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [OutingTheme.brandOrange, Color(hex: "FF855D")],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                            }
                            .padding(.top, 24)
                            
                            VStack(spacing: 6) {
                                Text("Select Server Link")
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .foregroundColor(OutingTheme.primaryText)
                                
                                Text("Choose your FastAPI backend environment for this session")
                                    .font(.subheadline)
                                    .foregroundColor(OutingTheme.secondaryText)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 24)
                            }
                        }
                        
                        // MARK: - Server URL Input Card
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("SERVER ENDPOINT")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(OutingTheme.secondaryText)
                                Spacer()
                                if testStatusText != nil {
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(isSuccess ? Color.green : Color.red)
                                            .frame(width: 6, height: 6)
                                        Text(isSuccess ? "Online" : "Unreachable")
                                            .font(.caption2.bold())
                                            .foregroundColor(isSuccess ? .green : .red)
                                    }
                                }
                            }
                            
                            HStack(spacing: 10) {
                                Image(systemName: "network")
                                    .foregroundColor(OutingTheme.brandOrange)
                                    .font(.subheadline)
                                
                                TextField("http://127.0.0.1:8000", text: $serverURL)
                                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                                    .autocorrectionDisabled()
                                    .textInputAutocapitalization(.never)
                                    .foregroundColor(OutingTheme.primaryText)
                                
                                if !serverURL.isEmpty {
                                    Button {
                                        serverURL = ""
                                        testStatusText = nil
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundColor(OutingTheme.secondaryText)
                                    }
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 14)
                            .background(OutingTheme.elevatedCard)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                            )
                            
                            // Test Button & Status Message
                            HStack {
                                Button {
                                    testConnection()
                                } label: {
                                    HStack(spacing: 6) {
                                        if isTesting {
                                            ProgressView()
                                                .scaleEffect(0.8)
                                        } else {
                                            Image(systemName: "bolt.fill")
                                                .font(.caption.bold())
                                        }
                                        Text(isTesting ? "Testing..." : "Test Connection")
                                            .font(.caption.bold())
                                    }
                                    .foregroundColor(OutingTheme.brandOrange)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(OutingTheme.brandOrange.opacity(0.12))
                                    .clipShape(Capsule())
                                }
                                .disabled(isTesting || serverURL.trimmingCharacters(in: .whitespaces).isEmpty)
                                
                                Spacer()
                                
                                if let status = testStatusText {
                                    Text(status)
                                        .font(.caption2)
                                        .foregroundColor(isSuccess ? .green : .red)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .padding(18)
                        .background(OutingTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .padding(.horizontal, 20)
                        
                        // MARK: - Quick Presets
                        VStack(alignment: .leading, spacing: 14) {
                            Text("QUICK PRESETS")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(OutingTheme.secondaryText)
                                .padding(.horizontal, 24)
                            
                            VStack(spacing: 10) {
                                presetRow(
                                    title: "iOS Simulator",
                                    url: "http://127.0.0.1:8000",
                                    icon: "laptopcomputer",
                                    description: "Default for Xcode iPhone Simulator"
                                )
                                
                                presetRow(
                                    title: "Physical iPhone (Wi-Fi)",
                                    url: "http://172.20.10.5:8000",
                                    icon: "iphone.gen3",
                                    description: "Local Wi-Fi Network IP"
                                )
                                
                                presetRow(
                                    title: "Vercel Cloud (Live)",
                                    url: "https://ios-app-backend-qjc7.vercel.app",
                                    icon: "cloud.fill",
                                    description: "Live HTTPS backend (works on Wi-Fi & 4G/5G)"
                                )
                            }
                            .padding(.horizontal, 20)
                        }
                    }
                    .padding(.bottom, 24)
                }
                
                // MARK: - Bottom CTA: Connect & Enter App
                VStack(spacing: 10) {
                    Button {
                        applyAndContinue()
                    } label: {
                        HStack(spacing: 8) {
                            Text("Connect & Continue")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                            Image(systemName: "arrow.right")
                                .font(.system(size: 15, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "FF5B35"), Color(hex: "FF784E")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Color(hex: "FF5B35").opacity(0.35), radius: 10, y: 5)
                    }
                    .disabled(serverURL.trimmingCharacters(in: .whitespaces).isEmpty)
                    
                    // Offline Demo Bypass: Guarantees zero freezes even without local Wi-Fi / server
                    Button {
                        continueOfflineDemo()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill")
                                .foregroundColor(OutingTheme.brandOrange)
                                .font(.caption.bold())
                            Text("Skip & Explore (Offline Demo Mode)")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(OutingTheme.primaryText.opacity(0.85))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(OutingTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(OutingTheme.cardBackground.ignoresSafeArea())
            }
        }
        .onAppear {
            testConnection()
        }
    }
    
    private func presetRow(title: String, url: String, icon: String, description: String) -> some View {
        let isSelected = serverURL.trimmingCharacters(in: .whitespaces) == url
        return Button {
            let gen = UISelectionFeedbackGenerator()
            gen.selectionChanged()
            serverURL = url
            testConnection()
        } label: {
            HStack(spacing: 14) {
                Circle()
                    .fill(isSelected ? OutingTheme.brandOrange.opacity(0.2) : OutingTheme.elevatedCard)
                    .frame(width: 42, height: 42)
                    .overlay(
                        Image(systemName: icon)
                            .foregroundColor(isSelected ? OutingTheme.brandOrange : OutingTheme.secondaryText)
                            .font(.subheadline.bold())
                    )
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.bold())
                        .foregroundColor(OutingTheme.primaryText)
                    Text(url)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(isSelected ? OutingTheme.brandOrange : OutingTheme.secondaryText)
                        .lineLimit(1)
                }
                
                Spacer()
                
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? OutingTheme.brandOrange : OutingTheme.secondaryText.opacity(0.4))
                    .font(.title3)
            }
            .padding(14)
            .background(OutingTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? OutingTheme.brandOrange : Color.white.opacity(0.08), lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }
    
    private func normalizedURLString(_ raw: String) -> String {
        var clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while clean.hasSuffix("/") {
            clean.removeLast()
        }
        if !clean.isEmpty && !clean.hasPrefix("http://") && !clean.hasPrefix("https://") {
            clean = "http://" + clean
        }
        return clean
    }
    
    private func testConnection() {
        let clean = normalizedURLString(serverURL)
        guard let url = URL(string: clean) else {
            testStatusText = "Invalid URL"
            isSuccess = false
            isTesting = false
            return
        }
        
        isTesting = true
        testStatusText = nil
        
        Task {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 2.0
            config.timeoutIntervalForResource = 2.0
            config.waitsForConnectivity = false
            let session = URLSession(configuration: config)
            
            do {
                var request = URLRequest(url: url)
                request.timeoutInterval = 2.0
                
                // Strict 2.0 second timeout race to prevent physical iPhone hangs
                try await withThrowingTaskGroup(of: (Data, URLResponse).self) { group in
                    group.addTask {
                        try await session.data(for: request)
                    }
                    group.addTask {
                        try await Task.sleep(nanoseconds: 2_000_000_000)
                        throw URLError(.timedOut)
                    }
                    
                    let result = try await group.next()!
                    group.cancelAll()
                    
                    let (_, response) = result
                    await MainActor.run {
                        self.isTesting = false
                        if let http = response as? HTTPURLResponse, (200...399).contains(http.statusCode) {
                            self.isSuccess = true
                            self.testStatusText = "Online (HTTP \(http.statusCode))"
                        } else {
                            self.isSuccess = false
                            self.testStatusText = "Offline (Local Cache)"
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    self.isTesting = false
                    self.isSuccess = false
                    self.testStatusText = "Offline (Local Cache)"
                }
            }
        }
    }
    
    private func applyAndContinue() {
        let clean = normalizedURLString(serverURL)
        guard !clean.isEmpty else { return }
        
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
        
        NetworkManager.shared.baseURLString = clean
        onContinue()
    }
    
    private func continueOfflineDemo() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
        
        let clean = normalizedURLString(serverURL)
        if !clean.isEmpty {
            NetworkManager.shared.baseURLString = clean
        }
        
        if AuthManager.shared.currentUser == nil {
            let demoUser = UserAccount(
                id: "user_naitik_1",
                username: "naitik",
                email: "naitik@gmail.com",
                fullName: "Naitik Dhiman",
                city: "Dehradun, India",
                avatarColor: "FA724C"
            )
            AuthManager.shared.saveOfflineSession(user: demoUser)
        }
        
        onContinue()
    }
}
