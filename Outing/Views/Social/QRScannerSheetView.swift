import SwiftUI
import AVFoundation

struct QRScannerSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var net = NetworkManager.shared
    
    // Bottom Switcher Mode: 0 = Camera, 1 = Username
    @State private var selectedTab: Int = 0
    
    // Camera States
    @State private var isScanningAnimation: Bool = false
    @State private var isTorchOn: Bool = false
    @State private var cameraPermissionGranted: Bool = false
    @State private var hasScannedResult: Bool = false
    
    // Username Search States
    @State private var searchUsernameText: String = ""
    @State private var sendingTargetId: String? = nil
    @State private var sentUsernames: Set<String> = []
    
    // Feedback Banner
    @State private var alertMessage: String? = nil
    @State private var isSuccess: Bool = false
    
    private var isCameraAvailable: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return AVCaptureDevice.default(for: .video) != nil
        #endif
    }
    
    // Filter registered users for username tab
    private var filteredUsers: [UserDTO] {
        let currentUserId = AuthManager.shared.currentUser?.id
        let currentUsername = AuthManager.shared.currentUser?.username.lowercased()
        
        let trimmed = searchUsernameText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().replacingOccurrences(of: "@", with: "")
        
        return net.registeredUsers.filter { user in
            // Exclude current user
            if let uid = currentUserId, user.id == uid { return false }
            if let cun = currentUsername, user.username.lowercased() == cun { return false }
            
            if trimmed.isEmpty {
                return true
            }
            
            return user.username.lowercased().contains(trimmed) ||
                   user.full_name.lowercased().contains(trimmed) ||
                   (user.phone_number?.contains(trimmed) ?? false)
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                // Main Content depending on bottom switcher
                VStack(spacing: 0) {
                    if selectedTab == 0 {
                        cameraTabContent
                    } else {
                        usernameSearchTabContent
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                // Bottom Switcher Line: [Camera] | [Username]
                bottomSwitcherBar
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle(selectedTab == 0 ? "Scan QR Code" : "Add by Username")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                        .foregroundColor(OutingTheme.secondaryText)
                }
                
                if selectedTab == 0 && isCameraAvailable {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            isTorchOn.toggle()
                        } label: {
                            Image(systemName: isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                                .foregroundColor(isTorchOn ? OutingTheme.brandOrange : OutingTheme.secondaryText)
                        }
                    }
                }
            }
            .onAppear {
                checkCameraPermission()
                isScanningAnimation = true
                Task {
                    await net.fetchRegisteredUsers()
                }
            }
        }
    }
    
    // MARK: - Bottom Switcher Bar (Camera | Username)
    private var bottomSwitcherBar: some View {
        HStack(spacing: 0) {
            Button {
                let haptic = UIImpactFeedbackGenerator(style: .light)
                haptic.impactOccurred()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    selectedTab = 0
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 15, weight: .bold))
                    Text("Camera")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(selectedTab == 0 ? .white : OutingTheme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    selectedTab == 0
                    ? OutingTheme.brandOrange
                    : Color.clear
                )
                .clipShape(Capsule())
            }
            
            Button {
                let haptic = UIImpactFeedbackGenerator(style: .light)
                haptic.impactOccurred()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    selectedTab = 1
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "at")
                        .font(.system(size: 15, weight: .bold))
                    Text("Username")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(selectedTab == 1 ? .white : OutingTheme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    selectedTab == 1
                    ? OutingTheme.brandOrange
                    : Color.clear
                )
                .clipShape(Capsule())
            }
        }
        .padding(4)
        .background(OutingTheme.cardBackground)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 10, y: 4)
        .padding(.horizontal, 48)
        .padding(.bottom, 18)
    }
    
    // MARK: - 1. Camera Viewfinder Scanner Tab
    private var cameraTabContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                // Viewfinder Scanner Box
                ZStack {
                    if isCameraAvailable && cameraPermissionGranted {
                        QRCameraScannerView(
                            onCodeFound: { rawCode in
                                handleScannedCode(rawCode)
                            },
                            isTorchOn: $isTorchOn
                        )
                        .frame(width: 270, height: 270)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    } else {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(Color(hex: "18181D"))
                            .frame(width: 270, height: 270)
                            .overlay(
                                VStack(spacing: 12) {
                                    Image(systemName: "camera.viewfinder")
                                        .font(.system(size: 48, weight: .light))
                                        .foregroundColor(OutingTheme.brandOrange.opacity(0.85))
                                    Text(isCameraAvailable ? "Camera Access Required" : "Live Camera Viewfinder")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(OutingTheme.primaryText)
                                    Text("Point camera at friend's QR code")
                                        .font(.caption2)
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                            )
                    }
                    
                    // Framing Border
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(OutingTheme.brandOrange.opacity(0.35), lineWidth: 1.5)
                        .frame(width: 270, height: 270)
                    
                    // 4 Sharp Corner Brackets
                    scannerCornerBrackets
                        .frame(width: 270, height: 270)
                    
                    // Animated Scanning Laser Beam
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.clear,
                                    OutingTheme.brandOrange.opacity(0.95),
                                    Color(hex: "FF3D57"),
                                    Color.clear
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 230, height: 3)
                        .shadow(color: OutingTheme.brandOrange, radius: 6, y: 0)
                        .offset(y: isScanningAnimation ? 100 : -100)
                        .animation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true), value: isScanningAnimation)
                }
                .padding(.top, 28)
                
                // Instructions
                VStack(spacing: 6) {
                    Text("Point Camera to Connect")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("Align friend's QR code within the orange frame to instantly add them to your crew.")
                        .font(.caption)
                        .foregroundColor(OutingTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
                
                // Status / Success Alert Card
                if let msg = alertMessage {
                    HStack(spacing: 8) {
                        Image(systemName: isSuccess ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.system(size: 16, weight: .bold))
                        Text(msg)
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(isSuccess ? Color.green.opacity(0.9) : Color.red.opacity(0.9))
                    .clipShape(Capsule())
                    .transition(.scale.combined(with: .opacity))
                }
                
                #if targetEnvironment(simulator)
                VStack(spacing: 8) {
                    Text("SIMULATOR QUICK TEST")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(OutingTheme.secondaryText)
                    
                    HStack(spacing: 10) {
                        ForEach(["sarthak", "ujjawal", "lakshya"], id: \.self) { testName in
                            Button {
                                handleScannedCode("outing://friend?id=\(testName)&u=\(testName)")
                            } label: {
                                Text("@\(testName)")
                                    .font(.caption.bold())
                                    .foregroundColor(OutingTheme.brandOrange)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(OutingTheme.cardBackground)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(OutingTheme.brandOrange.opacity(0.3), lineWidth: 1))
                            }
                        }
                    }
                }
                .padding(.top, 4)
                #endif
                
                Spacer(minLength: 90)
            }
        }
    }
    
    // MARK: - 2. Username Search Tab Content
    private var usernameSearchTabContent: some View {
        VStack(spacing: 14) {
            // Theme-adaptive Search Bar
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(OutingTheme.secondaryText)
                
                TextField("Search username, name, or phone...", text: $searchUsernameText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundColor(OutingTheme.primaryText)
                    .font(.system(size: 15))
                
                if !searchUsernameText.isEmpty {
                    Button {
                        searchUsernameText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
            }
            .padding(12)
            .background(Color(uiColor: .secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .padding(.horizontal, 18)
            .padding(.top, 12)
            
            // Status Feedback Banner
            if let msg = alertMessage {
                HStack(spacing: 8) {
                    Image(systemName: isSuccess ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                        .foregroundColor(isSuccess ? .green : .orange)
                    Text(msg)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(isSuccess ? Color(hex: "16A34A") : Color(hex: "EA580C"))
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background((isSuccess ? Color.green : Color.orange).opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.horizontal, 18)
            }
            
            // Results list
            if filteredUsers.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "person.slash")
                        .font(.system(size: 40))
                        .foregroundColor(OutingTheme.secondaryText)
                    Text(searchUsernameText.isEmpty ? "No Users Found" : "No users matching \"\(searchUsernameText)\"")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(OutingTheme.secondaryText)
                    
                    // If user typed a specific username, allow sending request directly
                    if !searchUsernameText.isEmpty {
                        Button {
                            sendRequest(target: searchUsernameText, displayHint: searchUsernameText)
                        } label: {
                            Text("Send request to @\(searchUsernameText.replacingOccurrences(of: "@", with: ""))")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(OutingTheme.brandOrange)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(OutingTheme.brandOrange.opacity(0.12))
                                .clipShape(Capsule())
                        }
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredUsers.enumerated()), id: \.element.id) { index, user in
                            usernameUserRow(user: user)
                            
                            if index < filteredUsers.count - 1 {
                                Divider()
                                    .padding(.leading, 72)
                            }
                        }
                    }
                    .background(OutingTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                    )
                    .padding(.horizontal, 18)
                    .padding(.bottom, 90)
                }
            }
        }
    }
    
    // MARK: - Username User Row
    private func usernameUserRow(user: UserDTO) -> some View {
        let isFriend = net.friends.contains { $0.id == user.id || $0.username.lowercased() == user.username.lowercased() }
        let isPending = sentUsernames.contains(user.username.lowercased())
        let isSendingThis = sendingTargetId == user.id
        
        return HStack(spacing: 14) {
            // Profile Picture
            if let photo = user.uiImage {
                Image(uiImage: photo)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 46, height: 46)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color(hex: user.avatar_color))
                    .frame(width: 46, height: 46)
                    .overlay(
                        Text(String(user.full_name.prefix(1)).uppercased())
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    )
            }
            
            // Name & Username
            VStack(alignment: .leading, spacing: 2) {
                Text(user.full_name)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                Text("@\(user.username)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(OutingTheme.secondaryText)
            }
            
            Spacer()
            
            // Action Button
            if isFriend {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                    Text("Friends")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundColor(OutingTheme.secondaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(uiColor: .secondarySystemBackground))
                .clipShape(Capsule())
            } else if isPending {
                Text("Sent")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(OutingTheme.secondaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(uiColor: .secondarySystemBackground))
                    .clipShape(Capsule())
            } else {
                Button {
                    sendRequest(target: user.username, displayHint: user.full_name, targetId: user.id)
                } label: {
                    if isSendingThis {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(width: 16, height: 16)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(OutingTheme.brandOrange.opacity(0.6))
                            .clipShape(Capsule())
                    } else {
                        Text("Add")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .background(OutingTheme.brandOrange)
                            .clipShape(Capsule())
                    }
                }
                .buttonStyle(.plain)
                .disabled(isSendingThis)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
    
    // MARK: - Scanner Corner Brackets View
    private var scannerCornerBrackets: some View {
        GeometryReader { geo in
            let cornerSize: CGFloat = 28
            let strokeWidth: CGFloat = 3.5
            let color = OutingTheme.brandOrange
            
            ZStack {
                // Top-Left
                Path { p in
                    p.move(to: CGPoint(x: 0, y: cornerSize))
                    p.addLine(to: CGPoint(x: 0, y: 0))
                    p.addLine(to: CGPoint(x: cornerSize, y: 0))
                }
                .stroke(color, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))
                
                // Top-Right
                Path { p in
                    p.move(to: CGPoint(x: geo.size.width - cornerSize, y: 0))
                    p.addLine(to: CGPoint(x: geo.size.width, y: 0))
                    p.addLine(to: CGPoint(x: geo.size.width, y: cornerSize))
                }
                .stroke(color, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))
                
                // Bottom-Left
                Path { p in
                    p.move(to: CGPoint(x: 0, y: geo.size.height - cornerSize))
                    p.addLine(to: CGPoint(x: 0, y: geo.size.height))
                    p.addLine(to: CGPoint(x: cornerSize, y: geo.size.height))
                }
                .stroke(color, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))
                
                // Bottom-Right
                Path { p in
                    p.move(to: CGPoint(x: geo.size.width - cornerSize, y: geo.size.height))
                    p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                    p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height - cornerSize))
                }
                .stroke(color, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))
            }
        }
    }
    
    // MARK: - Actions & QR Code Parsing
    private func checkCameraPermission() {
        #if targetEnvironment(simulator)
        cameraPermissionGranted = false
        #else
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraPermissionGranted = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    self.cameraPermissionGranted = granted
                }
            }
        default:
            cameraPermissionGranted = false
        }
        #endif
    }
    
    private func handleScannedCode(_ rawString: String) {
        guard !hasScannedResult else { return }
        hasScannedResult = true
        
        let (target, display) = parseQRString(rawString)
        sendRequest(target: target, displayHint: display)
    }
    
    private func parseQRString(_ raw: String) -> (String, String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() {
            if scheme == "outing" {
                if let components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
                    let u = components.queryItems?.first(where: { $0.name == "u" })?.value
                    let id = components.queryItems?.first(where: { $0.name == "id" })?.value
                    if let u = u, !u.isEmpty { return (u, u) }
                    if let id = id, !id.isEmpty { return (id, u ?? id) }
                }
            } else if scheme == "http" || scheme == "https" {
                let last = url.lastPathComponent
                if !last.isEmpty && last != "/" {
                    return (last, last)
                }
            }
        }
        let cleaned = trimmed.replacingOccurrences(of: "@", with: "")
        return (cleaned, cleaned)
    }
    
    private func sendRequest(target: String, displayHint: String, targetId: String? = nil) {
        let cleaned = target.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "@", with: "")
        guard !cleaned.isEmpty else { return }
        sendingTargetId = targetId ?? cleaned
        
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()
        
        Task {
            // Pass targetId (when we have a resolved user id, not just a scanned username/handle)
            // so a successful send also updates the shared sentFriendRequestTargetIds set -- that's
            // what makes "already sent" show up in the proximity sheet and Add Friends list too,
            // not just here.
            let (success, message) = await NetworkManager.shared.sendFriendRequest(targetUserId: targetId, targetUsernameOrId: cleaned)
            await MainActor.run {
                sendingTargetId = nil
                isSuccess = success
                
                if success {
                    sentUsernames.insert(cleaned.lowercased())
                    if message.contains("auto_accepted") {
                        alertMessage = "You and \(displayHint) are now friends! 🎉"
                    } else {
                        alertMessage = "Friend request sent to \(displayHint)!"
                    }
                    let successHaptic = UINotificationFeedbackGenerator()
                    successHaptic.notificationOccurred(.success)
                    
                    if selectedTab == 0 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            dismiss()
                        }
                    }
                } else if message.contains("already_friends") || message.contains("already mutual") {
                    isSuccess = true
                    alertMessage = "You're already friends with \(displayHint)"
                } else if message.contains("already_requested") {
                    sentUsernames.insert(cleaned.lowercased())
                    alertMessage = "Request already pending for \(displayHint)"
                } else {
                    alertMessage = "Could not connect to \(displayHint). Try again."
                    hasScannedResult = false
                }
            }
        }
    }
}

// MARK: - Live Camera Preview Controller Representable
struct QRCameraScannerView: UIViewControllerRepresentable {
    var onCodeFound: (String) -> Void
    @Binding var isTorchOn: Bool
    
    func makeUIViewController(context: Context) -> QRScannerViewController {
        let vc = QRScannerViewController()
        vc.delegate = context.coordinator
        return vc
    }
    
    func updateUIViewController(_ uiViewController: QRScannerViewController, context: Context) {
        uiViewController.setTorch(isTorchOn)
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
    
    class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        let parent: QRCameraScannerView
        private var hasScanned = false
        
        init(parent: QRCameraScannerView) {
            self.parent = parent
        }
        
        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard !hasScanned else { return }
            if let metadataObject = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
               metadataObject.type == .qr,
               let stringValue = metadataObject.stringValue {
                hasScanned = true
                AudioServicesPlaySystemSound(SystemSoundID(kSystemSoundID_Vibrate))
                DispatchQueue.main.async {
                    self.parent.onCodeFound(stringValue)
                }
            }
        }
    }
}

class QRScannerViewController: UIViewController {
    weak var delegate: AVCaptureMetadataOutputObjectsDelegate?
    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupCamera()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if let session = captureSession, !session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async {
                session.startRunning()
            }
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if let session = captureSession, session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async {
                session.stopRunning()
            }
        }
    }
    
    func setTorch(_ on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = on ? .on : .off
        device.unlockForConfiguration()
    }
    
    private func setupCamera() {
        let session = AVCaptureSession()
        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else { return }
        guard let videoInput = try? AVCaptureDeviceInput(device: videoCaptureDevice) else { return }
        
        if session.canAddInput(videoInput) {
            session.addInput(videoInput)
        } else {
            return
        }
        
        let metadataOutput = AVCaptureMetadataOutput()
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(delegate, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        } else {
            return
        }
        
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.frame = view.layer.bounds
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        
        self.captureSession = session
        self.previewLayer = preview
        
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }
}
