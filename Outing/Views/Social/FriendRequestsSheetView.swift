import SwiftUI

struct FriendRequestsSheetView: View {
    @Environment(\.dismiss) private var dismiss
    private let net = NetworkManager.shared
    
    @State private var respondingIds: Set<String> = []
    @State private var respondingAction: [String: String] = [:]
    
    var pendingCrewInvites: [CrewDTO] {
        net.crews.filter { $0.isPendingInvite(forUser: AuthManager.shared.currentUser?.id) }
    }
    
    var totalRequestsCount: Int {
        net.pendingFriendRequests.count + pendingCrewInvites.count
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "F8F7F4")
                    .ignoresSafeArea()
                
                if totalRequestsCount == 0 {
                    VStack(spacing: 14) {
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(Color(hex: "FF6542").opacity(0.12))
                                .frame(width: 72, height: 72)
                            Image(systemName: "person.crop.circle.badge.checkmark")
                                .font(.system(size: 36))
                                .foregroundStyle(Color(hex: "FF6542"))
                        }
                        
                        Text("No Pending Requests")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "1F2937"))
                        
                        Text("When a friend sends you a connection invite or crew invitation, it will appear here.")
                            .font(.system(size: 14))
                            .foregroundStyle(Color(hex: "6B7280"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        Spacer()
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            if !pendingCrewInvites.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("CREW INVITATIONS (\(pendingCrewInvites.count))")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(Color(hex: "64748B"))
                                        .padding(.horizontal, 4)
                                    
                                    ForEach(pendingCrewInvites) { crew in
                                        crewInviteCard(crew: crew)
                                    }
                                }
                            }
                            
                            if !net.pendingFriendRequests.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    if !pendingCrewInvites.isEmpty {
                                        Text("FRIEND REQUESTS (\(net.pendingFriendRequests.count))")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(Color(hex: "64748B"))
                                            .padding(.horizontal, 4)
                                            .padding(.top, 10)
                                    }
                                    
                                    ForEach(net.pendingFriendRequests) { req in
                                        friendRequestCard(req: req)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle("Requests (\(totalRequestsCount))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(hex: "FF6542"))
                }
            }
        }
        .presentationDetents([.fraction(0.85), .large])
        .presentationDragIndicator(.visible)
        .task {
            await net.fetchPendingFriendRequests()
            await net.fetchCrews()
        }
    }
    
    // MARK: - Crew Invite Card
    @ViewBuilder
    private func crewInviteCard(crew: CrewDTO) -> some View {
        let creatorUser = net.registeredUsers.first(where: { $0.id == crew.creator_id })
        let creatorName = creatorUser?.full_name ?? "A friend"
        
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                if let uiImg = crew.uiImage {
                    Image(uiImage: uiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "FF6542"), Color(hex: "FF8566")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 48, height: 48)
                        .overlay(
                            Text(crew.accent_emoji.isEmpty ? String(crew.name.prefix(1)).uppercased() : crew.accent_emoji)
                                .font(.system(size: 22))
                        )
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text("Invited to join \(crew.name)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "0F172A"))
                    Text("Invited by \(creatorName) · \(crew.motto)")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(Color(hex: "64748B"))
                }
                
                Spacer()
            }
            
            HStack(spacing: 12) {
                Button {
                    let haptic = UINotificationFeedbackGenerator()
                    haptic.notificationOccurred(.success)
                    Task {
                        _ = await net.respondCrewInvite(crewId: crew.id, accept: true)
                    }
                } label: {
                    Text("Join Crew")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "FF6542"), Color(hex: "FF5029")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button {
                    let haptic = UIImpactFeedbackGenerator(style: .light)
                    haptic.impactOccurred()
                    Task {
                        _ = await net.respondCrewInvite(crewId: crew.id, accept: false)
                    }
                } label: {
                    Text("Decline")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "64748B"))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color(hex: "F1F5F9"))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 6, y: 2)
    }
    
    // MARK: - Individual Friend Request Card (Matches User Design)
    @ViewBuilder
    private func friendRequestCard(req: FriendRequestDTO) -> some View {
        let avatarImage = req.senderAvatarImage ?? net.registeredUsers.first(where: { $0.id == req.sender_id })?.uiImage
        let isProcessing = respondingIds.contains(req.id)
        let currentAction = respondingAction[req.id]
        
        VStack(spacing: 14) {
            // Top Row: Avatar + Name / Info + Timestamp
            HStack(alignment: .top, spacing: 12) {
                // Profile Photo / Avatar
                if let avatarImage = avatarImage {
                    Image(uiImage: avatarImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color(hex: req.avatar_color ?? "FF6542"))
                        .frame(width: 48, height: 48)
                        .overlay(
                            Text(String(req.sender_name.prefix(1)).uppercased())
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        )
                }
                
                // Name & Subtitle
                VStack(alignment: .leading, spacing: 3) {
                    Text(req.sender_name)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "0F172A"))
                    
                    Text(requestSubtitle(req: req))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(Color(hex: "64748B"))
                }
                
                Spacer()
                
                // Timestamp
                Text(req.timeAgoFormatted)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Color(hex: "64748B"))
            }
            
            // Bottom Row: [ Accept ] [ Decline ] with rounded rectangle corners
            HStack(spacing: 12) {
                // Accept Button
                Button {
                    handleResponse(req: req, action: "accept")
                } label: {
                    HStack(spacing: 6) {
                        if isProcessing && currentAction == "accept" {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(0.85)
                        } else {
                            Text("Accept")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 255/255, green: 108/255, blue: 72/255), // #FF6C48
                                Color(red: 255/255, green: 88/255, blue: 51/255)   // #FF5833
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: Color(red: 255/255, green: 88/255, blue: 51/255).opacity(0.25), radius: 6, y: 3)
                }
                .disabled(isProcessing)
                
                // Decline Button
                Button {
                    handleResponse(req: req, action: "decline")
                } label: {
                    HStack(spacing: 6) {
                        if isProcessing && currentAction == "decline" {
                            ProgressView()
                                .tint(Color(hex: "0F172A"))
                                .scaleEffect(0.85)
                        } else {
                            Text("Decline")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "0F172A"))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color(hex: "E2E8F0"), lineWidth: 1.5)
                    )
                }
                .disabled(isProcessing)
            }
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 8, y: 3)
    }
    
    private func requestSubtitle(req: FriendRequestDTO) -> String {
        if let username = req.sender_username, !username.isEmpty {
            if let city = req.sender_city, !city.isEmpty {
                return "@\(username) • \(city)"
            }
            return "@\(username)"
        }
        if let city = req.sender_city, !city.isEmpty {
            return city
        }
        return "Nearby connection"
    }
    
    private func handleResponse(req: FriendRequestDTO, action: String) {
        respondingIds.insert(req.id)
        respondingAction[req.id] = action
        HapticFeedbackEngine.impact(.light)
        
        Task {
            let success = await net.respondFriendRequest(requestId: req.id, senderId: req.sender_id, action: action)
            await MainActor.run {
                respondingIds.remove(req.id)
                respondingAction.removeValue(forKey: req.id)
                if success && action == "accept" {
                    HapticFeedbackEngine.success()
                }
            }
        }
    }
}

// MARK: - Add Friend by Username Sheet
struct AddFriendByUsernameSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let net = NetworkManager.shared
    
    @State private var searchText: String = ""
    // The id of the row currently sending a request, if any -- NOT a single shared bool,
    // so sending to one person doesn't disable (or re-enable) every other row's button.
    @State private var sendingUserId: String? = nil
    @State private var resultMessage: String = ""
    @State private var resultIsSuccess: Bool = false
    @State private var showResult: Bool = false
    
    private var currentUserId: String {
        AuthManager.shared.currentUser?.id ?? ""
    }
    
    private var friendIds: Set<String> {
        Set(net.friends.map { $0.id })
    }
    
    private var filteredUsers: [UserDTO] {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return [] }
        return net.registeredUsers.filter { user in
            user.id != currentUserId &&
            !friendIds.contains(user.id) &&
            (user.username.lowercased().contains(query) ||
             user.full_name.lowercased().contains(query) ||
             (user.phone_number ?? "").contains(query))
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "F8F7F4")
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Search Bar
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(OutingTheme.brandOrange)
                        
                        TextField("Search by username, name, or phone", text: $searchText)
                            .font(.system(size: 15))
                            .foregroundColor(OutingTheme.primaryText)
                            .autocapitalization(.none)
                            .autocorrectionDisabled(true)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color(uiColor: .secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    
                    // Result Banner
                    if showResult {
                        HStack(spacing: 8) {
                            Image(systemName: resultIsSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundColor(resultIsSuccess ? .green : .orange)
                            Text(resultMessage)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(resultIsSuccess ? Color(hex: "16A34A") : Color(hex: "EA580C"))
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background((resultIsSuccess ? Color.green : Color.orange).opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    
                    if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                        VStack(spacing: 14) {
                            Spacer()
                            Image(systemName: "person.badge.plus")
                                .font(.system(size: 42))
                                .foregroundStyle(Color(hex: "FF6542"))
                            Text("Find Friends")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "1F2937"))
                            Text("Search by username, name, or phone number to send a friend request.")
                                .font(.system(size: 14))
                                .foregroundStyle(Color(hex: "6B7280"))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 32)
                            Spacer()
                        }
                    } else if filteredUsers.isEmpty {
                        VStack(spacing: 12) {
                            Spacer()
                            Image(systemName: "person.slash")
                                .font(.system(size: 36))
                                .foregroundStyle(Color(hex: "9CA3AF"))
                            Text("No users found")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Color(hex: "6B7280"))
                            Text("Try a different username or name")
                                .font(.system(size: 13))
                                .foregroundStyle(Color(hex: "9CA3AF"))
                            Spacer()
                        }
                    } else {
                        ScrollView {
                            VStack(spacing: 0) {
                                ForEach(Array(filteredUsers.enumerated()), id: \.element.id) { index, user in
                                    userRow(user: user)
                                    
                                    if index < filteredUsers.count - 1 {
                                        Divider()
                                            .padding(.leading, 72)
                                    }
                                }
                            }
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                            )
                            .padding(.horizontal, 16)
                            .padding(.bottom, 20)
                        }
                    }
                }
            }
            .navigationTitle("Add Friend")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(hex: "FF6542"))
                }
            }
        }
        .presentationDetents([.fraction(0.85), .large])
        .presentationDragIndicator(.visible)
        .task {
            await net.fetchRegisteredUsers()
        }
    }
    
    @ViewBuilder
    private func userRow(user: UserDTO) -> some View {
        HStack(spacing: 14) {
            // Avatar
            if let uiImg = user.uiImage {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 46, height: 46)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color(hex: user.avatar_color))
                    .frame(width: 46, height: 46)
                    .overlay(
                        Text(String(user.full_name.prefix(1)).uppercased())
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    )
            }
            
            // Name & Username
            VStack(alignment: .leading, spacing: 2) {
                Text(user.full_name)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(hex: "1F2937"))
                Text("@\(user.username)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color(hex: "6B7280"))
            }
            
            Spacer()

            // Send Request Button
            let isSendingThis = sendingUserId == user.id
            let alreadySent = net.sentFriendRequestTargetIds.contains(user.id)

            if alreadySent {
                HStack(spacing: 4) {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 11))
                    Text("Sent")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(Color(hex: "FF6542"))
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Color(hex: "FF6542").opacity(0.12))
                .clipShape(Capsule())
            } else {
                Button {
                    sendRequest(to: user)
                } label: {
                    if isSendingThis {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(width: 18, height: 18)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color(hex: "FF6542").opacity(0.6))
                            .clipShape(Capsule())
                    } else {
                        Text("Add")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .background(Color(hex: "FF6542"))
                            .clipShape(Capsule())
                    }
                }
                .buttonStyle(.plain)
                .disabled(sendingUserId != nil)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
    
    private func sendRequest(to user: UserDTO) {
        sendingUserId = user.id
        showResult = false

        Task {
            let (success, status) = await net.sendFriendRequest(targetUserId: user.id, targetUsernameOrId: user.username)
            await MainActor.run {
                sendingUserId = nil
                if !success {
                    // `status` is a genuine transport/server error here, not a status code.
                    resultIsSuccess = false
                    resultMessage = "Could not send request. Try again."
                } else {
                    resultIsSuccess = true
                    switch status {
                    case "already_friends":
                        resultMessage = "You're already friends with \(user.full_name)"
                    case "auto_accepted":
                        resultMessage = "You and \(user.full_name) are now friends! 🎉"
                    case "already_requested":
                        resultMessage = "Request already sent to \(user.full_name)"
                    default:
                        resultMessage = "Friend request sent to \(user.full_name)!"
                    }
                }
                withAnimation(.spring(response: 0.3)) {
                    showResult = true
                }
            }
        }
    }
}
