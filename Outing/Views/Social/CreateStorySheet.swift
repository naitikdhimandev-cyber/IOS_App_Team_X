import SwiftUI
import PhotosUI

struct CreateStorySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var net = NetworkManager.shared
    
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var selectedUIImage: UIImage? = nil
    @State private var captionText: String = ""
    @State private var isPosting: Bool = false
    
    private var canShare: Bool {
        selectedUIImage != nil && !isPosting
    }
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    // MARK: - Photo Canvas / Picker Card
                    if let img = selectedUIImage {
                        selectedPhotoPreview(image: img)
                    } else {
                        emptyPhotoPickerView
                    }
                    
                    // MARK: - Caption Input Card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Caption", systemImage: "text.bubble.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(OutingTheme.secondaryText)
                            
                            Spacer()
                            
                            Text("\(captionText.count)/120")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(captionText.count > 120 ? .red : OutingTheme.secondaryText)
                        }
                        
                        TextField("What are you up to right now?...", text: $captionText, axis: .vertical)
                            .lineLimit(2...4)
                            .font(.system(size: 15))
                            .foregroundColor(OutingTheme.primaryText)
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                            )
                            .onChange(of: captionText) { _, newValue in
                                if newValue.count > 120 {
                                    captionText = String(newValue.prefix(120))
                                }
                            }
                    }
                    .padding(.horizontal, 20)
                    
                    // MARK: - Bottom Primary Action Button
                    Button {
                        postStory()
                    } label: {
                        HStack(spacing: 8) {
                            if isPosting {
                                ProgressView()
                                    .tint(.white)
                                Text("Sharing Memory...")
                                    .font(.headline)
                                    .foregroundColor(.white)
                            } else {
                                Image(systemName: "paperplane.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                Text(selectedUIImage != nil ? "Share Memory" : "Select Photo to Share")
                                    .font(.system(size: 16, weight: .bold))
                            }
                        }
                        .foregroundColor(selectedUIImage != nil ? .white : OutingTheme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            Group {
                                if selectedUIImage != nil {
                                    LinearGradient(
                                        colors: [OutingTheme.brandOrange, Color(hex: "FF855D")],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                } else {
                                    LinearGradient(
                                        colors: [OutingTheme.cardBackground, OutingTheme.cardBackground],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                }
                            }
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(
                            color: selectedUIImage != nil ? OutingTheme.brandOrange.opacity(0.35) : Color.clear,
                            radius: 10,
                            y: 4
                        )
                    }
                    .disabled(!canShare)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                }
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("New Memory")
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
                        postStory()
                    } label: {
                        if isPosting {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Text("Share")
                                .fontWeight(.bold)
                                .foregroundColor(canShare ? OutingTheme.brandOrange : OutingTheme.secondaryText.opacity(0.35))
                        }
                    }
                    .disabled(!canShare)
                }
            }
        }
    }
    
    // MARK: - Selected Photo Preview View
    private func selectedPhotoPreview(image: UIImage) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity)
                .frame(height: 380)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.2), radius: 12, y: 6)
            
            // Remove Photo Button
            Button {
                let haptic = UIImpactFeedbackGenerator(style: .light)
                haptic.impactOccurred()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    selectedUIImage = nil
                    selectedPhotoItem = nil
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 26))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.4), radius: 4, y: 2)
                    .padding(14)
            }
            
            // Change Photo Floating Pill at Bottom
            VStack {
                Spacer()
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 13, weight: .bold))
                        Text("Change Photo")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.3), radius: 6, y: 3)
                }
                .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .onChange(of: selectedPhotoItem) { _, newItem in
            handlePhotoSelection(newItem)
        }
    }
    
    // MARK: - Empty State Photo Picker View
    private var emptyPhotoPickerView: some View {
        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(OutingTheme.brandOrange.opacity(0.12))
                        .frame(width: 80, height: 80)
                    
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 34, weight: .medium))
                        .foregroundColor(OutingTheme.brandOrange)
                }
                
                VStack(spacing: 6) {
                    Text("Select a Photo")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("Choose a memory from your photo library\nto share with your friends and crews")
                        .font(.system(size: 13))
                        .foregroundColor(OutingTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                }
                
                HStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Open Photo Library")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(OutingTheme.brandOrange)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(OutingTheme.brandOrange.opacity(0.12))
                .clipShape(Capsule())
            }
            .frame(maxWidth: .infinity)
            .frame(height: 340)
            .background(OutingTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(
                        OutingTheme.brandOrange.opacity(0.3),
                        style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                    )
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .onChange(of: selectedPhotoItem) { _, newItem in
            handlePhotoSelection(newItem)
        }
    }
    
    // MARK: - Handle Photo Selection
    private func handlePhotoSelection(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self),
               let img = UIImage(data: data) {
                await MainActor.run {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                        self.selectedUIImage = img
                    }
                    let haptic = UIImpactFeedbackGenerator(style: .light)
                    haptic.impactOccurred()
                }
            }
        }
    }
    
    // MARK: - Post Story Action
    private func postStory() {
        guard canShare else { return }
        isPosting = true
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()
        
        Task {
            var base64: String? = nil
            if let img = selectedUIImage {
                let resized = Self.downscaleImage(img, maxDimension: 1080)
                if let jpeg = resized.jpegData(compressionQuality: 0.55) {
                    base64 = jpeg.base64EncodedString()
                }
            }
            
            _ = await net.createStory(
                caption: captionText.trimmingCharacters(in: .whitespacesAndNewlines),
                imageUrl: nil,
                imageBase64: base64
            )
            
            await MainActor.run {
                isPosting = false
                let successHaptic = UINotificationFeedbackGenerator()
                successHaptic.notificationOccurred(.success)
                dismiss()
            }
        }
    }
    
    private static func downscaleImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension else { return image }
        let scale = maxDimension / maxSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
