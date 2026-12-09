import SwiftUI
import PhotosUI
import Combine

// MARK: - Memories View (Outing Journal & Shared Albums)
struct MemoriesView: View {
    @State private var net = NetworkManager.shared
    
    // Header Customization & Search State
    @AppStorage("custom_memories_header_base64") private var customHeaderBase64: String = ""
    @State private var selectedHeaderPhotoItem: PhotosPickerItem? = nil
    @State private var isSearchActive: Bool = false
    @State private var searchText: String = ""
    
    // Highlighting & Upload State
    @State private var selectedHighlight: HighlightDTO? = nil
    @State private var selectedOutingForGallery: OutingDTO? = nil
    @State private var showingCreateHighlight = false
    @State private var newHighlightImageItem: PhotosPickerItem? = nil
    @State private var newHighlightImage: UIImage? = nil
    @State private var newHighlightTitle: String = ""
    @State private var newHighlightCaption: String = ""
    
    // Default Sunset Mountains Banner (Fallback)
    private let defaultHeaderURL = "https://images.unsplash.com/photo-1506744038136-46273834b3fb?w=1200&q=80"
    
    // MARK: - Strict Completed & Participant Outings Filtering
    /// Only outings that have concluded (event_date has passed or is completed) AND where the current user was an active participant
    var completedOutings: [OutingDTO] {
        let currentUserId = AuthManager.shared.currentUser?.id
        return net.outings.filter { outing in
            if outing.id.starts(with: "outing_dhurandhar") ||
               outing.id.starts(with: "outing_champ") ||
               outing.id.starts(with: "outing_mussoorie") ||
               outing.id == "outing_sunset_active" {
                return false
            }
            guard outing.isCompleted else { return false }
            return outing.isParticipant(userId: currentUserId)
        }.sorted { $0.parsedDate > $1.parsedDate }
    }
    
    var cleanHighlights: [HighlightDTO] {
        net.highlights.filter { h in
            h.id != "high_1" && h.id != "high_2" && h.id != "high_3" &&
            !h.title.lowercased().contains("mountain") &&
            !h.title.lowercased().contains("squad") &&
            !h.title.lowercased().contains("movie crew")
        }
    }
    
    var filteredCompletedOutings: [OutingDTO] {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        if query.isEmpty {
            return completedOutings
        }
        return completedOutings.filter { outing in
            outing.title.lowercased().contains(query) ||
            outing.venue_name.lowercased().contains(query) ||
            outing.venue_address.lowercased().contains(query) ||
            outing.notes.lowercased().contains(query)
        }
    }
    
    var mostRecentOuting: OutingDTO? {
        filteredCompletedOutings.first
    }
    
    var otherCompletedOutings: [OutingDTO] {
        Array(filteredCompletedOutings.dropFirst())
    }
    
    func memoriesForOuting(_ outingId: String) -> [MemoryDTO] {
        net.memories.filter { $0.outing_id == outingId }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    
                    // MARK: 1. Top Mountain Sunset Header Banner
                    headerBannerView
                    
                    // Optional Search Bar
                    if isSearchActive {
                        searchBarView
                            .padding(.horizontal, 16)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    
                    // MARK: 2. Section Subtitle ("YOUR OUTING JOURNAL")
                    Text("YOUR OUTING JOURNAL")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(2.0)
                        .foregroundColor(OutingTheme.secondaryText)
                        .padding(.horizontal, 16)
                        .padding(.top, -6)
                    
                    if completedOutings.isEmpty {
                        emptyJournalView
                            .padding(.horizontal, 16)
                    } else {
                        // MARK: 3. Main Featured Outing Card (Most Recent Completed Outing)
                        if let featured = mostRecentOuting {
                            Button {
                                let impact = UIImpactFeedbackGenerator(style: .medium)
                                impact.impactOccurred()
                                selectedOutingForGallery = featured
                            } label: {
                                FeaturedMemoryCardView(
                                    outing: featured,
                                    memories: memoriesForOuting(featured.id)
                                )
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 16)
                        }
                        
                        // MARK: 4. Other Memories Cards (Horizontal Scroll)
                        if !otherCompletedOutings.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(otherCompletedOutings) { outing in
                                        Button {
                                            let impact = UIImpactFeedbackGenerator(style: .medium)
                                            impact.impactOccurred()
                                            selectedOutingForGallery = outing
                                        } label: {
                                            CompactMemoryCardView(
                                                outing: outing,
                                                memoriesCount: memoriesForOuting(outing.id).count
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                    
                    // MARK: 5. "YOUR HIGHLIGHTS" Section
                    if !cleanHighlights.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("YOUR HIGHLIGHTS")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(2.0)
                                .foregroundColor(OutingTheme.secondaryText)
                                .padding(.horizontal, 16)
                            
                            highlightsScrollView
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(.bottom, 40)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .refreshable {
                await NetworkManager.shared.syncIfNeeded(includeFullSync: true)
            }
            .fullScreenCover(item: $selectedHighlight) { highlight in
                HighlightViewerModalView(highlight: highlight) {
                    selectedHighlight = nil
                }
            }
            .fullScreenCover(item: $selectedOutingForGallery) { outing in
                OutingGalleryDetailView(outing: outing)
            }
            .sheet(isPresented: $showingCreateHighlight) {
                createHighlightSheet
            }
        }
    }
    
    // MARK: - 1. Top Sunset Header Banner View
    private var headerBannerView: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottomLeading) {
                // Header Background (Custom chosen or default mountain sunset)
                if !customHeaderBase64.isEmpty,
                   let data = Data(base64Encoded: customHeaderBase64),
                   let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: 195)
                        .clipped()
                } else if !defaultHeaderURL.isEmpty {
                    CachedRemoteImage(urlString: defaultHeaderURL) {
                        LinearGradient(
                            colors: [Color(hex: "381D2A"), Color(hex: "1F1219")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .scaledToFill()
                    .frame(width: geo.size.width, height: 195)
                    .clipped()
                }
                
                // Dark overlay gradient for crisp typography
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.18),
                        Color.black.opacity(0.48),
                        Color.black.opacity(0.85)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                
                // Content: "Memories" & Actions
                VStack(spacing: 0) {
                    // Top Actions: Camera Photo Customizer & Search
                    HStack {
                        // Header Photo Picker button
                        PhotosPicker(selection: $selectedHeaderPhotoItem, matching: .images) {
                            HStack(spacing: 6) {
                                Image(systemName: "photo.badge.plus")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("Edit Cover")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundColor(.white.opacity(0.85))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.35))
                            .clipShape(Capsule())
                        }
                        .onChange(of: selectedHeaderPhotoItem) { _, newItem in
                            if let newItem {
                                Task {
                                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                                        await MainActor.run {
                                            self.customHeaderBase64 = data.base64EncodedString()
                                        }
                                    }
                                }
                            }
                        }
                        
                        Spacer()
                        
                        // Search Glassy Button
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                isSearchActive.toggle()
                                if !isSearchActive {
                                    searchText = ""
                                }
                            }
                        } label: {
                            Image(systemName: isSearchActive ? "xmark" : "magnifyingglass")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 38, height: 38)
                                .background(Color.white.opacity(0.2))
                                .clipShape(Circle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 44)
                    
                    Spacer()
                    
                    // Main Large Title: "Memories"
                    HStack {
                        Text("Memories")
                            .font(.system(size: 38, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
                }
            }
        }
        .frame(height: 195)
    }
    
    // MARK: - Search Bar View
    private var searchBarView: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(OutingTheme.brandOrange)
                .font(.subheadline)
            
            TextField("Search outings, venues, or cities...", text: $searchText)
                .font(.system(size: 14))
                .foregroundColor(OutingTheme.primaryText)
                .autocorrectionDisabled()
            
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
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
    
    // MARK: - Highlights Horizontal Scroll
    private var highlightsScrollView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                // Circular Add Button
                Button {
                    newHighlightTitle = ""
                    newHighlightCaption = ""
                    newHighlightImage = nil
                    showingCreateHighlight = true
                } label: {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 60, height: 60)
                            .shadow(color: Color(hex: "FF6542").opacity(0.4), radius: 8, y: 3)
                        
                        Image(systemName: "plus")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .frame(width: 76, height: 150)
                }
                
                // Real Highlights Cards
                ForEach(cleanHighlights) { highlight in
                    Button {
                        selectedHighlight = highlight
                    } label: {
                        HighlightTileView(highlight: highlight)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }
    
    // MARK: - Empty Journal View
    private var emptyJournalView: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(OutingTheme.brandOrange.opacity(0.12))
                    .frame(width: 72, height: 72)
                Image(systemName: "photo.stack.fill")
                    .font(.system(size: 32))
                    .foregroundColor(OutingTheme.brandOrange)
            }
            .padding(.top, 16)
            
            Text("No Outing Memories Yet")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(OutingTheme.primaryText)
            
            Text("When an outing concludes, its shared photo albums, recaps, and stories automatically archive here in your personal Outing Journal.")
                .font(.subheadline)
                .foregroundColor(OutingTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
    
    // MARK: - Create Highlight Sheet
    private var createHighlightSheet: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let image = newHighlightImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .padding(.horizontal)
                        .padding(.top, 16)
                } else {
                    PhotosPicker(selection: $newHighlightImageItem, matching: .images) {
                        VStack(spacing: 12) {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 40))
                                .foregroundColor(OutingTheme.brandOrange)
                            Text("Select Cover Photo")
                                .font(.subheadline.bold())
                                .foregroundColor(OutingTheme.primaryText)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 200)
                        .background(OutingTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )
                        .padding(.horizontal)
                        .padding(.top, 16)
                    }
                    .onChange(of: newHighlightImageItem) { _, newItem in
                        if let newItem {
                            Task {
                                if let data = try? await newItem.loadTransferable(type: Data.self),
                                   let img = UIImage(data: data) {
                                    await MainActor.run {
                                        self.newHighlightImage = img
                                    }
                                }
                            }
                        }
                    }
                }
                
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("HIGHLIGHT TITLE")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        TextField("e.g. Summer Roadtrip", text: $newHighlightTitle)
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("CAPTION (OPTIONAL)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        TextField("Memories with the crew", text: $newHighlightCaption)
                            .padding(14)
                            .background(OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(.horizontal)
                
                Spacer()
                
                Button {
                    if let image = newHighlightImage {
                        net.addHighlight(
                            title: newHighlightTitle.trimmingCharacters(in: .whitespaces),
                            image: image,
                            caption: newHighlightCaption.trimmingCharacters(in: .whitespaces)
                        )
                        let gen = UINotificationFeedbackGenerator()
                        gen.notificationOccurred(.success)
                        showingCreateHighlight = false
                    }
                } label: {
                    Text("Save to Highlights")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            newHighlightImage == nil
                            ? Color.gray.opacity(0.4)
                            : OutingTheme.brandOrange
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .disabled(newHighlightImage == nil)
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("New Highlight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showingCreateHighlight = false
                    }
                    .foregroundColor(OutingTheme.secondaryText)
                }
            }
        }
    }
}

// MARK: - 3. Featured 3-Photo Collage Memory Card
struct FeaturedMemoryCardView: View {
    let outing: OutingDTO
    let memories: [MemoryDTO]
    
    var photoCountText: String {
        let count = memories.count
        if count == 0 {
            return "No photos"
        } else if count == 1 {
            return "1 photo"
        } else {
            return "\(count) photos"
        }
    }
    
    var locationSubtitle: String {
        let date = outing.parsedDate.formatted(date: .abbreviated, time: .omitted)
        let loc = outing.venue_address.isEmpty ? outing.venue_name : outing.venue_address
        return "\(date) · \(loc)"
    }
    
    var attendeesText: String {
        guard let current = AuthManager.shared.currentUser else { return "" }
        let currentId = current.id
        let currentFullName = current.fullName.lowercased()
        let currentUserName = current.username.lowercased()
        let currentFirst = current.fullName.components(separatedBy: " ").first?.lowercased() ?? ""
        
        func isCurrent(name: String, id: String?) -> Bool {
            if let id = id, !id.isEmpty, id == currentId { return true }
            let lower = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lower == "you" { return true }
            if !currentFullName.isEmpty && lower == currentFullName { return true }
            if !currentUserName.isEmpty && lower == currentUserName { return true }
            if !currentFirst.isEmpty && lower == currentFirst { return true }
            return false
        }
        
        var otherNames: [String] = []
        
        if let creator = outing.creator_name, !creator.isEmpty {
            if !isCurrent(name: creator, id: outing.creator_id) {
                otherNames.append(creator)
            }
        }
        for rsvp in outing.rsvps {
            let name = rsvp.user_name
            let status = rsvp.status.lowercased()
            if status == "accepted" || status == "going" || status == "confirmed" {
                if !isCurrent(name: name, id: rsvp.user_id) {
                    if !otherNames.contains(where: { $0.lowercased() == name.lowercased() }) {
                        otherNames.append(name)
                    }
                }
            }
        }
        
        if otherNames.isEmpty { return "" }
        if otherNames.count == 1 {
            return "With \(otherNames[0])"
        } else if otherNames.count == 2 {
            return "With \(otherNames[0]) and \(otherNames[1])"
        } else {
            let firstPart = otherNames.dropLast().joined(separator: ", ")
            return "With \(firstPart) and \(otherNames.last!)"
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // MARK: 3-Photo Collage Box matching user mockup
            GeometryReader { geo in
                let totalWidth = geo.size.width
                let leftWidth = (totalWidth - 2.5) * 0.62
                let rightWidth = (totalWidth - 2.5) * 0.38
                
                HStack(spacing: 2.5) {
                    // Left Large Photo
                    collageImageTile(index: 0)
                        .frame(width: leftWidth, height: 215)
                        .clipped()
                    
                    // Right Column: 2 Stacked Photos
                    VStack(spacing: 2.5) {
                        collageImageTile(index: 1)
                            .frame(width: rightWidth, height: (215 - 2.5) / 2)
                            .clipped()
                        
                        collageImageTile(index: 2)
                            .frame(width: rightWidth, height: (215 - 2.5) / 2)
                            .clipped()
                    }
                }
            }
            .frame(height: 215)
            .clipped()
            .allowsHitTesting(false)
            
            // MARK: Bottom Details & Photo Badge
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(outing.title)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(OutingTheme.primaryText)
                        .lineLimit(1)
                    
                    Text(locationSubtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(OutingTheme.secondaryText)
                        .lineLimit(1)
                    
                    if !attendeesText.isEmpty {
                        HStack(spacing: 5) {
                            Image(systemName: "person.2.fill")
                                .font(.system(size: 10))
                                .foregroundColor(OutingTheme.brandOrange)
                            Text(attendeesText)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(OutingTheme.primaryText.opacity(0.85))
                                .lineLimit(1)
                        }
                        .padding(.top, 1)
                    }
                }
                
                Spacer()
                
                // Orange Pill Badge
                Text(photoCountText)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(OutingTheme.cardBackground)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 10, y: 4)
    }
    
    @ViewBuilder
    private func collageImageTile(index: Int) -> some View {
        if index < memories.count, let img = memories[index].uiImage {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
        } else if index < memories.count, let urlStr = memories[index].image_url, !urlStr.isEmpty {
            CachedRemoteImage(urlString: urlStr) {
                Color.black.opacity(0.3)
            }
            .scaledToFill()
        } else if let outingURL = outing.image_url, !outingURL.isEmpty {
            CachedRemoteImage(urlString: outingURL) {
                Color.black.opacity(0.3)
            }
            .scaledToFill()
        } else {
            LinearGradient(
                colors: [Color(hex: "FF6542").opacity(0.8), Color(hex: "7C3AED").opacity(0.8)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - 4. Compact Memory Card (Horizontal Slider)
struct CompactMemoryCardView: View {
    let outing: OutingDTO
    let memoriesCount: Int
    
    var subtitleText: String {
        let date = outing.parsedDate.formatted(date: .abbreviated, time: .omitted)
        if memoriesCount == 0 {
            return "\(date) · No memories"
        } else if memoriesCount == 1 {
            return "\(date) · 1 memory"
        } else {
            return "\(date) · \(memoriesCount) memories"
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Cover Photo
            Group {
                if let urlStr = outing.image_url, !urlStr.isEmpty {
                    CachedRemoteImage(urlString: urlStr) {
                        Color.black.opacity(0.25)
                    }
                    .scaledToFill()
                } else {
                    LinearGradient(
                        colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .frame(width: 185, height: 135)
            .clipped()
            
            // Bottom Info
            VStack(alignment: .leading, spacing: 4) {
                Text(outing.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(OutingTheme.primaryText)
                    .lineLimit(1)
                
                Text(subtitleText)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(OutingTheme.secondaryText)
                    .lineLimit(1)
            }
            .padding(12)
            .frame(width: 185, alignment: .leading)
            .background(OutingTheme.cardBackground)
        }
        .frame(width: 185, height: 205)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.06), radius: 8, y: 3)
    }
}

// MARK: - 5. Highlight Tile View
struct HighlightTileView: View {
    let highlight: HighlightDTO
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Photo
            Group {
                if let img = highlight.uiImage {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else if let urlStr = highlight.cover_image_url, !urlStr.isEmpty {
                    CachedRemoteImage(urlString: urlStr) {
                        Color.black.opacity(0.35)
                    }
                    .scaledToFill()
                } else {
                    LinearGradient(
                        colors: [Color(hex: "FF6542"), Color(hex: "7C3AED")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .frame(width: 115, height: 150)
            .clipped()
            
            // Subtle Dark Gradient at bottom
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.75)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(width: 115, height: 70)
            
            // Highlight Title
            Text(highlight.title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .padding(10)
        }
        .frame(width: 115, height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 6, y: 3)
    }
}

// MARK: - 6. Interactive Highlight Fullscreen Story Viewer
struct HighlightViewerModalView: View {
    let highlight: HighlightDTO
    let onDismiss: () -> Void
    
    @State private var currentIndex: Int = 0
    @State private var progress: CGFloat = 0.0
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()
    
    var items: [HighlightItemDTO] {
        if highlight.items.isEmpty {
            return [
                HighlightItemDTO(
                    id: "default_item",
                    image_url: highlight.cover_image_url,
                    image_base64: highlight.cover_image_base64,
                    caption: highlight.title,
                    created_at: ""
                )
            ]
        }
        return highlight.items
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            // Current Highlight Image
            if currentIndex < items.count {
                let item = items[currentIndex]
                Group {
                    if let img = item.uiImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                    } else if let urlStr = item.image_url, !urlStr.isEmpty {
                        CachedRemoteImage(urlString: urlStr) {
                            ProgressView().tint(.white)
                        }
                        .scaledToFit()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()
            }
            
            // Top Controls & Progress Bars
            VStack {
                // Progress Indicators
                HStack(spacing: 4) {
                    ForEach(0..<items.count, id: \.self) { idx in
                        GeometryReader { barGeo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.3))
                                if idx < currentIndex {
                                    Capsule().fill(Color.white)
                                } else if idx == currentIndex {
                                    Capsule()
                                        .fill(Color.white)
                                        .frame(width: barGeo.size.width * progress)
                                }
                            }
                        }
                        .frame(height: 3)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 54)
                
                // Highlight Title & Close Button
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(highlight.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Text(highlight.date_text)
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.75))
                    }
                    
                    Spacer()
                    
                    Button {
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .padding(8)
                            .background(Color.black.opacity(0.4))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                
                Spacer()
                
                // Caption at bottom
                if currentIndex < items.count, !items[currentIndex].caption.isEmpty {
                    Text(items[currentIndex].caption)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.6))
                        .clipShape(Capsule())
                        .padding(.bottom, 40)
                }
            }
            
            // Left/Right Tap Zones for Story Navigation
            HStack {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if currentIndex > 0 {
                            currentIndex -= 1
                            progress = 0.0
                        }
                    }
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if currentIndex < items.count - 1 {
                            currentIndex += 1
                            progress = 0.0
                        } else {
                            onDismiss()
                        }
                    }
            }
        }
        .onReceive(timer) { _ in
            if progress < 1.0 {
                progress += 0.015
            } else {
                if currentIndex < items.count - 1 {
                    currentIndex += 1
                    progress = 0.0
                } else {
                    onDismiss()
                }
            }
        }
    }
}

// MARK: - Outing Full Album Gallery Detail View (Pinterest-Style Layout)
struct OutingGalleryDetailView: View {
    let outing: OutingDTO
    @Environment(\.dismiss) private var dismiss
    @State private var net = NetworkManager.shared
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var pickedImage: UIImage? = nil
    @State private var photoCaption: String = ""
    @State private var isUploading = false
    @State private var showingUploadSheet = false
    @State private var selectedMemoryForFullScreen: MemoryDTO? = nil
    @State private var selectedUploaderGroup: UploaderPhotoGroup? = nil

    var memories: [MemoryDTO] {
        net.memories.filter { $0.outing_id == outing.id }
    }

    // One entry per person who uploaded a photo to this outing, instead of one entry per photo.
    // Each group's photos are newest-first, so the group's own "cover" (what shows on its card)
    // is simply photos.first — their most recent upload.
    struct UploaderPhotoGroup: Identifiable {
        var id: String { userKey }
        let userKey: String
        let name: String
        let photos: [MemoryDTO]
    }

    var memoriesByUploader: [UploaderPhotoGroup] {
        let key: (MemoryDTO) -> String = { $0.user_id.isEmpty ? $0.user_name : $0.user_id }
        let grouped = Dictionary(grouping: memories, by: key)
        return grouped.map { userKey, photos in
            let newestFirst = photos.sorted { $0.parsedDate > $1.parsedDate }
            return UploaderPhotoGroup(userKey: userKey, name: newestFirst.first?.user_name ?? "Someone", photos: newestFirst)
        }
        .sorted { ($0.photos.first?.parsedDate ?? .distantPast) > ($1.photos.first?.parsedDate ?? .distantPast) }
    }

    var attendeesList: [String] {
        guard let current = AuthManager.shared.currentUser else {
            return ["You"]
        }
        let currentId = current.id
        let currentFullName = current.fullName.lowercased()
        let currentUserName = current.username.lowercased()
        let currentFirst = current.fullName.components(separatedBy: " ").first?.lowercased() ?? ""
        
        func isCurrent(name: String, id: String?) -> Bool {
            if let id = id, !id.isEmpty, id == currentId { return true }
            let lower = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lower == "you" { return true }
            if !currentFullName.isEmpty && lower == currentFullName { return true }
            if !currentUserName.isEmpty && lower == currentUserName { return true }
            if !currentFirst.isEmpty && lower == currentFirst { return true }
            return false
        }
        
        var names: [String] = []
        var hasCurrentUser = false
        
        if let creator = outing.creator_name, !creator.isEmpty {
            if isCurrent(name: creator, id: outing.creator_id) {
                hasCurrentUser = true
            } else {
                names.append(creator)
            }
        }
        for rsvp in outing.rsvps {
            let name = rsvp.user_name
            let status = rsvp.status.lowercased()
            if status == "accepted" || status == "going" || status == "confirmed" {
                if isCurrent(name: name, id: rsvp.user_id) {
                    hasCurrentUser = true
                } else if !names.contains(where: { $0.lowercased() == name.lowercased() }) {
                    names.append(name)
                }
            }
        }
        
        if hasCurrentUser {
            names.insert("You", at: 0)
        }
        
        if names.isEmpty {
            names = ["You"]
        }
        return names
    }
    
    private func colorForAttendee(_ name: String) -> Color {
        let colors: [Color] = [
            Color(hex: "FF6542"), Color(hex: "7C3AED"), Color(hex: "10B981"),
            Color(hex: "3B82F6"), Color(hex: "F59E0B"), Color(hex: "EC4899")
        ]
        let hash = abs(name.hashValue)
        return colors[hash % colors.count]
    }
    
    private var whoWasThereCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "person.2.fill")
                    .foregroundColor(OutingTheme.brandOrange)
                    .font(.system(size: 13))
                Text("WHO WAS THERE")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.5)
                    .foregroundColor(OutingTheme.secondaryText)
                
                Spacer()
                
                Text("\(attendeesList.count) \(attendeesList.count == 1 ? "member" : "members")")
                    .font(.caption2.bold())
                    .foregroundColor(OutingTheme.brandOrange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(OutingTheme.brandOrange.opacity(0.12))
                    .clipShape(Capsule())
            }
            
            // Member Chips Row
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(attendeesList, id: \.self) { attendee in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(colorForAttendee(attendee))
                                .frame(width: 24, height: 24)
                                .overlay(
                                    Text(String(attendee.prefix(1)).uppercased())
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.white)
                                )
                            Text(attendee)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(OutingTheme.primaryText)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(OutingTheme.elevatedCard)
                        .clipShape(Capsule())
                    }
                }
            }
            
            Divider().opacity(0.3)
            
            // Outing Time & Location Details
            HStack(spacing: 14) {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .foregroundColor(OutingTheme.secondaryText)
                        .font(.caption2)
                    Text(outing.parsedDate.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(OutingTheme.secondaryText)
                }
                
                let venueLoc = outing.venue_address.isEmpty ? outing.venue_name : outing.venue_address
                if !venueLoc.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundColor(OutingTheme.secondaryText)
                            .font(.caption2)
                        Text(venueLoc)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(OutingTheme.secondaryText)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(14)
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 16)
    }
    
    var body: some View {
        ZStack {
            OutingTheme.background.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // MARK: Custom Top Header Bar
                HStack(spacing: 12) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(OutingTheme.primaryText)
                            .frame(width: 40, height: 40)
                            .background(OutingTheme.cardBackground)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(outing.title)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(OutingTheme.primaryText)
                            .lineLimit(1)
                        Text("\(outing.venue_name) • \(memories.count) \(memories.count == 1 ? "photo" : "photos")")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(OutingTheme.secondaryText)
                            .lineLimit(1)
                    }
                    
                    Spacer()
                    
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .clipShape(Circle())
                            .shadow(color: Color(hex: "FF6542").opacity(0.35), radius: 6, y: 3)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(OutingTheme.background)
                
                // MARK: Album Content (Pinterest / Masonry Grid)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        whoWasThereCard
                        
                        if memories.isEmpty {
                            VStack(spacing: 14) {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 42))
                                    .foregroundColor(OutingTheme.brandOrange)
                                Text("Be the first to add a moment!")
                                    .font(.headline)
                                    .foregroundColor(OutingTheme.primaryText)
                                Text("Capture group selfies, food pics, or scenic views from this hangout.")
                                    .font(.caption)
                                    .foregroundColor(OutingTheme.secondaryText)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 32)
                                
                                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "plus")
                                        Text("Upload Photo")
                                    }
                                    .font(.subheadline.bold())
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 22)
                                    .padding(.vertical, 11)
                                    .background(OutingTheme.brandOrange)
                                    .clipShape(Capsule())
                                    .shadow(color: OutingTheme.brandOrange.opacity(0.35), radius: 6, y: 3)
                                }
                                .padding(.top, 8)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 80)
                        } else {
                            // One card per person who uploaded, cover = their most recent photo —
                            // instead of the old Pinterest/masonry grid showing one tile per photo
                            // (so 5 photos from one person used to mean 5 separate tiles here).
                            // Tapping a person's card opens their photos as a swipeable stack.
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                                ForEach(memoriesByUploader) { group in
                                    Button {
                                        let impact = UIImpactFeedbackGenerator(style: .light)
                                        impact.impactOccurred()
                                        selectedUploaderGroup = group
                                    } label: {
                                        uploaderCoverCard(group: group)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                    .padding(.top, 4)
                    .padding(.bottom, 40)
                }
            }
            
            // MARK: In-Place Full Screen Photo Viewer Overlay (matching Image 2)
            if let selectedMemory = selectedMemoryForFullScreen {
                MemoryFullScreenView(memory: selectedMemory) {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        selectedMemoryForFullScreen = nil
                    }
                }
                .transition(.opacity)
                .zIndex(100)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .onChange(of: selectedPhotoItem) { _, newItem in
            if let newItem {
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        await MainActor.run {
                            self.pickedImage = image
                            self.photoCaption = ""
                            self.showingUploadSheet = true
                            self.selectedPhotoItem = nil
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingUploadSheet) {
            if let image = pickedImage {
                UploadMemorySheet(
                    outingId: outing.id,
                    image: image,
                    caption: $photoCaption,
                    isUploading: $isUploading,
                    onCancel: {
                        showingUploadSheet = false
                        pickedImage = nil
                    },
                    onUpload: {
                        Task {
                            isUploading = true
                            let success = await NetworkManager.shared.uploadMemory(
                                outingId: outing.id,
                                caption: photoCaption,
                                image: image
                            )
                            isUploading = false
                            if success {
                                showingUploadSheet = false
                                pickedImage = nil
                                let generator = UINotificationFeedbackGenerator()
                                generator.notificationOccurred(.success)
                            }
                        }
                    }
                )
            }
        }
        .fullScreenCover(item: $selectedUploaderGroup) { group in
            PersonMemoriesStackView(outing: outing, group: group) {
                selectedUploaderGroup = nil
            }
        }
    }

    // MARK: - Per-Uploader Cover Card (cover = their most recent photo)
    @ViewBuilder
    private func uploaderCoverCard(group: UploaderPhotoGroup) -> some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let cover = group.photos.first {
                    if let img = cover.uiImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                    } else if let urlStr = cover.image_url, !urlStr.isEmpty {
                        CachedRemoteImage(urlString: urlStr) {
                            Color.gray.opacity(0.2)
                        }
                    } else {
                        Color.gray.opacity(0.2)
                    }
                } else {
                    Color.gray.opacity(0.2)
                }
            }
            .frame(height: 190)
            .frame(maxWidth: .infinity)
            .clipped()

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.75)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(group.name)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text("\(group.photos.count) \(group.photos.count == 1 ? "photo" : "photos")")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.85))
            }
            .padding(10)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Pinterest Photo Card View
    @ViewBuilder
    private func pinterestPhotoCard(memory: MemoryDTO, height: CGFloat) -> some View {
        Button {
            let impact = UIImpactFeedbackGenerator(style: .medium)
            impact.impactOccurred()
            withAnimation(.easeInOut(duration: 0.22)) {
                selectedMemoryForFullScreen = memory
            }
        } label: {
            ZStack(alignment: .bottomLeading) {
                // Photo Image (overlay on Color.clear prevents wide landscape images from expanding parent VStack beyond screen width)
                Color.clear
                    .frame(height: height)
                    .frame(maxWidth: .infinity)
                    .overlay(
                        Group {
                            if let img = memory.uiImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                            } else if let urlStr = memory.image_url, !urlStr.isEmpty {
                                CachedRemoteImage(urlString: urlStr) {
                                    Color.black.opacity(0.2)
                                }
                                .scaledToFill()
                            } else {
                                Color.gray.opacity(0.3)
                            }
                        }
                    )
                    .clipped()
                
                // Bottom subtle dark vignette for uploader label visibility
                LinearGradient(
                    colors: [Color.black.opacity(0.65), Color.clear],
                    startPoint: .bottom,
                    endPoint: .center
                )
                .frame(height: 55)
                
                // Uploader Name Pill (Avatar circle + Name)
                HStack(spacing: 6) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 18, height: 18)
                        .overlay(
                            Text(String(memory.user_name.prefix(1)).uppercased())
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(.white)
                        )
                    
                    Text(memory.user_name)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Color.black.opacity(0.6))
                .clipShape(Capsule())
                .padding(8)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Upload Memory Sheet
struct UploadMemorySheet: View {
    let outingId: String
    let image: UIImage
    @Binding var caption: String
    @Binding var isUploading: Bool
    let onCancel: () -> Void
    let onUpload: () -> Void
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 240)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal)
                    .padding(.top, 16)
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("CAPTION")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(OutingTheme.secondaryText)
                    
                    TextField("What made this moment unforgettable?", text: $caption)
                        .padding(14)
                        .background(OutingTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.horizontal)
                
                Spacer()
                
                Button {
                    onUpload()
                } label: {
                    if isUploading {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Share with Outing Crew")
                            .font(.headline)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isUploading)
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(OutingTheme.background.ignoresSafeArea())
            .navigationTitle("Add to Memories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        onCancel()
                    }
                    .foregroundColor(OutingTheme.secondaryText)
                }
            }
        }
    }
}

// MARK: - Swipeable Card Stack for One Person's Photos
//
// Replaces the old Pinterest/masonry grid for an individual uploader's photos: instead of
// every photo sitting in a scrollable grid, their photos appear as a stack of cards (most
// recent on top). Swiping a card away reveals the next one underneath, like a deck of cards —
// the outing's own details (date, venue, who was there) stay visible above the stack, unchanged.
struct PersonMemoriesStackView: View {
    let outing: OutingDTO
    let group: OutingGalleryDetailView.UploaderPhotoGroup
    let onDismiss: () -> Void

    @State private var currentIndex: Int = 0
    @State private var dragOffset: CGSize = .zero

    private var remainingPhotos: [MemoryDTO] {
        Array(group.photos.dropFirst(currentIndex))
    }

    var body: some View {
        ZStack {
            OutingTheme.background.ignoresSafeArea()

            VStack(spacing: 18) {
                // Header: back button + person + outing context (unchanged details, just moved
                // here from the grid's old per-photo captions).
                HStack(spacing: 12) {
                    Button {
                        onDismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(OutingTheme.primaryText)
                            .frame(width: 40, height: 40)
                            .background(OutingTheme.cardBackground)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.name)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(OutingTheme.primaryText)
                        Text("\(outing.title) • \(outing.parsedDate.formatted(date: .abbreviated, time: .omitted))")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(OutingTheme.secondaryText)
                            .lineLimit(1)
                    }

                    Spacer()

                    Text("\(min(currentIndex + 1, group.photos.count))/\(group.photos.count)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                // The card stack itself.
                GeometryReader { geo in
                    ZStack {
                        if remainingPhotos.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 36))
                                    .foregroundColor(OutingTheme.brandOrange)
                                Text("That's all of \(group.name)'s photos")
                                    .font(.subheadline.bold())
                                    .foregroundColor(OutingTheme.secondaryText)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            // Show the top 3 cards of the stack (or fewer near the end), back
                            // ones peeking out slightly behind/below the front one.
                            ForEach(Array(remainingPhotos.prefix(3).enumerated().reversed()), id: \.element.id) { offset, memory in
                                photoCard(memory: memory)
                                    .frame(width: geo.size.width - 32, height: geo.size.height - 16)
                                    .scaleEffect(offset == 0 ? 1 : 1 - (CGFloat(offset) * 0.04))
                                    .offset(y: offset == 0 ? 0 : CGFloat(offset) * 10)
                                    .offset(offset == 0 ? dragOffset : .zero)
                                    .rotationEffect(.degrees(offset == 0 ? Double(dragOffset.width / 20) : 0))
                                    .opacity(offset == 0 ? 1 : 0.9)
                                    .zIndex(offset == 0 ? 10 : Double(10 - offset))
                                    .gesture(
                                        offset == 0 ?
                                        DragGesture()
                                            .onChanged { value in
                                                dragOffset = value.translation
                                            }
                                            .onEnded { value in
                                                let distance = abs(value.translation.width) + abs(value.translation.height)
                                                if distance > 120 {
                                                    // Swipe this card away, advance to the next.
                                                    withAnimation(.easeOut(duration: 0.25)) {
                                                        dragOffset = CGSize(
                                                            width: value.translation.width * 4,
                                                            height: value.translation.height * 4
                                                        )
                                                    }
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                                                        currentIndex += 1
                                                        dragOffset = .zero
                                                    }
                                                } else {
                                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                                        dragOffset = .zero
                                                    }
                                                }
                                            }
                                        : nil
                                    )
                            }
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                .padding(.horizontal, 16)

                if !remainingPhotos.isEmpty {
                    Text("Swipe to see more")
                        .font(.caption)
                        .foregroundColor(OutingTheme.secondaryText)
                        .padding(.bottom, 12)
                }
            }
        }
    }

    @ViewBuilder
    private func photoCard(memory: MemoryDTO) -> some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let img = memory.uiImage {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else if let urlStr = memory.image_url, !urlStr.isEmpty {
                    CachedRemoteImage(urlString: urlStr) {
                        Color.gray.opacity(0.2)
                    }
                } else {
                    Color.gray.opacity(0.2)
                }
            }
            .clipped()

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.7)],
                startPoint: .center,
                endPoint: .bottom
            )

            if !memory.caption.isEmpty {
                Text(memory.caption)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                    .padding(14)
            }
        }
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.18), radius: 14, y: 8)
    }
}

// MARK: - Full Screen Memory Photo Viewer (matching Image 2)
struct MemoryFullScreenView: View {
    let memory: MemoryDTO
    let onDismiss: () -> Void
    @State private var showingSavedToast = false
    @State private var showingShareSheet = false
    @State private var shareItems: [Any] = []
    @State private var dragOffset: CGFloat = 0
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            // Photo centered / fitted with drag gesture to dismiss
            Group {
                if let img = memory.uiImage {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                } else if let urlStr = memory.image_url, !urlStr.isEmpty {
                    CachedRemoteImage(urlString: urlStr) {
                        ProgressView().tint(.white)
                    }
                    .scaledToFit()
                } else {
                    Color.black
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .offset(y: max(0, dragOffset))
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if value.translation.height > 0 {
                            dragOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height > 120 {
                            onDismiss()
                        } else {
                            withAnimation(.spring()) {
                                dragOffset = 0
                            }
                        }
                    }
            )
            .ignoresSafeArea()
            
            // Top Controls (Close button)
            VStack {
                HStack {
                    Button {
                        onDismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Circle())
                    }
                    .padding(.leading, 18)
                    .padding(.top, 50)
                    
                    Spacer()
                }
                
                Spacer()
                
                // Bottom Bar matching Image 2
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .bottom) {
                        // Left: Uploader Pill & Uploaded Date
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 8) {
                                Text("Shared by \(memory.user_name)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 22, height: 22)
                                    .overlay(
                                        Text(String(memory.user_name.prefix(1)).uppercased())
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(.white)
                                    )
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.black.opacity(0.75))
                            .clipShape(Capsule())
                            
                            Text("Uploaded \(memory.formattedUploadedDate)")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color.white.opacity(0.85))
                                .padding(.leading, 6)
                        }
                        
                        Spacer()
                        
                        // Right: Share and Save Buttons
                        HStack(spacing: 12) {
                            // Share Button
                            Button {
                                sharePhotoAction()
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(width: 42, height: 42)
                                    .background(Color.black.opacity(0.55))
                                    .clipShape(Circle())
                            }
                            
                            // Save Button
                            Button {
                                savePhotoAction()
                            } label: {
                                Text("Save")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 22)
                                    .padding(.vertical, 10)
                                    .background(
                                        LinearGradient(
                                            colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 36)
                }
                .background(
                    LinearGradient(
                        colors: [Color.clear, Color.black.opacity(0.7), Color.black.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                )
            }
            
            // Saved To Photos Toast
            if showingSavedToast {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Saved to Photos")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.85))
                    .clipShape(Capsule())
                    .padding(.bottom, 110)
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .sheet(isPresented: $showingShareSheet) {
            ShareActivitySheet(items: shareItems)
        }
    }
    
    private func savePhotoAction() {
        if let img = memory.uiImage {
            UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
            withAnimation(.spring()) {
                showingSavedToast = true
            }
            HapticFeedbackEngine.success()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation { showingSavedToast = false }
            }
        } else if let urlStr = memory.image_url, let url = URL(string: urlStr) {
            Task {
                if let (data, _) = try? await URLSession.shared.data(from: url),
                   let img = UIImage(data: data) {
                    await MainActor.run {
                        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                        withAnimation(.spring()) {
                            showingSavedToast = true
                        }
                        HapticFeedbackEngine.success()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            withAnimation { showingSavedToast = false }
                        }
                    }
                }
            }
        }
    }
    
    private func sharePhotoAction() {
        if let img = memory.uiImage {
            shareItems = [img]
            showingShareSheet = true
        } else if let urlStr = memory.image_url, let url = URL(string: urlStr) {
            Task {
                if let (data, _) = try? await URLSession.shared.data(from: url),
                   let img = UIImage(data: data) {
                    await MainActor.run {
                        shareItems = [img]
                        showingShareSheet = true
                    }
                } else {
                    await MainActor.run {
                        shareItems = [url]
                        showingShareSheet = true
                    }
                }
            }
        }
    }
}

// MARK: - UIActivityViewController Representable for Photo Sharing
struct ShareActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
