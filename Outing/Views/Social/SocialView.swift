import SwiftUI

// Grouped User Moments Model (Instagram-Style)
struct UserMomentGroup: Identifiable, Equatable {
    var id: String { userId }
    let userId: String
    let userName: String
    let userAvatar: String?
    let moments: [StoryDTO]
    
    var isCurrentUser: Bool {
        if let currentUid = AuthManager.shared.currentUser?.id, !currentUid.isEmpty {
            return userId == currentUid
        }
        return false
    }
    
    static func == (lhs: UserMomentGroup, rhs: UserMomentGroup) -> Bool {
        lhs.userId == rhs.userId && lhs.moments.count == rhs.moments.count
    }
}

struct SocialView: View {
    @State private var net = NetworkManager.shared
    
    // Sheets & Modals
    @State private var showingCreateMomentSheet = false
    @State private var showingCreateCrewSheet = false
    @State private var showingQRScanner = false
    @State private var showingRequestsSheet = false
    @State private var selectedGroup: UserMomentGroup? = nil
    @State private var selectedMomentIndex: Int = 0
    
    // Viewed Moments Tracking (Persisted across sessions)
    @AppStorage("viewed_moment_ids_csv") private var viewedMomentIdsCSV: String = ""
    
    private var viewedMomentIds: Set<String> {
        Set(viewedMomentIdsCSV.components(separatedBy: ",").filter { !$0.isEmpty })
    }
    
    private func markMomentViewed(_ id: String) {
        var set = viewedMomentIds
        if !set.contains(id) {
            set.insert(id)
            viewedMomentIdsCSV = set.joined(separator: ",")
        }
    }
    
    private func isGroupAllViewed(_ group: UserMomentGroup) -> Bool {
        guard !group.moments.isEmpty else { return true }
        return group.moments.allSatisfy { viewedMomentIds.contains($0.id) }
    }
    
    private var pendingRequestsCount: Int {
        let friendReqs = net.pendingFriendRequests.count
        let crewInvites = net.crews.filter { $0.isPendingInvite(forUser: AuthManager.shared.currentUser?.id) }.count
        return friendReqs + crewInvites
    }
    
    // Grouped Moments (Grouped by User)
    private var groupedMoments: [UserMomentGroup] {
        let currentUserId = AuthManager.shared.currentUser?.id
        let friendIds = Set(net.friends.map { $0.id })
        let friendNames = Set(net.friends.map { $0.full_name.lowercased() })
        
        let relevantStories = net.stories.filter { story in
            if let uid = currentUserId, story.user_id == uid { return true }
            if friendIds.contains(story.user_id) { return true }
            if friendNames.contains(story.user_name.lowercased()) { return true }
            return false
        }
        
        var groupsDict: [String: [StoryDTO]] = [:]
        var userNames: [String: String] = [:]
        var userAvatars: [String: String?] = [:]
        
        for story in relevantStories {
            groupsDict[story.user_id, default: []].append(story)
            userNames[story.user_id] = story.user_name
            if story.user_avatar != nil {
                userAvatars[story.user_id] = story.user_avatar
            }
        }
        
        var result: [UserMomentGroup] = []
        
        // 1. Current user group first if they have moments
        if let uid = currentUserId, let myMoments = groupsDict[uid] {
            let sorted = myMoments.sorted { $0.created_at < $1.created_at }
            result.append(
                UserMomentGroup(
                    userId: uid,
                    userName: AuthManager.shared.currentUser?.fullName ?? userNames[uid] ?? "You",
                    userAvatar: AuthManager.shared.currentUser?.profileImageBase64 ?? userAvatars[uid] ?? nil,
                    moments: sorted
                )
            )
        }
        
        // 2. Friends groups
        for (uid, moments) in groupsDict {
            if uid == currentUserId { continue }
            let sorted = moments.sorted { $0.created_at < $1.created_at }
            result.append(
                UserMomentGroup(
                    userId: uid,
                    userName: userNames[uid] ?? "Friend",
                    userAvatar: userAvatars[uid] ?? nil,
                    moments: sorted
                )
            )
        }
        
        return result
    }
    
    // User Crews (Filtered ONLY to confirmed crews where user is accepted member or creator)
    private var myCrews: [CrewDTO] {
        let currentUserId = AuthManager.shared.currentUser?.id
        return net.crews.filter { $0.isConfirmed(forUser: currentUserId) }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    
                    // MARK: - 0. Matching Top Header
                    headerView
                        .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
                        .padding(.top, OutingsHomeConfig.headerTopPadding)
                    
                    // MARK: - 1. Moments Bar (Grouped by User with Unviewed Rings)
                    momentsSection
                    
                    // MARK: - 2. Action Buttons ("Invite Link" & "Scan QR")
                    actionButtonsRow
                    
                    // MARK: - 3. "Your crews" Section
                    yourCrewsSection
                    
                    // MARK: - 4. "Your friends" Section
                    yourFriendsSection
                }
                .padding(.bottom, OutingsHomeConfig.screenBottomPadding)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .sheet(isPresented: $showingCreateMomentSheet) {
                CreateStorySheet()
            }
            .sheet(isPresented: $showingCreateCrewSheet) {
                CreateCrewSheet()
            }
            .sheet(isPresented: $showingQRScanner) {
                QRScannerSheetView()
            }
            .sheet(isPresented: $showingRequestsSheet) {
                FriendRequestsSheetView()
            }
            .fullScreenCover(item: $selectedGroup) { group in
                StoryViewerModalView(
                    stories: group.moments,
                    userName: group.isCurrentUser ? (AuthManager.shared.currentUser?.fullName ?? group.userName) : group.userName,
                    userAvatar: group.isCurrentUser ? (AuthManager.shared.currentUser?.profileImageBase64 ?? group.userAvatar) : group.userAvatar,
                    currentIndex: $selectedMomentIndex,
                    onMomentViewed: { momentId in
                        markMomentViewed(momentId)
                    }
                )
            }
            .refreshable {
                await net.fetchStories()
                await net.fetchCrews()
                await net.fetchFriends()
                await net.fetchPendingFriendRequests()
            }
            .task {
                await net.fetchStories()
                await net.fetchCrews()
                await net.fetchFriends()
                await net.fetchPendingFriendRequests()
            }
        }
    }
    
    // MARK: - Top Header (Matches OutingsListView)
    private var headerView: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: OutingsHomeConfig.headerTitleSubtitleSpacing) {
                Text("Social")
                    .font(.system(size: OutingsHomeConfig.headlineFontSize, weight: .bold, design: .rounded))
                    .tracking(OutingsHomeConfig.headlineTracking)
                    .foregroundColor(OutingTheme.primaryText)
                
                Text("YOUR CIRCLE")
                    .font(.system(size: OutingsHomeConfig.subtitleFontSize, weight: .bold, design: .rounded))
                    .tracking(OutingsHomeConfig.subtitleTracking)
                    .foregroundColor(OutingTheme.secondaryText)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Moments Section
    private var momentsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("MOMENTS")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundColor(OutingTheme.secondaryText)
                .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    // Add Moment Button (Dashed ring + corner coral badge)
                    Button {
                        showingCreateMomentSheet = true
                    } label: {
                        VStack(spacing: 8) {
                            ZStack(alignment: .bottomTrailing) {
                                ZStack {
                                    Circle()
                                        .stroke(
                                            OutingsHomeConfig.brandCoral.opacity(0.45),
                                            style: StrokeStyle(lineWidth: 2, dash: [5, 4])
                                        )
                                        .frame(width: 68, height: 68)
                                    
                                    if let photo = AuthManager.shared.currentUser?.uiImage {
                                        Image(uiImage: photo)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 58, height: 58)
                                            .clipShape(Circle())
                                    } else {
                                        Circle()
                                            .fill(OutingsHomeConfig.brandCoral.opacity(0.10))
                                            .frame(width: 58, height: 58)
                                            .overlay(
                                                Image(systemName: "camera.fill")
                                                    .font(.system(size: 20, weight: .semibold))
                                                    .foregroundColor(OutingsHomeConfig.brandCoral)
                                            )
                                    }
                                }
                                
                                // Small coral "+" badge
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [OutingsHomeConfig.coralGradientStart, OutingsHomeConfig.coralGradientEnd],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 22, height: 22)
                                    .overlay(
                                        Image(systemName: "plus")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(.white)
                                    )
                                    .overlay(
                                        Circle().stroke(OutingTheme.background, lineWidth: 2)
                                    )
                            }
                            
                            Text("Add Moment")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(OutingTheme.primaryText)
                        }
                    }
                    .buttonStyle(.plain)
                    
                    // Grouped User Moments
                    ForEach(groupedMoments) { group in
                        let allViewed = isGroupAllViewed(group)
                        
                        Button {
                            selectedMomentIndex = 0
                            selectedGroup = group
                        } label: {
                            VStack(spacing: 8) {
                                ZStack {
                                    if allViewed {
                                        Circle()
                                            .stroke(Color.gray.opacity(0.35), lineWidth: 1.5)
                                            .frame(width: 68, height: 68)
                                    } else {
                                        Circle()
                                            .stroke(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 255/255, green: 90/255, blue: 50/255),
                                                        Color(red: 255/255, green: 60/255, blue: 120/255),
                                                        Color(red: 180/255, green: 70/255, blue: 240/255)
                                                    ],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                ),
                                                lineWidth: 2.5
                                            )
                                            .frame(width: 68, height: 68)
                                    }
                                    
                                    Group {
                                        if group.isCurrentUser, let photo = AuthManager.shared.currentUser?.uiImage {
                                            Image(uiImage: photo)
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } else if let avatar = group.userAvatar, !avatar.isEmpty {
                                            if let data = Data(base64Encoded: avatar), let img = UIImage(data: data) {
                                                Image(uiImage: img)
                                                    .resizable()
                                                    .aspectRatio(contentMode: .fill)
                                            } else {
                                                CachedRemoteImage(urlString: avatar) {
                                                    Circle().fill(OutingTheme.cardBackground)
                                                }
                                                .aspectRatio(contentMode: .fill)
                                            }
                                        } else if let asset = assetForFriend(group.userName) {
                                            Image(asset)
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } else if let lastMoment = group.moments.last, let uiImg = lastMoment.uiImage {
                                            Image(uiImage: uiImg)
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } else {
                                            Circle()
                                                .fill(
                                                    LinearGradient(
                                                        colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    )
                                                )
                                                .overlay(
                                                    Text(String(group.userName.prefix(1)).uppercased())
                                                        .font(.system(size: 20, weight: .bold))
                                                        .foregroundColor(.white)
                                                )
                                        }
                                    }
                                    .frame(width: 58, height: 58)
                                    .clipShape(Circle())
                                }
                                
                                Text(group.isCurrentUser ? "Your Moment" : group.userName)
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundColor(allViewed ? OutingTheme.secondaryText : OutingTheme.primaryText)
                                    .lineLimit(1)
                                    .frame(maxWidth: 74)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            }
        }
    }
    
    // MARK: - Action Buttons ("Invite Link" & "Scan QR")
    private var actionButtonsRow: some View {
        HStack(spacing: 12) {
            ShareLink(
                item: "Join my crew on Outing! Connect with me: https://outing.app/join?ref=\(AuthManager.shared.currentUser?.id ?? "friend")"
            ) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(OutingTheme.brandOrange.opacity(0.14))
                        .frame(width: 44, height: 44)
                        .overlay(
                            Image(systemName: "link")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(OutingTheme.brandOrange)
                        )
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Invite link")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(OutingTheme.primaryText)
                        Text("Share via apps")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                    
                    Spacer()
                }
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 66)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
            }
            .buttonStyle(.plain)
            
            Button {
                showingQRScanner = true
            } label: {
                HStack(spacing: 12) {
                    Circle()
                        .fill(Color.blue.opacity(0.14))
                        .frame(width: 44, height: 44)
                        .overlay(
                            Image(systemName: "qrcode.viewfinder")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.blue)
                        )
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Scan QR")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(OutingTheme.primaryText)
                        Text("Camera & code")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                    
                    Spacer()
                }
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 66)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
    }
    
    // MARK: - "Your crews" Section
    private var yourCrewsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    Text("Your crews")
                        .font(.system(size: OutingsHomeConfig.sectionTitleFontSize, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("\(myCrews.count)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OutingTheme.secondaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(OutingTheme.cardBackground)
                        .clipShape(Capsule())
                }
                
                Spacer()
                
                if !myCrews.isEmpty {
                    Button {
                        showingCreateCrewSheet = true
                    } label: {
                        Text("+ New Crew")
                            .font(.system(size: OutingsHomeConfig.sectionLinkFontSize, weight: .semibold))
                            .foregroundColor(OutingsHomeConfig.brandCoral)
                    }
                }
            }
            .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            
            if myCrews.isEmpty {
                Button {
                    showingCreateCrewSheet = true
                } label: {
                    HStack(spacing: 14) {
                        Circle()
                            .fill(OutingsHomeConfig.brandCoral.opacity(0.12))
                            .frame(width: 44, height: 44)
                            .overlay(
                                Image(systemName: "plus")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(OutingsHomeConfig.brandCoral)
                            )
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Create Your First Crew")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(OutingTheme.primaryText)
                            
                            Text("Group friends together for faster plans")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(OutingTheme.secondaryText.opacity(0.6))
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(OutingTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(myCrews) { crew in
                            NavigationLink(destination: CrewDetailView(crewId: crew.id)) {
                                crewCardView(crew: crew)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
                }
            }
        }
    }
    
    // Crew Card View
    private func crewCardView(crew: CrewDTO) -> some View {
        VStack(spacing: 10) {
            Group {
                if let uiImg = crew.uiImage {
                    Image(uiImage: uiImg)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                } else if crew.name == "Team X" {
                    Image("crew_team_x")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                } else if crew.name == "Team R" {
                    Circle()
                        .fill(Color(red: 45/255, green: 75/255, blue: 160/255))
                        .frame(width: 48, height: 48)
                        .overlay(
                            Text("R")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        )
                } else if crew.name == "Team O" {
                    Image("crew_team_o")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                } else if let imgUrl = crew.image_url, !imgUrl.isEmpty {
                    CachedRemoteImage(urlString: imgUrl) {
                        Circle().fill(OutingTheme.cardBackground)
                    }
                    .frame(width: 48, height: 48)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(OutingTheme.brandOrange.opacity(0.18))
                        .frame(width: 48, height: 48)
                        .overlay(
                            Text(crew.accent_emoji.isEmpty ? String(crew.name.prefix(1)) : crew.accent_emoji)
                                .font(.title3)
                        )
                }
            }
            .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
            
            Text(crew.name)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(OutingTheme.primaryText)
                .lineLimit(1)
        }
        .frame(width: 98, height: 106)
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
    }
    
    // MARK: - "Your friends" Section
    private var yourFriendsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    Text("Your friends")
                        .font(.system(size: OutingsHomeConfig.sectionTitleFontSize, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("\(net.friends.count)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OutingTheme.secondaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(OutingTheme.cardBackground)
                        .clipShape(Capsule())
                }
                
                Spacer()
                
                // SF Symbol-only Requests Button
                Button {
                    showingRequestsSheet = true
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color(hex: "1F2937"))
                            .frame(width: 34, height: 34)
                            .contentShape(Rectangle())
                        
                        if pendingRequestsCount > 0 {
                            Circle()
                                .fill(OutingsHomeConfig.brandCoral)
                                .frame(width: 8, height: 8)
                                .offset(x: -2, y: 4)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            
            if net.friends.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "person.2.slash")
                        .font(.system(size: 34))
                        .foregroundColor(OutingTheme.secondaryText.opacity(0.7))
                    Text("No Friends Yet")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                    Text("Tap 'Invite link' or 'Scan QR' to add your friends!")
                        .font(.caption)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
                .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(net.friends.enumerated()), id: \.element.id) { index, friend in
                        NavigationLink {
                            SharedActivityView(friendName: friend.full_name, friendUsername: friend.username)
                        } label: {
                            HStack(spacing: 14) {
                                Group {
                                    if let uiImg = friend.uiImage {
                                        Image(uiImage: uiImg)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 44, height: 44)
                                            .clipShape(Circle())
                                    } else if let assetName = assetForFriend(friend.full_name) {
                                        Image(assetName)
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
                                                    .font(.system(size: 16, weight: .bold))
                                                    .foregroundColor(.white)
                                            )
                                    }
                                }
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(friend.full_name)
                                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                                        .foregroundColor(OutingTheme.primaryText)
                                    
                                    Text("@\(friend.username)")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                                
                                Spacer()
                                
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(OutingTheme.secondaryText.opacity(0.6))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            NavigationLink {
                                SharedActivityView(friendName: friend.full_name, friendUsername: friend.username)
                            } label: {
                                Label("View Activity", systemImage: "clock.arrow.circlepath")
                            }
                            
                            Button(role: .destructive) {
                                let haptic = UIImpactFeedbackGenerator(style: .medium)
                                haptic.impactOccurred()
                                Task {
                                    _ = await net.removeFriend(friendId: friend.id)
                                }
                            } label: {
                                Label("Remove Friend", systemImage: "person.crop.circle.badge.minus")
                            }
                        }
                        
                        if index < net.friends.count - 1 {
                            Divider()
                                .padding(.leading, 74)
                        }
                    }
                }
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
                .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            }
        }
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
