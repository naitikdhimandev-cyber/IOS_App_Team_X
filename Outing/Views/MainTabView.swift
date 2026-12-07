import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: Int = 0
    @State private var isMapPresented: Bool = false
    @State private var focusedMapSpot: ExploreSpotDTO? = nil
    @State private var mapDragOffset: CGFloat = -UIScreen.main.bounds.width
    @State private var isProximitySheetPresented: Bool = false
    
    private let net = NetworkManager.shared
    
    init() {
        // Start the location engine at launch (no prompt: it only runs if permission was already granted),
        // so friends see a fresh position even when the map screen was never opened.
        _ = LocationManager.shared
    }
    
    var body: some View {
        GeometryReader { geo in
            let screenWidth = geo.size.width
            
            ZStack(alignment: .leading) {
                // MARK: - 4 Core Bottom Tabs
                TabView(selection: $selectedTab) {
                    OutingsListView(
                        onOpenMap: {
                            focusedMapSpot = nil
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                isMapPresented = true
                            }
                        },
                        onOpenMapToSpot: { spot in
                            focusedMapSpot = spot
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                isMapPresented = true
                            }
                        },
                        onSwitchToMemories: {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                selectedTab = 2
                            }
                        }
                    )
                    .tabItem {
                        Label("Outings", systemImage: "calendar")
                    }
                    .tag(0)
                    
                    SocialView()
                        .tabItem {
                            Label("Social", systemImage: "person.2.fill")
                        }
                        .tag(1)
                    
                    MemoriesView()
                        .tabItem {
                            Label("Memories", systemImage: "photo.on.rectangle.angled")
                        }
                        .tag(2)
                    
                    SettingsView()
                        .tabItem {
                            Label("Settings", systemImage: "gearshape.fill")
                        }
                        .tag(3)
                }
                .tint(OutingTheme.brandOrange)
                // Leading edge swipe gesture ONLY when on the Outings tab (tag 0) to slide in the Map
                .simultaneousGesture(
                    DragGesture(minimumDistance: 20)
                        .onEnded { value in
                            guard selectedTab == 0 else { return }
                            if value.startLocation.x < 50 && value.translation.width > 50 {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                    isMapPresented = true
                                }
                            }
                        }
                )
                
                // MARK: - Instagram-Style Swipe-In Discover Map
                if isMapPresented {
                    DiscoverMapView(
                        focusedSpot: focusedMapSpot,
                        onDismiss: {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                isMapPresented = false
                                focusedMapSpot = nil
                            }
                        }
                    )
                    .frame(width: screenWidth)
                    .transition(.move(edge: .leading))
                    .zIndex(10)
                    // Swipe back gesture on the Map to return to Tabs
                    .gesture(
                        DragGesture(minimumDistance: 25)
                            .onEnded { value in
                                if value.translation.width < -60 || (value.startLocation.x > screenWidth - 60 && value.translation.width < -30) {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                        isMapPresented = false
                                    }
                                }
                            }
                    )
                }
                
                // MARK: - Incoming Real-Time Proximity Notification Banner
                if let proximity = net.incomingProximity {
                    VStack {
                        IncomingProximityBannerView(proximity: proximity) {
                            withAnimation(.spring(response: 0.3)) {
                                net.incomingProximity = nil
                            }
                        }
                        .padding(.top, 50)
                        Spacer()
                    }
                    .zIndex(100)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // MARK: - Incoming Real-Time Outing ETA Notification Banner
                if let liveAlert = net.incomingLiveAlert {
                    VStack {
                        IncomingLiveAlertBannerView(alert: liveAlert) {
                            withAnimation(.spring(response: 0.3)) {
                                net.incomingLiveAlert = nil
                            }
                        }
                        .padding(.top, 50)
                        Spacer()
                    }
                    .zIndex(101)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        // MARK: - Native Shake to Proximity Proximity Detection
        .onDeviceShake {
            HapticFeedbackEngine.shakeDetected()
            isProximitySheetPresented = true
        }
        .sheet(isPresented: $isProximitySheetPresented) {
            ProximityActionSheet()
        }
    }
}

// MARK: - Real-Time Live Hangout ETA Notification Banner
struct IncomingLiveAlertBannerView: View {
    let alert: LiveHangoutAlertDTO
    let onDismiss: () -> Void
    
    @State private var autoDismissTask: Task<Void, Never>?
    
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "10B981"), Color(hex: "059669")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 42, height: 42)
                
                Image(systemName: "figure.walk.motion")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)
            }
            
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(alert.outing_title)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(hex: "10B981"))
                        .lineLimit(1)
                    
                    Text("• LIVE ETA")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(Color.secondary)
                }
                
                Text("**\(alert.user_name)** started and will be arriving in ~\(alert.eta_minutes) min!")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.primary)
                    .lineLimit(2)
            }
            
            Spacer()
            
            Button {
                dismissBanner()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color.secondary.opacity(0.5))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(UIColor.secondarySystemBackground))
                .shadow(color: Color.black.opacity(0.16), radius: 14, x: 0, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color(hex: "10B981").opacity(0.35), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .onAppear {
            autoDismissTask = Task {
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                if !Task.isCancelled {
                    await MainActor.run {
                        dismissBanner()
                    }
                }
            }
        }
        .onDisappear {
            autoDismissTask?.cancel()
        }
    }
    
    private func dismissBanner() {
        autoDismissTask?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            onDismiss()
        }
    }
}
