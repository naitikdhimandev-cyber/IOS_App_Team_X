import SwiftUI
import PhotosUI

struct CrewDetailView: View {
    let crewId: String
    
    @Environment(\.dismiss) private var dismiss
    @State private var net = NetworkManager.shared
    @State private var showingAddMemberSheet = false
    @State private var showingEditCrewSheet = false
    @State private var showingPlanOutingSheet = false
    
    // Edit state
    @State private var editName = ""
    @State private var editMotto = ""
    @State private var editPhotoItem: PhotosPickerItem? = nil
    @State private var editUIImage: UIImage? = nil
    @State private var editPresetUrl: String? = nil
    @State private var isSavingEdit = false
    
    private let presetCrewLogos = [
        ("Squad X", "https://images.unsplash.com/photo-1522071820081-009f0129c71c?w=400&q=80"),
        ("Mountain Crew", "https://images.unsplash.com/photo-1529156069898-49953e39b3ac?w=400&q=80"),
        ("Chai & Chill", "https://images.unsplash.com/photo-1517486808906-6ca8b3f04846?w=400&q=80"),
        ("Night City", "https://images.unsplash.com/photo-1511632765486-a01980e01a18?w=400&q=80")
    ]
    
    private var crew: CrewDTO? {
        net.crews.first(where: { $0.id == crewId })
    }
    
    private var availableFriendsToAdd: [UserDTO] {
        guard let crew = crew else { return [] }
        let currentMemberIds = Set(crew.member_ids ?? crew.members?.map { $0.user_id } ?? [])
        return net.friends.filter { !currentMemberIds.contains($0.id) }
    }
    
    var body: some View {
        Group {
            if let crew = crew {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        // Header Banner
                        headerBanner(crew)
                        
                        // Stats Overview (Total Outings + Member count)
                        statsSection(crew)
                        
                        // Members Section
                        membersSection(crew)
                        
                        // Outings with Crew Section
                        crewOutingsSection(crew)
                    }
                    .padding(.bottom, 40)
                }
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading Crew...")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(OutingTheme.background.ignoresSafeArea())
        .navigationTitle(crew?.name ?? "Crew")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        if let crew = crew {
                            editName = crew.name
                            editMotto = crew.motto
                            editPresetUrl = crew.image_url
                            editUIImage = crew.uiImage
                            showingEditCrewSheet = true
                        }
                    } label: {
                        Label("Edit Crew", systemImage: "pencil")
                    }
                    
                    Button(role: .destructive) {
                        let haptic = UINotificationFeedbackGenerator()
                        haptic.notificationOccurred(.warning)
                        Task {
                            _ = await net.deleteCrew(crewId: crewId)
                            dismiss()
                        }
                    } label: {
                        Label("Delete Crew", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.headline)
                        .foregroundColor(OutingTheme.primaryText)
                }
            }
        }
        .sheet(isPresented: $showingAddMemberSheet) {
            addMemberSheet
        }
        .sheet(isPresented: $showingEditCrewSheet) {
            editCrewSheet
        }
        .sheet(isPresented: $showingPlanOutingSheet) {
            if let crew = crew {
                CreateOutingView(
                    initialTitle: "\(crew.name) Outing",
                    initialCategory: "Crew Hangout"
                )
            }
        }
        .task {
            await net.fetchCrews()
            await net.fetchFriends()
        }
    }
    
    // MARK: - Header Banner
    @ViewBuilder
    private func headerBanner(_ crew: CrewDTO) -> some View {
        VStack(spacing: 14) {
            // Crew Logo / Photo
            ZStack {
                if let uiImg = crew.uiImage {
                    Image(uiImage: uiImg)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 88, height: 88)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 2))
                        .shadow(color: Color.black.opacity(0.2), radius: 8, y: 4)
                } else if let imgUrl = crew.image_url, !imgUrl.isEmpty {
                    CachedRemoteImage(urlString: imgUrl) {
                        fallbackCrewLogo(crew)
                    }
                    .frame(width: 88, height: 88)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 2))
                    .shadow(color: Color.black.opacity(0.2), radius: 8, y: 4)
                } else {
                    fallbackCrewLogo(crew)
                }
            }
            .padding(.top, 10)
            
            VStack(spacing: 4) {
                Text(crew.name)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                
                Text(crew.motto)
                    .font(.subheadline)
                    .foregroundColor(OutingTheme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal)
    }
    
    private func fallbackCrewLogo(_ crew: CrewDTO) -> some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [OutingTheme.brandOrange, Color(red: 255/255, green: 80/255, blue: 60/255)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: 88, height: 88)
            .overlay(
                Text(String(crew.name.prefix(1)).uppercased())
                    .font(.system(size: 38, weight: .bold))
                    .foregroundColor(.white)
            )
            .shadow(color: OutingTheme.brandOrange.opacity(0.3), radius: 8, y: 4)
    }
    
    // MARK: - Stats Section
    private func statsSection(_ crew: CrewDTO) -> some View {
        HStack(spacing: 12) {
            // Outings count
            VStack(spacing: 4) {
                Text("\(crew.outings_count ?? crew.outings?.count ?? 0)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.brandOrange)
                Text("Total Outings")
                    .font(.caption.bold())
                    .foregroundColor(OutingTheme.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(OutingTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            
            // Members count
            VStack(spacing: 4) {
                Text("\(crew.members_count ?? crew.members?.count ?? 1)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(.blue)
                Text("Crew Members")
                    .font(.caption.bold())
                    .foregroundColor(OutingTheme.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(OutingTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(.horizontal)
    }
    
    // MARK: - Members Section
    private func membersSection(_ crew: CrewDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("CREW MEMBERS (\(crew.members?.count ?? crew.members_count ?? 0))")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OutingTheme.secondaryText)
                
                Spacer()
                
                Button {
                    showingAddMemberSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "person.badge.plus")
                        Text("Add Member")
                    }
                    .font(.caption.bold())
                    .foregroundColor(OutingTheme.brandOrange)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(OutingTheme.brandOrange.opacity(0.12))
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal)
            
            VStack(spacing: 0) {
                if let members = crew.members, !members.isEmpty {
                    ForEach(members) { member in
                        NavigationLink {
                            SharedActivityView(friendName: member.user_name, friendUsername: member.user_name)
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(OutingTheme.brandOrange.opacity(0.2))
                                    .frame(width: 40, height: 40)
                                    .overlay(
                                        Text(String(member.user_name.prefix(1)).uppercased())
                                            .font(.subheadline.bold())
                                            .foregroundColor(OutingTheme.brandOrange)
                                    )
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(member.user_name)
                                        .font(.subheadline.bold())
                                        .foregroundColor(OutingTheme.primaryText)
                                    
                                    Text(member.user_id == crew.creator_id ? "Crew Leader" : "Member")
                                        .font(.caption2)
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                                
                                Spacer()
                                
                                Image(systemName: "chevron.right")
                                    .font(.caption2.bold())
                                    .foregroundColor(OutingTheme.secondaryText.opacity(0.4))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            NavigationLink {
                                SharedActivityView(friendName: member.user_name, friendUsername: member.user_name)
                            } label: {
                                Label("View Activity", systemImage: "clock.arrow.circlepath")
                            }
                            
                            if member.user_id != crew.creator_id {
                                Button(role: .destructive) {
                                    let haptic = UIImpactFeedbackGenerator(style: .medium)
                                    haptic.impactOccurred()
                                    Task {
                                        _ = await net.removeCrewMember(crewId: crewId, userId: member.user_id)
                                    }
                                } label: {
                                    Label("Remove from Crew", systemImage: "person.badge.minus")
                                }
                            }
                        }
                        
                        if member.id != members.last?.id {
                            Divider()
                                .padding(.leading, 68)
                        }
                    }
                } else {
                    HStack {
                        Text("No members yet")
                            .font(.subheadline)
                            .foregroundColor(OutingTheme.secondaryText)
                        Spacer()
                    }
                    .padding(16)
                }
            }
            .background(OutingTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal)
        }
    }
    
    // MARK: - Outings With This Crew Section
    private func crewOutingsSection(_ crew: CrewDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("OUTINGS WITH THIS CREW")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OutingTheme.secondaryText)
                
                Spacer()
                
                Button {
                    showingPlanOutingSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                        Text("Plan Outing")
                    }
                    .font(.caption.bold())
                    .foregroundColor(OutingTheme.brandOrange)
                }
            }
            .padding(.horizontal)
            
            if let outings = crew.outings, !outings.isEmpty {
                VStack(spacing: 10) {
                    ForEach(outings) { out in
                        NavigationLink(destination: OutingDetailView(outingId: out.id)) {
                            HStack(spacing: 12) {
                                ZStack {
                                    if let img = out.image_url, !img.isEmpty {
                                        CachedRemoteImage(urlString: img) {
                                            RoundedRectangle(cornerRadius: 12)
                                                .fill(OutingTheme.cardBackground)
                                        }
                                        .frame(width: 52, height: 52)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    } else {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(OutingTheme.brandOrange.opacity(0.15))
                                            .frame(width: 52, height: 52)
                                            .overlay(
                                                Image(systemName: "calendar")
                                                    .foregroundColor(OutingTheme.brandOrange)
                                            )
                                    }
                                }
                                
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(out.title)
                                        .font(.subheadline.bold())
                                        .foregroundColor(OutingTheme.primaryText)
                                        .lineLimit(1)
                                    
                                    HStack(spacing: 6) {
                                        if let venue = out.venue_name, !venue.isEmpty {
                                            Text(venue)
                                                .font(.caption2)
                                                .foregroundColor(OutingTheme.secondaryText)
                                                .lineLimit(1)
                                        }
                                        Text("•")
                                            .font(.caption2)
                                            .foregroundColor(OutingTheme.secondaryText)
                                        Text(out.event_date.prefix(10))
                                            .font(.caption2)
                                            .foregroundColor(OutingTheme.secondaryText)
                                    }
                                }
                                
                                Spacer()
                                
                                Image(systemName: "chevron.right")
                                    .font(.caption.bold())
                                    .foregroundColor(OutingTheme.secondaryText.opacity(0.5))
                            }
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "sparkles")
                        .font(.title2)
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("No outings with this crew yet")
                        .font(.subheadline.bold())
                        .foregroundColor(OutingTheme.primaryText)
                    Text("Tap 'Plan Outing' to start your first adventure together!")
                        .font(.caption)
                        .foregroundColor(OutingTheme.secondaryText)
                        .multilineTextAlignment(.center)
                    
                    Button {
                        showingPlanOutingSheet = true
                    } label: {
                        Text("Plan Outing Now")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(OutingTheme.brandOrange)
                            .clipShape(Capsule())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal)
            }
        }
    }
    
    // MARK: - Add Member Sheet
    private var addMemberSheet: some View {
        NavigationStack {
            Group {
                if availableFriendsToAdd.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 44))
                            .foregroundColor(.green)
                        Text("All Friends Added!")
                            .font(.headline)
                            .foregroundColor(OutingTheme.primaryText)
                        Text("Every friend on your list is already in this crew.")
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(availableFriendsToAdd) { friend in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(Color(hex: friend.avatar_color))
                                .frame(width: 40, height: 40)
                                .overlay(
                                    Text(String(friend.full_name.prefix(1)).uppercased())
                                        .font(.subheadline.bold())
                                        .foregroundColor(.white)
                                )
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(friend.full_name)
                                    .font(.subheadline.bold())
                                    .foregroundColor(OutingTheme.primaryText)
                                Text("@\(friend.username)")
                                    .font(.caption2)
                                    .foregroundColor(OutingTheme.secondaryText)
                            }
                            
                            Spacer()
                            
                            Button("Add") {
                                let haptic = UIImpactFeedbackGenerator(style: .medium)
                                haptic.impactOccurred()
                                Task {
                                    _ = await net.addCrewMember(crewId: crewId, userId: friend.id, userName: friend.full_name)
                                }
                            }
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(OutingTheme.brandOrange)
                            .clipShape(Capsule())
                        }
                    }
                }
            }
            .navigationTitle("Add to Crew")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { showingAddMemberSheet = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    // MARK: - Edit Crew Sheet (Clean, Simple, Photo + Name + Motto)
    private var editCrewSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Profile Photo Frame
                    VStack(spacing: 12) {
                        ZStack {
                            if let img = editUIImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 90, height: 90)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 2))
                                    .shadow(color: Color.black.opacity(0.15), radius: 6, y: 3)
                            } else if let pUrl = editPresetUrl, !pUrl.isEmpty {
                                CachedRemoteImage(urlString: pUrl) {
                                    Circle().fill(OutingTheme.cardBackground)
                                }
                                .frame(width: 90, height: 90)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 2))
                                .shadow(color: Color.black.opacity(0.15), radius: 6, y: 3)
                            } else {
                                Circle()
                                    .fill(OutingTheme.brandOrange)
                                    .frame(width: 90, height: 90)
                                    .overlay(
                                        Text(String(editName.prefix(1)).uppercased())
                                            .font(.system(size: 36, weight: .bold))
                                            .foregroundColor(.white)
                                    )
                            }
                        }
                        
                        PhotosPicker(selection: $editPhotoItem, matching: .images) {
                            HStack(spacing: 6) {
                                Image(systemName: "camera.fill")
                                    .font(.caption)
                                Text(editUIImage != nil ? "Change Photo" : "Upload Crew Photo")
                                    .font(.caption.bold())
                            }
                            .foregroundColor(OutingTheme.brandOrange)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(OutingTheme.brandOrange.opacity(0.12))
                            .clipShape(Capsule())
                        }
                        .onChange(of: editPhotoItem) { _, newItem in
                            guard let newItem else { return }
                            Task {
                                if let data = try? await newItem.loadTransferable(type: Data.self),
                                   let img = UIImage(data: data) {
                                    await MainActor.run {
                                        editUIImage = img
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
                                    let preset = presetCrewLogos[idx]
                                    Button {
                                        editPresetUrl = preset.1
                                        editUIImage = nil
                                    } label: {
                                        CachedRemoteImage(urlString: preset.1) {
                                            Circle().fill(Color.gray)
                                        }
                                        .frame(width: 50, height: 50)
                                        .clipShape(Circle())
                                        .overlay(
                                            Circle()
                                                .stroke(editPresetUrl == preset.1 ? OutingTheme.brandOrange : Color.clear, lineWidth: 2.5)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    // Fields
                    VStack(alignment: .leading, spacing: 14) {
                        Text("CREW INFO")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        
                        VStack(spacing: 12) {
                            TextField("Crew Name", text: $editName)
                                .font(.subheadline)
                                .padding(14)
                                .background(OutingTheme.elevatedCard)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            
                            TextField("Motto", text: $editMotto)
                                .font(.subheadline)
                                .padding(14)
                                .background(OutingTheme.elevatedCard)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(16)
                    .background(OutingTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal)
                    
                    // Save Button
                    Button {
                        saveCrewEdits()
                    } label: {
                        HStack(spacing: 6) {
                            if isSavingEdit {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "checkmark")
                                Text("Save Changes")
                            }
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            editName.trimmingCharacters(in: .whitespaces).isEmpty || isSavingEdit
                            ? Color.gray.opacity(0.4)
                            : OutingTheme.brandOrange
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: OutingTheme.brandOrange.opacity(0.35), radius: 8, y: 4)
                    }
                    .disabled(editName.trimmingCharacters(in: .whitespaces).isEmpty || isSavingEdit)
                    .padding(.horizontal)
                    .padding(.top, 8)
                }
                .padding(.vertical, 16)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("Edit Crew")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showingEditCrewSheet = false }
                }
            }
        }
    }
    
    private func saveCrewEdits() {
        let name = editName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        isSavingEdit = true
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()
        
        Task {
            var base64: String? = nil
            var urlString: String? = editPresetUrl
            
            if let img = editUIImage {
                if let jpeg = img.jpegData(compressionQuality: 0.6) {
                    base64 = jpeg.base64EncodedString()
                    urlString = nil
                }
            }
            
            _ = await net.updateCrew(
                crewId: crewId,
                name: name,
                motto: editMotto,
                accentEmoji: "✨",
                imageUrl: urlString,
                imageBase64: base64
            )
            
            await MainActor.run {
                isSavingEdit = false
                let success = UINotificationFeedbackGenerator()
                success.notificationOccurred(.success)
                showingEditCrewSheet = false
            }
        }
    }
}
