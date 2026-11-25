import SwiftUI

struct SignUpView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var fullName = ""
    @State private var phoneNumber = ""
    @State private var username = ""
    @State private var password = ""
    
    @State private var isSubmitting = false
    @State private var errorMessage: String? = nil
    
    var isFormValid: Bool {
        !fullName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !phoneNumber.trimmingCharacters(in: .whitespaces).isEmpty &&
        !username.trimmingCharacters(in: .whitespaces).isEmpty &&
        password.count >= 4
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Header (From Figma Page 8)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Let’s get you in!")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundColor(OutingTheme.primaryText)
                    Text("Fill in your details to create your real account")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .padding(.top, 16)
                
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
                        
                        Divider()
                        
                        // Offline Demo Bypass Button
                        Button {
                            continueOfflineDemo()
                        } label: {
                            HStack {
                                Image(systemName: "bolt.fill")
                                    .foregroundColor(.orange)
                                Text("Continue in Offline Demo Mode")
                                    .font(.caption.bold())
                                    .foregroundColor(OutingTheme.primaryText)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                
                // Form Fields
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("FULL NAME")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        TextField("e.g. Naitik Dhiman", text: $fullName)
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PHONE NUMBER")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        TextField("e.g. +91 98765 43210", text: $phoneNumber)
                            .keyboardType(.phonePad)
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("USERNAME")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        TextField("e.g. naitik", text: $username)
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
                        SecureField("Create a password", text: $password)
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                
                // Submit Button
                Button {
                    performSignUp()
                } label: {
                    if isSubmitting {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Sign up")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!isFormValid || isSubmitting)
                .padding(.top, 10)
                
                // Terms Notice
                Text("By signing up, you agree to our Terms of Use and Privacy Policy.")
                    .font(.caption2)
                    .foregroundColor(OutingTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
        }
        .background(OutingTheme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func performSignUp() {
        isSubmitting = true
        errorMessage = nil
        
        Task {
            do {
                try await AuthManager.shared.register(
                    fullName: fullName,
                    phoneNumber: phoneNumber,
                    username: username,
                    password: password
                )
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    private func continueOfflineDemo() {
        let name = fullName.isEmpty ? "Naitik Dhiman" : fullName
        let uname = username.isEmpty ? "naitik" : username
        let user = UserAccount(
            id: UUID().uuidString,
            username: uname,
            email: "\(uname)@outing.app",
            fullName: name,
            city: "Dehradun, India",
            phoneNumber: phoneNumber.isEmpty ? "+91 98765 43210" : phoneNumber
        )
        AuthManager.shared.saveOfflineSession(user: user)
    }
}
