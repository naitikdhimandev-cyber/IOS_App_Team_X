import SwiftUI
import MapKit

// MARK: - Alerts Main View (Image 2)
struct AlertsView: View {
    @Environment(\.dismiss) private var dismiss
    private let net = NetworkManager.shared
    
    @State private var selectedInviteOuting: OutingDTO? = nil
    @State private var navigatedOutingId: String? = nil
    
    var currentUserName: String {
        AuthManager.shared.currentUser?.fullName ?? "You"
    }
    
    var currentUserId: String? {
        AuthManager.shared.currentUser?.id
    }
    
    // MARK: - Computed Outing & Crew Invites (New / Pending)
    var pendingInvites: [OutingDTO] {
        net.outings.filter { $0.isPendingInvite(forUser: currentUserId, userName: currentUserName) }
    }
    
    var pendingCrewInvites: [CrewDTO] {
        net.crews.filter { $0.isPendingInvite(forUser: currentUserId) }
    }
    
    var totalPendingCount: Int {
        pendingInvites.count + pendingCrewInvites.count
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "F3F4F6")
                    .ignoresSafeArea()
                
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        // Header: Circular Back Button + Title & Subtitle
                        headerSection
                        
                        // Section 1: New Invites (Outings & Crews)
                        if totalPendingCount > 0 {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("New (\(totalPendingCount))")
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color(hex: "1F2937"))
                                
                                ForEach(pendingInvites) { outing in
                                    inviteAlertCard(outing: outing)
                                }
                                
                                ForEach(pendingCrewInvites) { crew in
                                    crewInviteAlertCard(crew: crew)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            // Clean Empty State
                            VStack(spacing: 12) {
                                Image(systemName: "bell.slash")
                                    .font(.system(size: 38))
                                    .foregroundStyle(Color(hex: "94A3B8"))
                                
                                Text("No Alerts Yet")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color(hex: "1F2937"))
                                
                                Text("When friends invite you to outings or join your plans, updates will appear right here.")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Color(hex: "64748B"))
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 24)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .shadow(color: Color.black.opacity(0.04), radius: 8, y: 3)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
                }
                .frame(maxWidth: .infinity)
            }
            .navigationBarBackButtonHidden(true)
            .sheet(item: $selectedInviteOuting) { outing in
                OutingInviteDetailSheet(outing: outing) { joinedOuting in
                    selectedInviteOuting = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        navigatedOutingId = joinedOuting.id
                    }
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { navigatedOutingId != nil },
                set: { if !$0 { navigatedOutingId = nil } }
            )) {
                if let oId = navigatedOutingId {
                    OutingDetailView(outingId: oId)
                }
            }
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Circular Back Chevron Button
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color(hex: "1F2937"))
                    .frame(width: 42, height: 42)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.04), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Alerts")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "111827"))
                
                Text("Your plans, people & updates")
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: "64748B"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }
    
    // MARK: - Pending Invite Card (Image 2)
    @ViewBuilder
    private func inviteAlertCard(outing: OutingDTO) -> some View {
        let hostName = outing.creator_name ?? "Friend"
        let hostAvatar = net.registeredUsers.first(where: { $0.full_name.lowercased() == hostName.lowercased() })?.uiImage
        
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                // Host Avatar
                if let avatar = hostAvatar {
                    Image(uiImage: avatar)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 46, height: 46)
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
                        .frame(width: 46, height: 46)
                        .overlay(
                            Text(String(hostName.prefix(1)).uppercased())
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        )
                }
                
                // Description Text + Timestamp + Action Button perfectly aligned
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .top) {
                            (Text(hostName).bold() + Text(" invited you to join ") + Text("\(outing.title).").bold())
                                .font(.system(size: 15))
                                .foregroundStyle(Color(hex: "111827"))
                                .lineLimit(2)
                            
                            Spacer()
                            
                            Text("1 min ago")
                                .font(.system(size: 12))
                                .foregroundStyle(Color(hex: "64748B"))
                        }
                        
                        // Date & Time
                        Text(formattedInviteDateTime(outing: outing))
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: "64748B"))
                    }
                    
                    // "View invite" Action Button (aligned with alert text)
                    Button {
                        selectedInviteOuting = outing
                    } label: {
                        Text("View invite")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 9)
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: "FF6542"), Color(hex: "FF5029")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .shadow(color: Color(hex: "FF5029").opacity(0.3), radius: 6, y: 3)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 8, y: 3)
    }
    
    // MARK: - Crew Invite Alert Card
    @ViewBuilder
    private func crewInviteAlertCard(crew: CrewDTO) -> some View {
        let creatorUser = net.registeredUsers.first(where: { $0.id == crew.creator_id })
        let creatorName = creatorUser?.full_name ?? "A friend"
        let creatorAvatar = creatorUser?.uiImage
        
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                // Crew Logo or Creator Avatar
                if let uiImg = crew.uiImage {
                    Image(uiImage: uiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.1), radius: 4, y: 2)
                } else if let avatar = creatorAvatar {
                    Image(uiImage: avatar)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.1), radius: 4, y: 2)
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
                        .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
                }
                
                // Description Text + Timestamp + Actions aligned with text
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .top) {
                            (Text(creatorName).bold() + Text(" invited you to join the crew ") + Text(crew.name).bold())
                                .font(.system(size: 15))
                                .foregroundStyle(Color(hex: "111827"))
                                .lineLimit(2)
                            
                            Spacer()
                            
                            Text("Crew")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(OutingTheme.brandOrange)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(OutingTheme.brandOrange.opacity(0.12))
                                .clipShape(Capsule())
                        }
                        
                        Text(crew.motto.isEmpty ? "Official Crew" : crew.motto)
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: "64748B"))
                    }
                    
                    // Action Buttons aligned with alert text
                    HStack(spacing: 10) {
                        Button {
                            let haptic = UINotificationFeedbackGenerator()
                            haptic.notificationOccurred(.success)
                            Task {
                                _ = await net.respondCrewInvite(crewId: crew.id, accept: true)
                            }
                        } label: {
                            Text("Join Crew")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(
                                    LinearGradient(
                                        colors: [Color(hex: "FF6542"), Color(hex: "FF5029")],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .shadow(color: Color(hex: "FF5029").opacity(0.3), radius: 6, y: 3)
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
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "64748B"))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(Color(hex: "F1F5F9"))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 8, y: 3)
    }
    
    // MARK: - Generic Activity Row
    private func activityRow(
        avatarName: String,
        attributedText: Text,
        timeText: String,
        avatarColor: String
    ) -> some View {
        let avatarImg = net.registeredUsers.first(where: { $0.full_name.lowercased().contains(avatarName.lowercased()) })?.uiImage
        
        return HStack(alignment: .center, spacing: 12) {
            if let img = avatarImg {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color(hex: avatarColor))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Text(String(avatarName.prefix(1)).uppercased())
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    )
            }
            
            VStack(alignment: .leading, spacing: 3) {
                attributedText
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: "111827"))
                    .lineLimit(2)
                
                Text(timeText)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: "64748B"))
            }
            
            Spacer()
        }
        .padding(16)
    }
    
    private func formattedInviteDateTime(outing: OutingDTO) -> String {
        let df = DateFormatter()
        df.dateFormat = "EEE, d MMM · h:mm a"
        return df.string(from: outing.parsedDate)
    }
}

// MARK: - Outing Invite Details Sheet (Image 3)
struct OutingInviteDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let outing: OutingDTO
    var onJoined: ((OutingDTO) -> Void)? = nil
    
    @State private var isJoining = false
    @State private var hasJoined = false
    
    var currentUserName: String {
        AuthManager.shared.currentUser?.fullName ?? "You"
    }
    
    var isAlreadyGoing: Bool {
        hasJoined || outing.rsvps.contains { r in
            r.user_name.lowercased() == currentUserName.lowercased() &&
            r.status.lowercased() == "going"
        }
    }
    
    // Attending RSVPs
    var goingMembers: [RSVPDTO] {
        outing.rsvps.filter { $0.status.lowercased() == "going" }
    }
    
    // Fallback names if RSVPs are empty
    var attendeeDisplayNames: String {
        if !goingMembers.isEmpty {
            let names = goingMembers.map { $0.user_name }
            if names.count == 1 { return names[0] }
            if names.count == 2 { return "\(names[0]) & \(names[1])" }
            return "\(names[0]), \(names[1]), & \(names.count - 2) others"
        }
        let host = outing.creator_name ?? "Host"
        return "\(host) is going"
    }
    
    var attendeeCount: Int {
        goingMembers.isEmpty ? 1 : goingMembers.count
    }
    
    var venueDisplayCoordinates: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: 30.2982, longitude: 78.0772)
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "F3F4F6")
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            // Top Close Button (Image 3)
                            HStack {
                                Button {
                                    dismiss()
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(Color(hex: "1F2937"))
                                        .frame(width: 36, height: 36)
                                        .background(Color.black.opacity(0.07))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                
                                Spacer()
                            }
                            .padding(.top, 14)
                            
                            // Title
                            Text("Outing details")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "111827"))
                            
                            // 1. Hero Card (Coral Gradient)
                            heroCard
                            
                            // 2. Who's Going Card
                            whosGoingCard
                            
                            // 3. The Plan Card
                            thePlanCard
                            
                            // 4. Map & Directions Card
                            mapLocationCard
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                    
                    // 5. Big Bottom Action Button
                    bottomActionButton
                }
            }
        }
    }
    
    // MARK: - 1. Hero Card (Coral Gradient)
    private var heroCard: some View {
        let hostName = outing.creator_name ?? "Host"
        let hostAvatar = NetworkManager.shared.registeredUsers.first(where: { $0.full_name.lowercased() == hostName.lowercased() })?.uiImage
        
        return VStack(alignment: .leading, spacing: 12) {
            Text(outing.title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            
            // Date & Time Row
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                
                Text(formattedEventDateTime(outing: outing))
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.95))
            }
            
            // Host Row
            HStack(spacing: 8) {
                if let avatar = hostAvatar {
                    Image(uiImage: avatar)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 24, height: 24)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.25))
                        .frame(width: 24, height: 24)
                        .overlay(
                            Text(String(hostName.prefix(1)).uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                        )
                }
                
                Text("Hosted by \(hostName) · \(timeAgo(date: outing.parsedDate))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color(red: 255/255, green: 104/255, blue: 68/255), Color(red: 255/255, green: 76/255, blue: 45/255)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color(hex: "FF5029").opacity(0.28), radius: 10, y: 5)
    }
    
    // MARK: - 2. Who's Going Card
    private var whosGoingCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Who's Going · \(attendeeCount) going")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "111827"))
                
                Text(attendeeDisplayNames)
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: "64748B"))
                    .lineLimit(1)
            }
            
            Spacer()
            
            // Overlapping Avatars + Chevron
            let avatarPalette = ["FF6542", "3B82F6", "10B981", "F59E0B"]
            HStack(spacing: -8) {
                if !goingMembers.isEmpty {
                    ForEach(Array(goingMembers.prefix(3).enumerated()), id: \.element.id) { idx, member in
                        avatarBubble(name: member.user_name, color: avatarPalette[idx % avatarPalette.count])
                    }
                } else {
                    let host = outing.creator_name ?? "Host"
                    avatarBubble(name: host, color: "FF6542")
                }
            }
            
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color(hex: "94A3B8"))
                .padding(.leading, 6)
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.03), radius: 6, y: 2)
    }
    
    private func avatarBubble(name: String, color: String) -> some View {
        Circle()
            .fill(Color(hex: color))
            .frame(width: 30, height: 30)
            .overlay(
                Circle().stroke(Color.white, lineWidth: 2)
            )
            .overlay(
                Text(String(name.prefix(1)).uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            )
    }
    
    // MARK: - 3. The Plan Card
    private var thePlanCard: some View {
        let planNotes = outing.notes.isEmpty
            ? "Bring Uno, card games, and a speaker—grab some snacks & cold drinks on the way! 😎🤘"
            : outing.notes
        
        let tags: [String] = [
            outing.venue_category.isEmpty ? "Outdoors" : outing.venue_category,
            "Bring snacks"
        ]
        
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("The Plan")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "111827"))
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(hex: "FF6542"))
            }
            
            Text(planNotes)
                .font(.system(size: 14))
                .foregroundStyle(Color(hex: "334155"))
                .lineSpacing(3)
            
            // Tags / Badges
            HStack(spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color(hex: "475569"))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(hex: "F1F5F9"))
                        .clipShape(Capsule())
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.03), radius: 6, y: 2)
    }
    
    // MARK: - 4. Map & Location Card
    private var mapLocationCard: some View {
        let venueName = outing.venue_name.isEmpty ? "Raipur Park" : outing.venue_name
        let venueAddress = outing.venue_address.isEmpty ? "Meeting spot" : outing.venue_address
        
        return ZStack(alignment: .bottom) {
            // Interactive Map View
            Map(initialPosition: .region(
                MKCoordinateRegion(
                    center: venueDisplayCoordinates,
                    span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                )
            )) {
                Annotation(venueName, coordinate: venueDisplayCoordinates) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: "FF6542").opacity(0.2))
                            .frame(width: 44, height: 44)
                        Circle()
                            .fill(Color(hex: "FF6542"))
                            .frame(width: 24, height: 24)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 10, height: 10)
                    }
                }
            }
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .allowsHitTesting(false)
            
            // Floating Location Bar
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(venueName)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "111827"))
                    
                    Text(venueAddress)
                        .font(.system(size: 12))
                        .foregroundStyle(Color(hex: "64748B"))
                }
                
                Spacer()
                
                Button {
                    openDirections(venue: venueName)
                } label: {
                    HStack(spacing: 4) {
                        Text("Directions")
                            .font(.system(size: 13, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(Color(hex: "1E293B"))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: Color.black.opacity(0.08), radius: 6, y: 2)
            .padding(10)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.03), radius: 6, y: 2)
    }
    
    // MARK: - 5. Bottom Action Button
    private var bottomActionButton: some View {
        HStack(spacing: 12) {
            if !isAlreadyGoing {
                Button {
                    declineOutingAction()
                } label: {
                    Text("Decline")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: "64748B"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color(hex: "F1F5F9"))
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            
            Button {
                joinOutingAction()
            } label: {
                HStack(spacing: 8) {
                    if isJoining {
                        ProgressView()
                            .tint(.white)
                    } else {
                        HStack(spacing: 6) {
                            if isAlreadyGoing {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 15, weight: .bold))
                            }
                            Text(isAlreadyGoing ? "You're Going" : "Join Outing")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    LinearGradient(
                        colors: isAlreadyGoing
                            ? [Color(hex: "10B981"), Color(hex: "059669")]
                            : [Color(hex: "FF6542"), Color(hex: "FF5029")],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: Color(hex: "FF5029").opacity(isAlreadyGoing ? 0 : 0.3), radius: 8, y: 4)
            }
            .disabled(isJoining)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.white)
        .overlay(
            Rectangle()
                .fill(Color(hex: "E2E8F0"))
                .frame(height: 1),
            alignment: .top
        )
    }
    
    // MARK: - Actions
    private func declineOutingAction() {
        HapticFeedbackEngine.impact(.light)
        Task {
            await NetworkManager.shared.updateRSVP(outingId: outing.id, userName: currentUserName, status: "Declined")
            await MainActor.run {
                dismiss()
            }
        }
    }
    private func joinOutingAction() {
        if isAlreadyGoing {
            dismiss()
            onJoined?(outing)
            return
        }
        
        isJoining = true
        HapticFeedbackEngine.impact(.medium)
        
        Task {
            await NetworkManager.shared.updateRSVP(outingId: outing.id, userName: currentUserName, status: "Going")
            await MainActor.run {
                isJoining = false
                hasJoined = true
                HapticFeedbackEngine.success()
                
                // Short delay to show joined feedback then dismiss & navigate
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    dismiss()
                    onJoined?(outing)
                }
            }
        }
    }
    
    private func openDirections(venue: String) {
        let query = venue.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "http://maps.apple.com/?daddr=\(query)") {
            UIApplication.shared.open(url)
        }
    }
    
    private func formattedEventDateTime(outing: OutingDTO) -> String {
        let df = DateFormatter()
        df.dateFormat = "EEE, d MMM · h:mm a"
        return df.string(from: outing.parsedDate)
    }
    
    private func timeAgo(date: Date) -> String {
        let diff = Int(Date().timeIntervalSince(date))
        if diff < 3600 { return "Just now" }
        if diff < 86400 { return "\(diff / 3600)h ago" }
        return "\(diff / 86400)d ago"
    }
}
