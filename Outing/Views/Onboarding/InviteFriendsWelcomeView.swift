import SwiftUI

// MARK: - Crisp Outlined Text Effect matching Figma Headline
struct OutlinedText: View {
    let text: String
    let font: Font
    let fillColor: Color
    let strokeColor: Color
    let strokeWidth: CGFloat
    
    var body: some View {
        ZStack {
            // Multi-direction offset shadows create an exact vector-style outline
            Text(text)
                .font(font)
                .foregroundColor(strokeColor)
                .offset(x: strokeWidth, y: 0)
            Text(text)
                .font(font)
                .foregroundColor(strokeColor)
                .offset(x: -strokeWidth, y: 0)
            Text(text)
                .font(font)
                .foregroundColor(strokeColor)
                .offset(x: 0, y: strokeWidth)
            Text(text)
                .font(font)
                .foregroundColor(strokeColor)
                .offset(x: 0, y: -strokeWidth)
            Text(text)
                .font(font)
                .foregroundColor(strokeColor)
                .offset(x: strokeWidth * 0.7, y: strokeWidth * 0.7)
            Text(text)
                .font(font)
                .foregroundColor(strokeColor)
                .offset(x: -strokeWidth * 0.7, y: strokeWidth * 0.7)
            Text(text)
                .font(font)
                .foregroundColor(strokeColor)
                .offset(x: strokeWidth * 0.7, y: -strokeWidth * 0.7)
            Text(text)
                .font(font)
                .foregroundColor(strokeColor)
                .offset(x: -strokeWidth * 0.7, y: -strokeWidth * 0.7)
            
            // Core Fill
            Text(text)
                .font(font)
                .foregroundColor(fillColor)
        }
    }
}

// MARK: - ⚙️ Customizable Layout, Photo Sizes & Positions
// You can adjust any photo size, ring size, or avatar offset right here!
enum InviteFriendsConfig {
    // 📸 Center Hero Photo (Rounded Rectangle / Squircle shape)
    static var heroWidth: CGFloat = 255 //265  20
    static var heroHeight: CGFloat = 370 //275  - 10
    static var heroCornerRadius: CGFloat = 150       // Rounded corners radius
    
    // 💫 Radar Concentric Rings (Width x Height)
    static var ring5: CGSize = CGSize(width: 430, height: 590) // Outermost
    static var ring4: CGSize = CGSize(width: 395, height: 540)
    static var ring3: CGSize = CGSize(width: 365, height: 490)
    static var ring2: CGSize = CGSize(width: 330, height: 445)
    static var ring1: CGSize = CGSize(width: 290, height: 405) // Innermost
    
    // 👤 Orbiting Satellite Avatars: Width, Height & Position (set each individually)
    static var satCornerRadius: CGFloat = 80          // Corner radius for all satellites
    
    // 1. Top Avatar (~ 1 o'clock)
    static var satTopWidth: CGFloat = 52
    static var satTopHeight: CGFloat = 62
    static var satTopOffset: CGSize = CGSize(width: 72, height: -220)
    
    // 2. Upper-Left Avatar (~ 10:30 o'clock)
    static var satUpperLeftWidth: CGFloat = 42
    static var satUpperLeftHeight: CGFloat = 52
    static var satUpperLeftOffset: CGSize = CGSize(width: -135, height: -155)
    
    // 3. Mid-Left Avatar (~ 8:30 o'clock)
    static var satMidLeftWidth: CGFloat = 42
    static var satMidLeftHeight: CGFloat = 52
    static var satMidLeftOffset: CGSize = CGSize(width: -168, height: 35)
    
    // 4. Bottom Avatar (~ 6 o'clock)
    static var satBottomWidth: CGFloat = 56
    static var satBottomHeight: CGFloat = 66
    static var satBottomOffset: CGSize = CGSize(width: -16, height: 225)
    
    // 5. Bottom-Right Avatar (~ 4:30 o'clock)
    static var satBottomRightWidth: CGFloat = 56
    static var satBottomRightHeight: CGFloat = 66
    static var satBottomRightOffset: CGSize = CGSize(width: 152, height: 150)
    
    // 6. Mid-Right Avatar (~ 2:30 o'clock)
    static var satMidRightWidth: CGFloat = 48
    static var satMidRightHeight: CGFloat = 58
    static var satMidRightOffset: CGSize = CGSize(width: 165, height: -40)
    
    // 📐 Section Sizing
    static var radarSectionHeight: CGFloat = 500
    static var buttonHeight: CGFloat = 56
}

struct InviteFriendsWelcomeView: View {
    @Environment(\.dismiss) private var dismiss
    var onAddFriends: () -> Void = {}
    var onSkip: () -> Void = {}
    
    // Background color matching exact design
    private let backgroundColor = Color(hex: "FAF8F5")
    
    @State private var showingAddFriendsSheet = false
    
    var body: some View {
        ZStack {
            backgroundColor
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // MARK: - Top Bar: SKIP Button
                HStack {
                    Spacer()
                    Button {
                        onSkip()
                        dismiss()
                    } label: {
                        Text("SKIP")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 9)
                            .background(Color(hex: "8E8E93").opacity(0.95))
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
                
                // MARK: - Headline: "Ready to Invite Your Friends?"
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ready to Invite")
                        .font(.system(size: 38, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(hex: "111827"))
                    
                    HStack(spacing: 4) {
                        OutlinedText(
                            text: "Your",
                            font: .system(size: 34, weight: .heavy, design: .rounded),
                            fillColor: backgroundColor,
                            strokeColor: Color(hex: "A3A3A8"),
                            strokeWidth: 1.2
                        )
                        
                        Text("Friends?")
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .foregroundColor(Color(hex: "FA4A38"))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 26)
                .padding(.top, 14)
                
                Spacer()
                
                // MARK: - Expanded Radar Composition (Concentric Rounded Rectangles)
                ZStack {
                    // Concentric rounded-rect rings expanding outward from the hero
                    // Pulse Ring 5 (Outermost)
                    RoundedRectangle(cornerRadius: InviteFriendsConfig.heroCornerRadius + 42, style: .continuous)
                        .stroke(Color.black.opacity(0.04), lineWidth: 1)
                        .frame(width: InviteFriendsConfig.ring5.width, height: InviteFriendsConfig.ring5.height)
                    
                    // Pulse Ring 4
                    RoundedRectangle(cornerRadius: InviteFriendsConfig.heroCornerRadius + 34, style: .continuous)
                        .stroke(Color.black.opacity(0.06), lineWidth: 1)
                        .frame(width: InviteFriendsConfig.ring4.width, height: InviteFriendsConfig.ring4.height)
                    
                    // Pulse Ring 3
                    RoundedRectangle(cornerRadius: InviteFriendsConfig.heroCornerRadius + 26, style: .continuous)
                        .stroke(Color.black.opacity(0.09), lineWidth: 1)
                        .frame(width: InviteFriendsConfig.ring3.width, height: InviteFriendsConfig.ring3.height)
                    
                    // Pulse Ring 2
                    RoundedRectangle(cornerRadius: InviteFriendsConfig.heroCornerRadius + 18, style: .continuous)
                        .stroke(Color.black.opacity(0.12), lineWidth: 1)
                        .frame(width: InviteFriendsConfig.ring2.width, height: InviteFriendsConfig.ring2.height)
                    
                    // Pulse Ring 1 (Innermost)
                    RoundedRectangle(cornerRadius: InviteFriendsConfig.heroCornerRadius + 10, style: .continuous)
                        .stroke(Color.black.opacity(0.15), lineWidth: 1)
                        .frame(width: InviteFriendsConfig.ring1.width, height: InviteFriendsConfig.ring1.height)
                    
                    // Center Hero Photo: Simple rounded corners
                    Image("invite_hero_friends")
                        .resizable()
                        .scaledToFill()
                        .frame(width: InviteFriendsConfig.heroWidth, height: InviteFriendsConfig.heroHeight)
                        .cornerRadius(InviteFriendsConfig.heroCornerRadius)
                        .shadow(color: Color.black.opacity(0.08), radius: 12, y: 4)
                    
                    // MARK: - 6 Orbiting Satellite Avatars (cornerRadius 80)
                    // 1. Top Avatar ~ 1 o'clock
                    Image("invite_sat_top")
                        .resizable()
                        .scaledToFill()
                        .frame(width: InviteFriendsConfig.satTopWidth, height: InviteFriendsConfig.satTopHeight)
                        .cornerRadius(InviteFriendsConfig.satCornerRadius)
                        .offset(InviteFriendsConfig.satTopOffset)
                    
                    // 2. Upper-Left Avatar ~ 10:30 o'clock
                    Image("invite_sat_upper_left")
                        .resizable()
                        .scaledToFill()
                        .frame(width: InviteFriendsConfig.satUpperLeftWidth, height: InviteFriendsConfig.satUpperLeftHeight)
                        .cornerRadius(InviteFriendsConfig.satCornerRadius)
                        .offset(InviteFriendsConfig.satUpperLeftOffset)
                    
                    // 3. Mid-Left Avatar ~ 8:30 o'clock
                    Image("invite_sat_mid_left")
                        .resizable()
                        .scaledToFill()
                        .frame(width: InviteFriendsConfig.satMidLeftWidth, height: InviteFriendsConfig.satMidLeftHeight)
                        .cornerRadius(InviteFriendsConfig.satCornerRadius)
                        .offset(InviteFriendsConfig.satMidLeftOffset)
                    
                    // 4. Bottom Avatar ~ 6 o'clock
                    Image("invite_sat_bottom")
                        .resizable()
                        .scaledToFill()
                        .frame(width: InviteFriendsConfig.satBottomWidth, height: InviteFriendsConfig.satBottomHeight)
                        .cornerRadius(InviteFriendsConfig.satCornerRadius)
                        .offset(InviteFriendsConfig.satBottomOffset)
                    
                    // 5. Bottom-Right Avatar ~ 4:30 o'clock
                    Image("invite_sat_bottom_right")
                        .resizable()
                        .scaledToFill()
                        .frame(width: InviteFriendsConfig.satBottomRightWidth, height: InviteFriendsConfig.satBottomRightHeight)
                        .cornerRadius(InviteFriendsConfig.satCornerRadius)
                        .offset(InviteFriendsConfig.satBottomRightOffset)
                    
                    // 6. Mid-Right Avatar ~ 2:30 o'clock
                    Image("invite_sat_mid_right")
                        .resizable()
                        .scaledToFill()
                        .frame(width: InviteFriendsConfig.satMidRightWidth, height: InviteFriendsConfig.satMidRightHeight)
                        .cornerRadius(InviteFriendsConfig.satCornerRadius)
                        .offset(InviteFriendsConfig.satMidRightOffset)
                }
                .frame(height: InviteFriendsConfig.radarSectionHeight)
                
                Spacer()
                
                // MARK: - Bottom CTA Button: "Add Friends!"
                Button {
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()
                    showingAddFriendsSheet = true
                } label: {
                    Text("Add Friends!")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: InviteFriendsConfig.buttonHeight)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "FF6842"), Color(hex: "FF855D")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: Color(hex: "FF6842").opacity(0.35), radius: 12, y: 6)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 2)
            }
        }
        .sheet(isPresented: $showingAddFriendsSheet) {
            AddFriendsDiscoverySheet(
                onFinish: {
                    showingAddFriendsSheet = false
                    onAddFriends()
                    dismiss()
                }
            )
        }
    }
}

// MARK: - Add Friends Discovery & Search Sheet
struct AddFriendsDiscoverySheet: View {
    var onFinish: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var searchText: String = ""
    @State private var selectedFriendIds: Set<String> = []
    @State private var isSubmitting: Bool = false
    
    private let net = NetworkManager.shared
    
    var currentUserId: String? {
        AuthManager.shared.currentUser?.id
    }
    
    // Nearby Active Friends (Top Priority)
    var nearbyFriends: [UserDTO] {
        let nearbyIds = Set(net.friendLocations.map { $0.id })
        return net.registeredUsers.filter { user in
            user.id != currentUserId && nearbyIds.contains(user.id)
        }
    }
    
    // All Other Registered Outing Friends
    var otherFriends: [UserDTO] {
        let nearbyIds = Set(net.friendLocations.map { $0.id })
        return net.registeredUsers.filter { user in
            user.id != currentUserId && !nearbyIds.contains(user.id)
        }
    }
    
    // Filtered by Search Query
    var searchFilteredFriends: [UserDTO] {
        let clean = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !clean.isEmpty else { return [] }
        return net.registeredUsers.filter { user in
            user.id != currentUserId &&
            (user.full_name.lowercased().contains(clean) || user.username.lowercased().contains(clean))
        }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search Bar (Theme-adaptive: light grey in Light Mode, dark grey in Dark Mode)
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(OutingTheme.brandOrange)
                    
                    TextField("Search by username (@sarthak) or name...", text: $searchText)
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.primaryText)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(Color(uiColor: .secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 12)
                
                // Friends List
                List {
                    if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                        // Search Results Section
                        Section(header: Text("SEARCH RESULTS").font(.caption.bold())) {
                            if searchFilteredFriends.isEmpty {
                                Text("No friends found matching \"\(searchText)\"")
                                    .font(.caption)
                                    .foregroundColor(OutingTheme.secondaryText)
                                    .padding(.vertical, 8)
                            } else {
                                ForEach(searchFilteredFriends) { friend in
                                    friendRowView(friend: friend, isNearby: false)
                                }
                            }
                        }
                    } else {
                        // 1. Nearby Friends Section (TOP PRIORITY)
                        if !nearbyFriends.isEmpty {
                            Section(header: Label("NEARBY FRIENDS (TOP PRIORITY)", systemImage: "location.fill").font(.caption.bold())) {
                                ForEach(nearbyFriends) { friend in
                                    friendRowView(friend: friend, isNearby: true)
                                }
                            }
                        }
                        
                        // 2. All Outing Members / Suggested Friends
                        Section(header: Text("SUGGESTED FRIENDS").font(.caption.bold())) {
                            if otherFriends.isEmpty && nearbyFriends.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "person.2.slash")
                                        .font(.title2)
                                        .foregroundColor(OutingTheme.secondaryText)
                                    Text("Invite your crew to join Outing!")
                                        .font(.caption)
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                            } else {
                                ForEach(otherFriends) { friend in
                                    friendRowView(friend: friend, isNearby: false)
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                
                // Bottom Button: "Let's Go!"
                VStack(spacing: 8) {
                    Button {
                        submitSelectedFriends()
                    } label: {
                        HStack(spacing: 8) {
                            Text(selectedFriendIds.isEmpty ? "Let's Go!" : "Let's Go! (\(selectedFriendIds.count) added)")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                            Image(systemName: "arrow.right")
                                .font(.system(size: 15, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "FF6842"), Color(hex: "FF855D")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Color(hex: "FF6842").opacity(0.35), radius: 10, y: 5)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(Color(uiColor: .systemBackground).ignoresSafeArea())
            }
            .navigationTitle("Add Friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .task {
                await net.fetchRegisteredUsers()
                await net.fetchFriendLocations()
            }
        }
    }
    
    // Friend Row with Toggleable Checkbox
    private func friendRowView(friend: UserDTO, isNearby: Bool) -> some View {
        let isSelected = selectedFriendIds.contains(friend.id)
        
        return Button {
            let gen = UISelectionFeedbackGenerator()
            gen.selectionChanged()
            if isSelected {
                selectedFriendIds.remove(friend.id)
            } else {
                selectedFriendIds.insert(friend.id)
            }
        } label: {
            HStack(spacing: 12) {
                // Avatar (Photo or Colored Initial)
                if let uiImg = friend.uiImage {
                    Image(uiImage: uiImg)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 44, height: 44)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color(hex: friend.avatar_color))
                        .frame(width: 44, height: 44)
                        .overlay(
                            Text(String(friend.full_name.prefix(1)).uppercased())
                                .font(.headline.bold())
                                .foregroundColor(.white)
                        )
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(friend.full_name)
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)
                        
                        if isNearby {
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 6, height: 6)
                                Text("Nearby")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.green)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.12))
                            .clipShape(Capsule())
                        }
                    }
                    
                    Text(friend.city.isEmpty ? "@\(friend.username)" : "@\(friend.username) • \(friend.city)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Checkbox
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundColor(isSelected ? Color(hex: "FF6842") : Color.secondary.opacity(0.4))
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    private func submitSelectedFriends() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
        
        // Broadcast friend connections
        Task {
            for friendId in selectedFriendIds {
                _ = await net.sendProximity(targetUserId: friendId, actionType: "add_friend")
            }
        }
        
        onFinish()
    }
}

// MARK: - 📱 Live Xcode Preview
#Preview("Invite Friends") {
    InviteFriendsWelcomeView()
}
