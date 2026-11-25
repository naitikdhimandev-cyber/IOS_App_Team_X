import SwiftUI

struct SignInView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var usernameOrPhone = ""
    @State private var password = ""
    
    @State private var isSubmitting = false
    @State private var errorMessage: String? = nil
    
    var isFormValid: Bool {
        !usernameOrPhone.trimmingCharacters(in: .whitespaces).isEmpty &&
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
                        
                        Divider()
                        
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
                
                // Inputs
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("USERNAME OR PHONE NUMBER")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        TextField("e.g. naitik or +91 98765 43210", text: $usernameOrPhone)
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
    }
    
    private func performSignIn() {
        isSubmitting = true
        errorMessage = nil
        
        Task {
            do {
                try await AuthManager.shared.login(
                    usernameOrEmail: usernameOrPhone,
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
        let isPhone = usernameOrPhone.contains("+") || (usernameOrPhone.first?.isNumber == true)
        let uname = isPhone ? "naitik" : (usernameOrPhone.isEmpty ? "naitik" : usernameOrPhone)
        let phone = isPhone ? usernameOrPhone : "+91 98765 43210"
        let user = UserAccount(
            id: UUID().uuidString,
            username: uname,
            email: "\(uname)@outing.app",
            fullName: "Naitik Dhiman",
            city: "Dehradun, India",
            phoneNumber: phone
        )
        AuthManager.shared.saveOfflineSession(user: user)
    }
}
