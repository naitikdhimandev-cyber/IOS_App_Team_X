import SwiftUI
import MapKit
import CoreLocation

// MARK: - Real CoreLocation GPS Engine
final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationManager()
    
    private let manager = CLLocationManager()
    @Published var userLocation: CLLocation? = nil
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    
    /// True when iOS will not give us a position (user chose "Never"/"Don't Allow", or Location Services are off).
    var permissionDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }
    
    /// Opens this app's page in the iPhone Settings app (the only place a denied permission can be changed).
    static func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    
    private var lastBroadcastLocation: CLLocation? = nil
    private var lastBroadcastTime: Date = .distantPast
    private var heartbeat: Timer? = nil
    /// Re-send the position this often while the app is open, so a standing-still user is not shown as stale.
    private let heartbeatSeconds: TimeInterval = 120
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 15.0
        heartbeat = Timer.scheduledTimer(withTimeInterval: heartbeatSeconds, repeats: true) { [weak self] _ in
            self?.broadcastNow()
        }
    }
    
    /// Sends the latest real GPS fix to the server (used by the heartbeat and after ghost mode is switched off).
    func broadcastNow() {
        guard let loc = userLocation, isUsable(loc) else { return }
        lastBroadcastLocation = loc
        lastBroadcastTime = Date()
        syncLocationToServer(loc)
    }
    
    /// Ignore invalid or very imprecise fixes (negative accuracy = invalid; > 300 m is too rough for a map pin).
    private func isUsable(_ loc: CLLocation) -> Bool {
        loc.horizontalAccuracy >= 0 && loc.horizontalAccuracy <= 300
            && abs(loc.timestamp.timeIntervalSinceNow) < 60
    }
    
    func requestPermission() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        authorizationStatus = manager.authorizationStatus
        manager.startUpdatingLocation()
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last, isUsable(latest) else { return }
        self.userLocation = latest
        
        if lastBroadcastLocation == nil || latest.distance(from: lastBroadcastLocation!) >= 30.0
            || Date().timeIntervalSince(lastBroadcastTime) >= heartbeatSeconds {
            lastBroadcastLocation = latest
            lastBroadcastTime = Date()
            syncLocationToServer(latest)
        }
    }
    
    private func syncLocationToServer(_ location: CLLocation) {
        guard let user = AuthManager.shared.currentUser else { return }
        let isGhost = UserDefaults.standard.bool(forKey: "isGhostModeEnabled")
        if isGhost { return }
        
        Task {
            await NetworkManager.shared.updateFriendStatus(
                name: user.fullName,
                statusText: "Active on Outing",
                etaMinutes: 0,
                isAtVenue: false,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                distanceKm: 0.0
            )
        }
    }
}

// MARK: - Real Road Route Model (Turn-by-Turn Practical Street Navigation)
struct MemberRealRoute: Identifiable {
    let id: String
    let name: String
    let polyline: MKPolyline
    let distanceMeters: CLLocationDistance
    let expectedTravelTime: TimeInterval
    let color: Color
    
    var formattedDistance: String {
        if distanceMeters < 1000 {
            return "\(Int(distanceMeters)) m"
        } else {
            return String(format: "%.1f km", distanceMeters / 1000.0)
        }
    }
    
    var formattedTime: String {
        let mins = max(1, Int(expectedTravelTime / 60))
        return "\(mins) min\(mins == 1 ? "" : "s")"
    }
}

// MARK: - Discover Map View Screen
struct DiscoverMapView: View {
    var focusedSpot: ExploreSpotDTO? = nil
    var onDismiss: (() -> Void)? = nil
    
    @AppStorage("isGhostModeEnabled") private var isGhostModeEnabled = false
    @StateObject private var locationManager = LocationManager.shared
    private let net = NetworkManager.shared
    
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    
    enum MapFilter: String, CaseIterable {
        case all = "All"
        case friends = "Friends"
        case places = "Places"
    }
    
    @State private var selectedFilter: MapFilter = .all
    @State private var selectedFriend: FriendLocationDTO? = nil
    @State private var selectedSpot: ExploreSpotDTO? = nil
    @State private var hasCenteredOnUser = false

    // The map's current on-screen region (kept in sync via .onMapCameraChange below), used to
    // decide which explore-spot pins to show -- see `visibleSpots`.
    @State private var visibleRegion: MKCoordinateRegion? = nil
    // Below this zoomed-out span, showing every spot in net.exploreSpots at once is just clutter
    // (think "every restaurant in the city" all crammed onto one screen); only start showing
    // individual pins once the user has zoomed in past city-wide, like Google Maps does.
    private let spotVisibilitySpanThreshold: Double = 0.035

    // Pins to actually draw for explore spots: just the selected one when something's selected
    // (so it reads as the one "main" destination, Google-Maps style), otherwise only the spots
    // that fall inside the currently visible map region once zoomed in close enough -- others
    // reappear on their own once the user pans/zooms over to them.
    private var visibleSpots: [ExploreSpotDTO] {
        guard selectedFilter == .all || selectedFilter == .places else { return [] }
        if let selected = selectedSpot {
            return [selected]
        }
        guard let region = visibleRegion, region.span.latitudeDelta <= spotVisibilitySpanThreshold else {
            return []
        }
        let latHalf = region.span.latitudeDelta / 2
        let lonHalf = region.span.longitudeDelta / 2
        let latRange = (region.center.latitude - latHalf)...(region.center.latitude + latHalf)
        let lonRange = (region.center.longitude - lonHalf)...(region.center.longitude + lonHalf)
        // Use the same `coordinate` (with its fallback) that the pin itself is actually plotted at,
        // rather than the raw optional lat/lon, so a spot with no coordinates isn't mistakenly
        // treated as always "in view" or always filtered out.
        return net.exploreSpots.filter { latRange.contains($0.coordinate.latitude) && lonRange.contains($0.coordinate.longitude) }
    }
    @State private var showingQuickDropSheet = false
    @State private var showingAddToOutingSheet = false
    @State private var showingCreateOutingForSpot = false
    @State private var destinationCoord: CLLocationCoordinate2D? = nil
    
    // Real Practical Road Routes (Turn-by-turn streets, no displacement lines!)
    @State private var activeMemberRoutes: [MemberRealRoute] = []
    @State private var spotRoute: MemberRealRoute? = nil
    @State private var isCalculatingRoute = false
    
    var activeOuting: OutingDTO? {
        net.currentActiveOuting
    }
    
    var liveFriends: [FriendLocationDTO] {
        let currentUserId = AuthManager.shared.currentUser?.id
        // Hide pins we cannot date or that are older than 30 minutes (also covers an old offline cache).
        return net.friendLocations.filter {
            guard $0.user_id != currentUserId, let d = $0.parsedDate else { return false }
            return abs(Date().timeIntervalSince(d)) <= 30 * 60
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                // Interactive Real Map
                Map(position: $position) {
                    UserAnnotation { ownLocationPin }
                    
                    // Friend Pins (ghost mode hides YOU from others; it must not hide your friends from you)
                    if selectedFilter == .all || selectedFilter == .friends {
                        ForEach(liveFriends) { friend in
                            Annotation(friend.name, coordinate: CLLocationCoordinate2D(latitude: friend.latitude, longitude: friend.longitude)) {
                                friendAnnotationPin(friend)
                            }
                        }
                    }
                    
                    // Curated Explore Spots & Restaurants -- only the ones currently in view (or
                    // just the selected one), not the whole city at once. See `visibleSpots`.
                    ForEach(visibleSpots) { spot in
                        Annotation(spot.name, coordinate: spot.coordinate) {
                            spotAnnotationPin(spot)
                        }
                    }
                    
                    // Active Outing Destination Pin
                    if let active = activeOuting, let dest = destinationCoord {
                        Annotation(active.venue_name, coordinate: dest) {
                            activeVenueDestinationPin(name: active.venue_name)
                        }
                    }
                    
                    // Real Road Route to Selected Restaurant
                    if let route = spotRoute {
                        MapPolyline(route.polyline)
                            .stroke(
                                LinearGradient(
                                    colors: [OutingTheme.brandOrange, Color(red: 255/255, green: 80/255, blue: 60/255)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round)
                            )
                    }
                    
                    // Real Road Routes for Active Outing Members
                    ForEach(activeMemberRoutes) { route in
                        MapPolyline(route.polyline)
                            .stroke(route.color, style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
                    }
                }
                .mapStyle(.standard(elevation: .realistic))
                .onMapCameraChange(frequency: .onEnd) { context in
                    visibleRegion = context.region
                }
                .ignoresSafeArea(edges: .top)
                
                // Top Overlay Controls
                topOverlayControls
                
                // Bottom Interactive Detail Cards
                bottomCardsOverlay
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showingCreateOutingForSpot) {
                if let spot = selectedSpot {
                    CreateOutingView(
                        initialTitle: "Hangout at \(spot.name)",
                        initialVenue: spot.name,
                        initialCategory: spot.category,
                        initialImageUrl: spot.image_url
                    )
                }
            }
            .sheet(isPresented: $showingAddToOutingSheet) {
                if let spot = selectedSpot {
                    AddSpotToOutingSheet(spot: spot)
                }
            }
            .onAppear {
                locationManager.requestPermission()
                if let spot = focusedSpot {
                    selectAndFocusSpot(spot)
                }
            }
            .onReceive(locationManager.$userLocation) { newLoc in
                if let loc = newLoc, !hasCenteredOnUser && focusedSpot == nil {
                    hasCenteredOnUser = true
                    withAnimation(.easeInOut(duration: 0.8)) {
                        position = .region(
                            MKCoordinateRegion(
                                center: loc.coordinate,
                                span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
                            )
                        )
                    }
                }
                if let spot = selectedSpot, let userLoc = newLoc {
                    calculateRouteToSpot(spot: spot, userLoc: userLoc.coordinate)
                }
            }
            .task(id: activeOuting?.id) {
                // The live-outing flag needs the venue's REAL coordinates (looked up from its name and address).
                await resolveDestinationCoord()
                calculateActiveMemberRealRoutes()
            }
            .task {
                await NetworkManager.shared.fetchFriendLocations()
                await NetworkManager.shared.fetchExploreSpots()
                
                // Continuous background location refresh loop while map is visible
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 12_000_000_000)
                    if Task.isCancelled { break }
                    await NetworkManager.shared.fetchFriendLocations()
                }
            }
            .confirmationDialog("Drop Live Alert on Map", isPresented: $showingQuickDropSheet, titleVisibility: .visible) {
                Button("📍 I've arrived at the venue!") { sendQuickAlert("📍 I've arrived at the venue!") }
                Button("🚗 5 minutes away, in traffic") { sendQuickAlert("🚗 5 minutes away, in traffic") }
                Button("🅿️ Found parking outside") { sendQuickAlert("🅿️ Found parking outside") }
                Button("🙋‍♂️ Waiting by the main entrance") { sendQuickAlert("🙋‍♂️ Waiting by the main entrance") }
                Button("Cancel", role: .cancel) { }
            }
        }
    }
    
    // MARK: - Map Pin Annotations
    @ViewBuilder
    private func friendAnnotationPin(_ friend: FriendLocationDTO) -> some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                selectedSpot = nil
                selectedFriend = friend
            }
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if friend.isLive {
                        Circle()
                            .stroke(Color.green.opacity(0.4), lineWidth: 4)
                            .frame(width: 52, height: 52)
                    }
                    
                    if let b64 = friend.profile_image_base64,
                       let data = Data(base64Encoded: b64),
                       let uiImg = UIImage(data: data) {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 44, height: 44)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(friend.isLive ? Color.green : Color.white, lineWidth: 2.5))
                            .shadow(color: Color.black.opacity(0.2), radius: 6, y: 3)
                    } else {
                        Circle()
                            .fill(colorForUser(friend.name))
                            .frame(width: 44, height: 44)
                            .overlay(Circle().stroke(friend.isLive ? Color.green : Color.white, lineWidth: 2.5))
                            .shadow(color: colorForUser(friend.name).opacity(0.5), radius: 8, y: 3)
                        Text(String(friend.name.prefix(1)).uppercased())
                            .font(.headline.bold())
                            .foregroundColor(.white)
                    }
                    
                    if friend.isLive {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 11, height: 11)
                            .overlay(Circle().stroke(Color.white, lineWidth: 2))
                            .offset(x: 16, y: -16)
                    }
                }
                
                if friend.isAtVenueBool {
                    Text("ARRIVED")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green)
                        .clipShape(Capsule())
                } else if friend.isLive {
                    Text(formattedRealDistance(to: CLLocationCoordinate2D(latitude: friend.latitude, longitude: friend.longitude)))
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(OutingTheme.brandOrange)
                        .clipShape(Capsule())
                } else {
                    HStack(spacing: 2) {
                        Image(systemName: "clock")
                            .font(.system(size: 7))
                        Text(friend.lastActiveTimeText)
                            .font(.system(size: 8, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.75))
                    .clipShape(Capsule())
                }
            }
        }
    }
    
    @ViewBuilder
    private func spotAnnotationPin(_ spot: ExploreSpotDTO) -> some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                selectedFriend = nil
                selectAndFocusSpot(spot)
            }
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [OutingTheme.brandOrange, Color(red: 255/255, green: 70/255, blue: 60/255)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: selectedSpot?.id == spot.id ? 48 : 38, height: selectedSpot?.id == spot.id ? 48 : 38)
                        .overlay(Circle().stroke(Color.white, lineWidth: 2.5))
                        .shadow(color: OutingTheme.brandOrange.opacity(0.5), radius: 8, y: 3)
                    
                    Image(systemName: spot.iconName)
                        .font(selectedSpot?.id == spot.id ? .headline.bold() : .caption.bold())
                        .foregroundColor(.white)
                }
                
                HStack(spacing: 3) {
                    Text(spot.name)
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                    Image(systemName: "star.fill")
                        .font(.system(size: 8))
                        .foregroundColor(.yellow)
                    Text(String(format: "%.1f", spot.rating))
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.black.opacity(0.85))
                .clipShape(Capsule())
            }
        }
    }
    
    /// Your own position: your photo (or initial) with a ring, instead of only the plain blue dot.
    @ViewBuilder
    private var ownLocationPin: some View {
        let user = AuthManager.shared.currentUser
        ZStack {
            Circle().fill(Color.blue.opacity(0.18)).frame(width: 54, height: 54)
            if let img = user?.uiImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 38, height: 38)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.blue, lineWidth: 3))
            } else {
                Circle().fill(Color.blue).frame(width: 38, height: 38)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .overlay(Text(String((user?.fullName ?? "Me").prefix(1)).uppercased())
                        .font(.headline.bold()).foregroundColor(.white))
            }
        }
        .shadow(color: Color.black.opacity(0.2), radius: 5, y: 2)
    }
    
    /// Explains why the map has no position for you, instead of failing silently.
    @ViewBuilder
    private var locationStatusBanner: some View {
        if locationManager.permissionDenied {
            HStack(spacing: 10) {
                Image(systemName: "location.slash.fill").foregroundColor(.white)
                Text("Location is off. Turn it on to see yourself and share with friends.")
                    .font(.caption.bold())
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button {
                    LocationManager.openAppSettings()
                } label: {
                    Text("Open Settings")
                        .font(.caption2.bold())
                        .foregroundColor(.red)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.red.opacity(0.9))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 16)
        } else if locationManager.userLocation == nil {
            HStack(spacing: 8) {
                ProgressView().tint(.white)
                Text("Finding your location…")
                    .font(.caption.bold())
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.black.opacity(0.75))
            .clipShape(Capsule())
        } else if isGhostModeEnabled {
            HStack(spacing: 8) {
                Image(systemName: "eye.slash.fill").foregroundColor(.white)
                Text("Ghost mode is on: friends can't see you")
                    .font(.caption.bold())
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.purple.opacity(0.85))
            .clipShape(Capsule())
        }
    }
    
    @ViewBuilder
    private func activeVenueDestinationPin(name: String) -> some View {
        VStack(spacing: 2) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.orange, Color.red],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 48, height: 48)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .shadow(color: Color.orange.opacity(0.5), radius: 10, y: 4)
                Image(systemName: "flag.fill")
                    .font(.title3.bold())
                    .foregroundColor(.white)
            }
            Text(name)
                .font(.system(size: 10, weight: .black))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.black.opacity(0.85))
                .clipShape(Capsule())
        }
    }
    
    // MARK: - Top Overlay Controls (Header with Back Button & Separate Filter Row)
    private var topOverlayControls: some View {
        VStack(spacing: 10) {
            // 1. Top Header Bar: [ Back Chevron ]  [ Radar & Live Map Title ]  [ GPS / Recenter ]
            HStack(alignment: .center) {
                // Back Button (Matching other screens)
                Button {
                    let haptic = UIImpactFeedbackGenerator(style: .light)
                    haptic.impactOccurred()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        onDismiss?()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(OutingTheme.primaryText)
                        .frame(width: 42, height: 42)
                        .background(OutingTheme.cardBackground)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                // Screen Title Capsule
                HStack(spacing: 6) {
                    Image(systemName: "location.north.circle.fill")
                        .foregroundColor(OutingTheme.brandOrange)
                        .font(.system(size: 14, weight: .bold))
                    Text("Radar & Live Map")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(OutingTheme.cardBackground)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.1), radius: 6, y: 2)
                
                Spacer()
                
                // Recenter GPS Button
                Button {
                    if locationManager.permissionDenied {
                        LocationManager.openAppSettings()
                        return
                    }
                    locationManager.requestPermission()
                    if let loc = locationManager.userLocation {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            position = .region(
                                MKCoordinateRegion(
                                    center: loc.coordinate,
                                    span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
                                )
                            )
                        }
                    }
                } label: {
                    Image(systemName: locationManager.userLocation != nil ? "location.fill" : "location")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(OutingTheme.brandOrange)
                        .frame(width: 42, height: 42)
                        .background(OutingTheme.cardBackground)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            
            locationStatusBanner
            
            // 2. Active Outing Live Banner (if ongoing)
            if let active = activeOuting {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("LIVE OUTING: \(active.title) · En Route to \(active.venue_name)")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        showingQuickDropSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "bell.badge.fill")
                            Text("Drop Alert")
                        }
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.2))
                        .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.black.opacity(0.82))
                .clipShape(Capsule())
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            
            // 3. Separate Dedicated Filter Pills Row (All | Friends | Places)
            HStack(spacing: 8) {
                ForEach(MapFilter.allCases, id: \.self) { filter in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { selectedFilter = filter }
                    } label: {
                        Text(filter.rawValue)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .background(selectedFilter == filter ? OutingTheme.brandOrange : OutingTheme.cardBackground)
                            .foregroundColor(selectedFilter == filter ? .white : OutingTheme.primaryText)
                            .clipShape(Capsule())
                            .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
                    }
                    .buttonStyle(.plain)
                }
                
                Spacer()
            }
            .padding(.horizontal, 16)
            
            Spacer()
        }
        .padding(.top, 8)
    }
    
    // MARK: - Bottom Cards Overlay
    private var bottomCardsOverlay: some View {
        VStack(spacing: 12) {
            if let spot = selectedSpot {
                restaurantDetailCard(spot: spot)
            }
            if let friend = selectedFriend {
                friendDetailCard(friend: friend)
            }
        }
    }
    
    // MARK: - Restaurant / Venue Detail Card
    @ViewBuilder
    private func restaurantDetailCard(spot: ExploreSpotDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                if let imgUrl = spot.image_url, !imgUrl.isEmpty {
                    CachedRemoteImage(urlString: imgUrl) {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(LinearGradient(colors: [spot.startColor, spot.endColor], startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(LinearGradient(colors: [spot.startColor, spot.endColor], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 68, height: 68)
                        .overlay(Image(systemName: spot.iconName).foregroundColor(.white))
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(spot.name)
                            .font(.headline.bold())
                            .foregroundColor(OutingTheme.primaryText)
                            .lineLimit(1)
                        
                        Spacer()
                        
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                selectedSpot = nil
                                spotRoute = nil
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                    }
                    
                    HStack(spacing: 6) {
                        Text(spot.category.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(OutingTheme.brandOrange)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(OutingTheme.brandOrange.opacity(0.12))
                            .clipShape(Capsule())
                        
                        HStack(spacing: 2) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.yellow)
                            Text(String(format: "%.1f", spot.rating))
                                .font(.caption.bold())
                                .foregroundColor(OutingTheme.primaryText)
                        }
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: "car.fill")
                            .font(.caption2)
                            .foregroundColor(.green)
                        
                        if let route = spotRoute {
                            Text("\(route.formattedDistance) via road • \(route.formattedTime)")
                                .font(.caption.bold())
                                .foregroundColor(OutingTheme.primaryText)
                        } else if isCalculatingRoute {
                            Text("Calculating practical road route...")
                                .font(.caption)
                                .foregroundColor(OutingTheme.secondaryText)
                        } else {
                            Text(formattedRealDistance(to: spot.coordinate))
                                .font(.caption.bold())
                                .foregroundColor(OutingTheme.primaryText)
                        }
                    }
                }
            }
            
            HStack(spacing: 10) {
                Button {
                    showingAddToOutingSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.rectangle.on.folder.fill")
                        Text("Add to Outing")
                    }
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        LinearGradient(
                            colors: [OutingTheme.brandOrange, Color(red: 255/255, green: 80/255, blue: 60/255)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: OutingTheme.brandOrange.opacity(0.3), radius: 6, y: 3)
                }
                
                Button {
                    openInAppleMaps(spot: spot)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        Text("Directions")
                    }
                    .font(.subheadline.bold())
                    .foregroundColor(OutingTheme.primaryText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(OutingTheme.elevatedCard)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
        .padding(16)
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.15), radius: 14, y: 6)
        .padding(.horizontal)
        .padding(.bottom, 20)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    // MARK: - Friend Detail Card
    @ViewBuilder
    private func friendDetailCard(friend: FriendLocationDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                if let b64 = friend.profile_image_base64,
                   let data = Data(base64Encoded: b64),
                   let uiImg = UIImage(data: data) {
                    Image(uiImage: uiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(friend.isLive ? Color.green : Color.white, lineWidth: 2))
                        .shadow(color: Color.black.opacity(0.15), radius: 6)
                } else {
                    Circle()
                        .fill(colorForUser(friend.name))
                        .frame(width: 48, height: 48)
                        .overlay(
                            Text(String(friend.name.prefix(1)).uppercased())
                                .font(.headline.bold())
                                .foregroundColor(.white)
                        )
                        .shadow(color: colorForUser(friend.name).opacity(0.4), radius: 6)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(friend.name)
                            .font(.headline.bold())
                        if friend.isAtVenueBool {
                            OutingBadge(text: "AT VENUE", icon: "checkmark.circle.fill", color: .green)
                        } else if friend.isLive {
                            OutingBadge(text: "LIVE NOW", icon: "dot.radiowaves.left.and.right", color: .green)
                        } else {
                            OutingBadge(text: friend.lastSeenText.uppercased(), icon: "clock.arrow.circlepath", color: OutingTheme.secondaryText)
                        }
                    }
                    Text(friend.isAtVenueBool ? "Arrived at destination" : "\(formattedRealDistance(to: CLLocationCoordinate2D(latitude: friend.latitude, longitude: friend.longitude))) away")
                        .font(.caption)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { selectedFriend = nil }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(OutingTheme.secondaryText)
                }
            }
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "bubble.left.fill")
                        .font(.caption)
                        .foregroundColor(OutingTheme.brandOrange)
                    Text("\"\(friend.status_text)\"")
                        .font(.subheadline.italic())
                        .foregroundColor(OutingTheme.primaryText)
                }
                
                HStack(spacing: 4) {
                    Image(systemName: friend.isLive ? "antenna.radiowaves.left.and.right" : "clock")
                        .font(.caption2)
                        .foregroundColor(friend.isLive ? Color.green : OutingTheme.secondaryText)
                    Text(friend.isLive ? "Transmitting real-time GPS" : "Last active: \(friend.lastActiveTimeText)")
                        .font(.caption2)
                        .foregroundColor(OutingTheme.secondaryText)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(OutingTheme.elevatedCard)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            
            HStack(spacing: 10) {
                Button {
                    let friendCoord = CLLocationCoordinate2D(latitude: friend.latitude, longitude: friend.longitude)
                    let encoded = friend.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Friend"
                    if let url = URL(string: "maps://?q=\(encoded)&daddr=\(friendCoord.latitude),\(friendCoord.longitude)") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        Text("Directions to Friend")
                    }
                    .font(.caption.bold())
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(OutingTheme.brandOrange)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                
                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        position = .region(
                            MKCoordinateRegion(
                                center: CLLocationCoordinate2D(latitude: friend.latitude, longitude: friend.longitude),
                                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                            )
                        )
                    }
                } label: {
                    Image(systemName: "scope")
                        .font(.subheadline.bold())
                        .foregroundColor(OutingTheme.primaryText)
                        .padding(10)
                        .background(OutingTheme.elevatedCard)
                        .clipShape(Circle())
                }
            }
        }
        .padding(16)
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 14, y: 5)
        .padding(.horizontal)
        .padding(.bottom, 20)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    // MARK: - Helper Functions
    func formattedRealDistance(to coordinate: CLLocationCoordinate2D) -> String {
        if let route = spotRoute, abs(coordinate.latitude - (selectedSpot?.latitude ?? 0)) < 0.0001 {
            return "\(route.formattedDistance) via road • \(route.formattedTime)"
        }
        guard let userLoc = locationManager.userLocation else { return "Nearby" }
        let targetLoc = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let straightMeters = userLoc.distance(from: targetLoc)
        if straightMeters < 1000 {
            return "\(Int(straightMeters)) m away"
        } else {
            return String(format: "%.1f km away", straightMeters / 1000.0)
        }
    }
    
    private func selectAndFocusSpot(_ spot: ExploreSpotDTO) {
        selectedSpot = spot
        selectedFriend = nil
        
        withAnimation(.easeInOut(duration: 0.7)) {
            position = .region(
                MKCoordinateRegion(
                    center: spot.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                )
            )
        }
        
        // Route only from a real position; when the position arrives, onReceive(userLocation) draws it.
        if let userCoord = locationManager.userLocation?.coordinate {
            calculateRouteToSpot(spot: spot, userLoc: userCoord)
        } else {
            spotRoute = nil
        }
    }
    
    private func calculateRouteToSpot(spot: ExploreSpotDTO, userLoc: CLLocationCoordinate2D) {
        isCalculatingRoute = true
        Task {
            let route = await calculateRealRoadRoute(from: userLoc, to: spot.coordinate, name: spot.name, color: OutingTheme.brandOrange)
            await MainActor.run {
                self.spotRoute = route
                self.isCalculatingRoute = false
            }
        }
    }
    
    private func calculateActiveMemberRealRoutes() {
        guard let dest = destinationCoord else { return }
        Task {
            var computed: [MemberRealRoute] = []
            for friend in liveFriends {
                let friendCoord = CLLocationCoordinate2D(latitude: friend.latitude, longitude: friend.longitude)
                let color = colorForUser(friend.name)
                if let r = await calculateRealRoadRoute(from: friendCoord, to: dest, name: friend.name, color: color) {
                    computed.append(r)
                }
            }
            await MainActor.run {
                self.activeMemberRoutes = computed
            }
        }
    }
    
    private func calculateRealRoadRoute(from source: CLLocationCoordinate2D, to dest: CLLocationCoordinate2D, name: String, color: Color) async -> MemberRealRoute? {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: source))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: dest))
        request.transportType = .automobile
        request.requestsAlternateRoutes = false
        
        let directions = MKDirections(request: request)
        do {
            let response = try await directions.calculate()
            if let primary = response.routes.first {
                return MemberRealRoute(
                    id: UUID().uuidString,
                    name: name,
                    polyline: primary.polyline,
                    distanceMeters: primary.distance,
                    expectedTravelTime: primary.expectedTravelTime,
                    color: color
                )
            }
        } catch {
            // No route available: show nothing rather than an invented road.
        }
        return nil
    }
    
    private func openInAppleMaps(spot: ExploreSpotDTO) {
        let placemark = MKPlacemark(coordinate: spot.coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = spot.name
        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }
    
    /// Looks the active outing's venue up on Apple Maps (name + address). If it cannot be found, no destination
    /// pin or route is shown: a made-up point would be worse than none.
    private func resolveDestinationCoord() async {
        guard let active = activeOuting else {
            destinationCoord = nil
            activeMemberRoutes = []
            return
        }
        let query = [active.venue_name, active.venue_address].filter { !$0.isEmpty }.joined(separator: ", ")
        guard !query.isEmpty else { destinationCoord = nil; return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let loc = locationManager.userLocation {
            request.region = MKCoordinateRegion(center: loc.coordinate, latitudinalMeters: 50_000, longitudinalMeters: 50_000)
        }
        do {
            let response = try await MKLocalSearch(request: request).start()
            destinationCoord = response.mapItems.first?.placemark.coordinate
        } catch {
            destinationCoord = nil
        }
    }
    
    private func sendQuickAlert(_ text: String) {
        guard let active = activeOuting else { return }
        let haptic = UINotificationFeedbackGenerator()
        haptic.notificationOccurred(.success)
        let sender = AuthManager.shared.currentUser?.fullName ?? "Friend"
        Task {
            await NetworkManager.shared.postChatMessage(outingId: active.id, senderName: sender, text: text)
        }
    }
    
    private func colorForUser(_ name: String) -> Color {
        let colors: [Color] = [OutingTheme.brandOrange, Color.blue, Color.purple, Color.teal, Color.indigo]
        // Deterministic: String.hashValue is re-randomised on every app launch, which re-coloured people each time.
        let hash = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7fffffff }
        return colors[hash % colors.count]
    }
}


// MARK: - Add Spot to Existing Outing Sheet
struct AddSpotToOutingSheet: View {
    let spot: ExploreSpotDTO
    @Environment(\.dismiss) private var dismiss
    @State private var net = NetworkManager.shared
    @State private var isAdding = false
    @State private var addedToOutingId: String? = nil
    @State private var showCreateNew = false
    
    // Active and upcoming outings only (filter out completed / memory outings)
    var availableOutings: [OutingDTO] {
        net.outings.filter { !$0.isCompleted }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Spot Preview Header
                spotPreviewHeader
                
                Divider()
                    .padding(.vertical, 8)
                
                if availableOutings.isEmpty {
                    emptyOutingsView
                } else {
                    outingsList
                }
            }
            .background(OutingTheme.background)
            .navigationTitle("Add to Outing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(OutingTheme.secondaryText)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showCreateNew = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                            Text("New")
                        }
                        .font(.subheadline.bold())
                        .foregroundColor(OutingTheme.brandOrange)
                    }
                }
            }
            .sheet(isPresented: $showCreateNew) {
                CreateOutingView(
                    initialTitle: "Hangout at \(spot.name)",
                    initialVenue: spot.name,
                    initialCategory: spot.category,
                    initialImageUrl: spot.image_url
                )
            }
        }
    }
    
    // MARK: - Spot Preview at Top
    private var spotPreviewHeader: some View {
        HStack(spacing: 14) {
            // Spot thumbnail
            ZStack {
                if let imgUrl = spot.image_url, !imgUrl.isEmpty {
                    CachedRemoteImage(urlString: imgUrl) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(OutingTheme.elevatedCard)
                    }
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(OutingTheme.elevatedCard)
                        .frame(width: 56, height: 56)
                        .overlay(
                            Image(systemName: spot.iconName)
                                .font(.title2)
                                .foregroundColor(OutingTheme.brandOrange)
                        )
                }
            }
            
            VStack(alignment: .leading, spacing: 3) {
                Text(spot.name)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                    .lineLimit(1)
                
                HStack(spacing: 4) {
                    Image(systemName: spot.iconName)
                        .font(.system(size: 10, weight: .bold))
                    Text(spot.category.uppercased())
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundColor(OutingTheme.secondaryText)
                
                HStack(spacing: 3) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.yellow)
                    Text(String(format: "%.1f", spot.rating))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(OutingTheme.primaryText)
                }
            }
            
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }
    
    // MARK: - Empty State
    private var emptyOutingsView: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(systemName: "calendar.badge.plus")
                .font(.system(size: 48))
                .foregroundColor(OutingTheme.secondaryText)
            
            Text("No outings yet")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(OutingTheme.primaryText)
            
            Text("Create your first outing and this spot will be added as a card.")
                .font(.subheadline)
                .foregroundColor(OutingTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Button {
                showCreateNew = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                    Text("Create New Outing")
                }
                .font(.subheadline.bold())
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(OutingTheme.brandOrange)
                .clipShape(Capsule())
            }
            
            Spacer()
        }
    }
    
    // MARK: - Outings List
    private var outingsList: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Section Label
                HStack {
                    Text("SELECT AN OUTING")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(OutingTheme.secondaryText)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 10)
                
                LazyVStack(spacing: 2) {
                    ForEach(availableOutings) { outing in
                        outingRow(outing)
                    }
                }
            }
            .padding(.bottom, 30)
        }
    }
    
    // MARK: - Each Outing Row
    @ViewBuilder
    private func outingRow(_ outing: OutingDTO) -> some View {
        let isAdded = addedToOutingId == outing.id
        
        Button {
            guard !isAdding, !isAdded else { return }
            addSpotAsCard(to: outing)
        } label: {
            HStack(spacing: 14) {
                // Outing Cover Thumbnail
                ZStack {
                    if let imgUrl = outing.image_url, !imgUrl.isEmpty {
                        CachedRemoteImage(urlString: imgUrl) {
                            outingFallbackThumb(outing)
                        }
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    } else {
                        outingFallbackThumb(outing)
                    }
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(outing.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                        .lineLimit(1)
                    
                    HStack(spacing: 6) {
                        // Date
                        HStack(spacing: 3) {
                            Image(systemName: "calendar")
                                .font(.system(size: 9))
                            Text(outing.parsedDate.formatted(.dateTime.day().month(.abbreviated)))
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundColor(OutingTheme.secondaryText)
                        
                        // Cards count
                        HStack(spacing: 3) {
                            Image(systemName: "rectangle.on.rectangle.angled")
                                .font(.system(size: 9))
                            Text("\(outing.cards.count) cards")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundColor(OutingTheme.secondaryText)
                        
                        // Active badge
                        if outing.isCurrentlyActive || outing.isToday {
                            Text("Active")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.green)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }
                }
                
                Spacer()
                
                // Right Action
                if isAdded {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundColor(.green)
                } else if isAdding {
                    ProgressView()
                        .tint(OutingTheme.brandOrange)
                } else {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 22))
                        .foregroundColor(OutingTheme.brandOrange)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                isAdded
                ? Color.green.opacity(0.06)
                : Color.clear
            )
        }
        .buttonStyle(.plain)
        .disabled(isAdding || isAdded)
    }
    
    // MARK: - Fallback Thumbnail
    private func outingFallbackThumb(_ outing: OutingDTO) -> some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [OutingTheme.brandOrange.opacity(0.7), OutingTheme.brandOrange],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: 48, height: 48)
            .overlay(
                Text(String(outing.title.prefix(1)).uppercased())
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            )
    }
    
    // MARK: - Add Spot as Card
    private func addSpotAsCard(to outing: OutingDTO) {
        isAdding = true
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()
        
        Task {
            await NetworkManager.shared.addCard(
                outingId: outing.id,
                name: spot.name,
                category: spot.category,
                timing: "To be decided",
                locationDescription: spot.name,
                linkUrl: nil,
                linkTitle: spot.name,
                linkImageUrl: spot.image_url
            )
            
            await MainActor.run {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    addedToOutingId = outing.id
                    isAdding = false
                }
                
                // Haptic success
                let success = UINotificationFeedbackGenerator()
                success.notificationOccurred(.success)
                
                // Auto-dismiss after short delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    dismiss()
                }
            }
        }
    }
}
