import SwiftUI
import PhotosUI

struct CreateCrewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var net = NetworkManager.shared
    
    @State private var crewName = ""
    @State private var crewMotto = "Official Squad"
    @State private var crewEmoji = "🔥"
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var selectedUIImage: UIImage? = nil
    @State private var selectedPresetIdx: Int? = 0
    @State private var selectedFriendIds: Set<String> = []
    @State private var isCreating = false
    
    // Curated Crew Logo Presets
    private let presetCrewLogos = [
        ("Squad X", "https://images.unsplash.com/photo-1522071820081-009f0129c71c?w=400&q=80"),
        ("Mountain Crew", "https://images.unsplash.com/photo-1529156069898-49953e39b3ac?w=400&q=80"),
        ("Chai & Chill", "https://images.unsplash.com/photo-1517486808906-6ca8b3f04846?w=400&q=80"),
        ("Night City", "https://images.unsplash.com/photo-1511632765486-a01980e01a18?w=400&q=80")
    ]
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Crew Photo / Logo Header
                    VStack(spacing: 12) {
                        ZStack {
                            if let img = selectedUIImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 90, height: 90)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 2))
                                    .shadow(color: Color.black.opacity(0.15), radius: 6, y: 3)
                            } else if let pIdx = selectedPresetIdx {
                                CachedRemoteImage(urlString: presetCrewLogos[pIdx].1) {
                                    Circle().fill(OutingTheme.cardBackground)
                                }
                                .frame(width: 90, height: 90)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 2))
                                .shadow(color: Color.black.opacity(0.15), radius: 6, y: 3)
                            } else {
                                Circle()
                                    .fill(OutingTheme.cardBackground)
                                    .frame(width: 90, height: 90)
                                    .overlay(
                                        Text(crewEmoji.isEmpty ? "👥" : crewEmoji)
                                            .font(.system(size: 40))
                                    )
                            }
                        }
                        
                        // Photo Picker Button
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            HStack(spacing: 6) {
                                Image(systemName: "camera.fill")
                                    .font(.caption)
                                Text(selectedUIImage != nil ? "Change Photo" : "Upload Crew Photo")
                                    .font(.caption.bold())
                            }
                            .foregroundColor(OutingTheme.brandOrange)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(OutingTheme.brandOrange.opacity(0.12))
                            .clipShape(Capsule())
                        }
                        .onChange(of: selectedPhotoItem) { _, newItem in
                            guard let newItem else { return }
                            Task {
                                if let data = try? await newItem.loadTransferable(type: Data.self),
                                   let img = UIImage(data: data) {
                                    await MainActor.run {
                                        selectedUIImage = img
                                        selectedPresetIdx = nil
                                    }
                                }
                            }
                        }
                    }
                    .padding(.top, 10)
                    
                    // Presets Row
                    VStack(alignment: .leading, spacing: 8) {
                        Text("OR CHOOSE PRESET LOGO")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                            .padding(.horizontal)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(0..<presetCrewLogos.count, id: \.self) { idx in
                                    Button {
                                        selectedPresetIdx = idx
                                        selectedUIImage = nil
                                    } label: {
                                        CachedRemoteImage(urlString: presetCrewLogos[idx].1) {
                                            Circle().fill(Color.gray)
                                        }
                                        .frame(width: 50, height: 50)
                                        .clipShape(Circle())
                                        .overlay(
                                            Circle()
                                                .stroke(selectedPresetIdx == idx ? OutingTheme.brandOrange : Color.clear, lineWidth: 2.5)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    // Details Form Card
                    VStack(alignment: .leading, spacing: 14) {
                        Text("CREW INFO")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        
                        VStack(spacing: 10) {
                            TextField("Crew Name (e.g. Team X)", text: $crewName)
                                .font(.subheadline)
                                .padding(12)
                                .background(OutingTheme.elevatedCard)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            
                            TextField("Motto (e.g. Always Exploring)", text: $crewMotto)
                                .font(.subheadline)
                                .padding(12)
                                .background(OutingTheme.elevatedCard)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            
                            HStack {
                                Text("Accent Emoji")
                                    .font(.subheadline)
                                    .foregroundColor(OutingTheme.secondaryText)
                                Spacer()
                                TextField("🔥", text: $crewEmoji)
                                    .frame(width: 50)
                                    .multilineTextAlignment(.trailing)
                                    .padding(8)
                                    .background(OutingTheme.elevatedCard)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .padding(.horizontal, 4)
                        }
                    }
                    .padding(16)
                    .background(OutingTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal)
                    
                    // Friend Multi-Select
                    if !net.friends.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("ADD FRIENDS TO CREW")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(OutingTheme.secondaryText)
                                .padding(.horizontal)
                            
                            VStack(spacing: 0) {
                                ForEach(net.friends) { friend in
                                    let isSelected = selectedFriendIds.contains(friend.id)
                                    Button {
                                        if isSelected {
                                            selectedFriendIds.remove(friend.id)
                                        } else {
                                            selectedFriendIds.insert(friend.id)
                                        }
                                    } label: {
                                        HStack(spacing: 12) {
                                            Circle()
                                                .fill(Color(hex: friend.avatar_color))
                                                .frame(width: 36, height: 36)
                                                .overlay(
                                                    Text(String(friend.full_name.prefix(1)).uppercased())
                                                        .font(.caption.bold())
                                                        .foregroundColor(.white)
                                                )
                                            
                                            Text(friend.full_name)
                                                .font(.subheadline.bold())
                                                .foregroundColor(OutingTheme.primaryText)
                                            
                                            Spacer()
                                            
                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .font(.title3)
                                                .foregroundColor(isSelected ? OutingTheme.brandOrange : OutingTheme.secondaryText)
                                        }
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                    }
                                    .buttonStyle(.plain)
                                    
                                    if friend.id != net.friends.last?.id {
                                        Divider()
                                            .padding(.leading, 64)
                                    }
                                }
                            }
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .padding(.horizontal)
                        }
                    }
                    
                    // Create Button
                    Button {
                        createCrew()
                    } label: {
                        HStack(spacing: 6) {
                            if isCreating {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "plus.circle.fill")
                                Text("Create Crew")
                            }
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            crewName.trimmingCharacters(in: .whitespaces).isEmpty
                            ? Color.gray.opacity(0.4)
                            : OutingTheme.brandOrange
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: OutingTheme.brandOrange.opacity(0.35), radius: 8, y: 4)
                    }
                    .disabled(crewName.trimmingCharacters(in: .whitespaces).isEmpty || isCreating)
                    .padding(.horizontal)
                    .padding(.top, 8)
                }
                .padding(.vertical, 16)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("New Crew")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
    
    private func createCrew() {
        let name = crewName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        isCreating = true
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()
        
        Task {
            var base64: String? = nil
            var urlString: String? = nil
            
            if let img = selectedUIImage {
                if let jpeg = img.jpegData(compressionQuality: 0.6) {
                    base64 = jpeg.base64EncodedString()
                }
            } else if let pIdx = selectedPresetIdx {
                urlString = presetCrewLogos[pIdx].1
            }
            
            let success = await net.createCrew(
                name: name,
                motto: crewMotto,
                accentEmoji: crewEmoji.isEmpty ? "🔥" : crewEmoji,
                imageUrl: urlString,
                imageBase64: base64,
                memberIds: Array(selectedFriendIds)
            )
            
            await MainActor.run {
                isCreating = false
                if success {
                    let h = UINotificationFeedbackGenerator()
                    h.notificationOccurred(.success)
                    dismiss()
                }
            }
        }
    }
}
