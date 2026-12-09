import SwiftUI
import MapKit
import EventKit
import PhotosUI

struct OutingDetailView: View {
    @Environment(\.dismiss) private var dismiss
    
    let outingId: String
    
    @State private var selectedSubTab: SubTab = .overview
    @Namespace private var tabIndicatorNamespace

    enum SubTab: String, CaseIterable {
        case overview = "Overview"
        case chat = "Chat"
        case cards = "Cards"
    }
    
    // Overview States
    @State private var showingCalendarAlert = false
    @State private var showingRSVPErrorAlert = false
    @State private var pendingRSVPStatus: String? = nil
    @State private var calendarAlertMessage = ""
    @State private var etaStatusText: String? = nil
    @State private var showingInviteFriendsSheet = false
    
    // Chat States
    @State private var chatInputText: String = ""
    @State private var lastReadMsgCount: Int = 0
    
    // Cards States
    @State private var showingAddCardSheet = false
    @State private var newCardName = ""
    @State private var newCardCategory = "Cafe"
    @State private var newCardTiming = "10:00 AM – 10:00 PM"
    @State private var newCardLink = ""
    @State private var isFetchingLink = false
    @State private var fetchedMetadata: ParsedLinkMetadata? = nil
    @State private var fetchedSmartPlace: SmartPlaceDetailDTO? = nil
    @State private var extractionStatusText: String? = nil
    @State private var isSubmittingCard = false
    @State private var selectedCategoryFilter: OutingCardCategoryGroup = .all
    
    // The Decision Edit & Delete States
    @State private var editingCard: CardDTO? = nil
    @State private var cardPendingDeletion: CardDTO? = nil
    @State private var showingDeleteDecisionAlert = false
    @State private var editCardName = ""
    @State private var editCardCategory = "Cafe"
    @State private var editCardTiming = "10:00 AM – 10:00 PM"
    @State private var editCardAddress = ""
    @State private var isLockingCard = false
    
    // Outing Edit & Delete States
    @State private var showingEditOutingSheet = false
    @State private var showingDeleteConfirmation = false
    @State private var showingLeaveConfirmation = false
    @State private var editTitle = ""
    @State private var editDate = Date()
    @State private var editVenueName = ""
    @State private var editVenueCategory = "Hangout"
    @State private var editVenueAddress = ""
    @State private var editNotes = ""
    @State private var editImageUrl: String? = nil
    @State private var editPhotoItem: PhotosPickerItem? = nil
    @State private var isSavingEdit = false
    
    var outing: OutingDTO? {
        NetworkManager.shared.outings.first(where: { $0.id == outingId })
    }
    
    var currentUserName: String {
        AuthManager.shared.currentUser?.fullName ?? "You"
    }
    
    var currentUserId: String {
        AuthManager.shared.currentUser?.id ?? ""
    }
    
    var isHost: Bool {
        guard let o = outing else { return false }
        if let cid = o.creator_id, !cid.isEmpty, !currentUserId.isEmpty {
            return cid == currentUserId
        }
        if let cname = o.creator_name, !cname.isEmpty {
            return cname.lowercased() == currentUserName.lowercased()
        }
        return false
    }
    
    var currentUserRSVP: RSVPDTO? {
        outing?.rsvps.first(where: { $0.user_name.lowercased() == currentUserName.lowercased() })
    }
    
    // MARK: - Reliable Locked and Unlocked Cards Determination
    func effectiveLockedCards(outing: OutingDTO) -> [CardDTO] {
        var result: [CardDTO] = []
        
        // 1. Direct card locks
        let direct = outing.cards.filter { $0.isLockedBool }
        result.append(contentsOf: direct)
        
        // 2. Outing locked_card_id pointer
        if let lockedId = outing.locked_card_id,
           let matched = outing.cards.first(where: { $0.id == lockedId }),
           !result.contains(where: { $0.id == matched.id }) {
            result.append(matched)
        }
        
        // 3. Outing is locked and matches card by venue name
        if outing.isLockedBool && !outing.venue_name.isEmpty && outing.venue_name != "Deciding Together" {
            if let matched = outing.cards.first(where: { $0.name.lowercased() == outing.venue_name.lowercased() }),
               !result.contains(where: { $0.id == matched.id }) {
                result.append(matched)
            }
        }
        
        // 4. Fallback synthetic decision card if outing is locked or venue is set
        if result.isEmpty && (outing.isLockedBool || (!outing.venue_name.isEmpty && outing.venue_name != "Deciding Together")) {
            result.append(
                CardDTO(
                    id: outing.locked_card_id ?? "final_venue_\(outing.id)",
                    outing_id: outing.id,
                    name: outing.venue_name,
                    category: outing.venue_category.isEmpty ? "Hangout Spot" : outing.venue_category,
                    location_description: outing.venue_address.isEmpty ? "Finalized Destination" : outing.venue_address,
                    timing: "10:00 AM – 11:00 PM",
                    rating: 4.8,
                    votes: max(1, outing.goingCount),
                    icon_name: "mappin.circle.fill",
                    link_url: nil,
                    link_title: outing.venue_name,
                    link_image_url: nil,
                    is_locked: 1,
                    voted_by: nil,
                    locked_by: nil
                )
            )
        }
        
        return result
    }
    
    func effectiveUnlockedCards(outing: OutingDTO) -> [CardDTO] {
        let lockedIds = Set(effectiveLockedCards(outing: outing).map { $0.id })
        return outing.cards.filter { card in
            if card.isLockedBool { return false }
            if lockedIds.contains(card.id) { return false }
            if outing.isLockedBool && card.name.lowercased() == outing.venue_name.lowercased() { return false }
            return true
        }
    }
    
    var body: some View {
        Group {
            if let outing = outing {
                VStack(spacing: 0) {
                    // Sub-navigation: Overview | Chat | Cards
                    HStack(spacing: 0) {
                        ForEach(SubTab.allCases, id: \.self) { tab in
                            Button {
                                // A looser spring (lower damping) is what gives the indicator its
                                // little overshoot/wobble as it settles — the "liquid" feel the
                                // flat .28/.75 spring didn't have.
                                withAnimation(.spring(response: 0.45, dampingFraction: 0.62)) {
                                    selectedSubTab = tab
                                }
                                if tab == .chat {
                                    markChatAsRead(count: outing.messages.count)
                                }
                            } label: {
                                VStack(spacing: 8) {
                                    HStack(spacing: 6) {
                                        Text(tab.rawValue)
                                            .font(.subheadline.bold())
                                        let hasUnread = outing.messages.count > lastReadMsgCount && selectedSubTab != .chat
                                        if tab == .chat && hasUnread {
                                            Circle()
                                                .fill(OutingTheme.brandOrange)
                                                .frame(width: 6, height: 6)
                                        } else if tab == .cards {
                                            let count = effectiveUnlockedCards(outing: outing).count
                                            if count > 0 {
                                                Text("\(count)")
                                                    .font(.caption2.bold())
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(selectedSubTab == tab ? OutingTheme.brandOrange : OutingTheme.elevatedCard)
                                                    .foregroundColor(selectedSubTab == tab ? .white : OutingTheme.secondaryText)
                                                    .clipShape(Capsule())
                                            }
                                        }
                                    }
                                    .foregroundColor(selectedSubTab == tab ? OutingTheme.brandOrange : OutingTheme.secondaryText)

                                    // One single indicator shared across all three tabs via
                                    // matchedGeometryEffect — it's the same view "traveling" from
                                    // the old tab's position to the new one (not three separate
                                    // bars popping in/out), which combined with the bouncier
                                    // spring above is what makes it read as flowing/liquid rather
                                    // than snapping instantly.
                                    ZStack {
                                        if selectedSubTab == tab {
                                            Capsule()
                                                .fill(OutingTheme.brandOrange)
                                                .matchedGeometryEffect(id: "subTabIndicator", in: tabIndicatorNamespace)
                                        } else {
                                            Color.clear
                                        }
                                    }
                                    .frame(height: 3)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.top, 8)
                    .background(OutingTheme.cardBackground)
                    
                    Divider()
                    
                    switch selectedSubTab {
                    case .overview:
                        overviewView(outing: outing)
                    case .chat:
                        chatView(outing: outing)
                    case .cards:
                        dynamicCardsView(outing: outing)
                    }
                }
                .navigationTitle(outing.title)
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading outing details...")
                        .font(.caption)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(OutingTheme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if isHost {
                        Button {
                            if let o = outing {
                                editTitle = o.title
                                editDate = o.parsedDate
                                editVenueName = o.venue_name
                                editVenueCategory = o.venue_category
                                editVenueAddress = o.venue_address
                                editNotes = o.notes
                                editImageUrl = o.image_url
                                showingEditOutingSheet = true
                            }
                        } label: {
                            Label("Edit Outing", systemImage: "pencil")
                        }
                        
                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            Label("Cancel Outing", systemImage: "trash")
                        }
                    } else {
                        Button(role: .destructive) {
                            showingLeaveConfirmation = true
                        } label: {
                            Label("Leave Outing", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 20))
                        .foregroundColor(OutingTheme.brandOrange)
                }
            }
        }
        .alert("Cancel Outing", isPresented: $showingDeleteConfirmation) {
            Button("Keep Outing", role: .cancel) { }
            Button("Cancel Outing", role: .destructive) {
                Task {
                    let success = await NetworkManager.shared.deleteOuting(outingId: outingId)
                    if success {
                        let gen = UINotificationFeedbackGenerator()
                        gen.notificationOccurred(.success)
                        dismiss()
                    }
                }
            }
        } message: {
            Text("Are you sure you want to cancel and delete '\(outing?.title ?? "this outing")'? This will remove cards, messages, and RSVPs.")
        }
        .alert("Leave Outing", isPresented: $showingLeaveConfirmation) {
            Button("Stay", role: .cancel) { }
            Button("Leave Outing", role: .destructive) {
                Task {
                    let success = await NetworkManager.shared.leaveOuting(outingId: outingId)
                    if success {
                        let gen = UINotificationFeedbackGenerator()
                        gen.notificationOccurred(.success)
                        dismiss()
                    }
                }
            }
        } message: {
            Text("Are you sure you want to leave '\(outing?.title ?? "this outing")'? You will no longer be listed as attending or receive updates.")
        }
        .alert("Apple Calendar", isPresented: $showingCalendarAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(calendarAlertMessage)
        }
        .alert("Couldn't Update RSVP", isPresented: $showingRSVPErrorAlert) {
            Button("Try Again") {
                if let status = pendingRSVPStatus {
                    updateRSVP(to: status)
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Something went wrong reaching the server. Check your connection and try again.")
        }
        .sheet(item: $editingCard) { card in
            editDecisionCardSheet(card: card)
        }
        .alert("Remove Decision?", isPresented: $showingDeleteDecisionAlert) {
            Button("Keep Decision", role: .cancel) { cardPendingDeletion = nil }
            Button("Remove", role: .destructive) {
                if let card = cardPendingDeletion {
                    Task {
                        _ = await NetworkManager.shared.deleteCard(outingId: outingId, cardId: card.id, userId: currentUserId)
                    }
                    cardPendingDeletion = nil
                }
            }
        } message: {
            Text("Are you sure you want to remove '\(cardPendingDeletion?.name ?? "this decision")'? As the host, removing it will return the outing to group voting.")
        }
        .sheet(isPresented: $showingAddCardSheet) {
            addCardSheetView
        }
        .sheet(isPresented: $showingInviteFriendsSheet) {
            if let o = outing {
                InviteFriendsToOutingSheet(outing: o)
            }
        }
        .sheet(isPresented: $showingEditOutingSheet) {
            NavigationStack {
                Form {
                    Section(header: Text("TITLE & VIBE").font(.caption.bold())) {
                        TextField("Title", text: $editTitle)
                        Picker("Category", selection: $editVenueCategory) {
                            ForEach(["Hangout", "Cafe", "Cinema", "Food", "Trip", "Nightout"], id: \.self) { cat in
                                Text(cat).tag(cat)
                            }
                        }
                    }
                    
                    Section(header: Text("COVER BACKGROUND PHOTO").font(.caption.bold())) {
                        if let img = editImageUrl, !img.isEmpty {
                            CachedRemoteImage(urlString: img) {
                                Color.gray.opacity(0.3)
                            }
                            .frame(height: 100)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        
                        PhotosPicker(selection: $editPhotoItem, matching: .images) {
                            HStack {
                                Image(systemName: "photo.badge.plus")
                                    .foregroundColor(OutingTheme.brandOrange)
                                Text("Choose from Photo Library")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(OutingTheme.primaryText)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach([
                                    ("Movie", "https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=800&q=80"),
                                    ("Cafe", "https://images.unsplash.com/photo-1501339847302-ac426a4a7cbb?w=800&q=80"),
                                    ("Party", "https://images.unsplash.com/photo-1513151233558-d860c5398176?w=800&q=80"),
                                    ("Trek", "https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?w=800&q=80"),
                                    ("Sunset", "https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?w=800&q=80"),
                                    ("Bistro", "https://images.unsplash.com/photo-1516483638261-f4dbaf036963?w=800&q=80")
                                ], id: \.0) { item in
                                    Button {
                                        editImageUrl = item.1
                                    } label: {
                                        CachedRemoteImage(urlString: item.1) {
                                            Color.gray.opacity(0.3)
                                        }
                                        .frame(width: 60, height: 44)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .stroke(editImageUrl == item.1 ? OutingTheme.brandOrange : Color.clear, lineWidth: 2)
                                        )
                                    }
                                }
                            }
                        }
                    }
                    
                    Section(header: Text("DATE & TIME").font(.caption.bold())) {
                        DatePicker("Event Date", selection: $editDate, in: Date()...)
                    }
                    
                    Section(header: Text("VENUE (OPTIONAL)").font(.caption.bold())) {
                        TextField("Venue Name", text: $editVenueName)
                        TextField("Address", text: $editVenueAddress)
                    }
                    
                    Section(header: Text("NOTES").font(.caption.bold())) {
                        TextField("Notes or instructions", text: $editNotes, axis: .vertical)
                            .lineLimit(3...5)
                    }
                }
                .navigationTitle("Edit Outing")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showingEditOutingSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            let title = editTitle.trimmingCharacters(in: .whitespaces)
                            guard !title.isEmpty else { return }
                            isSavingEdit = true
                            Task {
                                let isoDate = ISO8601DateFormatter().string(from: editDate)
                                let success = await NetworkManager.shared.updateOuting(
                                    outingId: outingId,
                                    title: title,
                                    date: isoDate,
                                    venueName: editVenueName,
                                    venueCategory: editVenueCategory,
                                    venueAddress: editVenueAddress,
                                    notes: editNotes,
                                    imageUrl: editImageUrl
                                )
                                await MainActor.run {
                                    isSavingEdit = false
                                    if success {
                                        let gen = UINotificationFeedbackGenerator()
                                        gen.notificationOccurred(.success)
                                        showingEditOutingSheet = false
                                    }
                                }
                            }
                        }
                        .disabled(isSavingEdit || editTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .onChange(of: editPhotoItem) { _, newItem in
                    Task {
                        if let data = try? await newItem?.loadTransferable(type: Data.self),
                           let img = UIImage(data: data) {
                            if let jpeg = img.jpegData(compressionQuality: 0.70) {
                                let base64 = "data:image/jpeg;base64," + jpeg.base64EncodedString()
                                await MainActor.run {
                                    self.editImageUrl = base64
                                }
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            lastReadMsgCount = UserDefaults.standard.integer(forKey: "last_read_msg_count_\(outingId)")
            if selectedSubTab == .chat, let o = outing {
                markChatAsRead(count: o.messages.count)
                NetworkManager.shared.sendChatPresence(outingId: outingId, active: true)
            }
            if selectedSubTab == .cards, let o = outing {
                markCardsAsSeen(count: o.cards.count)
            }
            updateChatHeartbeat()
        }
        .onDisappear {
            // Leaving the screen entirely counts as leaving chat too, whichever tab we were on.
            NetworkManager.shared.sendChatPresence(outingId: outingId, active: false)
            HapticFeedbackEngine.stopHeartbeatScanner()
        }
        .onChange(of: selectedSubTab) { oldTab, newTab in
            if newTab == .chat, let o = outing {
                markChatAsRead(count: o.messages.count)
            }
            if newTab == .cards, let o = outing {
                markCardsAsSeen(count: o.cards.count)
            }
            if oldTab != .chat && newTab == .chat {
                NetworkManager.shared.sendChatPresence(outingId: outingId, active: true)
            } else if oldTab == .chat && newTab != .chat {
                NetworkManager.shared.sendChatPresence(outingId: outingId, active: false)
            }
            updateChatHeartbeat()
        }
        .onChange(of: outing?.messages.count) { _, newCount in
            if selectedSubTab == .chat, let cnt = newCount {
                markChatAsRead(count: cnt)
            }
        }
        .onChange(of: outing?.cards.count) { _, newCount in
            if selectedSubTab == .cards, let cnt = newCount {
                markCardsAsSeen(count: cnt)
            }
        }
        .onChange(of: NetworkManager.shared.activeChatUsers[outingId]) { _, _ in
            updateChatHeartbeat()
        }
    }

    private func markChatAsRead(count: Int) {
        lastReadMsgCount = count
        UserDefaults.standard.set(count, forKey: "last_read_msg_count_\(outingId)")
    }

    // Someone else currently sitting in this same outing's chat gets you the signature
    // "dhag-dhag" heartbeat haptic (HapticFeedbackEngine, the same pattern used for the
    // proximity scanner) for as long as both of you are looking at the chat together.
    private func updateChatHeartbeat() {
        guard selectedSubTab == .chat else {
            HapticFeedbackEngine.stopHeartbeatScanner()
            return
        }
        let others = (NetworkManager.shared.activeChatUsers[outingId] ?? []).filter { $0 != currentUserId }
        if !others.isEmpty {
            HapticFeedbackEngine.startHeartbeatScanner()
        } else {
            HapticFeedbackEngine.stopHeartbeatScanner()
        }
    }

    // Mirrors markChatAsRead: the moment the user opens the Cards tab, today's card count
    // becomes the new baseline, so the outside "what's new" badge (OutingDTO.newCardsCount)
    // drops to 0 for cards until more are added later — independent of whether any of them
    // have been voted on or locked.
    private func markCardsAsSeen(count: Int) {
        UserDefaults.standard.set(count, forKey: "last_seen_card_count_\(outingId)")
    }
    
    // MARK: - 1. OVERVIEW VIEW
    private func overviewView(outing: OutingDTO) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Hero Info Card
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        OutingBadge(text: outing.venue_category.uppercased(), icon: "sparkles")
                        Spacer()
                        if outing.isToday {
                            OutingBadge(text: "TODAY", icon: "flame.fill", color: .green)
                        } else {
                            Text(outing.parsedDate.formatted(.dateTime.weekday(.wide)))
                                .font(.subheadline.bold())
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                    }
                    
                    Text(outing.title)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    if !outing.notes.isEmpty {
                        Text(outing.notes)
                            .font(.subheadline)
                            .foregroundColor(OutingTheme.secondaryText)
                            .lineSpacing(4)
                    }
                }
                .padding(18)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: Color.black.opacity(0.04), radius: 8, y: 3)
                
                // Date & Time + Calendar Sync
                HStack(spacing: 16) {
                    VStack(alignment: .center, spacing: 2) {
                        Text(outing.parsedDate.formatted(.dateTime.month(.abbreviated)).uppercased())
                            .font(.caption2.bold())
                            .foregroundColor(OutingTheme.brandOrange)
                        Text(outing.parsedDate.formatted(.dateTime.day()))
                            .font(.title2.bold())
                            .foregroundColor(OutingTheme.primaryText)
                    }
                    .frame(width: 52, height: 52)
                    .background(OutingTheme.brandOrange.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(outing.parsedDate.formatted(date: .long, time: .omitted))
                            .font(.headline)
                            .foregroundColor(OutingTheme.primaryText)
                        Text(outing.parsedDate.formatted(date: .omitted, time: .shortened))
                            .font(.subheadline)
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                    
                    Spacer()
                    
                    Button {
                        addToCalendar(outing: outing)
                    } label: {
                        Image(systemName: "calendar.badge.plus")
                            .font(.title3)
                            .foregroundColor(OutingTheme.brandOrange)
                            .padding(10)
                            .background(OutingTheme.elevatedCard)
                            .clipShape(Circle())
                    }
                }
                .padding(16)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                
                // 3. THE DECISION (Locked / Finalized Destinations)
                let lockedList = effectiveLockedCards(outing: outing)
                theDecisionSection(outing: outing, lockedCards: lockedList)
                
                // 4. DESTINATION ROUTE & MAP SNIPPET (Directly below Decision and above People)
                OutingReferenceMapSnippetView(outing: outing, lockedCards: lockedList)
                
                // RSVP Section (Real Database Sync)
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("YOUR RSVP")
                            .font(.caption.bold())
                            .foregroundColor(OutingTheme.secondaryText)
                        Spacer()
                        Text("\(outing.goingCount) Going • \(outing.maybeCount) Maybe")
                            .font(.caption.bold())
                            .foregroundColor(OutingTheme.brandOrange)
                    }
                    
                    HStack(spacing: 8) {
                        ForEach(["Going", "Maybe", "Can't Go"], id: \.self) { status in
                            let isSelected = currentUserRSVP?.status.lowercased() == status.lowercased()
                            Button {
                                updateRSVP(to: status)
                            } label: {
                                Text(status)
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(isSelected ? OutingTheme.brandOrange : OutingTheme.elevatedCard)
                                    .foregroundColor(isSelected ? .white : OutingTheme.primaryText)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                    
                    // Attendee List
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ATTENDEES (\(outing.rsvps.count))")
                            .font(.caption2.bold())
                            .foregroundColor(OutingTheme.secondaryText)
                            .padding(.top, 4)
                        
                        ForEach(outing.rsvps) { rsvp in
                            HStack {
                                Circle()
                                    .fill(colorForUser(rsvp.user_name))
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Text(String(rsvp.user_name.prefix(1)).uppercased())
                                            .font(.caption.bold())
                                            .foregroundColor(.white)
                                    )
                                Text(rsvp.user_name)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(OutingTheme.primaryText)
                                Spacer()
                                Text(rsvp.status)
                                    .font(.caption.bold())
                                    .foregroundColor(rsvp.status.lowercased() == "going" ? .green : .orange)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.gray.opacity(0.1))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                .padding(18)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                
                // Live ETA Status (ONLY visible when the outing is currently active after its start time)
                if outing.isCurrentlyActive {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Image(systemName: "location.fill")
                                .foregroundColor(OutingTheme.brandOrange)
                            Text("LIVE HANGOUT STATUS")
                                .font(.caption.bold())
                                .foregroundColor(OutingTheme.secondaryText)
                            Spacer()
                            Text("ACTIVE NOW")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.green)
                                .clipShape(Capsule())
                        }
                        
                        // Active Friends ETA List
                        let friendsOnWay = (NetworkManager.shared.activeOutingETAs[outing.id]?.values.filter { $0.user_id != currentUserId } ?? []).sorted { $0.timestamp > $1.timestamp }
                        if !friendsOnWay.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(friendsOnWay) { friendAlert in
                                    HStack(spacing: 10) {
                                        Image(systemName: "figure.walk.motion")
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundColor(.green)
                                        Text(friendAlert.message)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(OutingTheme.primaryText)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.green.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                            }
                        }
                        
                        // Current User Status
                        if let myAlert = NetworkManager.shared.activeOutingETAs[outing.id]?[currentUserId] {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text("You: Arriving in ~\(myAlert.eta_minutes) min")
                                    .font(.subheadline.bold())
                                    .foregroundColor(OutingTheme.primaryText)
                            }
                            .padding(12)
                            .background(Color.green.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        
                        Button {
                            let isAlreadyOnWay = NetworkManager.shared.activeOutingETAs[outing.id]?[currentUserId] != nil
                            triggerOnMyWay(minutes: isAlreadyOnWay ? 10 : 20)
                        } label: {
                            HStack {
                                Image(systemName: "paperplane.fill")
                                let isAlreadyOnWay = NetworkManager.shared.activeOutingETAs[outing.id]?[currentUserId] != nil
                                Text(isAlreadyOnWay ? "Update ETA: In 10 Minutes" : "I'm On My Way! (Notify Friends)")
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                    .padding(18)
                    .background(OutingTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                
                // In-App Invite + Native Share Link
                VStack(spacing: 10) {
                    Button {
                        showingInviteFriendsSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "person.badge.plus")
                            Text("Invite Friends to Outing")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    
                    ShareLink(
                        item: "Join my outing '\(outing.title)' at \(outing.venue_name) on \(outing.parsedDate.formatted(date: .abbreviated, time: .shortened))! Open in Outing App."
                    ) {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("Share Link Externally")
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                .padding(.top, 4)
            }
            .padding(.horizontal)
            .padding(.vertical, 16)
        }
    }
    
    // MARK: - 1B. The Decision Section View
    @ViewBuilder
    private func theDecisionSection(outing: OutingDTO, lockedCards: [CardDTO]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(.green)
                    Text("THE DECISION")
                        .font(.system(size: 13, weight: .bold))
                        .tracking(1.0)
                        .foregroundColor(OutingTheme.primaryText)
                }
                Spacer()
                if !lockedCards.isEmpty {
                    Text("\(lockedCards.count) Finalized")
                        .font(.caption2.bold())
                        .foregroundColor(.green)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.12))
                        .clipShape(Capsule())
                }
            }
            
            if !lockedCards.isEmpty {
                VStack(spacing: 12) {
                    ForEach(lockedCards) { card in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .top, spacing: 12) {
                                // Photo Thumbnail
                                if let imgBase64 = card.link_image_url,
                                   let data = Data(base64Encoded: imgBase64),
                                   let uiImg = UIImage(data: data) {
                                    Image(uiImage: uiImg)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 72, height: 72)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                } else if let imgUrl = card.link_image_url, imgUrl.hasPrefix("http"), let url = URL(string: imgUrl) {
                                    AsyncImage(url: url) { phase in
                                        if let img = phase.image {
                                            img.resizable()
                                                .aspectRatio(contentMode: .fill)
                                                .frame(width: 72, height: 72)
                                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        } else {
                                            RoundedRectangle(cornerRadius: 12)
                                                .fill(Color.gray.opacity(0.2))
                                                .frame(width: 72, height: 72)
                                                .overlay(Image(systemName: "mappin.circle.fill").foregroundColor(OutingTheme.brandOrange))
                                        }
                                    }
                                } else {
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(LinearGradient(colors: [Color(hex: "FF6542"), Color(hex: "FF855D")], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 72, height: 72)
                                        .overlay(Image(systemName: "mappin.and.ellipse").foregroundColor(.white))
                                }
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(card.category.uppercased())
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(.green)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.green.opacity(0.12))
                                            .clipShape(Capsule())
                                        
                                        Spacer()
                                        
                                        if card.rating > 0 {
                                        HStack(spacing: 3) {
                                            Image(systemName: "star.fill")
                                                .font(.caption2)
                                                .foregroundColor(.yellow)
                                            Text(String(format: "%.1f", card.rating))
                                                .font(.caption.bold())
                                                .foregroundColor(OutingTheme.primaryText)
                                        }
                                        }
                                    }
                                    
                                    Text(card.name)
                                        .font(.system(.headline, design: .rounded, weight: .bold))
                                        .foregroundColor(OutingTheme.primaryText)
                                        .lineLimit(1)
                                    
                                    Text(card.location_description)
                                        .font(.caption)
                                        .foregroundColor(OutingTheme.secondaryText)
                                        .lineLimit(1)
                                    
                                    HStack(spacing: 4) {
                                        Image(systemName: "clock")
                                            .font(.caption2)
                                            .foregroundColor(OutingTheme.secondaryText)
                                        Text(card.timing)
                                            .font(.caption2)
                                            .foregroundColor(OutingTheme.secondaryText)
                                    }
                                }
                            }
                            
                            Divider()
                            
                            // Bottom Action Row: Editable by anyone, Deletable ONLY by Host
                            HStack {
                                Button {
                                    editCardName = card.name
                                    editCardCategory = card.category
                                    editCardTiming = card.timing
                                    editCardAddress = card.location_description
                                    editingCard = card
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "pencil")
                                            .font(.caption.bold())
                                        Text("Edit Details")
                                            .font(.caption.bold())
                                    }
                                    .foregroundColor(OutingTheme.brandOrange)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(OutingTheme.brandOrange.opacity(0.1))
                                    .clipShape(Capsule())
                                }
                                
                                Spacer()
                                
                                if isHost {
                                    Button(role: .destructive) {
                                        cardPendingDeletion = card
                                        showingDeleteDecisionAlert = true
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "trash")
                                                .font(.caption)
                                            Text("Remove")
                                                .font(.caption.bold())
                                        }
                                        .foregroundColor(.red)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.red.opacity(0.1))
                                        .clipShape(Capsule())
                                    }
                                } else {
                                    HStack(spacing: 4) {
                                        Image(systemName: "lock.fill")
                                            .font(.caption2)
                                        Text("Host controls deletion")
                                            .font(.caption2)
                                    }
                                    .foregroundColor(OutingTheme.secondaryText)
                                }
                            }
                        }
                        .padding(16)
                        .background(OutingTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.green.opacity(0.3), lineWidth: 1.5)
                        )
                        .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
                    }
                }
            } else {
                // Pending Decision Placeholder
                VStack(spacing: 12) {
                    Image(systemName: "questionmark.circle.dashed")
                        .font(.system(size: 32))
                        .foregroundColor(OutingTheme.brandOrange.opacity(0.8))
                    
                    VStack(spacing: 4) {
                        Text("No Decision Finalized Yet")
                            .font(.subheadline.bold())
                            .foregroundColor(OutingTheme.primaryText)
                        Text("Your crew is proposing and voting on spots in Cards. Cast your votes or finalize the top pick.")
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                    }
                    
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                            selectedSubTab = .cards
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text("Open Venue Cards")
                                .font(.caption.bold())
                            Image(systemName: "arrow.right")
                                .font(.caption2.bold())
                        }
                        .foregroundColor(OutingTheme.brandOrange)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(OutingTheme.brandOrange.opacity(0.12))
                        .clipShape(Capsule())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(OutingTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }
    
    // MARK: - 2. IN-OUTING CHAT VIEW (Professional, Left/Right Bubbles, Offline-Safe)
    private func chatView(outing: OutingDTO) -> some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    if outing.messages.isEmpty {
                        VStack(spacing: 14) {
                            Image(systemName: "bubble.left.and.bubble.right.fill")
                                .font(.system(size: 42))
                                .foregroundColor(OutingTheme.brandOrange.opacity(0.8))
                            Text("Welcome to '\(outing.title)' Chat")
                                .font(.headline)
                                .foregroundColor(OutingTheme.primaryText)
                            Text("Drop plans, coordinate meeting spots, and message your crew in real-time.")
                                .font(.subheadline)
                                .foregroundColor(OutingTheme.secondaryText)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 32)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(outing.messages.enumerated()), id: \.element.id) { index, msg in
                                if shouldShowDateDivider(messages: outing.messages, currentIndex: index) {
                                    dateDividerPill(for: msg.timestamp)
                                        .padding(.vertical, 6)
                                }
                                
                                // Sanitize corrupted cached messages where sender_name/text were swapped
                                let displayName: String = {
                                    let name = msg.sender_name
                                    // If sender_name looks like a UUID, it's corrupted — use text or fallback
                                    if name.count > 30, name.contains("-"),
                                       UUID(uuidString: name) != nil {
                                        return (!msg.text.isEmpty && msg.text.count < 30) ? msg.text : currentUserName
                                    }
                                    return name
                                }()
                                let displayText: String = {
                                    let name = msg.sender_name
                                    if name.count > 30, name.contains("-"),
                                       UUID(uuidString: name) != nil {
                                        if msg.text == displayName {
                                            return "👋 Hello!"
                                        }
                                    }
                                    return msg.text
                                }()
                                
                                let isMe = (msg.sender_id != nil && msg.sender_id == currentUserId) ||
                                           (msg.sender_name == currentUserId) ||
                                           displayName.lowercased() == currentUserName.lowercased() ||
                                           displayName.lowercased() == "you"
                                
                                HStack(alignment: .bottom, spacing: 8) {
                                    if isMe {
                                        Spacer(minLength: 40)
                                        
                                        // My Sent Message (Right Side)
                                        VStack(alignment: .trailing, spacing: 4) {
                                            Text(displayText.isEmpty ? " " : displayText)
                                                .font(.system(size: 15))
                                                .foregroundColor(.white)
                                                .lineSpacing(2)
                                                .fixedSize(horizontal: false, vertical: true)
                                            
                                            HStack(spacing: 4) {
                                                Text(msg.formattedTime)
                                                    .font(.system(size: 10, weight: .medium))
                                                    .foregroundColor(Color.white.opacity(0.8))
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .foregroundColor(Color.white.opacity(0.8))
                                            }
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .background(
                                            LinearGradient(
                                                colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .clipShape(RoundedCornerShape(radius: 18, corners: [.topLeft, .topRight, .bottomLeft]))
                                        .shadow(color: Color(hex: "FF6542").opacity(0.25), radius: 4, y: 2)
                                    } else {
                                        // Friend Received Message (Left Side)
                                        Circle()
                                            .fill(colorForUser(displayName))
                                            .frame(width: 32, height: 32)
                                            .overlay(
                                                Text(String(displayName.prefix(1)).uppercased())
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundColor(.white)
                                            )
                                        
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(displayName)
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(colorForUser(displayName))
                                            
                                            Text(displayText.isEmpty ? " " : displayText)
                                                .font(.system(size: 15))
                                                .foregroundColor(OutingTheme.primaryText)
                                                .lineSpacing(2)
                                                .fixedSize(horizontal: false, vertical: true)
                                            
                                            HStack {
                                                Spacer()
                                                Text(msg.formattedTime)
                                                    .font(.system(size: 10))
                                                    .foregroundColor(OutingTheme.secondaryText)
                                            }
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .background(OutingTheme.cardBackground)
                                        .clipShape(RoundedCornerShape(radius: 18, corners: [.topLeft, .topRight, .bottomRight]))
                                        .overlay(
                                            RoundedCornerShape(radius: 18, corners: [.topLeft, .topRight, .bottomRight])
                                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                        )
                                        .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
                                        
                                        Spacer(minLength: 40)
                                    }
                                }
                                .id(msg.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                }
                .onChange(of: outing.messages.count) { _, _ in
                    if let last = outing.messages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
            
            // Professional Bottom Input Bar
            HStack(spacing: 10) {
                TextField("Message \(outing.title)...", text: $chatInputText)
                    .font(.system(size: 15))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(OutingTheme.elevatedCard)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
                
                Button {
                    sendChatMessage()
                } label: {
                    ZStack {
                        Circle()
                            .fill(
                                chatInputText.trimmingCharacters(in: .whitespaces).isEmpty
                                ? LinearGradient(colors: [Color.gray.opacity(0.4), Color.gray.opacity(0.4)], startPoint: .top, endPoint: .bottom)
                                : LinearGradient(colors: [Color(hex: "FF6542"), Color(hex: "FF855D")], startPoint: .topLeading, endPoint: .bottomTrailing)
                            )
                            .frame(width: 40, height: 40)
                        
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .disabled(chatInputText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(OutingTheme.cardBackground)
            .overlay(Divider(), alignment: .top)
        }
    }
    
    // MARK: - 3. DYNAMIC CARDS VIEW (Grouped by Category + Lock on Consensus)
    private func dynamicCardsView(outing: OutingDTO) -> some View {
        let unlockedCards = effectiveUnlockedCards(outing: outing).sorted { $0.votes > $1.votes }
        let topPickCandidate = unlockedCards.first
        
        let filteredCards = unlockedCards.filter { card in
            if selectedCategoryFilter == .all { return true }
            return categoryGroup(for: card.category) == selectedCategoryFilter
        }
        
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("DYNAMIC VENUE CARDS")
                            .font(.caption.bold())
                            .foregroundColor(OutingTheme.brandOrange)
                        Text("Shared by your crew · Vote & finalize")
                            .font(.headline)
                            .foregroundColor(OutingTheme.primaryText)
                    }
                    Spacer()
                    Button {
                        showingAddCardSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.caption.bold())
                            Text("Drop Link")
                                .font(.caption.bold())
                        }
                        .foregroundColor(OutingTheme.brandOrange)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(OutingTheme.brandOrange.opacity(0.12))
                        .clipShape(Capsule())
                    }
                }
                .padding(.horizontal)
                .padding(.top, 14)
                
                // Category Filter Pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(OutingCardCategoryGroup.allCases) { cat in
                            let count = cat == .all ? unlockedCards.count : unlockedCards.filter { categoryGroup(for: $0.category) == cat }.count
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    selectedCategoryFilter = cat
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: cat.iconName)
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(cat.rawValue)
                                        .font(.subheadline.bold())
                                    Text("\(count)")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(selectedCategoryFilter == cat ? Color.white.opacity(0.25) : Color.gray.opacity(0.15))
                                        .clipShape(Capsule())
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(selectedCategoryFilter == cat ? OutingTheme.brandOrange : OutingTheme.cardBackground)
                                .foregroundColor(selectedCategoryFilter == cat ? .white : OutingTheme.primaryText)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule().stroke(Color.white.opacity(selectedCategoryFilter == cat ? 0 : 0.08), lineWidth: 1)
                                )
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                
                if filteredCards.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "square.stack.3d.up.slash")
                            .font(.system(size: 40))
                            .foregroundColor(OutingTheme.brandOrange.opacity(0.6))
                        Text("No cards in \(selectedCategoryFilter.rawValue)")
                            .font(.headline)
                            .foregroundColor(OutingTheme.primaryText)
                        Text("Share a place link from Zomato, Google Maps, or Instagram to add it to the deck.")
                            .font(.subheadline)
                            .foregroundColor(OutingTheme.secondaryText)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    let groupsToShow: [OutingCardCategoryGroup] = selectedCategoryFilter == .all
                        ? [.food, .movies, .spots, .other]
                        : [selectedCategoryFilter]
                    
                    VStack(spacing: 22) {
                        ForEach(groupsToShow) { group in
                            let cardsInGroup = filteredCards.filter { categoryGroup(for: $0.category) == group }
                            if !cardsInGroup.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Text(group.rawValue.uppercased())
                                            .font(.system(size: 12, weight: .bold))
                                            .tracking(1.2)
                                            .foregroundColor(OutingTheme.brandOrange)
                                        
                                        Spacer()
                                        
                                        Text("\(cardsInGroup.count) spots")
                                            .font(.caption2.bold())
                                            .foregroundColor(OutingTheme.secondaryText)
                                    }
                                    .padding(.horizontal, 4)
                                    
                                    ForEach(cardsInGroup) { card in
                                        let isTopPick = (topPickCandidate?.id == card.id && !card.isLockedBool && card.votes > 0)
                                        renderVenueCard(card: card, isTopPick: isTopPick, outing: outing)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.bottom, 36)
        }
    }
    
    // MARK: - Render Individual Venue Card
    @ViewBuilder
    private func renderVenueCard(card: CardDTO, isTopPick: Bool, outing: OutingDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        if card.isLockedBool {
                            HStack(spacing: 4) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 9, weight: .bold))
                                Text("FINALIZED DECISION")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.green)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                        } else if isTopPick {
                            HStack(spacing: 4) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 9, weight: .bold))
                                Text("TOP PICK")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(OutingTheme.brandOrange)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                        }
                        
                        Text(card.category)
                            .font(.caption2.bold())
                            .foregroundColor(OutingTheme.secondaryText)
                    }
                    
                    Text(card.name)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundColor(OutingTheme.primaryText)
                    
                    Text(card.location_description)
                        .font(.caption)
                        .foregroundColor(OutingTheme.secondaryText)
                }
                
                Spacer()
                
                if card.isLockedBool {
                    Text("Locked ✓")
                        .font(.caption.bold())
                        .foregroundColor(.green)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.green.opacity(0.12))
                        .clipShape(Capsule())
                } else {
                    let hasVoted = (card.voted_by?.contains(currentUserId) ?? false) ||
                                   (!currentUserName.isEmpty && (card.voted_by?.contains(currentUserName) ?? false))
                    Button {
                        let impact = UIImpactFeedbackGenerator(style: .medium)
                        impact.impactOccurred()
                        Task {
                            await NetworkManager.shared.voteCard(outingId: outing.id, cardId: card.id)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: hasVoted ? "heart.fill" : "heart")
                                .foregroundColor(hasVoted ? Color(hex: "FF3B30") : OutingTheme.secondaryText)
                            Text("\(card.votes)")
                                .font(.subheadline.bold())
                                .foregroundColor(hasVoted ? Color(hex: "FF3B30") : OutingTheme.primaryText)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(hasVoted ? Color(hex: "FF3B30").opacity(0.12) : OutingTheme.elevatedCard)
                        .clipShape(Capsule())
                    }
                }
            }
            
            // Photo Thumbnail
            if let imgBase64 = card.link_image_url,
               let data = Data(base64Encoded: imgBase64),
               let uiImg = UIImage(data: data) {
                Image(uiImage: uiImg)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .frame(height: 140)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else if let imgUrl = card.link_image_url, imgUrl.hasPrefix("http"), let url = URL(string: imgUrl) {
                AsyncImage(url: url) { phase in
                    if let img = phase.image {
                        img.resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(maxWidth: .infinity)
                            .frame(height: 140)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            
            HStack(spacing: 14) {
                if card.rating > 0 {
                HStack(spacing: 3) {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundColor(.yellow)
                    Text(String(format: "%.1f", card.rating))
                        .font(.caption.bold())
                        .foregroundColor(OutingTheme.primaryText)
                }
                }
                Text("•")
                    .foregroundColor(OutingTheme.secondaryText)
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption2)
                    Text(card.timing)
                        .font(.caption)
                }
                .foregroundColor(OutingTheme.secondaryText)
                
                Spacer()
                
                if let linkUrl = card.link_url, let url = URL(string: linkUrl) {
                    Button {
                        UIApplication.shared.open(url)
                    } label: {
                        HStack(spacing: 4) {
                            Text("View Spot")
                                .font(.caption.bold())
                            Image(systemName: "arrow.up.right")
                                .font(.caption2.bold())
                        }
                        .foregroundColor(OutingTheme.brandOrange)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(OutingTheme.brandOrange.opacity(0.1))
                        .clipShape(Capsule())
                    }
                }
            }
            
            // CONSENSUS LOCK LOGIC
            let totalMembers = max(1, outing.rsvps.filter { $0.status.lowercased() == "going" || $0.status.lowercased() == "invited" }.count)
            let likeCount = card.voted_by?.count ?? card.votes
            let allMembersLiked = (likeCount >= totalMembers) && (totalMembers > 0) && (likeCount > 0)
            let lockedUsers = card.locked_by ?? []
            let locksCount = lockedUsers.count
            let hasCurrentLocked = lockedUsers.contains(currentUserId) || (!currentUserId.isEmpty && lockedUsers.contains(currentUserName))
            
            if !card.isLockedBool {
                if !allMembersLiked {
                    // Lock NOT activated yet — waiting for all members to like
                    HStack(spacing: 6) {
                        Image(systemName: "heart.slash")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OutingTheme.secondaryText)
                        Text("Locked until all members like (\(likeCount)/\(totalMembers) liked)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OutingTheme.secondaryText)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.top, 2)
                } else {
                    // All members liked! Locking is active!
                    VStack(spacing: 6) {
                        HStack {
                            HStack(spacing: 4) {
                                Image(systemName: "lock.circle.fill")
                                    .font(.caption.bold())
                                    .foregroundColor(OutingTheme.brandOrange)
                                Text("Consensus Lock Progress")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(OutingTheme.primaryText)
                            }
                            Spacer()
                            Text("\(locksCount)/\(totalMembers) Locked")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(OutingTheme.brandOrange)
                        }
                        
                        // Progress bar
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.gray.opacity(0.2))
                                    .frame(height: 5)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: g.size.width * CGFloat(min(1.0, Double(locksCount) / Double(totalMembers))), height: 5)
                            }
                        }
                        .frame(height: 5)
                        
                        if hasCurrentLocked {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text("Locked by You ✓ (\(totalMembers - locksCount) more needed)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.green)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.green.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            Button {
                                let gen = UINotificationFeedbackGenerator()
                                gen.notificationOccurred(.success)
                                Task {
                                    _ = await NetworkManager.shared.lockCard(outingId: outing.id, cardId: card.id, userId: currentUserId)
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "lock.shield.fill")
                                        .font(.subheadline.bold())
                                    Text("Lock as Final Decision (\(locksCount)/\(totalMembers))")
                                        .font(.subheadline.bold())
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(
                                    LinearGradient(
                                        colors: [Color(hex: "FF6542"), Color(hex: "FF855D")],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .shadow(color: Color(hex: "FF6542").opacity(0.3), radius: 6, y: 2)
                            }
                        }
                    }
                    .padding(.top, 4)
                }
            }
        }
        .padding(16)
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
    }
    
    // MARK: - Edit Decision Card Sheet
    @ViewBuilder
    private func editDecisionCardSheet(card: CardDTO) -> some View {
        NavigationStack {
            Form {
                Section(header: Text("PLACE NAME").font(.caption.bold())) {
                    TextField("Name", text: $editCardName)
                }
                
                Section(header: Text("CATEGORY").font(.caption.bold())) {
                    Picker("Category", selection: $editCardCategory) {
                        ForEach(["Restaurant", "Cafe", "Cinema & Movies", "Tourist Spot", "Lounge & Bar", "Hangout Spot"], id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }
                }
                
                Section(header: Text("OPERATING HOURS / TIMING").font(.caption.bold())) {
                    TextField("e.g. 11:00 AM – 11:00 PM", text: $editCardTiming)
                }
                
                Section(header: Text("LOCATION / ADDRESS").font(.caption.bold())) {
                    TextField("Address or area", text: $editCardAddress)
                }
            }
            .navigationTitle("Edit Finalized Spot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { editingCard = nil }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let name = editCardName.trimmingCharacters(in: .whitespaces)
                        guard !name.isEmpty else { return }
                        Task {
                            _ = await NetworkManager.shared.updateCard(
                                outingId: outingId,
                                cardId: card.id,
                                name: name,
                                category: editCardCategory,
                                timing: editCardTiming.trimmingCharacters(in: .whitespaces),
                                locationDescription: editCardAddress.trimmingCharacters(in: .whitespaces)
                            )
                            await MainActor.run {
                                let gen = UINotificationFeedbackGenerator()
                                gen.notificationOccurred(.success)
                                editingCard = nil
                            }
                        }
                    }
                    .font(.headline.bold())
                    .foregroundColor(OutingTheme.brandOrange)
                }
            }
        }
    }
    
    // Add Card Sheet (Real Server Extraction + On-Device Fallback)
    private var addCardSheetView: some View {
        NavigationStack {
            Form {
                Section(
                    header: Text("SHARE / PASTE A LINK").font(.caption.bold()),
                    footer: Text("Drop any place link from Zomato, Google Maps, Swiggy, Instagram, or BookMyShow. The server extracts the real restaurant name, opening hours, and rating.").font(.caption2)
                ) {
                    HStack {
                        TextField("Paste Zomato, Maps, or Cafe URL...", text: $newCardLink)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                        
                        if isFetchingLink {
                            ProgressView()
                                .padding(.horizontal, 4)
                        } else {
                            Button("Auto-Extract") {
                                fetchLinkInfo()
                            }
                            .font(.caption.bold())
                            .foregroundColor(newCardLink.isEmpty ? .gray : OutingTheme.brandOrange)
                            .disabled(newCardLink.isEmpty)
                        }
                    }
                    
                    if let status = extractionStatusText {
                        Text(status)
                            .font(.caption2)
                            .foregroundColor(status.contains("⚡") ? OutingTheme.brandOrange : OutingTheme.secondaryText)
                    }
                    
                    if let place = fetchedSmartPlace {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                if let imgUrl = place.link_image_url, let url = URL(string: imgUrl) {
                                    AsyncImage(url: url) { phase in
                                        switch phase {
                                        case .success(let image):
                                            image
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        default:
                                            Image(systemName: place.icon_name)
                                                .font(.title2)
                                                .foregroundColor(OutingTheme.brandOrange)
                                        }
                                    }
                                    .frame(width: 56, height: 56)
                                    .background(OutingTheme.brandOrange.opacity(0.1))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                } else {
                                    Image(systemName: place.icon_name)
                                        .font(.title2)
                                        .foregroundColor(OutingTheme.brandOrange)
                                        .frame(width: 56, height: 56)
                                        .background(OutingTheme.brandOrange.opacity(0.1))
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                                
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(place.name)
                                            .font(.subheadline.bold())
                                            .foregroundColor(OutingTheme.primaryText)
                                            .lineLimit(1)
                                        
                                        Spacer()
                                        
                                        if place.rating > 0 {
                                        HStack(spacing: 3) {
                                            Image(systemName: "star.fill")
                                                .font(.caption2)
                                                .foregroundColor(.yellow)
                                            Text(String(format: "%.1f", place.rating))
                                                .font(.caption.bold())
                                                .foregroundColor(OutingTheme.primaryText)
                                        }
                                        }
                                    }
                                    
                                    HStack(spacing: 6) {
                                        Text(place.category)
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(OutingTheme.brandOrange.opacity(0.12))
                                            .foregroundColor(OutingTheme.brandOrange)
                                            .clipShape(Capsule())
                                        
                                        if let dom = place.domain, !dom.isEmpty {
                                            Text(dom)
                                                .font(.caption2)
                                                .foregroundColor(OutingTheme.secondaryText)
                                        }
                                    }
                                    
                                    if !place.location_description.isEmpty {
                                        Text(place.location_description)
                                            .font(.caption2)
                                            .foregroundColor(OutingTheme.secondaryText)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            
                            if let summary = place.summary, !summary.isEmpty {
                                Text(summary)
                                    .font(.caption)
                                    .foregroundColor(OutingTheme.primaryText)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color(uiColor: .secondarySystemBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .padding(.vertical, 4)
                    } else if let meta = fetchedMetadata {
                        HStack(spacing: 12) {
                            if let imgBase64 = meta.imageBase64,
                               let data = Data(base64Encoded: imgBase64),
                               let uiImg = UIImage(data: data) {
                                Image(uiImage: uiImg)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 48, height: 48)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            } else {
                                Image(systemName: "mappin.circle.fill")
                                    .font(.title)
                                    .foregroundColor(OutingTheme.brandOrange)
                                    .frame(width: 48, height: 48)
                            }
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(meta.title)
                                    .font(.subheadline.bold())
                                    .foregroundColor(OutingTheme.primaryText)
                                    .lineLimit(2)
                                Text(meta.domain)
                                    .font(.caption2)
                                    .foregroundColor(OutingTheme.secondaryText)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                
                Section(header: Text("MANUAL OVERRIDE (OPTIONAL)").font(.caption.bold())) {
                    TextField("Venue Name", text: $newCardName)
                    Picker("Category", selection: $newCardCategory) {
                        ForEach(["Restaurant", "Cafe", "Lounge & Bar", "Cinema & Movies", "Tourist Spot", "Outdoor & Adventure", "Gaming & Fun", "Hangout Spot"], id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }
                    TextField("Operating Hours (e.g. 10 AM - 10 PM)", text: $newCardTiming)
                }
            }
            .navigationTitle("Drop a Place Link")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        newCardName = ""
                        newCardLink = ""
                        fetchedMetadata = nil
                        fetchedSmartPlace = nil
                        extractionStatusText = nil
                        showingAddCardSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        submitNewCard()
                    } label: {
                        if isSubmittingCard {
                            ProgressView()
                        } else {
                            Text("Add to Cards")
                                .bold()
                        }
                    }
                    .font(.headline.bold())
                    .foregroundColor(OutingTheme.brandOrange)
                    .disabled((newCardLink.trimmingCharacters(in: .whitespaces).isEmpty && newCardName.trimmingCharacters(in: .whitespaces).isEmpty) || isSubmittingCard)
                }
            }
        }
    }
    
    private func fetchLinkInfo() {
        let clean = extractCleanUrl(from: newCardLink)
        guard !clean.isEmpty else { return }
        isFetchingLink = true
        extractionStatusText = nil
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()
        
        Task {
            // 1. First attempt full server AI Smart Place Engine
            if let place = await NetworkManager.shared.extractSmartPlace(url: clean, sharedBy: currentUserName) {
                await MainActor.run {
                    self.fetchedSmartPlace = place
                    if !isGibberishTitle(place.name) {
                        self.newCardName = place.name
                    }
                    if !place.category.isEmpty {
                        self.newCardCategory = place.category
                    }
                    if !place.timing.isEmpty {
                        self.newCardTiming = place.timing
                    }
                    self.extractionStatusText = "⚡ Extracted via \(place.domain ?? "Smart Engine")"
                    self.isFetchingLink = false
                    let successHaptic = UINotificationFeedbackGenerator()
                    successHaptic.notificationOccurred(.success)
                }
                return
            }
            
            // 2. Fallback to LinkMetadataService
            if let meta = await LinkMetadataService.shared.fetchMetadata(for: clean) {
                await MainActor.run {
                    self.fetchedMetadata = meta
                    if let smart = meta.smartPlace {
                        self.fetchedSmartPlace = smart
                        self.newCardName = smart.name
                        if !smart.category.isEmpty { self.newCardCategory = smart.category }
                        if !smart.timing.isEmpty { self.newCardTiming = smart.timing }
                        self.extractionStatusText = "⚡ Extracted via \(smart.domain ?? "Smart Engine")"
                    } else if self.newCardName.isEmpty && !isGibberishTitle(meta.title) {
                        self.newCardName = meta.title
                    }
                    self.isFetchingLink = false
                }
            } else {
                await MainActor.run {
                    self.extractionStatusText = "Could not auto-extract details. Enter venue name below."
                    self.isFetchingLink = false
                }
            }
        }
    }
    
    private func submitNewCard() {
        let cleanUrl = extractCleanUrl(from: newCardLink)
        let placeName = newCardName.trimmingCharacters(in: .whitespaces).isEmpty 
            ? (fetchedSmartPlace?.name ?? fetchedMetadata?.title ?? "Shared Place")
            : newCardName.trimmingCharacters(in: .whitespaces)
        
        isSubmittingCard = true
        let haptic = UINotificationFeedbackGenerator()
        
        Task {
            if let place = fetchedSmartPlace {
                _ = await NetworkManager.shared.addCard(
                    outingId: outingId,
                    name: placeName,
                    category: newCardCategory,
                    timing: newCardTiming,
                    locationDescription: place.location_description,
                    linkUrl: place.link_url ?? cleanUrl,
                    linkTitle: placeName,
                    linkImageUrl: place.link_image_url
                )
            } else if !cleanUrl.isEmpty {
                let res = await NetworkManager.shared.addCardFromUrl(outingId: outingId, url: cleanUrl, sharedBy: currentUserName)
                if res == nil && !placeName.isEmpty {
                    _ = await NetworkManager.shared.addCard(
                        outingId: outingId,
                        name: placeName,
                        category: newCardCategory,
                        timing: newCardTiming,
                        locationDescription: "Shared Destination",
                        linkUrl: cleanUrl,
                        linkTitle: placeName,
                        linkImageUrl: nil
                    )
                }
            } else if !placeName.isEmpty {
                _ = await NetworkManager.shared.addCard(
                    outingId: outingId,
                    name: placeName,
                    category: newCardCategory,
                    timing: newCardTiming,
                    locationDescription: "Manual Suggestion",
                    linkUrl: nil,
                    linkTitle: placeName,
                    linkImageUrl: nil
                )
            }
            
            await MainActor.run {
                haptic.notificationOccurred(.success)
                newCardName = ""
                newCardLink = ""
                fetchedMetadata = nil
                fetchedSmartPlace = nil
                extractionStatusText = nil
                isSubmittingCard = false
                showingAddCardSheet = false
            }
        }
    }
    
    // MARK: - Actions
    private func sendChatMessage() {
        let text = chatInputText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        chatInputText = ""
        
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        
        Task {
            await NetworkManager.shared.postChatMessage(outingId: outingId, senderName: currentUserName, text: text)
        }
    }
    
    private func updateRSVP(to status: String) {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        Task {
            // Local state already updates instantly (optimistic update inside updateRSVP itself);
            // this await is just to catch an actual failure so we can tell the user and offer a
            // retry, not to gate anything visible on the response.
            let success = await NetworkManager.shared.updateRSVP(outingId: outingId, userName: currentUserName, status: status)
            if !success {
                pendingRSVPStatus = status
                showingRSVPErrorAlert = true
            }
        }
    }
    
    private func triggerOnMyWay(minutes: Int = 20) {
        withAnimation(.spring()) {
            etaStatusText = "You're on the way! (~\(minutes)m)"
        }
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        
        Task {
            await NetworkManager.shared.sendOnMyWay(outingId: outingId, etaMinutes: minutes)
            await NetworkManager.shared.updateFriendStatus(name: currentUserName, statusText: "On my way! Arriving in ~\(minutes) minutes", etaMinutes: minutes, isAtVenue: false)
        }
    }
    
    private func openInAppleMaps(outing: OutingDTO) {
        let searchQuery = outing.venue_address.isEmpty ? outing.venue_name : "\(outing.venue_name), \(outing.venue_address)"
        let encoded = searchQuery.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "maps://?q=\(encoded)") {
            UIApplication.shared.open(url)
        }
    }
    
    private func addToCalendar(outing: OutingDTO) {
        let store = EKEventStore()
        store.requestWriteOnlyAccessToEvents { granted, error in
            DispatchQueue.main.async {
                if granted {
                    let event = EKEvent(eventStore: store)
                    event.title = outing.title
                    event.startDate = outing.parsedDate
                    event.endDate = Calendar.current.date(byAdding: .hour, value: 3, to: outing.parsedDate) ?? outing.parsedDate
                    event.location = "\(outing.venue_name), \(outing.venue_address)"
                    event.notes = outing.notes
                    event.calendar = store.defaultCalendarForNewEvents
                    
                    do {
                        try store.save(event, span: .thisEvent)
                        calendarAlertMessage = "Successfully added '\(outing.title)' to your Apple Calendar!"
                        showingCalendarAlert = true
                    } catch {
                        calendarAlertMessage = "Could not save to Calendar: \(error.localizedDescription)"
                        showingCalendarAlert = true
                    }
                } else {
                    calendarAlertMessage = "Please enable Calendar permissions in iOS Settings to sync outings."
                    showingCalendarAlert = true
                }
            }
        }
    }
    
    private func colorForUser(_ name: String) -> Color {
        let colors: [Color] = [OutingTheme.brandOrange, Color.blue, Color.purple, Color.teal, Color.indigo]
        let hash = abs(name.hashValue)
        return colors[hash % colors.count]
    }
    
    private func categoryGroup(for category: String) -> OutingCardCategoryGroup {
        let cat = category.lowercased()
        if cat.contains("cafe") || cat.contains("restaurant") || cat.contains("food") || cat.contains("bakery") || cat.contains("lounge") || cat.contains("bar") || cat.contains("bistro") || cat.contains("dining") {
            return .food
        } else if cat.contains("movie") || cat.contains("cinema") || cat.contains("theater") || cat.contains("game") || cat.contains("bowling") || cat.contains("fun") {
            return .movies
        } else if cat.contains("tourist") || cat.contains("scenic") || cat.contains("spot") || cat.contains("park") || cat.contains("lake") || cat.contains("mall") || cat.contains("destination") || cat.contains("trek") {
            return .spots
        } else {
            return .other
        }
    }
    
    private func shouldShowDateDivider(messages: [MessageDTO], currentIndex: Int) -> Bool {
        if currentIndex == 0 { return true }
        let prev = messages[currentIndex - 1]
        let curr = messages[currentIndex]
        return String(prev.timestamp.prefix(10)) != String(curr.timestamp.prefix(10))
    }
    
    private func dateDividerPill(for timestamp: String) -> some View {
        let text = formattedDatePillText(from: timestamp)
        return Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(OutingTheme.secondaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(OutingTheme.cardBackground)
            .clipShape(Capsule())
            .shadow(color: Color.black.opacity(0.04), radius: 3, y: 1)
    }
    
    private func formattedDatePillText(from timestamp: String) -> String {
        let isoFormatter = ISO8601DateFormatter()
        guard let date = isoFormatter.date(from: timestamp) else {
            return "Today"
        }
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            return "Today"
        } else if cal.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            let df = DateFormatter()
            df.dateStyle = .medium
            df.timeStyle = .none
            return df.string(from: date)
        }
    }
}

// MARK: - Outing Card Category Group Enum
enum OutingCardCategoryGroup: String, CaseIterable, Identifiable {
    case all = "All"
    case food = "Food & Cafes"
    case movies = "Movies & Fun"
    case spots = "Spots"
    case other = "Other"
    
    var id: String { rawValue }
    
    var iconName: String {
        switch self {
        case .all: return "square.grid.2x2.fill"
        case .food: return "fork.knife"
        case .movies: return "film.fill"
        case .spots: return "mappin.and.ellipse"
        case .other: return "lightbulb.fill"
        }
    }
}

// MARK: - Rounded Corner Custom Shape for Chat Bubbles
struct RoundedCornerShape: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

// MARK: - Reference Map Snippet View (Real Geocoded Outing Venue Location)
struct OutingReferenceMapSnippetView: View {
    let outing: OutingDTO
    let lockedCards: [CardDTO]
    
    @State private var resolvedCoordinate: CLLocationCoordinate2D = CLLocationCoordinate2D(latitude: 30.3165, longitude: 78.0322)
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 30.3165, longitude: 78.0322),
            span: MKCoordinateSpan(latitudeDelta: 0.024, longitudeDelta: 0.024)
        )
    )
    
    private var venueDisplayName: String {
        if let firstLocked = lockedCards.first {
            return firstLocked.name
        }
        if !outing.venue_name.isEmpty && outing.venue_name != "Deciding Together" {
            return outing.venue_name
        }
        if !outing.venue_address.isEmpty && outing.venue_address != "Vote on cards below" {
            return outing.venue_address
        }
        return outing.title
    }
    
    struct DestItem: Identifiable {
        let id: String
        let name: String
        let category: String
        let coordinate: CLLocationCoordinate2D
        let iconName: String
    }
    
    var destinationPoints: [DestItem] {
        if lockedCards.isEmpty {
            let cat = outing.venue_category.lowercased()
            let icon = iconForCategory(cat)
            return [
                DestItem(
                    id: "main_venue",
                    name: venueDisplayName,
                    category: outing.venue_category,
                    coordinate: resolvedCoordinate,
                    iconName: icon
                )
            ]
        }
        
        return lockedCards.enumerated().map { index, card in
            let offsetLat = Double(index) * 0.0075
            let offsetLon = Double(index) * 0.0065
            let icon = iconForCategory(card.category.lowercased())
            return DestItem(
                id: card.id,
                name: card.name,
                category: card.category,
                coordinate: CLLocationCoordinate2D(
                    latitude: resolvedCoordinate.latitude + offsetLat,
                    longitude: resolvedCoordinate.longitude + offsetLon
                ),
                iconName: icon
            )
        }
    }
    
    private func iconForCategory(_ cat: String) -> String {
        if cat.contains("cafe") || cat.contains("coffee") || cat.contains("bakery") {
            return "cup.and.saucer.fill"
        } else if cat.contains("restaurant") || cat.contains("food") || cat.contains("dining") {
            return "fork.knife"
        } else if cat.contains("movie") || cat.contains("cinema") || cat.contains("theater") {
            return "film.fill"
        } else if cat.contains("mall") || cat.contains("shop") {
            return "bag.fill"
        } else {
            return "mappin.and.ellipse"
        }
    }
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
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
                                    .font(.system(size: 34))
                                    .foregroundColor(Color(hex: "FF6542"))
                                    .shadow(color: Color(hex: "FF6542").opacity(0.4), radius: 6, y: 3)
                                
                                Image(systemName: point.iconName)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .offset(y: -4)
                            }
                            
                            Text(point.name)
                                .font(.system(size: 11, weight: .bold))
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
            
            // Top Right: "15 mins away" (Glassy Capsule Pill)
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
            
            // Bottom Right: "Directions ↗" (Glassy Capsule Pill)
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        openDirections()
                    } label: {
                        HStack(spacing: 4) {
                            Text("Directions")
                                .font(.system(size: 12, weight: .bold))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(Color.black.opacity(0.85))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.92))
                        .clipShape(Capsule())
                        .shadow(color: Color.black.opacity(0.15), radius: 4, y: 2)
                    }
                    .padding(.bottom, 12)
                    .padding(.trailing, 12)
                }
            }
        }
        .frame(height: 180)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 8, y: 3)
        .onAppear {
            resolveLocation()
        }
        .onChange(of: outing.venue_name) { _, _ in
            resolveLocation()
        }
        .onChange(of: lockedCards.count) { _, _ in
            resolveLocation()
        }
    }
    
    private func resolveLocation() {
        let searchQuery: String
        if let firstLocked = lockedCards.first {
            searchQuery = "\(firstLocked.name), \(firstLocked.location_description.isEmpty ? outing.venue_address : firstLocked.location_description)"
        } else if !outing.venue_address.isEmpty && outing.venue_address != "Vote on cards below" {
            searchQuery = outing.venue_address
        } else if !outing.venue_name.isEmpty && outing.venue_name != "Deciding Together" {
            searchQuery = outing.venue_name
        } else {
            searchQuery = outing.title
        }
        
        let query = searchQuery.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        
        CLGeocoder().geocodeAddressString(query) { placemarks, _ in
            if let coordinate = placemarks?.first?.location?.coordinate {
                DispatchQueue.main.async {
                    self.resolvedCoordinate = coordinate
                    self.cameraPosition = .region(
                        MKCoordinateRegion(
                            center: coordinate,
                            span: MKCoordinateSpan(latitudeDelta: 0.024, longitudeDelta: 0.024)
                        )
                    )
                }
            }
        }
    }
    
    private func openDirections() {
        let name = destinationPoints.first?.name ?? venueDisplayName
        let query = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "maps://?q=\(query)&daddr=\(resolvedCoordinate.latitude),\(resolvedCoordinate.longitude)") {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Direct In-App Outing Invite Sheet
struct InviteFriendsToOutingSheet: View {
    let outing: OutingDTO
    @Environment(\.dismiss) private var dismiss
    private let net = NetworkManager.shared
    @State private var invitedUserIds: Set<String> = []
    @State private var invitedCrewIds: Set<String> = []
    
    var candidateFriends: [UserDTO] {
        net.friends
    }
    
    var candidateCrews: [CrewDTO] {
        net.crews
    }
    
    var body: some View {
        NavigationStack {
            List {
                // Section 1: Invite Whole Crew (1 Tap)
                if !candidateCrews.isEmpty {
                    Section(header: Text("INVITE A CREW (1 TAP SQUAD)").font(.caption.bold())) {
                        ForEach(candidateCrews) { crew in
                            let isJustInvited = invitedCrewIds.contains(crew.id)
                            HStack(spacing: 12) {
                                Text(crew.accent_emoji.isEmpty ? "⚡️" : crew.accent_emoji)
                                    .font(.title2)
                                    .frame(width: 42, height: 42)
                                    .background(OutingTheme.brandOrange.opacity(0.12))
                                    .clipShape(Circle())
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(crew.name)
                                        .font(.subheadline.bold())
                                        .foregroundColor(OutingTheme.primaryText)
                                    Text(crew.motto.isEmpty ? "Official Squad" : crew.motto)
                                        .font(.caption2)
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                                
                                Spacer()
                                
                                if isJustInvited {
                                    Text("Squad Invited ✓")
                                        .font(.caption.bold())
                                        .foregroundColor(.green)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.green.opacity(0.12))
                                        .clipShape(Capsule())
                                } else {
                                    Button {
                                        invitedCrewIds.insert(crew.id)
                                        let haptic = UIImpactFeedbackGenerator(style: .medium)
                                        haptic.impactOccurred()
                                        Task {
                                            _ = await net.inviteCrewToOuting(outingId: outing.id, crewId: crew.id)
                                        }
                                    } label: {
                                        Text("Invite Squad")
                                            .font(.caption.bold())
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(OutingTheme.brandOrange)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                
                // Section 2: Individual Friends
                Section(header: Text(candidateCrews.isEmpty ? "SELECT FRIENDS TO INVITE" : "OR INVITE INDIVIDUAL FRIENDS").font(.caption.bold())) {
                    if candidateFriends.isEmpty {
                        Text("No friends found. Connect with friends in the Social tab or shake phones together!")
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(candidateFriends) { friend in
                            let isAlreadyIn = outing.rsvps.contains(where: {
                                $0.user_id == friend.id || $0.user_name.lowercased() == friend.full_name.lowercased()
                            })
                            let isJustInvited = invitedUserIds.contains(friend.id)
                            
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(Color(hex: friend.avatar_color.isEmpty ? "FF6B4A" : friend.avatar_color))
                                    .frame(width: 42, height: 42)
                                    .overlay(
                                        Text(String(friend.full_name.prefix(1)).uppercased())
                                            .font(.headline.bold())
                                            .foregroundColor(.white)
                                    )
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(friend.full_name)
                                        .font(.subheadline.bold())
                                        .foregroundColor(OutingTheme.primaryText)
                                    Text("@\(friend.username)")
                                        .font(.caption2)
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                                
                                Spacer()
                                
                                if isAlreadyIn {
                                    Text("In Outing")
                                        .font(.caption.bold())
                                        .foregroundColor(.blue)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.blue.opacity(0.12))
                                        .clipShape(Capsule())
                                } else if isJustInvited {
                                    Text("Invited ✓")
                                        .font(.caption.bold())
                                        .foregroundColor(.green)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.green.opacity(0.12))
                                        .clipShape(Capsule())
                                } else {
                                    Button {
                                        invitedUserIds.insert(friend.id)
                                        let haptic = UIImpactFeedbackGenerator(style: .medium)
                                        haptic.impactOccurred()
                                        Task {
                                            // sendProximity now patches this outing's RSVPs locally on
                                            // success, so there's no need to refetch every outing here too.
                                            _ = await net.sendProximity(
                                                targetUserId: friend.id,
                                                targetUserName: friend.full_name,
                                                actionType: "outing_invite",
                                                outingId: outing.id,
                                                outingTitle: outing.title
                                            )
                                        }
                                    } label: {
                                        Text("Invite")
                                            .font(.caption.bold())
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 6)
                                            .background(OutingTheme.brandOrange)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .navigationTitle("Invite Friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Add Shared Place from Any App (Zomato / Google Maps / Instagram) Modal
struct SharePlaceModalView: View {
    let sharedUrl: String
    var onFinished: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    private let net = NetworkManager.shared
    
    @State private var selectedOutingId: String = ""
    @State private var isExtracting = true
    @State private var extractedMetadata: ParsedLinkMetadata? = nil
    @State private var extractedSmartPlace: SmartPlaceDetailDTO? = nil
    @State private var isSubmitting = false
    @State private var errorMessage: String? = nil
    
    var candidateOutings: [OutingDTO] {
        net.outings.filter { !$0.isCompleted }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if isExtracting {
                        VStack(spacing: 12) {
                            ProgressView()
                                .scaleEffect(1.2)
                                .tint(OutingTheme.brandOrange)
                            Text("Analyzing Place Details with AI...")
                                .font(.subheadline.bold())
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    } else if let place = extractedSmartPlace {
                        // Place Card Preview (Displays ONLY real venue details, NEVER raw URL)
                        VStack(alignment: .leading, spacing: 14) {
                            if let imgUrl = place.link_image_url, let url = URL(string: imgUrl) {
                                AsyncImage(url: url) { phase in
                                    switch phase {
                                    case .success(let image):
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 180)
                                            .clipped()
                                    default:
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(LinearGradient(colors: [Color.orange.opacity(0.8), Color.red.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                                .frame(height: 140)
                                            Image(systemName: place.icon_name)
                                                .font(.system(size: 48))
                                                .foregroundColor(.white)
                                        }
                                    }
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            } else {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(LinearGradient(colors: [Color.orange.opacity(0.8), Color.red.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(height: 140)
                                    Image(systemName: place.icon_name)
                                        .font(.system(size: 48))
                                        .foregroundColor(.white)
                                }
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(place.category)
                                        .font(.caption.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(OutingTheme.brandOrange.opacity(0.12))
                                        .foregroundColor(OutingTheme.brandOrange)
                                        .clipShape(Capsule())
                                    
                                    Spacer()
                                    
                                    if place.rating > 0 {
                                    HStack(spacing: 3) {
                                        Image(systemName: "star.fill")
                                            .font(.caption2)
                                            .foregroundColor(.yellow)
                                        Text(String(format: "%.1f", place.rating))
                                            .font(.caption.bold())
                                            .foregroundColor(OutingTheme.primaryText)
                                    }
                                    }
                                }
                                
                                Text(place.name)
                                    .font(.title3.bold())
                                    .foregroundColor(OutingTheme.primaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                                
                                if !place.location_description.isEmpty {
                                    Text(place.location_description)
                                        .font(.caption)
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                                
                                if let sum = place.summary, !sum.isEmpty {
                                    Text(sum)
                                        .font(.caption2)
                                        .foregroundColor(OutingTheme.secondaryText)
                                        .lineLimit(2)
                                }
                            }
                        }
                        .padding(16)
                        .background(OutingTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: Color.black.opacity(0.06), radius: 10, y: 4)
                        
                        // Select Outing Section
                        selectOutingSection
                    } else if let meta = extractedMetadata {
                        // Fallback Place Card Preview
                        VStack(alignment: .leading, spacing: 14) {
                            if let imgBase64 = meta.imageBase64,
                               let data = Data(base64Encoded: imgBase64),
                               let uiImg = UIImage(data: data) {
                                Image(uiImage: uiImg)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 180)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            } else {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color.orange.opacity(0.8), Color.red.opacity(0.8)],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(height: 140)
                                    
                                    Image(systemName: "fork.knife.circle.fill")
                                        .font(.system(size: 48))
                                        .foregroundColor(.white)
                                }
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(meta.domain.capitalized)
                                        .font(.caption.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(OutingTheme.brandOrange.opacity(0.12))
                                        .foregroundColor(OutingTheme.brandOrange)
                                        .clipShape(Capsule())
                                    
                                    Spacer()
                                    
                                    HStack(spacing: 3) {
                                        Image(systemName: "star.fill")
                                            .font(.caption2)
                                            .foregroundColor(.yellow)
                                        Text("4.8")
                                            .font(.caption.bold())
                                            .foregroundColor(OutingTheme.primaryText)
                                    }
                                }
                                
                                Text(meta.title)
                                    .font(.title3.bold())
                                    .foregroundColor(OutingTheme.primaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                                
                                Text("Discovered via \(meta.domain) · Ready to vote")
                                    .font(.caption)
                                    .foregroundColor(OutingTheme.secondaryText)
                            }
                        }
                        .padding(16)
                        .background(OutingTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: Color.black.opacity(0.06), radius: 10, y: 4)
                        
                        // Select Outing Section
                        selectOutingSection
                    }
                    
                    if let error = errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
                .padding(20)
            }
            .navigationTitle("Add Shared Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        submitPlace()
                    } label: {
                        if isSubmitting {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text("Add to Outing")
                                .bold()
                        }
                    }
                    .foregroundColor(OutingTheme.brandOrange)
                    .disabled(isExtracting || selectedOutingId.isEmpty || isSubmitting)
                }
            }
            .task {
                await extractPlace()
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    private var selectOutingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SELECT DESTINATION OUTING")
                .font(.caption.bold())
                .foregroundColor(OutingTheme.secondaryText)
                .padding(.horizontal, 4)
            
            if candidateOutings.isEmpty {
                Text("No active outings found. Create an outing first!")
                    .font(.subheadline)
                    .foregroundColor(OutingTheme.secondaryText)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(OutingTheme.elevatedCard)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            } else {
                VStack(spacing: 8) {
                    ForEach(candidateOutings) { outing in
                        Button {
                            selectedOutingId = outing.id
                            let haptic = UIImpactFeedbackGenerator(style: .light)
                            haptic.impactOccurred()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: selectedOutingId == outing.id ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundColor(selectedOutingId == outing.id ? OutingTheme.brandOrange : OutingTheme.secondaryText)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(outing.title)
                                        .font(.subheadline.bold())
                                        .foregroundColor(OutingTheme.primaryText)
                                    Text("\(outing.rsvps.count) Members · \(outing.cards.count) Places")
                                        .font(.caption2)
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                                
                                Spacer()
                            }
                            .padding(14)
                            .background(selectedOutingId == outing.id ? OutingTheme.brandOrange.opacity(0.08) : OutingTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(selectedOutingId == outing.id ? OutingTheme.brandOrange : Color.clear, lineWidth: 1.5)
                            )
                        }
                    }
                }
            }
        }
    }
    
    private func extractPlace() async {
        isExtracting = true
        let clean = extractCleanUrl(from: sharedUrl)
        if let place = await net.extractSmartPlace(url: clean) {
            await MainActor.run {
                self.extractedSmartPlace = place
                self.isExtracting = false
                if selectedOutingId.isEmpty, let first = candidateOutings.first {
                    selectedOutingId = first.id
                }
            }
            return
        }
        let parsed = await LinkMetadataService.shared.fetchMetadata(for: clean)
        await MainActor.run {
            self.extractedMetadata = parsed
            if let smart = parsed?.smartPlace {
                self.extractedSmartPlace = smart
            }
            self.isExtracting = false
            if selectedOutingId.isEmpty, let first = candidateOutings.first {
                selectedOutingId = first.id
            }
        }
    }
    
    private func submitPlace() {
        guard !selectedOutingId.isEmpty else { return }
        isSubmitting = true
        let haptic = UINotificationFeedbackGenerator()
        let clean = extractCleanUrl(from: sharedUrl)
        
        Task {
            var success = false
            if let place = extractedSmartPlace {
                let res = await net.addCard(
                    outingId: selectedOutingId,
                    name: place.name,
                    category: place.category,
                    timing: place.timing,
                    locationDescription: place.location_description,
                    linkUrl: place.link_url ?? clean,
                    linkTitle: place.link_title ?? place.name,
                    linkImageUrl: place.link_image_url
                )
                success = res
            }
            if !success {
                let res = await net.addCardFromUrl(outingId: selectedOutingId, url: clean)
                success = (res != nil)
            }
            await MainActor.run {
                isSubmitting = false
                if success {
                    haptic.notificationOccurred(.success)
                    dismiss()
                    onFinished()
                } else {
                    errorMessage = "Failed to add place. Please check your network connection."
                }
            }
        }
    }
}
