import SwiftUI

struct SignInView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var usernameOrEmail = ""
    @State private var password = ""
    
    @State private var isSubmitting = false
    @State private var errorMessage: String? = nil
    @State private var otpMode: EmailOTPMode? = nil
    
    var isFormValid: Bool {
        !usernameOrEmail.trimmingCharacters(in: .whitespaces).isEmpty &&
        !password.isEmpty
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header (From Figma Page 9)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Well,\nlook who’s back!")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundColor(OutingTheme.primaryText)
                    Text("Fill in your details to access your account")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .padding(.top, 24)
                
                // Error Banner with Direct Solution
                if let error = errorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.red)
                            Text(error)
                                .font(.caption.bold())
                                .foregroundColor(.red)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                
                // Inputs
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("USERNAME OR EMAIL")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        TextField("Enter your username or email", text: $usernameOrEmail)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PASSWORD")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        SecureField("Enter your password", text: $password)
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                
                // Submit Button
                Button {
                    performSignIn()
                } label: {
                    if isSubmitting {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Sign in")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!isFormValid || isSubmitting)
                .padding(.top, 10)
                
                Spacer()
            }
            .padding(24)
        }
        .background(OutingTheme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $otpMode) { mode in
            EmailOTPVerificationSheet(mode: mode)
        }
    }
    
    private func performSignIn() {
        isSubmitting = true
        errorMessage = nil
        
        Task {
            do {
                let challenge = try await AuthManager.shared.initiateLoginWithOTP(
                    usernameOrEmail: usernameOrEmail,
                    password: password
                )
                await MainActor.run {
                    isSubmitting = false
                    otpMode = .login(
                        usernameOrEmail: usernameOrEmail,
                        password: password,
                        initialChallenge: challenge
                    )
                }
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
