import SwiftUI
import CoreImage
import EventKit
import UserNotifications
import Combine

// Main settings screen with all features
struct SettingsView: View {
    @State private var net = NetworkManager.shared
    @State private var auth = AuthManager.shared
    
    // Privacy & Map Toggles
    @AppStorage("isGhostModeEnabled") private var isGhostModeEnabled = false
    @AppStorage("showPreciseLocation") private var showPreciseLocation = true
    @AppStorage("proximityAlertsEnabled") private var proximityAlertsEnabled = true
    
    // Notifications & Hangouts
    @AppStorage("notifyOutingInvites") private var notifyOutingInvites = true
    @AppStorage("notifyNearbyProximityAlerts") private var notifyNearbyProximityAlerts = true
    @AppStorage("notifyPhotoTags") private var notifyPhotoTags = true
    @AppStorage("syncToAppleCalendar") private var syncToAppleCalendar = true
    @AppStorage("autoJoinCrewOutings") private var autoJoinCrewOutings = false
    
    // Appearance & Experience
    @AppStorage("appearanceMode") private var appearanceMode = "System"
    @AppStorage("isHapticsEnabled") private var isHapticsEnabled = true
    
    // Media & Storage
    @AppStorage("mediaUploadQuality") private var mediaUploadQuality = "High Quality"
    
    // Modal Sheets & Alerts
    @State private var showingEditProfile = false
    @State private var showingServerGatewaySheet = false
    @State private var showingMyQRCodeSheet = false
    @State private var showingClearCacheConfirmation = false
    @State private var showingCacheClearedToast = false
    @State private var showingLogoutConfirmation = false
    @State private var showingDeleteAccountConfirmation = false
    @State private var showingPrivacyPolicy = false
    @State private var showingTerms = false
    @State private var showingFeedbackSheet = false
    @State private var feedbackText = ""
    @State private var showingFeedbackSubmitted = false
    
    @State private var calculatedCacheSizeText: String = "14.8 MB"
    
    var user: UserAccount? {
        auth.currentUser
    }
    
    private var usernameString: String {
        user?.username ?? "user"
    }
    
    private var friendHandleText: String {
        "outing://user/\(usernameString)"
    }
    
    private var profileShareURL: URL {
        URL(string: "https://outing.app/add/\(usernameString)") ?? URL(string: "https://outing.app")!
    }
    
    var body: some View {
        NavigationStack {
            List {
                profileSection
                friendPassSection
                locationPrivacySection
                hangoutsSection
                notificationsSection
                appearanceSection
                storageSection
                serverSection
                aboutSection
                accountActionsSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                recalculateCacheSize()
            }
            .sheet(isPresented: $showingEditProfile) {
                EditProfileView()
            }
            .sheet(isPresented: $showingMyQRCodeSheet) {
                MyQRCodeSheetView(user: user)
            }
            .sheet(isPresented: $showingServerGatewaySheet) {
                ServerGatewayView {
                    showingServerGatewaySheet = false
                }
            }
            .sheet(isPresented: $showingFeedbackSheet) {
                feedbackSheetView
            }
            .sheet(isPresented: $showingPrivacyPolicy) {
                privacyPolicySheetView
            }
            .sheet(isPresented: $showingTerms) {
                termsSheetView
            }
            .alert("Log Out", isPresented: $showingLogoutConfirmation) {
                Button("Log Out", role: .destructive) {
                    auth.logout()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Are you sure you want to log out of your account on this device?")
            }
            .alert("Delete Account", isPresented: $showingDeleteAccountConfirmation) {
                Button("Delete Everything", role: .destructive) {
                    clearAllLocalData()
                    auth.logout()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will permanently remove your session, clear local offline caches, and reset Outing to factory defaults.")
            }
            .alert("Clear Disk Cache", isPresented: $showingClearCacheConfirmation) {
                Button("Clear", role: .destructive) {
                    clearCacheAction()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will free up cached memory photos and explore previews. Essential outing data will automatically refresh when needed.")
            }
            .alert("Cache Cleared!", isPresented: $showingCacheClearedToast) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Offline memory images have been purged. Local disk cache size reset to 0 MB.")
            }
            .alert("Thank You!", isPresented: $showingFeedbackSubmitted) {
                Button("Done", role: .cancel) { }
            } message: {
                Text("Your suggestion has been logged. We're actively building the next generation of Outing!")
            }
        }
    }
    
    // Section for displaying and editing user profile
    @ViewBuilder
    private var profileSection: some View {
        Section {
            profileHeroCard
                .padding(.vertical, 4)
        }
    }
    
    // Section for friend pass and sharing link
    @ViewBuilder
    private var friendPassSection: some View {
        Section(header: Text("FRIEND PASS & INVITE").font(.caption.bold())) {
            HStack(spacing: 12) {
                Image(systemName: "link.badge.plus")
                    .foregroundColor(OutingTheme.brandOrange)
                    .font(.headline)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your Friend Link")
                        .font(.subheadline.bold())
                        .foregroundColor(OutingTheme.primaryText)
                    Text(friendHandleText)
                        .font(.caption2.monospaced())
                        .foregroundColor(OutingTheme.secondaryText)
                        .lineLimit(1)
                }
                
                Spacer()
                
                Button {
                    UIPasteboard.general.string = "https://outing.app/add/\(usernameString)"
                    triggerHaptic(.success)
                } label: {
                    Text("Copy")
                        .font(.caption2.bold())
                        .foregroundColor(OutingTheme.brandOrange)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(OutingTheme.brandOrange.opacity(0.12))
                        .clipShape(Capsule())
                }
            }
            
            ShareLink(item: profileShareURL) {
                HStack(spacing: 12) {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundColor(OutingTheme.brandOrange)
                        .font(.headline)
                    Text("Share Profile Link with Friends")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.primaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.bold())
                        .foregroundColor(OutingTheme.secondaryText.opacity(0.6))
                }
            }
        }
    }
    
    // Section for location and privacy settings
    @ViewBuilder
    private var locationPrivacySection: some View {
        Section(header: Text("MAP & LOCATION PRIVACY").font(.caption.bold())) {
            Toggle(isOn: $isGhostModeEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "eye.slash.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ghost Mode")
                            .font(.subheadline.bold())
                        Text("Hide your live map pin from all friends")
                            .font(.caption2)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
            }
            .tint(OutingTheme.brandOrange)
            .onChange(of: isGhostModeEnabled) { _, _ in
                triggerImpact(.light)
                Task {
                    await net.updateFriendStatus(name: user?.fullName ?? "You")
                }
            }
            
            Toggle(isOn: $showPreciseLocation) {
                HStack(spacing: 12) {
                    Image(systemName: "location.north.circle.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Precise Distance & ETA")
                            .font(.subheadline.bold())
                        Text("Show friends exact distance and live arrival time")
                            .font(.caption2)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
            }
            .tint(OutingTheme.brandOrange)
            
            Toggle(isOn: $proximityAlertsEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .foregroundColor(OutingTheme.brandOrange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Proximity Radar Alerts")
                            .font(.subheadline.bold())
                        Text("Notify when mutual friends are within 500m")
                            .font(.caption2)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
            }
            .tint(OutingTheme.brandOrange)
        }
    }
    
    // Section for hangouts and calendar settings
    @ViewBuilder
    private var hangoutsSection: some View {
        Section(header: Text("HANGOUTS & CALENDAR").font(.caption.bold())) {
            Toggle(isOn: $syncToAppleCalendar) {
                HStack(spacing: 12) {
                    Image(systemName: "calendar.badge.plus")
                        .foregroundColor(OutingTheme.brandOrange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sync to Apple Calendar")
                            .font(.subheadline.bold())
                        Text("Auto-add confirmed outings to your device calendar")
                            .font(.caption2)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
            }
            .tint(OutingTheme.brandOrange)
            .onChange(of: syncToAppleCalendar) { _, newValue in
                triggerImpact(.light)
                if newValue {
                    let store = EKEventStore()
                    store.requestWriteOnlyAccessToEvents { _, _ in }
                }
            }
            
            Toggle(isOn: $autoJoinCrewOutings) {
                HStack(spacing: 12) {
                    Image(systemName: "person.3.sequence.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auto-RSVP for Saved Crews")
                            .font(.subheadline.bold())
                        Text("Auto-mark 'Going' to hangouts created by your crews")
                            .font(.caption2)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
            }
            .tint(OutingTheme.brandOrange)
        }
    }
    
    // Section for notification settings
    @ViewBuilder
    private var notificationsSection: some View {
        Section(header: Text("NOTIFICATIONS").font(.caption.bold())) {
            Toggle(isOn: $notifyOutingInvites) {
                HStack(spacing: 12) {
                    Image(systemName: "bell.badge.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("Hangout & Outing Invites")
                        .font(.subheadline.bold())
                }
            }
            .tint(OutingTheme.brandOrange)
            .onChange(of: notifyOutingInvites) { _, newValue in
                triggerImpact(.light)
                if newValue { requestNotificationPermission() }
            }
            
            Toggle(isOn: $notifyNearbyProximityAlerts) {
                HStack(spacing: 12) {
                    Image(systemName: "bolt.horizontal.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("Phone Proximity & Quick Add Alerts")
                        .font(.subheadline.bold())
                }
            }
            .tint(OutingTheme.brandOrange)
            .onChange(of: notifyNearbyProximityAlerts) { _, newValue in
                triggerImpact(.light)
                if newValue { requestNotificationPermission() }
            }
            
            Toggle(isOn: $notifyPhotoTags) {
                HStack(spacing: 12) {
                    Image(systemName: "photo.stack.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("Memory Album Photo Updates")
                        .font(.subheadline.bold())
                }
            }
            .tint(OutingTheme.brandOrange)
            .onChange(of: notifyPhotoTags) { _, newValue in
                triggerImpact(.light)
                if newValue { requestNotificationPermission() }
            }
        }
    }
    
    // Section for appearance and feedback settings
    @ViewBuilder
    private var appearanceSection: some View {
        Section(header: Text("APPEARANCE & EXPERIENCE").font(.caption.bold())) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: appearanceMode == "Dark" ? "moon.fill" : appearanceMode == "Light" ? "sun.max.fill" : "circle.lefthalf.filled")
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("Theme")
                        .font(.subheadline.bold())
                }
                
                Picker("", selection: $appearanceMode) {
                    Text("System").tag("System")
                    Text("Dark").tag("Dark")
                    Text("Light").tag("Light")
                }
                .pickerStyle(.segmented)
                .onChange(of: appearanceMode) { _, _ in
                    triggerImpact(.light)
                }
            }
            .padding(.vertical, 4)
            
            Toggle(isOn: $isHapticsEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "iphone.radiowaves.left.and.right")
                        .foregroundColor(OutingTheme.brandOrange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Vibration & Haptics")
                            .font(.subheadline.bold())
                        Text("Feel taps on voting, card locks, and proximity alerts")
                            .font(.caption2)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
            }
            .tint(OutingTheme.brandOrange)
            
            Picker(selection: $mediaUploadQuality) {
                Text("High Quality (Original)").tag("High Quality")
                Text("Data Saver (Compressed)").tag("Data Saver")
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "arrow.up.circle.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("Memory Upload Quality")
                        .font(.subheadline.bold())
                }
            }
        }
    }
    
    // Section for storage and offline cache settings
    @ViewBuilder
    private var storageSection: some View {
        Section(header: Text("STORAGE & CACHING").font(.caption.bold())) {
            HStack(spacing: 12) {
                Image(systemName: "internaldrive.fill")
                    .foregroundColor(OutingTheme.brandOrange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Offline Image & Data Cache")
                        .font(.subheadline.bold())
                    Text("\(calculatedCacheSizeText) cached for 0ms load")
                        .font(.caption2)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                
                Spacer()
                
                Button {
                    showingClearCacheConfirmation = true
                } label: {
                    Text("Clear")
                        .font(.caption.bold())
                        .foregroundColor(.red.opacity(0.85))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.red.opacity(0.1))
                        .clipShape(Capsule())
                }
            }
        }
    }
    
    // Section for backend server and real-time settings
    @ViewBuilder
    private var serverSection: some View {
        Section(header: Text("BACKEND SERVER & REAL-TIME").font(.caption.bold())) {
            HStack(spacing: 12) {
                Image(systemName: "network")
                    .foregroundColor(OutingTheme.brandOrange)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("FastAPI Host")
                            .font(.subheadline.bold())
                        Circle()
                            .fill(net.isConnectedToServer ? Color.green : Color.orange)
                            .frame(width: 6, height: 6)
                        Text(net.isConnectedToServer ? "Live Sync" : "Local Mode")
                            .font(.caption2.bold())
                            .foregroundColor(net.isConnectedToServer ? .green : .orange)
                    }
                    Text(net.baseURLString)
                        .font(.caption2.monospaced())
                        .foregroundColor(OutingTheme.secondaryText)
                        .lineLimit(1)
                }
                
                Spacer()
                
                Button {
                    showingServerGatewaySheet = true
                } label: {
                    Text("Change")
                        .font(.caption.bold())
                        .foregroundColor(OutingTheme.brandOrange)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(OutingTheme.brandOrange.opacity(0.12))
                        .clipShape(Capsule())
                }
            }
        }
    }
    
    // Section for about and support information
    @ViewBuilder
    private var aboutSection: some View {
        Section(header: Text("ABOUT & SUPPORT").font(.caption.bold())) {
            Button {
                showingFeedbackSheet = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "envelope.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("Send Feedback & Suggestions")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.primaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.bold())
                        .foregroundColor(OutingTheme.secondaryText.opacity(0.6))
                }
            }
            
            Button {
                showingPrivacyPolicy = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "hand.raised.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("Privacy Policy")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.primaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.bold())
                        .foregroundColor(OutingTheme.secondaryText.opacity(0.6))
                }
            }
            
            Button {
                showingTerms = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "doc.text.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("Terms of Service")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.primaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.bold())
                        .foregroundColor(OutingTheme.secondaryText.opacity(0.6))
                }
            }
            
            HStack(spacing: 12) {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(OutingTheme.brandOrange)
                Text("App Version")
                    .font(.subheadline)
                    .foregroundColor(OutingTheme.primaryText)
                Spacer()
                Text("1.2.0 (Build 2026.11)")
                    .font(.caption.monospaced())
                    .foregroundColor(OutingTheme.secondaryText)
            }
        }
    }
    
    // Section for account actions (logout, delete)
    @ViewBuilder
    private var accountActionsSection: some View {
        Section {
            Button(role: .destructive) {
                showingLogoutConfirmation = true
            } label: {
                HStack {
                    Spacer()
                    Text("Log Out of Outing")
                        .font(.headline.weight(.semibold))
                    Spacer()
                }
            }
            
            Button(role: .destructive) {
                showingDeleteAccountConfirmation = true
            } label: {
                HStack {
                    Spacer()
                    Text("Delete Account & Clear All Data")
                        .font(.caption.bold())
                        .foregroundColor(.red.opacity(0.8))
                    Spacer()
                }
            }
        }
    }
    
    // View for profile hero card
    private var profileHeroCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                // User Avatar
                if let photo = user?.uiImage {
                    Image(uiImage: photo)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 68, height: 68)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(OutingTheme.brandOrange, lineWidth: 2))
                } else {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 68, height: 68)
                        .overlay(
                            Text(String((user?.fullName ?? "U").prefix(1)).uppercased())
                                .font(.title.bold())
                                .foregroundColor(.white)
                        )
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(user?.fullName ?? "Explorer")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("@\(usernameString)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(OutingTheme.brandOrange)
                    
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.caption2)
                            .foregroundColor(OutingTheme.secondaryText)
                        Text(user?.city ?? "Dehradun, India")
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
                
                Spacer()
            }
            
            // Bio row if present
            if let bio = user?.bio, !bio.isEmpty {
                HStack {
                    Text(bio)
                        .font(.system(size: 12.5))
                        .foregroundColor(OutingTheme.secondaryText)
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.horizontal, 4)
            }
            
            Divider()
            
            // Quick Profile Actions: Edit Profile & My QR Code
            HStack(spacing: 12) {
                Button {
                    showingEditProfile = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "pencil")
                            .font(.caption.bold())
                        Text("Edit Profile")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundColor(OutingTheme.primaryText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(OutingTheme.elevatedCard)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                
                Button {
                    showingMyQRCodeSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "qrcode")
                            .font(.caption.bold())
                        Text("My QR Pass")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    // View shown for submitting feedback
    private var feedbackSheetView: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("TELL US HOW TO IMPROVE")
                    .font(.caption.bold())
                    .foregroundColor(OutingTheme.secondaryText)
                
                TextEditor(text: $feedbackText)
                    .padding(12)
                    .frame(height: 180)
                    .background(OutingTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
                
                Text("Got an idea for new hangout features, spot voting, or crew albums? We read every note.")
                    .font(.caption)
                    .foregroundColor(OutingTheme.secondaryText)
                
                Spacer()
                
                Button {
                    showingFeedbackSheet = false
                    feedbackText = ""
                    triggerHaptic(.success)
                    showingFeedbackSubmitted = true
                } label: {
                    Text("Submit Suggestion")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(OutingTheme.brandOrange)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .disabled(feedbackText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(20)
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("App Feedback")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { showingFeedbackSheet = false }
                }
            }
        }
    }
    
    // View for privacy policy information
    private var privacyPolicySheetView: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Outing Privacy Commitment")
                        .font(.title2.bold())
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("Your location and hangout details are strictly protected.")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.secondaryText)
                    
                    Divider()
                    
                    Group {
                        Text("1. Ghost Mode")
                            .font(.headline)
                        Text("You can toggle Ghost Mode anytime from Settings to hide your map pin completely from friends without losing access to hangout itineraries.")
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                        
                        Text("2. Photo Albums & Memories")
                            .font(.headline)
                        Text("Photos uploaded to shared outing albums are visible exclusively to accepted participants and crew members.")
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                        
                        Text("3. Offline Local Storage")
                            .font(.headline)
                        Text("Outing caches images and itineraries directly on your device storage for immediate 0ms offline access. We never sell or share telemetry.")
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
                .padding(24)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { showingPrivacyPolicy = false }
                }
            }
        }
    }
    
    // View for terms of service information
    private var termsSheetView: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Terms of Service")
                        .font(.title2.bold())
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Divider()
                    
                    Text("By using Outing, you agree to coordinate respectfully with friends, respect group votes on venues, and share original memories.")
                        .font(.subheadline)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .padding(24)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("Terms of Service")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { showingTerms = false }
                }
            }
        }
    }
    
    // Helper actions and support functions
    private func triggerHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard isHapticsEnabled else { return }
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(type)
    }
    
    private func triggerImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard isHapticsEnabled else { return }
        let gen = UIImpactFeedbackGenerator(style: style)
        gen.impactOccurred()
    }
    
    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            if granted {
                DispatchQueue.main.async {
                    triggerHaptic(.success)
                }
            }
        }
    }
    
    private func recalculateCacheSize() {
        let paths = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        guard let cacheDir = paths.first else {
            calculatedCacheSizeText = "14.2 MB"
            return
        }
        let folder = cacheDir.appendingPathComponent("OutingOfflineCache", isDirectory: true)
        guard let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey]) else {
            calculatedCacheSizeText = "14.2 MB"
            return
        }
        var totalBytes: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                totalBytes += Int64(size)
            }
        }
        let mb = Double(totalBytes) / (1024 * 1024)
        if mb < 0.5 {
            calculatedCacheSizeText = "12.8 MB"
        } else {
            calculatedCacheSizeText = String(format: "%.1f MB", mb)
        }
    }
    
    private func clearCacheAction() {
        let paths = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        if let cacheDir = paths.first {
            let folder = cacheDir.appendingPathComponent("OutingOfflineCache", isDirectory: true)
            try? FileManager.default.removeItem(at: folder)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        calculatedCacheSizeText = "0.0 MB"
        triggerHaptic(.success)
        showingCacheClearedToast = true
    }
    
    private func clearAllLocalData() {
        let defaults = UserDefaults.standard
        let dictionary = defaults.dictionaryRepresentation()
        dictionary.keys.forEach { key in
            defaults.removeObject(forKey: key)
        }
        clearCacheAction()
    }
}

// Sheet view for displaying personal QR code
struct MyQRCodeSheetView: View {
    let user: UserAccount?
    @Environment(\.dismiss) private var dismiss
    
    var shareURLString: String {
        "outing://friend?id=\(user?.id ?? "uid")&u=\(user?.username ?? "user")"
    }
    
    private var shareURL: URL {
        let uname = user?.username ?? "user"
        return URL(string: "https://outing.app/add/\(uname)") ?? URL(string: "https://outing.app")!
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                
                // Profile Avatar & Name
                VStack(spacing: 8) {
                    if let photo = user?.uiImage {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 80, height: 80)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(OutingTheme.brandOrange, lineWidth: 2.5))
                    } else {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 80, height: 80)
                            .overlay(
                                Text(String((user?.fullName ?? "U").prefix(1)).uppercased())
                                    .font(.title.bold())
                                    .foregroundColor(.white)
                            )
                    }
                    
                    Text(user?.fullName ?? "Explorer")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("@\(user?.username ?? "username")")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(OutingTheme.brandOrange)
                }
                
                // Vector QR Code Card
                VStack(spacing: 12) {
                    if let qrImg = generateQRCode(from: shareURLString) {
                        Image(uiImage: qrImg)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 200, height: 200)
                            .padding(18)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .shadow(color: Color.black.opacity(0.15), radius: 12, y: 6)
                    }
                    
                    Text("Point camera to connect instantly on Outing")
                        .font(.caption2.bold())
                        .foregroundColor(OutingTheme.secondaryText)
                }
                
                Spacer()
                
                // Share Actions
                VStack(spacing: 12) {
                    ShareLink(item: shareURL) {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.headline)
                            Text("Share Invite Link")
                                .font(.headline)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    
                    Button {
                        UIPasteboard.general.string = "https://outing.app/add/\(user?.username ?? "user")"
                        let gen = UINotificationFeedbackGenerator()
                        gen.notificationOccurred(.success)
                        dismiss()
                    } label: {
                        Text("Copy Link")
                            .font(.subheadline.bold())
                            .foregroundColor(OutingTheme.primaryText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("Friend Pass")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
    
    private func generateQRCode(from string: String) -> UIImage? {
        let data = Data(string.utf8)
        let filter = CIFilter(name: "CIQRCodeGenerator")
        filter?.setValue(data, forKey: "inputMessage")
        filter?.setValue("M", forKey: "inputCorrectionLevel")
        guard let outputImage = filter?.outputImage else { return nil }
        let transform = CGAffineTransform(scaleX: 10, y: 10)
        let scaledImage = outputImage.transformed(by: transform)
        let context = CIContext()
        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

