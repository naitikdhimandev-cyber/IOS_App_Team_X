import SwiftUI

struct SharedActivityView: View {
    @Environment(\.dismiss) private var dismiss
    let friendName: String
    let friendUsername: String
    
    @State private var net = NetworkManager.shared
    @State private var showingCreateOuting = false
    
    var currentUser: UserAccount? {
        AuthManager.shared.currentUser
    }
    
    var myName: String {
        currentUser?.fullName ?? "You"
    }
    
    var friend: UserDTO? {
        net.friends.first { $0.username == friendUsername || $0.full_name == friendName }
    }
    
    // Real Outings shared between current user and this friend
    var sharedOutings: [OutingDTO] {
        net.outings.filter { outing in
            let inRsvps = outing.rsvps.contains { rsvp in
                rsvp.user_name.localizedCaseInsensitiveContains(friendName) ||
                (friend != nil && rsvp.user_id == friend?.id)
            }
            let inTitleOrNotes = outing.title.localizedCaseInsensitiveContains(friendName) || outing.notes.localizedCaseInsensitiveContains(friendName)
            return inRsvps || inTitleOrNotes
        }
    }
    
    // Real Memories/Photos shared between current user and this friend
    var sharedPhotos: [MemoryDTO] {
        net.memories.filter { mem in
            mem.user_name.localizedCaseInsensitiveContains(friendName) ||
            mem.caption.localizedCaseInsensitiveContains(friendName) ||
            sharedOutings.contains(where: { $0.id == mem.outing_id })
        }
    }
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                
                // MARK: - 1. Top Card: Overlapping Real Avatars
                topAvatarsBanner
                
                // MARK: - 2. Title and Subtitle
                VStack(alignment: .leading, spacing: 4) {
                    Text("You and \(friendName)")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("View your photos and outings completed together")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .padding(.horizontal, 20)
                
                // MARK: - 3. Photos Section
                photosSection
                
                // MARK: - 4. Outings Section
                outingsSection
            }
            .padding(.bottom, 36)
        }
        .background(OutingTheme.background.ignoresSafeArea())
        .navigationTitle("Shared Activity")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showingCreateOuting) {
            CreateOutingView(
                initialTitle: "Hangout with \(friendName)",
                initialCategory: "Friends Outing"
            )
        }
    }
    
    // MARK: - Top Overlapping Avatars Banner (Matching Mockup Image)
    private var topAvatarsBanner: some View {
        ZStack {
            // Coral Gradient Card
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 255/255, green: 94/255, blue: 58/255),
                            Color(red: 255/255, green: 120/255, blue: 75/255)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(maxWidth: .infinity)
                .frame(height: 150)
                .shadow(color: Color(red: 255/255, green: 94/255, blue: 58/255).opacity(0.3), radius: 10, y: 5)
            
            // Overlapping Avatars (You on Left, Friend on Right)
            HStack(spacing: -18) {
                // You
                userAvatarView(
                    image: currentUser?.uiImage,
                    name: myName,
                    colorHex: currentUser?.avatarColor ?? "FA724C"
                )
                .zIndex(1)
                
                // Friend
                userAvatarView(
                    image: friend?.uiImage,
                    name: friendName,
                    colorHex: friend?.avatar_color ?? "3B82F6"
                )
                .zIndex(2)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }
    
    // Circular Avatar with 3pt White Stroke
    private func userAvatarView(image: UIImage?, name: String, colorHex: String) -> some View {
        Group {
            if let img = image {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 82, height: 82)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .shadow(color: Color.black.opacity(0.2), radius: 6, y: 3)
            } else if let assetName = assetForFriend(name) {
                Image(assetName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 82, height: 82)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .shadow(color: Color.black.opacity(0.2), radius: 6, y: 3)
            } else {
                Circle()
                    .fill(Color(hex: colorHex))
                    .frame(width: 82, height: 82)
                    .overlay(
                        Text(String(name.prefix(1)).uppercased())
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(.white)
                    )
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .shadow(color: Color.black.opacity(0.2), radius: 6, y: 3)
            }
        }
    }
    
    // MARK: - Photos Section
    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Photos")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                
                Spacer()
                
                NavigationLink(destination: MemoriesView()) {
                    Text("View All")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(OutingTheme.brandOrange)
                }
            }
            .padding(.horizontal, 20)
            
            if !sharedPhotos.isEmpty {
                // Real Photos Grid (Montage style)
                HStack(spacing: 8) {
                    if let first = sharedPhotos.first {
                        photoThumbnail(first)
                            .frame(height: 190)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    
                    if sharedPhotos.count > 1 {
                        VStack(spacing: 8) {
                            photoThumbnail(sharedPhotos[1])
                                .frame(height: 91)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            
                            if sharedPhotos.count > 2 {
                                photoThumbnail(sharedPhotos[2])
                                    .frame(height: 91)
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 18)
            } else {
                // Clean Empty State
                VStack(spacing: 8) {
                    Image(systemName: "photo.stack")
                        .font(.system(size: 32))
                        .foregroundColor(OutingTheme.secondaryText)
                    Text("No shared photos yet")
                        .font(.subheadline.bold())
                        .foregroundColor(OutingTheme.primaryText)
                    Text("Photos taken together during your outings will appear here.")
                        .font(.caption)
                        .foregroundColor(OutingTheme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 18)
            }
        }
    }
    
    @ViewBuilder
    private func photoThumbnail(_ memory: MemoryDTO) -> some View {
        if let uiImg = memory.uiImage {
            Image(uiImage: uiImg)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else if let imgUrl = memory.image_url, !imgUrl.isEmpty {
            CachedRemoteImage(urlString: imgUrl) {
                Color.gray.opacity(0.3)
            }
            .aspectRatio(contentMode: .fill)
        } else {
            Color.gray.opacity(0.3)
        }
    }
    
    // MARK: - Outings Section
    private var outingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Outings")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                
                Spacer()
                
                Button {
                    showingCreateOuting = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                        Text("Plan Outing")
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(OutingTheme.brandOrange)
                }
            }
            .padding(.horizontal, 20)
            
            if !sharedOutings.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(sharedOutings) { outing in
                            NavigationLink(destination: OutingDetailView(outingId: outing.id)) {
                                outingCard(outing)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 18)
                }
            } else {
                Button {
                    showingCreateOuting = true
                } label: {
                    HStack(spacing: 14) {
                        Circle()
                            .fill(OutingTheme.brandOrange.opacity(0.14))
                            .frame(width: 48, height: 48)
                            .overlay(
                                Image(systemName: "calendar.badge.plus")
                                    .font(.headline)
                                    .foregroundColor(OutingTheme.brandOrange)
                            )
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Plan your first outing with \(friendName)")
                                .font(.subheadline.bold())
                                .foregroundColor(OutingTheme.primaryText)
                            Text("Tap to invite \(friendName) and pick spots together")
                                .font(.caption)
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption.bold())
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                    .padding(16)
                    .background(OutingTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 18)
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    // Outing Card View matching Coral Gradient Mockup
    private func outingCard(_ outing: OutingDTO) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(outing.title)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(2)
            
            Spacer()
            
            // Member Avatar Bubbles
            HStack(spacing: -8) {
                if !outing.rsvps.isEmpty {
                    ForEach(outing.rsvps.prefix(3)) { rsvp in
                        UserAvatarBubble(name: rsvp.user_name, size: 26)
                    }
                } else {
                    UserAvatarBubble(name: "You", size: 26)
                    UserAvatarBubble(name: friendName, size: 26)
                }
            }
            
            Spacer().frame(height: 10)
            
            HStack(spacing: 4) {
                Image(systemName: "calendar")
                    .font(.system(size: 9))
                Text("Created on: \(outing.parsedDate.formatted(.dateTime.day().month().year()))")
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundColor(Color.white.opacity(0.9))
        }
        .padding(16)
        .frame(width: 175, height: 135, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color(hex: "FF5E3A"), Color(hex: "FF3E3A")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color(hex: "FF5E3A").opacity(0.25), radius: 8, y: 4)
    }
    
    private func assetForFriend(_ name: String) -> String? {
        let lower = name.lowercased()
        if lower.contains("ujjawal") { return "friend_ujjawal" }
        if lower.contains("sarthak") { return "friend_sarthak" }
        if lower.contains("lakshya") { return "friend_lakshya" }
        if lower.contains("sandeep") { return "friend_sandeep" }
        if lower.contains("rayyan") { return "friend_rayyan" }
        return nil
    }
}
