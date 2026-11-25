import SwiftUI
import PhotosUI

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var fullName: String = ""
    @State private var username: String = ""
    @State private var phoneNumber: String = ""
    @State private var city: String = ""
    @State private var bio: String = ""
    
    // Photo Picker State
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var selectedImage: UIImage? = nil
    @State private var didRemovePhoto: Bool = false
    
    @State private var isSaving: Bool = false
    @State private var errorMessage: String? = nil
    
    var body: some View {
        NavigationStack {
            Form {
                // MARK: - Profile Photo Section
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 12) {
                            ZStack {
                                if let img = selectedImage {
                                    Image(uiImage: img)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 100, height: 100)
                                        .clipShape(Circle())
                                        .overlay(Circle().stroke(OutingTheme.brandOrange, lineWidth: 2.5))
                                } else if let currentImg = AuthManager.shared.currentUser?.uiImage, !didRemovePhoto {
                                    Image(uiImage: currentImg)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 100, height: 100)
                                        .clipShape(Circle())
                                        .overlay(Circle().stroke(OutingTheme.brandOrange, lineWidth: 2.5))
                                } else {
                                    Circle()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(width: 100, height: 100)
                                    
                                    Text(String(fullName.prefix(1)).uppercased())
                                        .font(.system(size: 40, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                }
                                
                                // Camera Badge
                                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                    ZStack {
                                        Circle()
                                            .fill(OutingTheme.brandOrange)
                                            .frame(width: 32, height: 32)
                                            .overlay(Circle().stroke(Color.white, lineWidth: 2))
                                        
                                        Image(systemName: "camera.fill")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(.white)
                                    }
                                }
                                .offset(x: 35, y: 35)
                            }
                            
                            HStack(spacing: 14) {
                                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                    Text("Change Photo")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(OutingTheme.brandOrange)
                                }
                                
                                if selectedImage != nil || (AuthManager.shared.currentUser?.profileImageBase64 != nil && !didRemovePhoto) {
                                    Button {
                                        selectedImage = nil
                                        didRemovePhoto = true
                                    } label: {
                                        Text("Remove")
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundColor(.red.opacity(0.85))
                                    }
                                }
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 10)
                    .listRowBackground(Color.clear)
                }
                
                // MARK: - Personal Information
                Section(header: Text("PERSONAL INFO")) {
                    HStack {
                        Text("Full Name")
                            .frame(width: 90, alignment: .leading)
                            .foregroundColor(OutingTheme.secondaryText)
                            .font(.subheadline)
                        TextField("Your full name", text: $fullName)
                            .font(.system(size: 15))
                    }
                    
                    HStack {
                        Text("Username")
                            .frame(width: 90, alignment: .leading)
                            .foregroundColor(OutingTheme.secondaryText)
                            .font(.subheadline)
                        Text("@")
                            .foregroundColor(OutingTheme.brandOrange)
                            .fontWeight(.bold)
                        TextField("username", text: $username)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .font(.system(size: 15))
                    }
                    
                    HStack {
                        Text("Phone")
                            .frame(width: 90, alignment: .leading)
                            .foregroundColor(OutingTheme.secondaryText)
                            .font(.subheadline)
                        TextField("e.g. +91 98765 43210", text: $phoneNumber)
                            .keyboardType(.phonePad)
                            .font(.system(size: 15))
                    }
                    
                    HStack {
                        Text("City")
                            .frame(width: 90, alignment: .leading)
                            .foregroundColor(OutingTheme.secondaryText)
                            .font(.subheadline)
                        TextField("e.g. Dehradun, India", text: $city)
                            .font(.system(size: 15))
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Bio")
                            .foregroundColor(OutingTheme.secondaryText)
                            .font(.caption.bold())
                        TextField("Ready to wander together...", text: $bio, axis: .vertical)
                            .lineLimit(2...4)
                            .font(.system(size: 14))
                    }
                }
                
                if let err = errorMessage {
                    Section {
                        Text(err)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(OutingTheme.secondaryText)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        saveProfile()
                    } label: {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text("Save")
                                .fontWeight(.bold)
                                .foregroundColor(OutingTheme.brandOrange)
                        }
                    }
                    .disabled(isSaving || fullName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let user = AuthManager.shared.currentUser {
                    fullName = user.fullName
                    username = user.username
                    phoneNumber = user.phoneNumber ?? ""
                    city = user.city
                    bio = user.bio ?? ""
                    selectedImage = user.uiImage
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let uiImg = UIImage(data: data) {
                        await MainActor.run {
                            self.selectedImage = uiImg
                            self.didRemovePhoto = false
                        }
                    }
                }
            }
        }
    }
    
    private func saveProfile() {
        guard !fullName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isSaving = true
        errorMessage = nil
        
        let finalImage: UIImage? = didRemovePhoto ? nil : selectedImage
        let avatarColor = AuthManager.shared.currentUser?.avatarColor ?? "FA724C"
        
        Task {
            let success = await AuthManager.shared.updateProfile(
                fullName: fullName.trimmingCharacters(in: .whitespaces),
                username: username.trimmingCharacters(in: .whitespaces).lowercased(),
                city: city.trimmingCharacters(in: .whitespaces),
                phoneNumber: phoneNumber.trimmingCharacters(in: .whitespaces).isEmpty ? nil : phoneNumber.trimmingCharacters(in: .whitespaces),
                bio: bio.trimmingCharacters(in: .whitespaces),
                avatarColor: avatarColor,
                image: finalImage
            )
            
            await MainActor.run {
                isSaving = false
                if success {
                    let gen = UINotificationFeedbackGenerator()
                    gen.notificationOccurred(.success)
                    dismiss()
                } else {
                    errorMessage = "Failed to update profile. Please try again."
                }
            }
        }
    }
}
