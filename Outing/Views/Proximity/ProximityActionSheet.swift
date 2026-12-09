import SwiftUI
import CoreLocation

struct NearbyUserItem: Identifiable {
    let user: UserDTO
    let distanceMeters: Double?
    
    var id: String { user.id }
    
    var formattedDistance: String {
        guard let d = distanceMeters else { return "Nearby" }
        if d < 50 {
            return "⚡️ \(Int(d))m away • Right Next to You"
        } else if d < 1000 {
            return "📍 \(Int(d))m away"
        } else {
            return String(format: "📍 %.1f km away", d / 1000)
        }
    }
}

// MARK: - Realistic Expanding Water Ripple Waves
struct WaterRippleRingsView: View {
    let color: Color
    @State private var wave1 = false
    @State private var wave2 = false
    @State private var wave3 = false
    @State private var wave4 = false
    
    var body: some View {
        ZStack {
            // Ripple Wave 4 (Furthest reach)
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [color.opacity(0.35), color.opacity(0.0)],
                        startPoint: .center,
                        endPoint: .trailing
                    ),
                    lineWidth: 1.5
                )
                .frame(width: 100, height: 100)
                .scaleEffect(wave4 ? 2.9 : 0.8)
                .opacity(wave4 ? 0 : 0.6)
            
            // Ripple Wave 3
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [color.opacity(0.5), color.opacity(0.05)],
                        startPoint: .center,
                        endPoint: .trailing
                    ),
                    lineWidth: 2
                )
                .frame(width: 100, height: 100)
                .scaleEffect(wave3 ? 2.3 : 0.8)
                .opacity(wave3 ? 0 : 0.75)
            
            // Ripple Wave 2
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [color.opacity(0.65), color.opacity(0.1)],
                        startPoint: .center,
                        endPoint: .trailing
                    ),
                    lineWidth: 2.5
                )
                .frame(width: 100, height: 100)
                .scaleEffect(wave2 ? 1.7 : 0.8)
                .opacity(wave2 ? 0 : 0.85)
            
            // Ripple Wave 1 (Immediate crest)
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [color.opacity(0.85), color.opacity(0.2)],
                        startPoint: .center,
                        endPoint: .trailing
                    ),
                    lineWidth: 3
                )
                .frame(width: 100, height: 100)
                .scaleEffect(wave1 ? 1.25 : 0.8)
                .opacity(wave1 ? 0 : 0.95)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false)) {
                wave1 = true
            }
            withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false).delay(0.55)) {
                wave2 = true
            }
            withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false).delay(1.1)) {
                wave3 = true
            }
            withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false).delay(1.65)) {
                wave4 = true
            }
        }
    }
}

struct ProximityActionSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let net = NetworkManager.shared
    
    enum ProximityMode {
        case selectMode
        case selectOuting
        case scanningRadar(actionType: String, outingId: String?, outingTitle: String?)
        case sentSuccess(name: String)
    }
    
    @State private var mode: ProximityMode = .selectMode
    @State private var isPulsing = false
    @State private var isSending = false
    
    var currentUserId: String? {
        AuthManager.shared.currentUser?.id
    }
    
    // Proximity Filter: ONLY devices that are physically nearby (within 500m radius) will appear!
    var nearbyUsers: [NearbyUserItem] {
        let myLocation = LocationManager.shared.userLocation
        let allOtherUsers = net.registeredUsers.filter { $0.id != currentUserId }
        
        return allOtherUsers.compactMap { user in
            let friendLoc = net.friendLocations.first(where: { $0.user_id == user.id || $0.name.lowercased() == user.full_name.lowercased() })
            var distance: Double? = nil
            if let myLoc = myLocation, let targetLoc = friendLoc {
                let targetCLLoc = CLLocation(latitude: targetLoc.latitude, longitude: targetLoc.longitude)
                distance = myLoc.distance(from: targetCLLoc)
            }
            
            // Filter devices further than 500 meters
            if let dist = distance, dist > 500 {
                return nil
            }
            
            return NearbyUserItem(user: user, distanceMeters: distance)
        }
        .sorted { ($0.distanceMeters ?? 9999) < ($1.distanceMeters ?? 9999) }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "F8F7F4")
                    .ignoresSafeArea()
                
                VStack(spacing: 20) {
                    switch mode {
                    case .selectMode:
                        modeSelectionView
                    case .selectOuting:
                        outingSelectionView
                    case .scanningRadar(let actionType, let outingId, let outingTitle):
                        rippleRadarScanView(actionType: actionType, outingId: outingId, outingTitle: outingTitle)
                    case .sentSuccess(let name):
                        sentSuccessView(targetName: name)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(Color.black.opacity(0.3))
                    }
                }
            }
        }
        .presentationDetents([.fraction(0.85), .large])
        .presentationDragIndicator(.visible)
        .onDisappear {
            HapticFeedbackEngine.stopHeartbeatScanner()
        }
    }
    
    private var navigationTitle: String {
        switch mode {
        case .selectMode: return "Wave Nearby"
        case .selectOuting: return "Select Outing"
        case .scanningRadar(let actionType, _, _):
            return actionType == "friend_request" ? "Searching Nearby..." : "Invite Nearby..."
        case .sentSuccess: return "Connected!"
        }
    }
    
    // MARK: - Step 1: Mode Selection (2 Options on Shake)
    private var modeSelectionView: some View {
        VStack(spacing: 22) {
            // Animated Phone Wave Icon
            ZStack {
                Circle()
                    .stroke(Color(hex: "FF6B4A").opacity(0.2), lineWidth: 1.5)
                    .frame(width: 88, height: 88)
                    .scaleEffect(isPulsing ? 1.25 : 1.0)
                    .opacity(isPulsing ? 0 : 0.8)
                
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "FF6B4A"), Color(hex: "FF8E53")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 64)
                    .shadow(color: Color(hex: "FF6B4A").opacity(0.35), radius: 10, y: 5)
                
                Image(systemName: "iphone.radiowaves.left.and.right")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: false)) {
                    isPulsing = true
                }
            }
            .padding(.top, 10)
            
            VStack(spacing: 6) {
                Text("Wave Nearby")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "1F2937"))
                
                Text("Connect instantly with friends or invite people right next to you.")
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: "6B7280"))
                    .multilineTextAlignment(.center)
            }
            
            VStack(spacing: 14) {
                // Option 1: Add Nearby Friend
                Button {
                    HapticFeedbackEngine.success()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        mode = .scanningRadar(actionType: "friend_request", outingId: nil, outingTitle: nil)
                    }
                } label: {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(Color(hex: "FF6B4A").opacity(0.12))
                                .frame(width: 50, height: 50)
                            Image(systemName: "person.crop.circle.badge.plus")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(Color(hex: "FF6B4A"))
                        }
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Add Nearby Friend")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Color(hex: "1F2937"))
                            Text("Ripple scan and vibrate their phone to add")
                                .font(.system(size: 13))
                                .foregroundStyle(Color(hex: "6B7280"))
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.black.opacity(0.2))
                    }
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
                }
                .buttonStyle(.plain)
                
                // Option 2: Invite to Outing
                Button {
                    HapticFeedbackEngine.success()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        if net.outings.isEmpty {
                            mode = .scanningRadar(actionType: "outing_invite", outingId: nil, outingTitle: "Hangout")
                        } else if net.outings.count == 1 {
                            let outing = net.outings[0]
                            mode = .scanningRadar(actionType: "outing_invite", outingId: outing.id, outingTitle: outing.title)
                        } else {
                            mode = .selectOuting
                        }
                    }
                } label: {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(Color(hex: "3B82F6").opacity(0.12))
                                .frame(width: 50, height: 50)
                            Image(systemName: "calendar.badge.plus")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(Color(hex: "3B82F6"))
                        }
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Invite to Outing")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Color(hex: "1F2937"))
                            Text("Ripple scan and send instant outing RSVP")
                                .font(.system(size: 13))
                                .foregroundStyle(Color(hex: "6B7280"))
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.black.opacity(0.2))
                    }
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
                }
                .buttonStyle(.plain)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Step 2: Select Outing View
    private var outingSelectionView: some View {
        VStack(spacing: 16) {
            Text("Select which outing to invite nearby friends to:")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color(hex: "6B7280"))
                .frame(maxWidth: .infinity, alignment: .leading)
            
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(net.outings) { outing in
                        Button {
                            HapticFeedbackEngine.success()
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                mode = .scanningRadar(
                                    actionType: "outing_invite",
                                    outingId: outing.id,
                                    outingTitle: outing.title
                                )
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(outing.title)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(Color(hex: "1F2937"))
                                    Text("\(outing.venue_name) • \(outing.event_date)")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color(hex: "6B7280"))
                                }
                                Spacer()
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color(hex: "FF6B4A"))
                            }
                            .padding(14)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: Color.black.opacity(0.03), radius: 4, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
    
    // MARK: - Step 3: Realistic Water Ripple Waves with My Profile Photo in Center
    private func rippleRadarScanView(actionType: String, outingId: String?, outingTitle: String?) -> some View {
        VStack(spacing: 18) {
            // Ripple Waves Animation Stage
            ZStack {
                // Expanding Realistic Water Waves
                WaterRippleRingsView(color: Color(hex: "FF6B4A"))
                
                // Center User Profile Photo
                Group {
                    if let _ = UIImage(named: "avatar_you") {
                        Image("avatar_you")
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "FF6B4A"), Color(hex: "FF8E53")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                Text(String(AuthManager.shared.currentUser?.fullName.prefix(1) ?? "U").uppercased())
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundStyle(.white)
                            )
                    }
                }
                .frame(width: 74, height: 74)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white, lineWidth: 3.5))
                .shadow(color: Color(hex: "FF6B4A").opacity(0.4), radius: 14, y: 6)
            }
            .frame(height: 180)
            
            // Status Headline
            VStack(spacing: 4) {
                Text(actionType == "friend_request" ? "Rippling for Nearby Friends..." : "Rippling for \(outingTitle ?? "Outing")...")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color(hex: "1F2937"))
                
                Text("Searching within walking distance (500m)...")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: "6B7280"))
            }
            
            // Devices Found: Coming in the list vertically
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("DEVICES FOUND (\(nearbyUsers.count))")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(hex: "9CA3AF"))
                    Spacer()
                }
                
                if nearbyUsers.isEmpty {
                    VStack(spacing: 12) {
                        Spacer()
                        Image(systemName: "waveform.path.badge.plus")
                            .font(.system(size: 34))
                            .foregroundStyle(Color.black.opacity(0.15))
                        Text("No other devices online yet")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(hex: "374151"))
                        Text("When another phone with Outing is active nearby, it will slide in here automatically.")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: "9CA3AF"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                        Spacer()
                    }
                    .frame(height: 140)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(nearbyUsers) { item in
                                let user = item.user
                                let isFriend = net.friends.contains(where: { $0.id == user.id })
                                let selectedOuting = net.outings.first(where: { $0.id == outingId })
                                let isAlreadyInOuting = selectedOuting?.rsvps.contains(where: {
                                    $0.user_id == user.id || $0.user_name.lowercased() == user.full_name.lowercased()
                                }) ?? false
                                let isPendingRequest = net.pendingFriendRequests.contains(where: { $0.sender_id == user.id })
                                // We've already sent this person a friend request (server-confirmed), so
                                // offering "Add" again would just queue up a duplicate send.
                                let alreadySentRequest = net.sentFriendRequestTargetIds.contains(user.id)

                                let isAlreadyConnected: Bool = (actionType == "friend_request" && (isFriend || alreadySentRequest)) || (actionType == "outing_invite" && isAlreadyInOuting)
                                
                                Button {
                                    triggerProximity(targetUser: user, actionType: actionType, outingId: outingId, outingTitle: outingTitle)
                                } label: {
                                    HStack(spacing: 14) {
                                        Circle()
                                            .fill(Color(hex: user.avatar_color.isEmpty ? "FF6B4A" : user.avatar_color))
                                            .frame(width: 46, height: 46)
                                            .overlay(
                                                Text(String(user.full_name.prefix(1)).uppercased())
                                                    .font(.system(size: 18, weight: .bold))
                                                    .foregroundStyle(.white)
                                            )
                                        
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(user.full_name)
                                                .font(.system(size: 16, weight: .bold))
                                                .foregroundStyle(Color(hex: "1F2937"))
                                            Text("@\(user.username) • \(item.formattedDistance)")
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundStyle(Color(hex: "FF6B4A"))
                                        }
                                        
                                        Spacer()
                                        
                                        if actionType == "friend_request" {
                                            if isFriend {
                                                HStack(spacing: 4) {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .font(.system(size: 12))
                                                    Text("Friends")
                                                        .font(.system(size: 12, weight: .bold))
                                                }
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(Color.green.opacity(0.12))
                                                .foregroundStyle(.green)
                                                .clipShape(Capsule())
                                            } else if isPendingRequest {
                                                HStack(spacing: 4) {
                                                    Image(systemName: "clock.fill")
                                                        .font(.system(size: 11))
                                                    Text("Pending")
                                                        .font(.system(size: 12, weight: .bold))
                                                }
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(Color.orange.opacity(0.12))
                                                .foregroundStyle(.orange)
                                                .clipShape(Capsule())
                                            } else if alreadySentRequest {
                                                HStack(spacing: 4) {
                                                    Image(systemName: "paperplane.fill")
                                                        .font(.system(size: 11))
                                                    Text("Sent")
                                                        .font(.system(size: 12, weight: .bold))
                                                }
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(Color.orange.opacity(0.12))
                                                .foregroundStyle(.orange)
                                                .clipShape(Capsule())
                                            } else {
                                                HStack(spacing: 5) {
                                                    Image(systemName: "person.badge.plus")
                                                        .font(.system(size: 13))
                                                    Text("Add")
                                                        .font(.system(size: 13, weight: .bold))
                                                }
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 8)
                                                .background(
                                                    LinearGradient(
                                                        colors: [Color(hex: "FF6B4A"), Color(hex: "FF8E53")],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    )
                                                )
                                                .foregroundStyle(.white)
                                                .clipShape(Capsule())
                                                .shadow(color: Color(hex: "FF6B4A").opacity(0.3), radius: 6, y: 3)
                                            }
                                        } else {
                                            if isAlreadyInOuting {
                                                HStack(spacing: 4) {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .font(.system(size: 12))
                                                    Text("In Outing")
                                                        .font(.system(size: 12, weight: .bold))
                                                }
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(Color.blue.opacity(0.12))
                                                .foregroundStyle(.blue)
                                                .clipShape(Capsule())
                                            } else {
                                                HStack(spacing: 5) {
                                                    Image(systemName: "paperplane.fill")
                                                        .font(.system(size: 12))
                                                    Text("Invite")
                                                        .font(.system(size: 13, weight: .bold))
                                                }
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 8)
                                                .background(
                                                    LinearGradient(
                                                        colors: [Color(hex: "3B82F6"), Color(hex: "60A5FA")],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    )
                                                )
                                                .foregroundStyle(.white)
                                                .clipShape(Capsule())
                                                .shadow(color: Color(hex: "3B82F6").opacity(0.3), radius: 6, y: 3)
                                            }
                                        }
                                    }
                                    .padding(14)
                                    .background(Color.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .shadow(color: Color.black.opacity(0.04), radius: 5, y: 2)
                                }
                                .buttonStyle(.plain)
                                .disabled(isSending || isAlreadyConnected)
                                .transition(.asymmetric(
                                    insertion: .move(edge: .bottom).combined(with: .opacity),
                                    removal: .opacity
                                ))
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            HapticFeedbackEngine.startHeartbeatScanner()
        }
        .onDisappear {
            HapticFeedbackEngine.stopHeartbeatScanner()
        }
    }
    
    // MARK: - Step 4: Success Feedback
    private func sentSuccessView(targetName: String) -> some View {
        VStack(spacing: 20) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(Color(hex: "10B981").opacity(0.15))
                    .frame(width: 80, height: 80)
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Color(hex: "10B981"))
            }
            
            VStack(spacing: 8) {
                Text("Wave Sent!")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Color(hex: "1F2937"))
                
                Text("\(targetName)'s phone is vibrating right now with your proximity invitation.")
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: "6B7280"))
                    .multilineTextAlignment(.center)
            }
            
            Spacer()
            
            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.system(size: 16, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color(hex: "1F2937"))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }
    
    private func triggerProximity(targetUser: UserDTO, actionType: String, outingId: String?, outingTitle: String?) {
        HapticFeedbackEngine.stopHeartbeatScanner()
        isSending = true
        HapticFeedbackEngine.impact(.medium)
        
        Task {
            let success = await net.sendProximity(
                targetUserId: targetUser.id,
                targetUserName: targetUser.full_name,
                actionType: actionType,
                outingId: outingId,
                outingTitle: outingTitle
            )
            await MainActor.run {
                isSending = false
                if success {
                    HapticFeedbackEngine.success()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        mode = .sentSuccess(name: targetUser.full_name)
                    }
                }
            }
        }
    }
}
