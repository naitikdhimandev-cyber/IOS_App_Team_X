import SwiftUI
import Combine

enum EmailOTPMode: Identifiable {
    case signup(fullName: String, phoneNumber: String, username: String, password: String)
    case login(usernameOrEmail: String, password: String, initialChallenge: AuthManager.OTPChallengeResponse)
    
    var id: String {
        switch self {
        case .signup(_, _, let username, _): return "signup_\(username)"
        case .login(let u, _, _): return "login_\(u)"
        }
    }
}

struct EmailOTPVerificationSheet: View {
    @Environment(\.dismiss) private var dismiss
    let mode: EmailOTPMode
    
    @State private var emailInput: String = ""
    @State private var otpCode: String = ""
    @State private var otpToken: String? = nil
    @State private var maskedEmail: String? = nil
    @State private var hasSentCode: Bool = false
    
    @State private var secondsRemaining: Int = 300
    @State private var resendCooldown: Int = 0
    @State private var isLoading: Bool = false
    @State private var errorMessage: String? = nil
    
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    private var isSignup: Bool {
        if case .signup = mode { return true }
        return false
    }
    
    private var formattedTimer: String {
        let mins = secondsRemaining / 60
        let secs = secondsRemaining % 60
        return String(format: "%02d:%02d", mins, secs)
    }
    
    private var isValidEmail: Bool {
        let trimmed = emailInput.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.contains("@") && trimmed.contains(".") && trimmed.count >= 5
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    // Icon + Title
                    VStack(alignment: .leading, spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(OutingTheme.brandOrange.opacity(0.14))
                                .frame(width: 56, height: 56)
                            Image(systemName: "envelope.badge.shield.half.filled")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundColor(OutingTheme.brandOrange)
                        }
                        .padding(.bottom, 4)
                        
                        Text("Email Verification")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundColor(OutingTheme.primaryText)
                        
                        if hasSentCode {
                            Text("Enter the 6-digit verification code sent to \(maskedEmail ?? emailInput).")
                                .font(.subheadline)
                                .foregroundColor(OutingTheme.secondaryText)
                        } else {
                            Text("Enter your email address to receive a one-time verification code before creating your account.")
                                .font(.subheadline)
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                    }
                    
                    if let error = errorMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.red)
                            Text(error)
                                .font(.caption.bold())
                                .foregroundColor(.red)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    
                    if isSignup && !hasSentCode {
                        // Step 2A: Enter Email for Signup
                        VStack(alignment: .leading, spacing: 6) {
                            Text("EMAIL ADDRESS")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(OutingTheme.secondaryText)
                            TextField("e.g. you@gmail.com", text: $emailInput)
                                .keyboardType(.emailAddress)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .padding(14)
                                .background(OutingTheme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        
                        Button {
                            sendCode()
                        } label: {
                            if isLoading {
                                ProgressView().tint(.white)
                            } else {
                                Text("Send Verification Code")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!isValidEmail || isLoading)
                    } else {
                        // Step 2B: Enter 6-Digit Code + Countdown Timer
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("6-DIGIT CODE")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(OutingTheme.secondaryText)
                                Spacer()
                                HStack(spacing: 4) {
                                    Image(systemName: "timer")
                                        .font(.caption.bold())
                                    Text(secondsRemaining > 0 ? formattedTimer : "Expired")
                                        .font(.caption.bold().monospacedDigit())
                                }
                                .foregroundColor(secondsRemaining > 60 ? OutingTheme.brandOrange : .red)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background((secondsRemaining > 60 ? OutingTheme.brandOrange : Color.red).opacity(0.12))
                                .clipShape(Capsule())
                            }
                            
                            TextField("000000", text: $otpCode)
                                .keyboardType(.numberPad)
                                .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                                .multilineTextAlignment(.center)
                                .padding(16)
                                .background(OutingTheme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .onChange(of: otpCode) { _, newValue in
                                    let filtered = String(newValue.filter(\.isNumber).prefix(6))
                                    if filtered != newValue { otpCode = filtered }
                                }
                        }
                        
                        Button {
                            verifyCode()
                        } label: {
                            if isLoading {
                                ProgressView().tint(.white)
                            } else {
                                Text(isSignup ? "Verify & Create Account" : "Verify & Sign In")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(otpCode.count != 6 || secondsRemaining <= 0 || isLoading)
                        
                        HStack {
                            if isSignup {
                                Button("Change Email") {
                                    hasSentCode = false
                                    otpCode = ""
                                    otpToken = nil
                                    errorMessage = nil
                                }
                                .font(.caption.bold())
                                .foregroundColor(OutingTheme.secondaryText)
                            }
                            Spacer()
                            Button {
                                sendCode()
                            } label: {
                                if resendCooldown > 0 {
                                    Text("Resend in \(resendCooldown)s")
                                } else {
                                    Text("Resend Code")
                                }
                            }
                            .font(.caption.bold())
                            .foregroundColor(resendCooldown > 0 ? OutingTheme.secondaryText : OutingTheme.brandOrange)
                            .disabled(resendCooldown > 0 || isLoading)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(24)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(OutingTheme.secondaryText)
                }
            }
            .onAppear {
                if case .login(_, _, let challenge) = mode {
                    self.otpToken = challenge.otp_token
                    self.maskedEmail = challenge.masked_email
                    self.secondsRemaining = challenge.expires_in
                    self.resendCooldown = 30
                    self.hasSentCode = true
                }
            }
            .onReceive(timer) { _ in
                if hasSentCode && secondsRemaining > 0 {
                    secondsRemaining -= 1
                }
                if resendCooldown > 0 {
                    resendCooldown -= 1
                }
            }
        }
        .interactiveDismissDisabled(isLoading)
    }
    
    private func sendCode() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let challenge: AuthManager.OTPChallengeResponse
                switch mode {
                case .signup(_, let phoneNumber, let username, _):
                    challenge = try await AuthManager.shared.sendSignupOTP(
                        email: emailInput,
                        username: username,
                        phoneNumber: phoneNumber
                    )
                case .login(let usernameOrEmail, let password, _):
                    challenge = try await AuthManager.shared.initiateLoginWithOTP(
                        usernameOrEmail: usernameOrEmail,
                        password: password
                    )
                }
                await MainActor.run {
                    self.otpToken = challenge.otp_token
                    self.maskedEmail = challenge.masked_email ?? emailInput
                    self.secondsRemaining = challenge.expires_in
                    self.resendCooldown = 30
                    self.otpCode = ""
                    self.hasSentCode = true
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.isLoading = false
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    private func verifyCode() {
        guard let token = otpToken, otpCode.count == 6 else { return }
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                switch mode {
                case .signup(let fullName, let phoneNumber, let username, let password):
                    try await AuthManager.shared.completeVerifiedRegistration(
                        fullName: fullName,
                        phoneNumber: phoneNumber,
                        username: username,
                        password: password,
                        email: emailInput,
                        otpCode: otpCode,
                        otpToken: token
                    )
                case .login:
                    try await AuthManager.shared.verifyLoginOTP(
                        otpCode: otpCode,
                        otpToken: token
                    )
                }
                await MainActor.run {
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.success)
                    self.isLoading = false
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    self.isLoading = false
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }
}
