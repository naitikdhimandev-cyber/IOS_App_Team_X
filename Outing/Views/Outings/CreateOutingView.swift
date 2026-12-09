import SwiftUI
import PhotosUI

// MARK: - Curated Cover Photo Preset Model
struct OutingCoverPreset: Identifiable {
    let id = UUID()
    let title: String
    let url: String
    let icon: String
}

struct CreateOutingView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var title: String
    @State private var selectedCategory: String
    @State private var eventDate: Date = Date().addingTimeInterval(3600 * 4) // 4 hours from now
    @State private var notes: String = ""
    @State private var venueName: String
    @State private var imageUrl: String?
    @State private var isSubmitting: Bool = false
    @State private var showErrorAlert = false
    
    // Custom Photo Picker State
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var customPhotoData: Data? = nil
    
    let categories = ["Hangout", "Cafe", "Cinema", "Food", "Trip", "Nightout"]
    
    let presets: [OutingCoverPreset] = [
        OutingCoverPreset(
            title: "Movie Night",
            url: "https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=800&q=80",
            icon: "film.fill"
        ),
        OutingCoverPreset(
            title: "Cafe & Chai",
            url: "https://images.unsplash.com/photo-1501339847302-ac426a4a7cbb?w=800&q=80",
            icon: "cup.and.saucer.fill"
        ),
        OutingCoverPreset(
            title: "Party & Birthday",
            url: "https://images.unsplash.com/photo-1513151233558-d860c5398176?w=800&q=80",
            icon: "party.popper.fill"
        ),
        OutingCoverPreset(
            title: "Mountain Trek",
            url: "https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?w=800&q=80",
            icon: "mountain.2.fill"
        ),
        OutingCoverPreset(
            title: "Sunset Lounge",
            url: "https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?w=800&q=80",
            icon: "sun.max.fill"
        ),
        OutingCoverPreset(
            title: "Italian Bistro",
            url: "https://images.unsplash.com/photo-1516483638261-f4dbaf036963?w=800&q=80",
            icon: "fork.knife"
        )
    ]
    
    init(initialTitle: String = "", initialVenue: String = "Deciding Together", initialCategory: String = "Hangout", initialImageUrl: String? = nil) {
        _title = State(initialValue: initialTitle)
        _venueName = State(initialValue: initialVenue)
        _selectedCategory = State(initialValue: initialCategory)
        _imageUrl = State(initialValue: initialImageUrl ?? "https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=800&q=80")
    }
    
    var isFormValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    var body: some View {
        NavigationStack {
            Form {
                // Section 1: Title & Category
                Section(header: Text("WHAT ARE WE PLANNING?").font(.caption.bold())) {
                    TextField("Outing Name (e.g. Doomsday movie night)", text: $title)
                        .font(.headline)
                    
                    Picker("Vibe / Category", selection: $selectedCategory) {
                        ForEach(categories, id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }
                    .pickerStyle(.menu)
                }
                
                // Section 2: Choose Cover Background Image
                Section(header: Text("COVER BACKGROUND PHOTO").font(.caption.bold())) {
                    // Live Cover Preview
                    ZStack(alignment: .bottomLeading) {
                        if let customData = customPhotoData, let uiImg = UIImage(data: customData) {
                            Image(uiImage: uiImg)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 120)
                                .clipped()
                        } else if let imgUrl = imageUrl, !imgUrl.isEmpty {
                            CachedRemoteImage(urlString: imgUrl) {
                                Color.gray.opacity(0.3)
                            }
                            .frame(height: 120)
                            .clipped()
                        } else {
                            Color(red: 28/255, green: 34/255, blue: 30/255)
                                .frame(height: 120)
                        }
                        
                        LinearGradient(
                            colors: [Color.clear, Color.black.opacity(0.8)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 120)
                        
                        HStack {
                            Text(title.isEmpty ? "Cover Preview" : title)
                                .font(.system(.subheadline, design: .rounded, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Spacer()
                            Text("Active")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(Color(red: 190/255, green: 235/255, blue: 200/255))
                        }
                        .padding(10)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    
                    // PhotosPicker for Custom Photo
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack {
                            Image(systemName: "photo.badge.plus")
                                .foregroundColor(OutingTheme.brandOrange)
                            Text("Choose from Photo Library")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(OutingTheme.primaryText)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Presets Horizontal Slider
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(presets) { preset in
                                Button {
                                    self.customPhotoData = nil
                                    self.imageUrl = preset.url
                                } label: {
                                    VStack(spacing: 4) {
                                        ZStack {
                                            CachedRemoteImage(urlString: preset.url) {
                                                Color.gray.opacity(0.3)
                                            }
                                            .frame(width: 72, height: 50)
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                            
                                            if imageUrl == preset.url && customPhotoData == nil {
                                                RoundedRectangle(cornerRadius: 8)
                                                    .stroke(OutingTheme.brandOrange, lineWidth: 2.5)
                                                    .frame(width: 72, height: 50)
                                            }
                                        }
                                        Text(preset.title)
                                            .font(.system(size: 9, weight: .medium))
                                            .foregroundColor(OutingTheme.secondaryText)
                                            .lineLimit(1)
                                    }
                                    .frame(width: 72)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                
                // Section 3: Date & Time
                Section(header: Text("WHEN").font(.caption.bold())) {
                    DatePicker("Date & Time", selection: $eventDate, in: Date()...)
                        .datePickerStyle(.graphical)
                        .tint(OutingTheme.brandOrange)
                }
                
                // Section 4: Notes
                Section(header: Text("DESCRIPTION / VIBE (OPTIONAL)").font(.caption.bold())) {
                    TextField("Who's invited, what's the plan, dress code...", text: $notes, axis: .vertical)
                        .lineLimit(3...5)
                }
                
                // Collaborative Decision Helper Info
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "sparkles")
                            .foregroundColor(OutingTheme.brandOrange)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Venue & Place Decided Together")
                                .font(.subheadline.bold())
                                .foregroundColor(OutingTheme.primaryText)
                            Text("Don't worry about where to go right now! Once created, everyone can drop Google Maps or Instagram links into the Cards tab, vote on favorites, and Swipe to Lock the top choice.")
                                .font(.caption)
                                .foregroundColor(OutingTheme.secondaryText)
                                .lineSpacing(2)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("New Outing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        saveOutingToServer()
                    } label: {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("Create")
                        }
                    }
                    .font(.headline.bold())
                    .foregroundColor(isFormValid ? OutingTheme.brandOrange : .gray)
                    .disabled(!isFormValid || isSubmitting)
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        if let jpeg = img.jpegData(compressionQuality: 0.70) {
                            let base64 = "data:image/jpeg;base64," + jpeg.base64EncodedString()
                            await MainActor.run {
                                self.customPhotoData = jpeg
                                self.imageUrl = base64
                            }
                        }
                    }
                }
            }
            .alert("Couldn't Create Outing", isPresented: $showErrorAlert) {
                Button("Try Again") { saveOutingToServer() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Something went wrong reaching the server. Check your connection and try again.")
            }
        }
        .interactiveDismissDisabled(isSubmitting)
    }

    private func saveOutingToServer() {
        isSubmitting = true
        Task {
            let success = await NetworkManager.shared.createOuting(
                title: title.trimmingCharacters(in: .whitespaces),
                eventDate: eventDate,
                venueName: venueName.isEmpty ? "Deciding Together" : venueName,
                venueCategory: selectedCategory,
                venueAddress: "Vote on cards to lock venue",
                notes: notes.trimmingCharacters(in: .whitespaces),
                imageUrl: imageUrl
            )

            await MainActor.run {
                isSubmitting = false
                if success {
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.success)
                    dismiss()
                } else {
                    showErrorAlert = true
                }
            }
        }
    }
}
