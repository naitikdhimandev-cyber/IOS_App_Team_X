import SwiftUI
import MapKit

// Outings Home Tab customization settings
// TWEAK ANY VARIABLE BELOW TO CUSTOMIZE SIZES, FONTS, CORNER RADII, PADDINGS, AND COLORS.
public enum OutingsHomeConfig {
    // Main header font and size settings
    public static var headlineFontSize: CGFloat = 34
    public static var headlineTracking: CGFloat = -0.5
    public static var subtitleFontSize: CGFloat = 11
    public static var subtitleTracking: CGFloat = 2.0
    public static var createButtonSize: CGFloat = 52
    public static var createButtonPlusIconSize: CGFloat = 20
    
    // Settings for hero card size and font
    public static var heroCardHeight: CGFloat = 220
    public static var heroCardCornerRadius: CGFloat = 26
    public static var heroTitleFontSize: CGFloat = 26
    public static var heroStatusFontSize: CGFloat = 13
    public static var heroInfoFontSize: CGFloat = 12
    public static var heroAvatarSize: CGFloat = 34
    public static var heroAvatarOverlap: CGFloat = -10
    public static var heroBadgeSize: CGFloat = 22
    
    // Settings for upcoming outings slider
    public static var upcomingCardWidth: CGFloat = 185
    public static var upcomingCardHeight: CGFloat = 160
    public static var upcomingCardCornerRadius: CGFloat = 22
    public static var upcomingTitleFontSize: CGFloat = 19
    public static var upcomingDateFontSize: CGFloat = 11
    public static var upcomingAvatarSize: CGFloat = 28
    public static var upcomingAvatarOverlap: CGFloat = -8
    public static var upcomingBadgeSize: CGFloat = 22
    
    // Settings for explore cards
    public static var exploreCardWidth: CGFloat = 180
    public static var exploreCardHeight: CGFloat = 145
    public static var exploreCardCornerRadius: CGFloat = 20
    public static var exploreTitleFontSize: CGFloat = 14
    public static var exploreCategoryFontSize: CGFloat = 10
    
    // Settings for friend memory cards
    public static var circleCardWidth: CGFloat = 180
    public static var circleCardHeight: CGFloat = 145
    public static var circleCardCornerRadius: CGFloat = 20
    
    // Font sizes for section headers and links
    public static var sectionTitleFontSize: CGFloat = 20
    public static var sectionLinkFontSize: CGFloat = 13
    
    // Paddings and spacings for the main screen
    public static var headerTopPadding: CGFloat = 8                 // Distance from top of screen to "Outings"
    public static var headerTitleSubtitleSpacing: CGFloat = 3       // Spacing between "Outings" and "WANDER TOGETHER"
    public static var headerToHeroSpacing: CGFloat = 22             // Distance from top header to "Your outings" section
    public static var sectionSpacing: CGFloat = 26                  // Distance between sections (Hero -> Upcoming -> Explore -> Circle)
    public static var sectionHeaderToCardSpacing: CGFloat = 12      // Distance between section title header and the cards below it
    public static var cardToCardSpacing: CGFloat = 14               // Horizontal distance between cards in sliders
    public static var screenHorizontalPadding: CGFloat = 16         // Screen left & right margins
    public static var screenBottomPadding: CGFloat = 40             // Distance from bottom-most card to bottom of screen
    
    // Spacing and padding within cards
    public static var heroCardInnerPadding: CGFloat = 18            // Padding inside the Hero Card
    public static var heroTitleToAvatarsSpacing: CGFloat = 10       // Spacing between Hero Title and Avatars
    public static var heroAvatarsToDetailsSpacing: CGFloat = 10     // Spacing between Avatars and Date/Venue
    public static var heroDetailsLineSpacing: CGFloat = 4           // Spacing between Date and Venue rows
    public static var upcomingCardInnerPadding: CGFloat = 14        // Padding inside Upcoming cards
    public static var exploreCardInnerPadding: CGFloat = 14         // Padding inside Explore cards
    public static var circleCardInnerPadding: CGFloat = 12          // Padding inside Circle cards
    
    // Color and gradient settings for UI
    public static var brandCoral: Color = Color(red: 255 / 255, green: 100 / 255, blue: 51 / 255) // #FF6433
    public static var coralGradientStart: Color = Color(red: 255 / 255, green: 108 / 255, blue: 80 / 255)
    public static var coralGradientEnd: Color = Color(red: 255 / 255, green: 72 / 255, blue: 60 / 255)
    public static var notificationRed: Color = Color(red: 235 / 255, green: 55 / 255, blue: 55 / 255)
    public static var activeBadgeGreen: Color = Color(red: 190 / 255, green: 235 / 255, blue: 200 / 255)
    public static var activePillBackground: Color = Color(red: 228 / 255, green: 232 / 255, blue: 238 / 255)
}

// Main outings list screen
struct OutingsListView: View {
    var onOpenMap: (() -> Void)? = nil
    var onOpenMapToSpot: ((ExploreSpotDTO) -> Void)? = nil
    var onSwitchToMemories: (() -> Void)? = nil
    
    @State private var net = NetworkManager.shared
    @State private var showingCreateSheet = false
    @State private var showingAllOutingsSheet = false
    @State private var showingExploreAllSheet = false
    @State private var selectedMemoryForDetails: MemoryDTO? = nil
    @State private var selectedSpotForOuting: ExploreSpotDTO? = nil
    @State private var showingAlertsSheet = false
    
    private var currentUserId: String? {
        AuthManager.shared.currentUser?.id
    }
    
    private var currentUserName: String? {
        AuthManager.shared.currentUser?.fullName
    }
    
    // Confirmed Outings: Host/Creator OR where user accepted the invite ('Going' or 'Maybe')
    private var confirmedOutings: [OutingDTO] {
        net.outings.filter { $0.isConfirmed(forUser: currentUserId, userName: currentUserName) }
    }
    
    // Filtered lists for only active and upcoming outings
    private var activeOutings: [OutingDTO] {
        confirmedOutings.filter { ($0.isCurrentlyActive || $0.isToday) && !$0.isCompleted }
    }
    
    private var allUpcoming: [OutingDTO] {
        let activeIds = Set(activeOutings.map { $0.id })
        return confirmedOutings
            .filter { $0.isUpcoming && !$0.isCompleted && !activeIds.contains($0.id) }
            .sorted { a, b in
                // Outings with unseen activity float to the front, same "what's new" count that
                // shows as the red badge on their cards — see OutingDTO.updateBadgeCount.
                if a.updateBadgeCount != b.updateBadgeCount {
                    return a.updateBadgeCount > b.updateBadgeCount
                }
                return a.parsedDate < b.parsedDate
            }
    }

    private var heroOuting: OutingDTO? {
        if let active = activeOutings.first {
            return active
        }
        return allUpcoming.first
    }

    private var upcomingOutingsSorted: [OutingDTO] {
        guard let hero = heroOuting else { return allUpcoming }
        return allUpcoming.filter { $0.id != hero.id }
    }
    
    private var unreadAlertsCount: Int {
        let pendingOutings = net.outings.filter { $0.isPendingInvite(forUser: currentUserId, userName: currentUserName) }.count
        let pendingCrews = net.crews.filter { $0.isPendingInvite(forUser: currentUserId) }.count
        return pendingOutings + pendingCrews
    }
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: OutingsHomeConfig.sectionSpacing) {
                    
                    // Outings main header view
                    headerView
                        .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
                        .padding(.top, OutingsHomeConfig.headerTopPadding)
                    
                    // Section for "Your outings" and the hero card
                    yourOutingsHeroSection
                        .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
                        .padding(.top, OutingsHomeConfig.headerToHeroSpacing - OutingsHomeConfig.sectionSpacing)
                    
                    // Section for upcoming outings slider if extra outings exist
                    if !upcomingOutingsSorted.isEmpty {
                        upcomingOutingsSection
                    }
                    
                    // Section for exploring nearby recommendations
                    exploreSection
                    
                    // Section for memories from your circle (friends)
                    if !net.memories.isEmpty {
                        fromYourCircleSection
                    }
                }
                .padding(.bottom, OutingsHomeConfig.screenBottomPadding)
            }
            .refreshable {
                await NetworkManager.shared.syncIfNeeded(includeFullSync: true)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .sheet(isPresented: $showingCreateSheet) {
                if let spot = selectedSpotForOuting {
                    CreateOutingView(
                        initialTitle: "Hangout at \(spot.name)",
                        initialVenue: spot.name,
                        initialCategory: spot.category,
                        initialImageUrl: spot.image_url
                    )
                } else {
                    CreateOutingView()
                }
            }
            .sheet(isPresented: $showingAllOutingsSheet) {
                AllOutingsModalView()
            }
            .sheet(isPresented: $showingExploreAllSheet) {
                ExploreAllPlacesSheet(
                    onSelectSpotForMap: { spot in
                        showingExploreAllSheet = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            onOpenMapToSpot?(spot)
                        }
                    },
                    onCreateOutingForSpot: { spot in
                        showingExploreAllSheet = false
                        selectedSpotForOuting = spot
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            showingCreateSheet = true
                        }
                    }
                )
            }
            .sheet(isPresented: $showingAlertsSheet) {
                AlertsView()
            }
            .sheet(item: $selectedMemoryForDetails) { memory in
                FriendCircleMemoryDetailSheet(
                    memory: memory,
                    onOpenMapToPlace: { place in
                        selectedMemoryForDetails = nil
                        let spot = ExploreSpotDTO(
                            id: place.id,
                            name: place.name,
                            category: place.category,
                            rating: place.rating ?? 0,
                            icon: "mappin.circle.fill",
                            image_url: place.image_url,
                            gradient_start: "#FF6542",
                            gradient_end: "#FF855D",
                            latitude: 30.2982,
                            longitude: 78.0772
                        )
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            onOpenMapToSpot?(spot)
                        }
                    }
                )
            }
            .task {
                await NetworkManager.shared.fetchOutings()
                await NetworkManager.shared.fetchMemories()
                await NetworkManager.shared.fetchExploreSpots()
            }
        }
    }
    
    // View for the top header area
        private var headerView: some View {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: OutingsHomeConfig.headerTitleSubtitleSpacing) {
                    Text("Outings")
                        .font(.system(size: OutingsHomeConfig.headlineFontSize, weight: .bold, design: .rounded))
                        .tracking(OutingsHomeConfig.headlineTracking)
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("WANDER TOGETHER")
                        .font(.system(size: OutingsHomeConfig.subtitleFontSize, weight: .bold, design: .rounded))
                        .tracking(OutingsHomeConfig.subtitleTracking)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                
                Spacer()
                
                HStack(spacing: 10) {
                    // Glass circular alerts bell button
                    Button {
                        showingAlertsSheet = true
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Color(hex: "1F2937"))
                            
                            if unreadAlertsCount > 0 {
                                Circle()
                                    .fill(OutingsHomeConfig.brandCoral)
                                    .frame(width: 8, height: 8)
                                    .offset(x: 4, y: -3)
                            }
                        }
                        .frame(width: 44, height: 44)
                        .background(Color.white)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.06), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                    
                    // Separate Coral "+" Circle Button
                    Button {
                        selectedSpotForOuting = nil
                        showingCreateSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(
                                LinearGradient(
                                    colors: [OutingsHomeConfig.coralGradientStart, OutingsHomeConfig.coralGradientEnd],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                in: Circle()
                            )
                            .shadow(color: OutingsHomeConfig.brandCoral.opacity(0.35), radius: 8, y: 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    
    
    
    // Section displaying your outings and hero card
    private var yourOutingsHeroSection: some View {
        VStack(alignment: .leading, spacing: OutingsHomeConfig.sectionHeaderToCardSpacing) {
            // Section Header
            HStack {
                Text("Your outings")
                    .font(.system(size: OutingsHomeConfig.sectionTitleFontSize, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                
                Spacer()
            }
            
            // Hero Card Content
            if let hero = heroOuting {
                NavigationLink(destination: OutingDetailView(outingId: hero.id)) {
                    HeroCardView(outing: hero)
                }
                .buttonStyle(.plain)
            } else {
                emptyHeroCard
            }
        }
    }
    
    // Empty state card for when there are no outings
    private var emptyHeroCard: some View {
        Button {
            selectedSpotForOuting = nil
            showingCreateSheet = true
        } label: {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: OutingsHomeConfig.heroCardCornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 28/255, green: 32/255, blue: 38/255), Color(red: 18/255, green: 20/255, blue: 24/255)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: OutingsHomeConfig.heroCardHeight)
                    .shadow(color: Color.black.opacity(0.12), radius: 14, y: 6)
                
                VStack(alignment: .leading, spacing: 0) {
                    // Top icon
                    Image(systemName: "sparkles")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(OutingsHomeConfig.brandCoral)
                    
                    Spacer()
                    
                    Text("Plan Your Next Outing")
                        .font(.system(size: OutingsHomeConfig.heroTitleFontSize, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.leading)
                    
                    Spacer().frame(height: 6)
                    
                    Text("Tap to invite friends, vote on spots, and wander together.")
                        .font(.system(size: OutingsHomeConfig.heroInfoFontSize + 1, weight: .medium))
                        .foregroundColor(.white.opacity(0.65))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(OutingsHomeConfig.heroCardInnerPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity)
            .frame(height: OutingsHomeConfig.heroCardHeight)
            .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.heroCardCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    // Section showing upcoming outings in a horizontal slider
    private var upcomingOutingsSection: some View {
        VStack(alignment: .leading, spacing: OutingsHomeConfig.sectionHeaderToCardSpacing) {
            HStack {
                Text("Upcoming Outings")
                    .font(.system(size: OutingsHomeConfig.sectionTitleFontSize, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                
                Spacer()
                
                Button {
                    showingAllOutingsSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Text("View all")
                        Image(systemName: "arrow.right")
                    }
                    .font(.system(size: OutingsHomeConfig.sectionLinkFontSize, weight: .semibold))
                    .foregroundColor(OutingsHomeConfig.brandCoral)
                }
            }
            .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OutingsHomeConfig.cardToCardSpacing) {
                    ForEach(upcomingOutingsSorted) { outing in
                        NavigationLink(destination: OutingDetailView(outingId: outing.id)) {
                            UpcomingOutingCard(outing: outing, pendingCount: outing.updateBadgeCount)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 10)
                .padding(.bottom, 12)
                .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            }
            .padding(.top, -10)
            .padding(.bottom, -12)
        }
    }
    
    // Section for exploring curated spots from the database
    private var exploreSection: some View {
        VStack(alignment: .leading, spacing: OutingsHomeConfig.sectionHeaderToCardSpacing) {
            HStack {
                Text("Explore")
                    .font(.system(size: OutingsHomeConfig.sectionTitleFontSize, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                
                Spacer()
                
                Button {
                    showingExploreAllSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Text("Explore all")
                        Image(systemName: "arrow.right")
                    }
                    .font(.system(size: OutingsHomeConfig.sectionLinkFontSize, weight: .semibold))
                    .foregroundColor(OutingsHomeConfig.brandCoral)
                }
            }
            .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OutingsHomeConfig.cardToCardSpacing) {
                    ForEach(net.exploreSpots) { spot in
                        Button {
                            // Opens Map centered on this restaurant/spot with live route
                            onOpenMapToSpot?(spot)
                        } label: {
                            ExploreSpotCard(spot: spot)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            }
        }
    }
    
    // Section to display memories shared by friends
    private var fromYourCircleSection: some View {
        VStack(alignment: .leading, spacing: OutingsHomeConfig.sectionHeaderToCardSpacing) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("From your circle")
                        .font(.system(size: OutingsHomeConfig.sectionTitleFontSize, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text("Public outings shared by friends & mutuals")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(OutingTheme.secondaryText)
                }
                
                Spacer()
                
                Button {
                    onSwitchToMemories?()
                } label: {
                    HStack(spacing: 4) {
                        Text("View all")
                        Image(systemName: "arrow.right")
                    }
                    .font(.system(size: OutingsHomeConfig.sectionLinkFontSize, weight: .semibold))
                    .foregroundColor(OutingsHomeConfig.brandCoral)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OutingsHomeConfig.cardToCardSpacing) {
                    ForEach(net.memories.prefix(6)) { memory in
                        Button {
                            selectedMemoryForDetails = memory
                        } label: {
                            CircleMemoryCard(memory: memory)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, OutingsHomeConfig.screenHorizontalPadding)
            }
        }
    }
}

// Hero card view component matching the design
struct HeroCardView: View {
    let outing: OutingDTO

    // Same shared calculation the rest of the app's cards use — see OutingDTO.updateBadgeCount.
    // This used to be its own separate count here (unvoted cards only, no messages, never
    // cleared by viewing), which is why the hero card's badge used to disagree with the number
    // shown on the same outing's card elsewhere.
    private var pendingCount: Int {
        outing.updateBadgeCount
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Background: Remote Cached Image from Backend or Cinematic Fallback
            if let imgUrl = outing.image_url, !imgUrl.isEmpty {
                CachedRemoteImage(urlString: imgUrl) {
                    heroDefaultDarkBackground
                }
                .frame(maxWidth: .infinity)
                .frame(height: OutingsHomeConfig.heroCardHeight)
                .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.heroCardCornerRadius, style: .continuous))
                
                // Dark Moody Scrim Gradient so text is sharp & readable
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.30),
                        Color.black.opacity(0.55),
                        Color.black.opacity(0.88)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.heroCardCornerRadius, style: .continuous))
                .frame(maxWidth: .infinity)
                .frame(height: OutingsHomeConfig.heroCardHeight)
            } else {
                heroDefaultDarkBackground
            }
            
            // Content Layout
            VStack(alignment: .leading, spacing: 0) {
                // Top Row: Clean subtle "Active" status & Red Notification Badge
                HStack(alignment: .center) {
                    if outing.isCurrentlyActive || outing.isToday {
                        Text("Active")
                            .font(.system(size: OutingsHomeConfig.heroStatusFontSize, weight: .semibold))
                            .foregroundColor(OutingsHomeConfig.activeBadgeGreen)
                    } else {
                        Text("⏳ Starts Soon")
                            .font(.system(size: OutingsHomeConfig.heroStatusFontSize, weight: .semibold))
                            .foregroundColor(Color.orange.opacity(0.95))
                    }
                    
                    Spacer()
                    
                    // Red Notification Pill
                    if pendingCount > 0 {
                        Text("\(pendingCount)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, pendingCount > 9 ? 6 : 0)
                            .frame(minWidth: OutingsHomeConfig.heroBadgeSize)
                            .frame(height: OutingsHomeConfig.heroBadgeSize)
                            .background(OutingsHomeConfig.notificationRed)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                            .shadow(color: Color.black.opacity(0.35), radius: 4, y: 2)
                    }
                }
                
                Spacer()
                
                // Outing Headline Title
                Text(outing.title)
                    .font(.system(size: OutingsHomeConfig.heroTitleFontSize, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .shadow(color: Color.black.opacity(0.6), radius: 3, y: 1)
                
                Spacer().frame(height: OutingsHomeConfig.heroTitleToAvatarsSpacing)
                
                // Overlapping Avatars Row
                HStack(spacing: OutingsHomeConfig.heroAvatarOverlap) {
                    if !outing.rsvps.isEmpty {
                        ForEach(outing.rsvps.prefix(4)) { rsvp in
                            UserAvatarBubble(name: rsvp.user_name, size: OutingsHomeConfig.heroAvatarSize)
                        }
                        if outing.rsvps.count > 4 {
                            ZStack {
                                Circle()
                                    .fill(Color(red: 45/255, green: 45/255, blue: 50/255))
                                    .frame(width: OutingsHomeConfig.heroAvatarSize, height: OutingsHomeConfig.heroAvatarSize)
                                    .overlay(Circle().stroke(Color.white.opacity(0.8), lineWidth: 1.5))
                                Text("+\(outing.rsvps.count - 4)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                    } else {
                        UserAvatarBubble(name: "You", size: OutingsHomeConfig.heroAvatarSize)
                    }
                }
                
                Spacer().frame(height: OutingsHomeConfig.heroAvatarsToDetailsSpacing)
                
                // Footer: Date and Venue Details
                VStack(alignment: .leading, spacing: OutingsHomeConfig.heroDetailsLineSpacing) {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar")
                            .font(.system(size: 11, weight: .semibold))
                        Text(outing.parsedDate.formatted(.dateTime.day().month(.abbreviated).hour().minute()))
                            .font(.system(size: OutingsHomeConfig.heroInfoFontSize, weight: .semibold))
                    }
                    .foregroundColor(.white.opacity(0.9))
                    
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Venue:")
                            .font(.system(size: OutingsHomeConfig.heroInfoFontSize, weight: .bold))
                        Text(outing.venue_name.isEmpty ? "Deciding Together" : outing.venue_name)
                            .font(.system(size: OutingsHomeConfig.heroInfoFontSize, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(.white.opacity(0.85))
                }
            }
            .padding(OutingsHomeConfig.heroCardInnerPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .frame(height: OutingsHomeConfig.heroCardHeight)
        .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.heroCardCornerRadius, style: .continuous))
        .shadow(color: Color.black.opacity(0.18), radius: 16, y: 8)
    }
    
    private var heroDefaultDarkBackground: some View {
        RoundedRectangle(cornerRadius: OutingsHomeConfig.heroCardCornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 32 / 255, green: 42 / 255, blue: 34 / 255),
                        Color(red: 20 / 255, green: 26 / 255, blue: 24 / 255),
                        Color(red: 12 / 255, green: 15 / 255, blue: 14 / 255)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(height: OutingsHomeConfig.heroCardHeight)
            .overlay(
                RadialGradient(
                    colors: [Color.green.opacity(0.18), Color.clear],
                    center: .topTrailing,
                    startRadius: 10,
                    endRadius: 200
                )
                .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.heroCardCornerRadius, style: .continuous))
            )
    }
}

// Card view for upcoming outings in the slider
// Bottom-left panel shape for UpcomingOutingCard: tall on the left (holding avatars + date),
// flat for roughly the first half of the width, then curving smoothly down to a short sliver
// on the right — not a straight-across rectangle. Matches the hand-drawn sketch exactly.
struct AngledBottomPanel: Shape {
    func path(in rect: CGRect) -> Path {
        let leftHeight = rect.height * 0.40
        let rightHeight = rect.height * 0.15
        let flatUntilX = rect.width * 0.45
        let topLeftY = rect.height - leftHeight
        let topRightY = rect.height - rightHeight

        var path = Path()
        path.move(to: CGPoint(x: 0, y: topLeftY))
        path.addLine(to: CGPoint(x: flatUntilX, y: topLeftY))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: topRightY),
            control: CGPoint(x: rect.width * 0.80, y: topLeftY)
        )
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct UpcomingOutingCard: View {
    let outing: OutingDTO
    let pendingCount: Int
    
    // Same "coral gradient" used as the fallback when the outing has no cover photo, matching
    // the card's previous always-on look so an outing with no photo doesn't look broken.
    private var coralFallback: some View {
        LinearGradient(
            colors: [OutingsHomeConfig.coralGradientStart, OutingsHomeConfig.coralGradientEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // A real iOS-style "glass" panel anchored to the bottom-left of the card — tall on the left
    // (where the avatars + date sit), flat for a bit, then curving down to a short sliver on
    // the right. This isn't a translucent material laid over the photo: it's a second copy of
    // the SAME photo, heavily blurred, clipped to the panel's shape — exactly like iOS's own
    // glass effect, where what you see through the glass is a blurred version of what's behind
    // it. A thin white edge + soft highlight give it the glass sheen/rim light.
    private func bottomPanel(imageURL: String?) -> some View {
        ZStack {
            if let imageURL, !imageURL.isEmpty {
                CachedRemoteImage(urlString: imageURL) {
                    coralFallback
                }
                .frame(width: OutingsHomeConfig.upcomingCardWidth, height: OutingsHomeConfig.upcomingCardHeight)
                .blur(radius: 22)
            } else {
                coralFallback
                    .frame(width: OutingsHomeConfig.upcomingCardWidth, height: OutingsHomeConfig.upcomingCardHeight)
                    .blur(radius: 22)
            }

            // A touch of real glass "fogging" on top of the blurred photo, and a soft diagonal
            // highlight near the top edge for the glass sheen.
            Color.white.opacity(0.10)
            LinearGradient(
                colors: [Color.white.opacity(0.18), Color.clear],
                startPoint: .top,
                endPoint: .center
            )
        }
        .clipShape(AngledBottomPanel())
        .overlay(
            AngledBottomPanel()
                .stroke(Color.white.opacity(0.35), lineWidth: 1)
        )
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Real cover photo when the outing has one (matches HeroCardView), coral gradient
            // only as a fallback — this used to always be solid orange regardless of the
            // outing's actual theme/photo, which is the "orange preview" bug.
            Group {
                if let imgUrl = outing.image_url, !imgUrl.isEmpty {
                    CachedRemoteImage(urlString: imgUrl) {
                        coralFallback
                    }
                    .frame(width: OutingsHomeConfig.upcomingCardWidth, height: OutingsHomeConfig.upcomingCardHeight)
                    .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.upcomingCardCornerRadius, style: .continuous))

                    bottomPanel(imageURL: imgUrl)
                        .frame(width: OutingsHomeConfig.upcomingCardWidth, height: OutingsHomeConfig.upcomingCardHeight)
                        .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.upcomingCardCornerRadius, style: .continuous))
                } else {
                    coralFallback
                        .frame(width: OutingsHomeConfig.upcomingCardWidth, height: OutingsHomeConfig.upcomingCardHeight)
                        .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.upcomingCardCornerRadius, style: .continuous))

                    bottomPanel(imageURL: nil)
                        .frame(width: OutingsHomeConfig.upcomingCardWidth, height: OutingsHomeConfig.upcomingCardHeight)
                        .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.upcomingCardCornerRadius, style: .continuous))
                }
            }

            // Content
            VStack(alignment: .leading, spacing: 0) {
                // Title
                Text(outing.title)
                    .font(.system(size: OutingsHomeConfig.upcomingTitleFontSize, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, 28)
                    // Sits directly on the clear photo now (no panel behind it up here), so a
                    // soft shadow keeps it readable over a bright photo.
                    .shadow(color: Color.black.opacity(0.5), radius: 4, y: 1)
                
                Spacer()
                
                // Overlapping Avatars
                HStack(spacing: OutingsHomeConfig.upcomingAvatarOverlap) {
                    if !outing.rsvps.isEmpty {
                        ForEach(outing.rsvps.prefix(3)) { rsvp in
                            UserAvatarBubble(name: rsvp.user_name, size: OutingsHomeConfig.upcomingAvatarSize)
                        }
                    } else {
                        UserAvatarBubble(name: "You", size: OutingsHomeConfig.upcomingAvatarSize)
                    }
                }
                
                Spacer().frame(height: 8)
                
                // Date — show event date, not creation date
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                        .font(.system(size: 9, weight: .semibold))
                    Text(outing.parsedDate.formatted(.dateTime.day().month(.abbreviated).year()))
                        .font(.system(size: OutingsHomeConfig.upcomingDateFontSize, weight: .semibold))
                }
                .foregroundColor(.white.opacity(0.92))
            }
            .padding(.horizontal, OutingsHomeConfig.upcomingCardInnerPadding)
            .padding(.top, OutingsHomeConfig.upcomingCardInnerPadding)
            // Smaller bottom inset than the other edges so the avatars + date sit lower,
            // closer to the card's bottom edge, matching the now-smaller orange panel.
            .padding(.bottom, 6)
            .frame(width: OutingsHomeConfig.upcomingCardWidth, height: OutingsHomeConfig.upcomingCardHeight, alignment: .leading)
            
            // Red Notification Badge floating on top-right edge (half inside, half outside)
            if pendingCount > 0 {
                Text("\(pendingCount)")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, pendingCount > 9 ? 6 : 0)
                    .frame(minWidth: OutingsHomeConfig.upcomingBadgeSize)
                    .frame(height: OutingsHomeConfig.upcomingBadgeSize)
                    .background(OutingsHomeConfig.notificationRed)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white, lineWidth: 2))
                    .shadow(color: Color.black.opacity(0.32), radius: 4, x: 0, y: 2)
                    .offset(x: 7, y: -7)
            }
        }
    }
}

// View for displaying explore spots with cached images
struct ExploreSpotCard: View {
    let spot: ExploreSpotDTO
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Dynamic Cached Image from Backend or Ambient Gradient
            if let imgUrl = spot.image_url, !imgUrl.isEmpty {
                CachedRemoteImage(urlString: imgUrl) {
                    fallbackGradient
                }
                .frame(width: OutingsHomeConfig.exploreCardWidth, height: OutingsHomeConfig.exploreCardHeight)
                .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.exploreCardCornerRadius, style: .continuous))
                
                // Gradient Scrim
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.65), Color.black.opacity(0.90)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.exploreCardCornerRadius, style: .continuous))
                .frame(width: OutingsHomeConfig.exploreCardWidth, height: OutingsHomeConfig.exploreCardHeight)
            } else {
                fallbackGradient
            }
            
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Image(systemName: spot.iconName)
                        .font(.system(size: 9, weight: .bold))
                    Text(spot.category.uppercased())
                        .font(.system(size: OutingsHomeConfig.exploreCategoryFontSize, weight: .bold))
                        .lineLimit(1)
                }
                .foregroundColor(.white.opacity(0.85))
                
                Text(spot.name)
                    .font(.system(size: OutingsHomeConfig.exploreTitleFontSize, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                
                HStack(spacing: 3) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.yellow)
                    Text(String(format: "%.1f", spot.rating))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                }
            }
            .padding(OutingsHomeConfig.exploreCardInnerPadding)
            .frame(width: OutingsHomeConfig.exploreCardWidth, alignment: .leading)
        }
        .frame(width: OutingsHomeConfig.exploreCardWidth, height: OutingsHomeConfig.exploreCardHeight)
        .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.exploreCardCornerRadius, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 8, y: 4)
    }
    
    private var fallbackGradient: some View {
        RoundedRectangle(cornerRadius: OutingsHomeConfig.exploreCardCornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [spot.startColor, spot.endColor],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: OutingsHomeConfig.exploreCardWidth, height: OutingsHomeConfig.exploreCardHeight)
            .overlay(
                Image(systemName: spot.iconName)
                    .font(.system(size: 64))
                    .foregroundColor(.white.opacity(0.08))
                    .offset(x: 35, y: -20)
            )
    }
}

// Card view for friend memories with server images
struct CircleMemoryCard: View {
    let memory: MemoryDTO
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let uiImage = memory.uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: OutingsHomeConfig.circleCardWidth, height: OutingsHomeConfig.circleCardHeight)
                    .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.circleCardCornerRadius, style: .continuous))
            } else if let imgUrl = memory.image_url, !imgUrl.isEmpty {
                CachedRemoteImage(urlString: imgUrl, cacheKey: memory.id) {
                    fallbackMemoryGradient
                }
                .frame(width: OutingsHomeConfig.circleCardWidth, height: OutingsHomeConfig.circleCardHeight)
                .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.circleCardCornerRadius, style: .continuous))
            } else {
                fallbackMemoryGradient
            }
            
            // Dark Gradient Scrim
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.70)],
                startPoint: .center,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.circleCardCornerRadius, style: .continuous))
            .frame(width: OutingsHomeConfig.circleCardWidth, height: OutingsHomeConfig.circleCardHeight)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(OutingsHomeConfig.brandCoral)
                        .frame(width: 18, height: 18)
                        .overlay(
                            Text(String(memory.user_name.prefix(1)))
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                        )
                    
                    Text(memory.user_name)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                
                if !memory.caption.isEmpty {
                    Text(memory.caption)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                        .lineLimit(1)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(OutingsHomeConfig.circleCardInnerPadding)
            .frame(width: OutingsHomeConfig.circleCardWidth, alignment: .leading)
        }
        .frame(width: OutingsHomeConfig.circleCardWidth, height: OutingsHomeConfig.circleCardHeight)
        .clipShape(RoundedRectangle(cornerRadius: OutingsHomeConfig.circleCardCornerRadius, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 8, y: 4)
    }
    
    private var fallbackMemoryGradient: some View {
        RoundedRectangle(cornerRadius: OutingsHomeConfig.circleCardCornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(red: 45/255, green: 50/255, blue: 65/255), Color(red: 20/255, green: 25/255, blue: 35/255)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: OutingsHomeConfig.circleCardWidth, height: OutingsHomeConfig.circleCardHeight)
    }
}

// Helper view for user avatar bubbles
struct UserAvatarBubble: View {
    let name: String
    let size: CGFloat
    
    var body: some View {
        ZStack {
            Circle()
                .fill(colorForUser(name))
                .frame(width: size, height: size)
                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                .shadow(color: Color.black.opacity(0.15), radius: 3, y: 1)
            
            Text(String(name.prefix(1)).uppercased())
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundColor(.white)
        }
    }
    
    private func colorForUser(_ name: String) -> Color {
        let colors: [Color] = [
            Color(red: 255/255, green: 100/255, blue: 51/255),
            Color.blue,
            Color.purple,
            Color.teal,
            Color.indigo,
            Color.pink,
            Color.orange
        ]
        let hash = abs(name.hashValue)
        return colors[hash % colors.count]
    }
}

// Modal view for "View All" outings with filters
struct AllOutingsModalView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var net = NetworkManager.shared

    private var currentUserId: String? {
        AuthManager.shared.currentUser?.id
    }

    private var currentUserName: String? {
        AuthManager.shared.currentUser?.fullName
    }

    private var confirmedOutings: [OutingDTO] {
        net.outings.filter { $0.isConfirmed(forUser: currentUserId, userName: currentUserName) }
    }

    // Upcoming-only (today included, same as the home screen's definition), soonest first —
    // no more All/Today/Upcoming filter pills, since this sheet is specifically "what's coming
    // up," not a general outings browser. Outings already underway (isCurrentlyActive) are
    // excluded too — they belong to the "Active" section on the home screen, not here.
    private var upcomingOutings: [OutingDTO] {
        confirmedOutings
            .filter { $0.isUpcoming && !$0.isCompleted && !$0.isCurrentlyActive }
            .sorted { $0.parsedDate < $1.parsedDate }
    }

    private var heroOuting: OutingDTO? {
        upcomingOutings.first
    }

    private var restOfOutings: [OutingDTO] {
        guard let hero = heroOuting else { return [] }
        return upcomingOutings.filter { $0.id != hero.id }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if upcomingOutings.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "calendar.badge.exclamationmark")
                                .font(.system(size: 40))
                                .foregroundColor(.secondary)
                            Text("No upcoming outings yet")
                                .font(.headline)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                    } else {
                        // Soonest upcoming outing (today's, if there is one) as the big featured
                        // card — same component as the home screen's hero card.
                        if let hero = heroOuting {
                            NavigationLink(destination: OutingDetailView(outingId: hero.id)) {
                                HeroCardView(outing: hero)
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal)
                            .padding(.top, 10)
                        }

                        if !restOfOutings.isEmpty {
                            LazyVStack(spacing: 14) {
                                ForEach(restOfOutings) { outing in
                                    NavigationLink(destination: OutingDetailView(outingId: outing.id)) {
                                        OutingCardView(outing: outing)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }
                .padding(.bottom, 30)
            }
            .navigationTitle("Upcoming Outings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.headline)
                    .foregroundColor(OutingsHomeConfig.brandCoral)
                }
            }
        }
    }
}

// Sheet for exploring all places and restaurants
struct ExploreAllPlacesSheet: View {
    var onSelectSpotForMap: ((ExploreSpotDTO) -> Void)? = nil
    var onCreateOutingForSpot: ((ExploreSpotDTO) -> Void)? = nil
    
    @Environment(\.dismiss) private var dismiss
    private let net = NetworkManager.shared
    
    @State private var searchText: String = ""
    @State private var selectedCategory: ExploreCategoryFilter = .all
    
    enum ExploreCategoryFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case cafes = "☕ Cafes"
        case dining = "🍽️ Dining"
        case entertainment = "🎬 Fun & Movies"
        case scenic = "🌄 Scenic & Spots"
        
        var id: String { rawValue }
    }
    
    var filteredSpots: [ExploreSpotDTO] {
        net.exploreSpots.filter { spot in
            let matchesCategory: Bool
            switch selectedCategory {
            case .all:
                matchesCategory = true
            case .cafes:
                let cat = spot.category.lowercased()
                matchesCategory = cat.contains("cafe") || cat.contains("coffee") || cat.contains("bakery") || cat.contains("roastery")
            case .dining:
                let cat = spot.category.lowercased()
                matchesCategory = cat.contains("dining") || cat.contains("bistro") || cat.contains("grill") || cat.contains("food") || cat.contains("gastropub") || cat.contains("pizzeria") || cat.contains("kitchen")
            case .entertainment:
                let cat = spot.category.lowercased()
                matchesCategory = cat.contains("entertainment") || cat.contains("cinema") || cat.contains("movie") || cat.contains("imax")
            case .scenic:
                let cat = spot.category.lowercased()
                matchesCategory = cat.contains("scenic") || cat.contains("lookout") || cat.contains("trail") || cat.contains("adventure") || cat.contains("trek") || cat.contains("resort")
            }
            
            if !matchesCategory { return false }
            
            let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
            if query.isEmpty { return true }
            return spot.name.lowercased().contains(query) || spot.category.lowercased().contains(query)
        }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Header Subtitle
                    Text("Curated restaurants, cafes, viewpoints, and hangout spots.")
                        .font(.footnote)
                        .foregroundColor(OutingTheme.secondaryText)
                        .padding(.horizontal)
                        .padding(.top, 4)
                    
                    // Search Bar
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(OutingTheme.secondaryText)
                        TextField("Search places, cafes, dining...", text: $searchText)
                            .font(.subheadline)
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(OutingTheme.secondaryText)
                            }
                        }
                    }
                    .padding(12)
                    .background(OutingTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.horizontal)
                    
                    // Category Filter Pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ExploreCategoryFilter.allCases) { filter in
                                Button {
                                    withAnimation(.spring(response: 0.3)) {
                                        selectedCategory = filter
                                    }
                                } label: {
                                    Text(filter.rawValue)
                                        .font(.caption.bold())
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(
                                            selectedCategory == filter
                                            ? OutingsHomeConfig.brandCoral
                                            : OutingTheme.cardBackground
                                        )
                                        .foregroundColor(
                                            selectedCategory == filter
                                            ? .white
                                            : OutingTheme.primaryText
                                        )
                                        .clipShape(Capsule())
                                        .shadow(color: Color.black.opacity(0.06), radius: 4, y: 2)
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    // Spots List
                    if filteredSpots.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "fork.knife.circle")
                                .font(.system(size: 44))
                                .foregroundColor(OutingTheme.secondaryText.opacity(0.6))
                            Text("No places found")
                                .font(.headline)
                                .foregroundColor(OutingTheme.primaryText)
                            Text("Try searching for another place or category")
                                .font(.caption)
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 50)
                    } else {
                        LazyVStack(spacing: 18) {
                            ForEach(filteredSpots) { spot in
                                ExplorePlaceRowCard(
                                    spot: spot,
                                    onViewOnMap: {
                                        onSelectSpotForMap?(spot)
                                    },
                                    onPlanOuting: {
                                        onCreateOutingForSpot?(spot)
                                    }
                                )
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.bottom, 40)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("Explore Places")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // Matches the circular-chip close/back button used elsewhere in the app
                    // (e.g. the Alerts screen) instead of a bare xmark.circle.fill symbol, which
                    // looked thin and out of place next to native iOS sheet chrome.
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                            .frame(width: 30, height: 30)
                            .background(Color(.systemGray5))
                            .clipShape(Circle())
                    }
                }
            }
        }
    }
}

// Row card for an explore place
struct ExplorePlaceRowCard: View {
    let spot: ExploreSpotDTO
    var onViewOnMap: () -> Void
    var onPlanOuting: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Hero Photo with Overlay Badges
            ZStack(alignment: .topLeading) {
                if let img = spot.image_url, !img.isEmpty {
                    CachedRemoteImage(urlString: img) {
                        LinearGradient(
                            colors: [spot.startColor, spot.endColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                    .frame(height: 175)
                    .frame(maxWidth: .infinity)
                    .clipped()
                } else {
                    LinearGradient(
                        colors: [spot.startColor, spot.endColor],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(height: 175)
                    .overlay(
                        Image(systemName: spot.iconName)
                            .font(.system(size: 40))
                            .foregroundColor(.white.opacity(0.6))
                    )
                }
                
                // Top Left Category Badge
                HStack(spacing: 4) {
                    Image(systemName: spot.iconName)
                        .font(.system(size: 10, weight: .bold))
                    Text(spot.category.uppercased())
                        .font(.system(size: 10, weight: .black))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.black.opacity(0.75))
                .clipShape(Capsule())
                .padding(12)
                
                // Top Right Rating Badge
                VStack {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.yellow)
                        Text(String(format: "%.1f", spot.rating))
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.75))
                    .clipShape(Capsule())
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(12)
            }
            
            // Bottom Info & Action Buttons
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(spot.name)
                        .font(.headline.bold())
                        .foregroundColor(OutingTheme.primaryText)
                        .lineLimit(1)
                    
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.caption2)
                            .foregroundColor(OutingsHomeConfig.brandCoral)
                        Text(spot.category)
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                }
                
                // Action Buttons Row
                HStack(spacing: 10) {
                    Button {
                        onViewOnMap()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "map.fill")
                            Text("View on Map")
                        }
                        .font(.subheadline.bold())
                        .foregroundColor(OutingsHomeConfig.brandCoral)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(OutingsHomeConfig.brandCoral.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    
                    Button {
                        onPlanOuting()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                            Text("Plan Outing")
                        }
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(
                                colors: [OutingsHomeConfig.coralGradientStart, OutingsHomeConfig.coralGradientEnd],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .padding(14)
            .background(OutingTheme.cardBackground)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.08), radius: 10, y: 4)
    }
}

// Detail sheet for friend circle memories with map and add-to-outing
struct FriendCircleMemoryDetailSheet: View {
    let memory: MemoryDTO
    var onOpenMapToPlace: ((SharedPlaceItemDTO) -> Void)? = nil
    
    @Environment(\.dismiss) private var dismiss
    private let net = NetworkManager.shared
    
    @State private var memoryPlaces: SharedMemoryPlacesDTO? = nil
    @State private var isLoading = true
    @State private var spotToAddToOuting: ExploreSpotDTO? = nil
    
    private var baseCoord: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: 30.2982, longitude: 78.0772)
    }
    
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 30.2982, longitude: 78.0772),
            span: MKCoordinateSpan(latitudeDelta: 0.024, longitudeDelta: 0.024)
        )
    )
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    
                    // Hero photo section for the friend memory detail
                    heroPhotoSection
                    
                    // Header section for the outing
                    outingHeaderSection
                        .padding(.horizontal)
                    
                    // 2D map window section for the outing places
                    mapSnippetSection
                        .padding(.horizontal)
                    
                    // Section listing final places visited
                    placesVisitedSection
                        .padding(.horizontal)
                }
                .padding(.bottom, 40)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("Shared Outing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(OutingTheme.secondaryText)
                    }
                }
            }
            .task {
                await loadPlaces()
            }
            .sheet(item: $spotToAddToOuting) { spot in
                AddSpotToOutingSheet(spot: spot)
            }
        }
    }
    
    private func loadPlaces() async {
        if let fetched = await net.fetchMemoryPlaces(memoryId: memory.id) {
            await MainActor.run {
                self.memoryPlaces = fetched
                self.isLoading = false
            }
            return
        }
        
        // Fallback to local outing cache if offline
        await MainActor.run {
            let matchedOuting = net.outings.first(where: { $0.id == memory.outing_id })
            let title = matchedOuting?.title ?? "Friend's Outing"
            let venue = matchedOuting?.venue_name.isEmpty == false ? matchedOuting!.venue_name : "Shared place"
            let cat = matchedOuting?.venue_category ?? "Hangout"
            let addr = matchedOuting?.venue_address ?? ""
            let date = matchedOuting?.event_date ?? memory.created_at
            
            var places: [SharedPlaceItemDTO] = []
            if let outing = matchedOuting {
                let locked = outing.cards.filter { $0.isLockedBool || $0.votes > 0 }
                if !locked.isEmpty {
                    places = locked.map {
                        SharedPlaceItemDTO(
                            id: $0.id,
                            name: $0.name,
                            category: $0.category,
                            location_description: $0.location_description,
                            timing: $0.timing,
                            rating: $0.rating,
                            image_url: $0.link_image_url
                        )
                    }
                }
            }
            if places.isEmpty {
                places = [
                    SharedPlaceItemDTO(
                        id: "venue_1",
                        name: venue == "Deciding Together" ? title : venue,
                        category: cat,
                        location_description: addr,
                        timing: "11:00 AM – 11:00 PM",
                        rating: 4.8,
                        image_url: memory.image_url
                    )
                ]
            }
            
            self.memoryPlaces = SharedMemoryPlacesDTO(
                memory_id: memory.id,
                outing_id: memory.outing_id,
                title: title,
                user_name: memory.user_name,
                caption: memory.caption,
                image_url: memory.image_url,
                image_base64: memory.image_base64,
                event_date: date,
                venue_name: venue,
                venue_category: cat,
                venue_address: addr,
                places: places
            )
            self.isLoading = false
        }
    }
    
    // Hero photo section for the friend memory detail
    private var heroPhotoSection: some View {
        ZStack(alignment: .bottomLeading) {
            if let uiImg = memory.uiImage {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 250)
                    .frame(maxWidth: .infinity)
                    .clipped()
            } else if let imgUrl = memory.image_url, !imgUrl.isEmpty {
                CachedRemoteImage(urlString: imgUrl, cacheKey: memory.id) {
                    LinearGradient(
                        colors: [Color(hex: "2D4637"), Color(hex: "19261C")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
                .frame(height: 250)
                .frame(maxWidth: .infinity)
                .clipped()
            } else {
                LinearGradient(
                    colors: [Color(hex: "2D4637"), Color(hex: "19261C")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(height: 250)
                .overlay(
                    Image(systemName: "photo.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.white.opacity(0.5))
                )
            }
            
            // Gradient Scrim Overlay
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.4), Color.black.opacity(0.85)],
                startPoint: .center,
                endPoint: .bottom
            )
            
            // Friend Info Pill
            HStack(spacing: 8) {
                Circle()
                    .fill(OutingsHomeConfig.brandCoral)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Text(String(memory.user_name.prefix(1)).uppercased())
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                    )
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(memory.user_name)
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                    Text("Shared with your circle")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.8))
                }
                
                Spacer()
                
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.caption2)
                    Text("MEMORY")
                        .font(.system(size: 10, weight: .black))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.2))
                .clipShape(Capsule())
            }
            .padding(14)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal)
        .padding(.top, 6)
        .shadow(color: Color.black.opacity(0.12), radius: 10, y: 4)
    }
    
    // Header section for the outing
    private var outingHeaderSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(memoryPlaces?.title ?? "Outing Memory")
                .font(.title2.bold())
                .foregroundColor(OutingTheme.primaryText)
            
            if !memory.caption.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "quote.opening")
                        .font(.caption)
                        .foregroundColor(OutingsHomeConfig.brandCoral)
                    Text(memory.caption)
                        .font(.subheadline.italic())
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }
    
    // 2D map window section for the outing places
    private var mapSnippetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "map.fill")
                        .font(.caption.bold())
                        .foregroundColor(OutingsHomeConfig.brandCoral)
                    Text("DESTINATION ROUTE")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.2)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                Spacer()
            }
            
            ZStack(alignment: .topTrailing) {
                // Interactive Reference Map
                Map(position: $cameraPosition) {
                    if destinationPoints.count > 1 {
                        MapPolyline(coordinates: destinationPoints.map { $0.coordinate })
                            .stroke(
                                LinearGradient(
                                    colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [8, 5])
                            )
                    }
                    
                    ForEach(destinationPoints) { point in
                        Annotation("", coordinate: point.coordinate) {
                            VStack(spacing: 4) {
                                ZStack {
                                    Image(systemName: "drop.fill")
                                        .rotationEffect(.degrees(180))
                                        .font(.system(size: 32))
                                        .foregroundColor(Color(hex: "FF6542"))
                                        .shadow(color: Color(hex: "FF6542").opacity(0.4), radius: 6, y: 3)
                                    
                                    Image(systemName: point.iconName)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(.white)
                                        .offset(y: -4)
                                }
                                
                                Text(point.name)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(Color.black.opacity(0.85))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.white.opacity(0.92))
                                    .clipShape(Capsule())
                                    .shadow(color: Color.black.opacity(0.12), radius: 4, y: 1)
                            }
                        }
                    }
                }
                .mapStyle(.standard(elevation: .realistic))
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                
                // Top Right Pill
                Text("15 mins away")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Color.black.opacity(0.85))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.92))
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.15), radius: 4, y: 2)
                    .padding(.top, 12)
                    .padding(.trailing, 12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: Color.black.opacity(0.08), radius: 8, y: 3)
        }
    }
    
    // Section listing final places visited
    private var placesVisitedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "fork.knife.circle.fill")
                        .font(.headline)
                        .foregroundColor(OutingsHomeConfig.brandCoral)
                    Text("PLACES VISITED")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.0)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                Spacer()
                Text("\(displayPlaces.count) \(displayPlaces.count == 1 ? "Spot" : "Spots")")
                    .font(.caption.bold())
                    .foregroundColor(OutingsHomeConfig.brandCoral)
            }
            
            LazyVStack(spacing: 12) {
                ForEach(displayPlaces) { place in
                    SharedPlaceCardView(
                        place: place,
                        onAddToOuting: {
                            spotToAddToOuting = place.asExploreSpot
                        },
                        onOpenMap: {
                            onOpenMapToPlace?(place)
                        }
                    )
                }
            }
        }
    }
    
    private var displayPlaces: [SharedPlaceItemDTO] {
        memoryPlaces?.places ?? []
    }
    
    struct DestItem: Identifiable {
        let id: String
        let name: String
        let coordinate: CLLocationCoordinate2D
        let iconName: String
    }
    
    private var destinationPoints: [DestItem] {
        if displayPlaces.isEmpty {
            return [
                DestItem(
                    id: "default",
                    name: memoryPlaces?.venue_name ?? "Destination",
                    coordinate: baseCoord,
                    iconName: "mappin.and.ellipse"
                )
            ]
        }
        
        return displayPlaces.enumerated().map { index, place in
            let offsetLat = Double(index) * 0.0075
            let offsetLon = Double(index) * 0.0065
            let icon = iconForCategory(place.category)
            return DestItem(
                id: place.id,
                name: place.name,
                coordinate: CLLocationCoordinate2D(
                    latitude: baseCoord.latitude + offsetLat,
                    longitude: baseCoord.longitude + offsetLon
                ),
                iconName: icon
            )
        }
    }
    
    private func iconForCategory(_ category: String) -> String {
        let cat = category.lowercased()
        if cat.contains("cafe") || cat.contains("coffee") || cat.contains("bakery") {
            return "cup.and.saucer.fill"
        } else if cat.contains("restaurant") || cat.contains("food") || cat.contains("dining") || cat.contains("bistro") {
            return "fork.knife"
        } else if cat.contains("movie") || cat.contains("cinema") || cat.contains("imax") {
            return "film.fill"
        } else if cat.contains("mall") || cat.contains("shop") {
            return "bag.fill"
        } else {
            return "mappin.and.ellipse"
        }
    }
    
    private func openDirections() {
        let name = displayPlaces.first?.name ?? (memoryPlaces?.venue_name ?? "Destination")
        let query = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Destination"
        if let url = URL(string: "maps://?q=\(query)&daddr=\(baseCoord.latitude),\(baseCoord.longitude)") {
            UIApplication.shared.open(url)
        }
    }
}

// View for shared place card
struct SharedPlaceCardView: View {
    let place: SharedPlaceItemDTO
    var onAddToOuting: () -> Void
    var onOpenMap: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Place Photo or Fallback Icon
            if let img = place.image_url, !img.isEmpty {
                CachedRemoteImage(urlString: img) {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(OutingsHomeConfig.brandCoral.opacity(0.15))
                }
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(OutingsHomeConfig.brandCoral.opacity(0.12))
                    .frame(width: 72, height: 72)
                    .overlay(
                        Image(systemName: iconForCategory(place.category))
                            .font(.title3)
                            .foregroundColor(OutingsHomeConfig.brandCoral)
                    )
            }
            
            // Place Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(place.name)
                        .font(.subheadline.bold())
                        .foregroundColor(OutingTheme.primaryText)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    if let rating = place.rating {
                        HStack(spacing: 2) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 9))
                                .foregroundColor(.yellow)
                            Text(String(format: "%.1f", rating))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(OutingTheme.primaryText)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(OutingTheme.elevatedCard)
                        .clipShape(Capsule())
                    }
                }
                
                HStack(spacing: 4) {
                    Text(place.category.uppercased())
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(OutingsHomeConfig.brandCoral)
                    
                    if let timing = place.timing, !timing.isEmpty {
                        Text("• \(timing)")
                            .font(.caption2)
                            .foregroundColor(OutingTheme.secondaryText)
                            .lineLimit(1)
                    }
                }
                
                Text(place.location_description)
                    .font(.caption2)
                    .foregroundColor(OutingTheme.secondaryText)
                    .lineLimit(1)
            }
            
            // Action Buttons: Add to Outing + Directions
            VStack(alignment: .trailing, spacing: 6) {
                Button {
                    onAddToOuting()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .bold))
                        Text("Add")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        LinearGradient(
                            colors: [OutingsHomeConfig.coralGradientStart, OutingsHomeConfig.coralGradientEnd],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: OutingsHomeConfig.brandCoral.opacity(0.25), radius: 3, y: 1)
                }
                
                Button {
                    let name = place.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Place"
                    if let url = URL(string: "maps://?q=\(name)") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("Route")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(OutingsHomeConfig.brandCoral)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(OutingsHomeConfig.brandCoral.opacity(0.12))
                    .clipShape(Capsule())
                }
            }
        }
        .padding(12)
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 6, y: 2)
    }
    
    private func iconForCategory(_ category: String) -> String {
        let cat = category.lowercased()
        if cat.contains("cafe") || cat.contains("coffee") || cat.contains("bakery") {
            return "cup.and.saucer.fill"
        } else if cat.contains("restaurant") || cat.contains("food") || cat.contains("dining") || cat.contains("bistro") {
            return "fork.knife"
        } else if cat.contains("movie") || cat.contains("cinema") || cat.contains("imax") {
            return "film.fill"
        } else if cat.contains("mall") || cat.contains("shop") {
            return "bag.fill"
        } else {
            return "mappin.and.ellipse"
        }
    }
}

// Extension to convert SharedPlaceItemDTO to ExploreSpotDTO
extension SharedPlaceItemDTO {
    var asExploreSpot: ExploreSpotDTO {
        ExploreSpotDTO(
            id: id,
            name: name,
            category: category,
            rating: rating ?? 4.8,
            icon: "mappin.circle.fill",
            image_url: image_url,
            gradient_start: "#FF6542",
            gradient_end: "#FF855D",
            latitude: 30.2982,
            longitude: 78.0772
        )
    }
}

