import Foundation
import SwiftUI
import CoreLocation
import UserNotifications

// MARK: - Real Production DTOs (Direct from SQLite Database)
struct OutingDTO: Codable, Identifiable {
    let id: String
    var title: String
    var event_date: String
    var venue_name: String
    var venue_category: String
    var venue_address: String
    var notes: String
    var image_url: String? = nil
    var is_locked: Int?
    var locked_card_id: String?
    var creator_id: String? = nil
    var creator_name: String? = nil
    var rsvps: [RSVPDTO] = []
    var cards: [CardDTO] = []
    var messages: [MessageDTO] = []
    
    var isLockedBool: Bool {
        (is_locked ?? 0) == 1
    }
    
    var parsedDate: Date {
        ISO8601DateFormatter().date(from: event_date) ?? Date()
    }
    
    var isToday: Bool {
        Calendar.current.isDateInToday(parsedDate)
    }
    
    var isUpcoming: Bool {
        parsedDate >= Calendar.current.startOfDay(for: Date())
    }
    
    var isCurrentlyActive: Bool {
        // Active when scheduled for today, start time has arrived, and not completed
        isToday && Date() >= parsedDate && !isCompleted
    }
    
    var isPast: Bool {
        parsedDate < Calendar.current.startOfDay(for: Date())
    }
    
    var isCompleted: Bool {
        isPast || (is_locked ?? 0) == 2 || notes.lowercased().contains("completed")
    }
    
    func isParticipant(userId: String?) -> Bool {
        guard let uid = userId, !uid.isEmpty else { return true }
        if let creator = creator_id, creator == uid { return true }
        if rsvps.isEmpty { return true }
        return rsvps.contains { $0.user_id == uid || $0.user_name.lowercased() == "you" }
    }
    
    /// Returns true only if the user is the creator OR has accepted/joined the outing (status == 'Going' or 'Maybe').
    func isConfirmed(forUser userId: String?, userName: String?) -> Bool {
        if let uid = userId, let cid = creator_id, !cid.isEmpty, cid == uid {
            return true
        }
        if let uname = userName, let cname = creator_name, !cname.isEmpty, cname.lowercased() == uname.lowercased() {
            return true
        }
        if let cname = creator_name, cname.lowercased() == "you" {
            return true
        }
        
        let userRsvp = rsvps.first { r in
            if let uid = userId, let rUid = r.user_id, !rUid.isEmpty, rUid == uid {
                return true
            }
            if let uname = userName, !uname.isEmpty, r.user_name.lowercased() == uname.lowercased() {
                return true
            }
            return false
        }
        
        guard let rsvp = userRsvp else { return false }
        let status = rsvp.status.lowercased()
        return status == "going" || status == "maybe" || status == "accepted"
    }
    
    /// Returns true if the user has an unaccepted, pending invite for this outing.
    func isPendingInvite(forUser userId: String?, userName: String?) -> Bool {
        if let uid = userId, let cid = creator_id, !cid.isEmpty, cid == uid {
            return false
        }
        if let uname = userName, let cname = creator_name, !cname.isEmpty, cname.lowercased() == uname.lowercased() {
            return false
        }
        if let cname = creator_name, cname.lowercased() == "you" {
            return false
        }
        
        let userRsvp = rsvps.first { r in
            if let uid = userId, let rUid = r.user_id, !rUid.isEmpty, rUid == uid {
                return true
            }
            if let uname = userName, !uname.isEmpty, r.user_name.lowercased() == uname.lowercased() {
                return true
            }
            return false
        }
        
        guard let rsvp = userRsvp else { return false }
        let status = rsvp.status.lowercased()
        return status == "invited" || status == "pending"
    }
    
    var goingCount: Int {
        rsvps.filter { $0.status.lowercased() == "going" }.count
    }
    
    var maybeCount: Int {
        rsvps.filter { $0.status.lowercased() == "maybe" }.count
    }
}

// MARK: - Unified "what's new" badge for an outing
//
// Single source of truth for the red notification count shown on an outing's card, used
// consistently by the hero card, the upcoming-outings slider, and the "View All" list — these
// used to each compute their own (different, inconsistent) numbers. The rule: unread chat
// activity always counts as exactly 1 (not one per message), new cards count exactly (2 new
// cards = +2), and both clear the moment the user opens that part of the outing — not when a
// card happens to get voted on or locked, which was the previous (confusing) behaviour.
extension OutingDTO {
    private var lastReadMsgCount: Int {
        UserDefaults.standard.integer(forKey: "last_read_msg_count_\(id)")
    }

    private var lastSeenCardCount: Int {
        UserDefaults.standard.integer(forKey: "last_seen_card_count_\(id)")
    }

    /// Whether there's chat activity the user hasn't opened the Chat tab to see yet.
    var hasUnreadMessages: Bool {
        messages.count > lastReadMsgCount
    }

    /// Exact number of cards (venue suggestions) added since the user last opened the Cards tab.
    var newCardsCount: Int {
        max(0, cards.count - lastSeenCardCount)
    }

    /// The single number shown as the red badge on this outing's card everywhere in the app.
    var updateBadgeCount: Int {
        (hasUnreadMessages ? 1 : 0) + newCardsCount
    }
}

struct RSVPDTO: Codable, Identifiable {
    let id: String
    let outing_id: String
    let user_id: String?
    let user_name: String
    let status: String
}

struct CardDTO: Codable, Identifiable {
    let id: String
    let outing_id: String
    let name: String
    let category: String
    let location_description: String
    let timing: String
    let rating: Double
    var votes: Int
    let icon_name: String
    var link_url: String?
    var link_title: String?
    var link_image_url: String?
    var is_locked: Int?
    var voted_by: [String]?
    var locked_by: [String]?
    
    var isLockedBool: Bool {
        (is_locked ?? 0) == 1
    }
}

struct SmartPlaceExtractionResponse: Codable {
    let status: String
    let engine: String
    let place: SmartPlaceDetailDTO
}

struct SmartPlaceDetailDTO: Codable {
    let name: String
    let category: String
    let location_description: String
    let timing: String
    let rating: Double
    let icon_name: String
    let link_url: String?
    let link_title: String?
    let link_image_url: String?
    let summary: String?
    let domain: String?
}

struct MessageDTO: Codable, Identifiable {
    let id: String
    let outing_id: String
    var sender_id: String?
    let sender_name: String
    let text: String
    let timestamp: String
    
    var formattedTime: String {
        let isoFormatter = ISO8601DateFormatter()
        if let date = isoFormatter.date(from: timestamp) {
            let df = DateFormatter()
            df.timeStyle = .short
            return df.string(from: date)
        }
        let dfCustom = DateFormatter()
        dfCustom.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
        if let date = dfCustom.date(from: timestamp) {
            let df = DateFormatter()
            df.timeStyle = .short
            return df.string(from: date)
        }
        if timestamp.contains(":") && timestamp.count <= 8 {
            return timestamp
        }
        return "Now"
    }
}

struct FriendLocationDTO: Codable, Identifiable {
    var id: String { user_id ?? name }
    let user_id: String?
    let name: String
    let latitude: Double
    let longitude: Double
    let status_text: String
    let eta_minutes: Int
    let distance_km: Double
    let is_at_venue: Int
    var updated_at: String?
    var avatar_color: String?
    var profile_image_base64: String?
    
    var isAtVenueBool: Bool {
        is_at_venue == 1
    }
    
    var parsedDate: Date? {
        guard let updated = updated_at, !updated.isEmpty else { return nil }
        
        // 1. ISO8601 with fractional seconds (e.g. 2026-11-20T07:25:00.123456Z)
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: updated) { return d }
        
        // 2. Standard ISO8601 (e.g. 2026-11-20T07:25:00Z)
        let iso = ISO8601DateFormatter()
        if let d = iso.date(from: updated) { return d }
        
        // 3. Normalize UTC strings missing trailing 'Z'
        let normalized = (updated.contains("Z") || updated.contains("+")) ? updated : updated + "Z"
        if let d = isoFrac.date(from: normalized) { return d }
        if let d = iso.date(from: normalized) { return d }
        
        // 4. POSIX DateFormatter explicitly set to UTC
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT: 0)
        
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
        if let d = df.date(from: updated) { return d }
        
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        if let d = df.date(from: updated) { return d }
        
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        if let d = df.date(from: updated) { return d }
        
        return nil
    }
    
    var isLive: Bool {
        guard let date = parsedDate else { return false }
        // Active within 3 minutes = live transmission
        return abs(Date().timeIntervalSince(date)) <= 180
    }
    
    /// Short relative time for map pins e.g. "Just now", "4m ago", "1h ago"
    var lastActiveTimeText: String {
        guard let date = parsedDate else { return "Recently" }
        let diff = abs(Date().timeIntervalSince(date))
        if diff < 45 {
            return "Just now"
        } else if diff < 3600 {
            let mins = max(1, Int(diff / 60))
            return "\(mins)m ago"
        } else if diff < 86400 {
            let hours = max(1, Int(diff / 3600))
            return "\(hours)h ago"
        } else if diff < 604800 {
            let days = max(1, Int(diff / 86400))
            return "\(days)d ago"
        } else {
            let df = DateFormatter()
            df.dateStyle = .short
            return df.string(from: date)
        }
    }
    
    /// Full description e.g. "Active just now", "Active 5m ago", "Active 2h ago"
    var lastSeenText: String {
        guard let date = parsedDate else { return "Active recently" }
        let diff = abs(Date().timeIntervalSince(date))
        if diff < 45 {
            return "Active just now"
        } else if diff < 3600 {
            let mins = max(1, Int(diff / 60))
            return "Active \(mins)m ago"
        } else if diff < 86400 {
            let hours = max(1, Int(diff / 3600))
            return "Active \(hours)h ago"
        } else if diff < 604800 {
            let days = max(1, Int(diff / 86400))
            return "Active \(days)d ago"
        } else {
            let df = DateFormatter()
            df.dateStyle = .short
            return "Active \(df.string(from: date))"
        }
    }
}

/// Decodes one array element and yields nil (instead of failing the whole array) when that element is malformed.
struct LossyDecodable<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

// A single missing/null field in one row must not make the whole friend list fail to load (all pins vanish).
extension FriendLocationDTO {
    private enum LooseKeys: String, CodingKey {
        case user_id, name, latitude, longitude, status_text, eta_minutes, distance_km, is_at_venue
        case updated_at, avatar_color, profile_image_base64
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: LooseKeys.self)
        self.user_id = try c.decodeIfPresent(String.self, forKey: .user_id)
        self.name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Friend"
        self.latitude = try c.decode(Double.self, forKey: .latitude)
        self.longitude = try c.decode(Double.self, forKey: .longitude)
        self.status_text = try c.decodeIfPresent(String.self, forKey: .status_text) ?? "Active on Outing"
        self.eta_minutes = try c.decodeIfPresent(Int.self, forKey: .eta_minutes) ?? 0
        self.distance_km = try c.decodeIfPresent(Double.self, forKey: .distance_km) ?? 0.0
        self.is_at_venue = try c.decodeIfPresent(Int.self, forKey: .is_at_venue) ?? 0
        self.updated_at = try c.decodeIfPresent(String.self, forKey: .updated_at)
        self.avatar_color = try c.decodeIfPresent(String.self, forKey: .avatar_color)
        self.profile_image_base64 = try c.decodeIfPresent(String.self, forKey: .profile_image_base64)
    }
}

// MARK: - Proximity Proximity Event DTO
struct ProximityEventDTO: Codable, Identifiable {
    let id: String
    let sender_id: String
    let sender_name: String
    let target_user_id: String
    let action_type: String // "friend_request" or "outing_invite"
    let outing_id: String?
    let outing_title: String?
    let timestamp: String
}

// MARK: - Live Hangout Alert / ETA DTO
struct LiveHangoutAlertDTO: Codable, Identifiable {
    var id: String { "\(outing_id)_\(user_id)_\(timestamp)" }
    let outing_id: String
    let outing_title: String
    let user_id: String
    let user_name: String
    let eta_minutes: Int
    let message: String
    let timestamp: String
}

// MARK: - Real Friend Request DTO
struct FriendRequestDTO: Codable, Identifiable {
    let id: String
    let sender_id: String
    let sender_name: String
    let sender_username: String?
    let sender_city: String?
    let avatar_color: String?
    var sender_avatar_base64: String? = nil
    let created_at: String
    
    var senderAvatarImage: UIImage? {
        if let base64 = sender_avatar_base64, !base64.isEmpty, let data = Data(base64Encoded: base64) {
            return UIImage(data: data)
        }
        return nil
    }
    
    var timeAgoFormatted: String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var date = formatter.date(from: created_at)
        if date == nil {
            formatter.formatOptions = [.withInternetDateTime]
            date = formatter.date(from: created_at)
        }
        guard let validDate = date else { return "2h ago" }
        let diff = Int(Date().timeIntervalSince(validDate))
        if diff < 60 { return "Just now" }
        if diff < 3600 { return "\(diff / 60)m ago" }
        if diff < 86400 { return "\(diff / 3600)h ago" }
        return "\(diff / 86400)d ago"
    }
}

// MARK: - Fast Offline Disk & Memory Cache Engine
final class OutingDiskCache {
    static let shared = OutingDiskCache()
    private let fileManager = FileManager.default
    private let imageMemoryCache = NSCache<NSString, UIImage>()
    
    private var cacheFolderURL: URL {
        let paths = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)
        let folder = paths[0].appendingPathComponent("OutingOfflineCache", isDirectory: true)
        if !fileManager.fileExists(atPath: folder.path) {
            try? fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder
    }
    
    func save<T: Encodable>(_ object: T, forKey key: String) {
        let fileURL = cacheFolderURL.appendingPathComponent("\(key).json")
        DispatchQueue.global(qos: .utility).async {
            if let data = try? JSONEncoder().encode(object) {
                try? data.write(to: fileURL, options: .atomic)
            }
        }
    }
    
    func load<T: Decodable>(forKey key: String, as type: T.Type) -> T? {
        let fileURL = cacheFolderURL.appendingPathComponent("\(key).json")
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    
    // Fast Image Memory + Disk Cache (60fps Gallery Scrolling)
    func cachedImage(forKey key: String) -> UIImage? {
        if let cached = imageMemoryCache.object(forKey: key as NSString) {
            return cached
        }
        let imageFileURL = cacheFolderURL.appendingPathComponent("img_\(key).jpg")
        if let data = try? Data(contentsOf: imageFileURL), let image = UIImage(data: data) {
            imageMemoryCache.setObject(image, forKey: key as NSString)
            return image
        }
        return nil
    }
    
    func cacheImage(_ image: UIImage, forKey key: String) {
        imageMemoryCache.setObject(image, forKey: key as NSString)
        let imageFileURL = cacheFolderURL.appendingPathComponent("img_\(key).jpg")
        DispatchQueue.global(qos: .utility).async {
            if let data = image.jpegData(compressionQuality: 0.7) {
                try? data.write(to: imageFileURL, options: .atomic)
            }
        }
    }
    
    func clearAllCache() {
        imageMemoryCache.removeAllObjects()
        if let files = try? fileManager.contentsOfDirectory(at: cacheFolderURL, includingPropertiesForKeys: nil) {
            for file in files {
                try? fileManager.removeItem(at: file)
            }
        }
    }
    
    // Asynchronous loader with 2-tier cache (RAM + Disk)
    func loadImage(from urlString: String?) async -> UIImage? {
        guard let urlString = urlString, !urlString.isEmpty else { return nil }
        let key = String(urlString.hashValue)
        if let cached = cachedImage(forKey: key) {
            return cached
        }
        if urlString.starts(with: "data:image") || (urlString.count > 300 && !urlString.starts(with: "http")) {
            let base64 = urlString.components(separatedBy: ",").last ?? urlString
            if let data = Data(base64Encoded: base64), let img = UIImage(data: data) {
                cacheImage(img, forKey: key)
                return img
            }
        }
        // App Transport Security is enforced: upgrade plain-http image links to https.
        guard var components = URLComponents(string: urlString) else { return nil }
        if components.scheme?.lowercased() == "http" { components.scheme = "https" }
        guard let url = components.url else { return nil }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 10.0
            let (data, _) = try await URLSession.shared.data(for: request)
            if let img = UIImage(data: data) {
                cacheImage(img, forKey: key)
                return img
            }
        } catch {
            return nil
        }
        return nil
    }
}

// MARK: - Reusable High-Speed Cached Remote Image Component
struct CachedRemoteImage<Placeholder: View>: View {
    let urlString: String?
    let cacheKey: String?
    @ViewBuilder let placeholder: () -> Placeholder
    
    @State private var image: UIImage? = nil
    
    init(urlString: String?, cacheKey: String? = nil, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.urlString = urlString
        self.cacheKey = cacheKey
        self.placeholder = placeholder
    }
    
    init(url: URL?, cacheKey: String? = nil, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.urlString = url?.absoluteString
        self.cacheKey = cacheKey
        self.placeholder = placeholder
    }
    
    var body: some View {
        Group {
            if let img = image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: urlString) {
            let key = cacheKey ?? (urlString != nil ? String(urlString!.hashValue) : "")
            if !key.isEmpty, let cached = OutingDiskCache.shared.cachedImage(forKey: key) {
                self.image = cached
                return
            }
            if let loaded = await OutingDiskCache.shared.loadImage(from: urlString) {
                withAnimation(.easeIn(duration: 0.2)) {
                    self.image = loaded
                }
            }
        }
    }
}

// MARK: - Real Dynamic Explore Spots DTO
struct ExploreSpotDTO: Codable, Identifiable {
    let id: String
    let name: String
    let category: String
    let rating: Double
    let icon: String?
    let image_url: String?
    let gradient_start: String?
    let gradient_end: String?
    let latitude: Double?
    let longitude: Double?
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude ?? 30.3165, longitude: longitude ?? 78.0322)
    }
    
    var iconName: String {
        icon ?? "mappin.circle.fill"
    }
    
    var startColor: Color {
        if let hex = gradient_start {
            return Color(hex: hex)
        }
        return Color(red: 45/255, green: 70/255, blue: 55/255)
    }
    
    var endColor: Color {
        if let hex = gradient_end {
            return Color(hex: hex)
        }
        return Color(red: 25/255, green: 38/255, blue: 28/255)
    }
}

// MARK: - Real Moments & Memories DTO
struct MemoryDTO: Codable, Identifiable {
    let id: String
    let outing_id: String
    let user_id: String
    let user_name: String
    let caption: String
    let image_base64: String
    var image_url: String? = nil
    let created_at: String
    
    var uiImage: UIImage? {
        if let cached = OutingDiskCache.shared.cachedImage(forKey: id) {
            return cached
        }
        if !image_base64.isEmpty,
           let data = Data(base64Encoded: image_base64),
           let image = UIImage(data: data) {
            OutingDiskCache.shared.cacheImage(image, forKey: id)
            return image
        }
        if let url = image_url, !url.isEmpty,
           let cached = OutingDiskCache.shared.cachedImage(forKey: String(url.hashValue)) {
            return cached
        }
        return nil
    }
    
    var parsedDate: Date {
        ISO8601DateFormatter().date(from: created_at) ?? Date()
    }
    
    var formattedUploadedDate: String {
        let df = DateFormatter()
        df.dateFormat = "d MMMM yyyy"
        return df.string(from: parsedDate)
    }
}

// MARK: - Story & Memory Highlights DTO
struct HighlightItemDTO: Codable, Identifiable {
    let id: String
    var image_url: String?
    var image_base64: String?
    var caption: String
    var created_at: String
    
    var uiImage: UIImage? {
        if let base64 = image_base64, !base64.isEmpty, let data = Data(base64Encoded: base64), let img = UIImage(data: data) {
            return img
        }
        if let url = image_url, !url.isEmpty, let cached = OutingDiskCache.shared.cachedImage(forKey: url) {
            return cached
        }
        return nil
    }
}

struct HighlightDTO: Codable, Identifiable {
    let id: String
    var title: String
    var cover_image_url: String?
    var cover_image_base64: String?
    var date_text: String
    var items: [HighlightItemDTO] = []
    
    var uiImage: UIImage? {
        if let base64 = cover_image_base64, !base64.isEmpty, let data = Data(base64Encoded: base64), let img = UIImage(data: data) {
            return img
        }
        if let url = cover_image_url, !url.isEmpty, let cached = OutingDiskCache.shared.cachedImage(forKey: url) {
            return cached
        }
        return nil
    }
}

// MARK: - Shared Friend Memory Final Places DTO (Privacy Protected - Zero People / No RSVPs)
struct SharedMemoryPlacesDTO: Codable, Identifiable {
    var id: String { memory_id }
    let memory_id: String
    let outing_id: String
    let title: String
    let user_name: String
    let caption: String
    let image_url: String?
    let image_base64: String?
    let event_date: String
    let venue_name: String
    let venue_category: String
    let venue_address: String
    let places: [SharedPlaceItemDTO]
}

struct SharedPlaceItemDTO: Codable, Identifiable {
    let id: String
    let name: String
    let category: String
    let location_description: String
    let timing: String?
    let rating: Double?
    let image_url: String?
}

// MARK: - Real Registered User DTO
struct UserDTO: Codable, Identifiable {
    let id: String
    let username: String
    let full_name: String
    let city: String
    let avatar_color: String
    let profile_image_base64: String?
    let phone_number: String?
    
    var uiImage: UIImage? {
        if let base64 = profile_image_base64, !base64.isEmpty, let data = Data(base64Encoded: base64) {
            return UIImage(data: data)
        }
        return nil
    }
}

// MARK: - Crew Member Item DTO
struct CrewMemberItemDTO: Codable, Identifiable {
    var id: String { user_id }
    let user_id: String
    let user_name: String
    var status: String?
}

// MARK: - Crew Outing Summary DTO
struct CrewOutingItemDTO: Codable, Identifiable {
    let id: String
    let title: String
    let event_date: String
    let venue_name: String?
    let venue_category: String?
    let image_url: String?
    let notes: String?
}

// MARK: - Real Server Synced Crew DTO
struct CrewDTO: Codable, Identifiable {
    let id: String
    var name: String
    var motto: String
    var accent_emoji: String
    let creator_id: String?
    var image_url: String?
    var image_base64: String?
    let created_at: String
    var members_count: Int?
    var member_ids: [String]?
    var members: [CrewMemberItemDTO]?
    var is_member: Bool?
    var is_pending_invite: Bool?
    var user_status: String?
    var outings: [CrewOutingItemDTO]?
    var outings_count: Int?
    
    var uiImage: UIImage? {
        if let base64 = image_base64, !base64.isEmpty, let data = Data(base64Encoded: base64) {
            return UIImage(data: data)
        }
        return nil
    }
    
    /// Returns true only if the user is the creator OR has accepted membership
    func isConfirmed(forUser userId: String?) -> Bool {
        guard let uid = userId, !uid.isEmpty else { return false }
        if let cid = creator_id, cid == uid { return true }
        if is_member == true && is_pending_invite != true { return true }
        if user_status == "accepted" { return true }
        if let m = members?.first(where: { $0.user_id == uid }) {
            return (m.status ?? "accepted") == "accepted"
        }
        return false
    }
    
    /// Returns true only if the user was invited to this crew and has not accepted yet
    func isPendingInvite(forUser userId: String?) -> Bool {
        guard let uid = userId, !uid.isEmpty else { return false }
        if let cid = creator_id, cid == uid { return false }
        if is_pending_invite == true { return true }
        if user_status == "invited" { return true }
        if let m = members?.first(where: { $0.user_id == uid }) {
            return m.status == "invited"
        }
        return false
    }
}

// MARK: - Instagram-Style Story DTO
struct StoryReactionDTO: Codable, Identifiable, Equatable {
    var id: String { user_id }
    let user_id: String
    let user_name: String
    let emoji: String
}

struct StoryDTO: Codable, Identifiable {
    let id: String
    let user_id: String
    let user_name: String
    let user_avatar: String?
    let image_url: String?
    let image_base64: String?
    let caption: String?
    let created_at: String
    var reactions: [StoryReactionDTO] = []

    var uiImage: UIImage? {
        if let base64 = image_base64, !base64.isEmpty, let data = Data(base64Encoded: base64) {
            return UIImage(data: data)
        }
        return nil
    }
    
    var timeAgoFormatted: String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var date = formatter.date(from: created_at)
        if date == nil {
            formatter.formatOptions = [.withInternetDateTime]
            date = formatter.date(from: created_at)
        }
        guard let validDate = date else { return "Just now" }
        let diff = Int(Date().timeIntervalSince(validDate))
        if diff < 60 { return "Just now" }
        if diff < 3600 { return "\(diff / 60)m ago" }
        if diff < 86400 { return "\(diff / 3600)h ago" }
        return "\(diff / 86400)d ago"
    }
}

private let productionServerBaseURL = "https://ios-app-backend-qjc7.vercel.app"

// MARK: - Authenticated API session
/// Thin wrapper over URLSession that attaches the Bearer access token ONLY to requests for our own
/// backend host (never to third-party URLs) and signs the user out when the server rejects the token.
final class APISession {
    private let session: URLSession

    init(configuration: URLSessionConfiguration) {
        self.session = URLSession(configuration: configuration)
    }

    private func isBackend(_ url: URL?) -> Bool {
        guard let host = url?.host, let backendHost = URL(string: productionServerBaseURL)?.host else { return false }
        return host.caseInsensitiveCompare(backendHost) == .orderedSame
    }

    private func authorized(_ request: URLRequest) -> URLRequest {
        var req = request
        if isBackend(req.url), let token = TokenStore.load() {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return req
    }

    func data(from url: URL) async throws -> (Data, URLResponse) {
        try await data(for: URLRequest(url: url))
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let isOurs = isBackend(request.url)
        let sentToken = isOurs ? TokenStore.load() : nil
        let result = try await session.data(for: authorized(request))
        guard isOurs else { return result }
        // The signed-in account changed (sign-in, sign-out, switch) while this request was in flight:
        // its response belongs to the OLD session and must never be applied to the new one.
        if TokenStore.load() != sentToken {
            throw URLError(.cancelled)
        }
        // Only a 401 for a request that carried the CURRENT token may sign the user out. A request sent
        // before sign-in (no token) that is rejected late must not log out the session created meanwhile.
        if let http = result.1 as? HTTPURLResponse, http.statusCode == 401, sentToken != nil {
            AuthManager.shared.handleSessionExpired()
        }
        return result
    }

    func webSocketTask(with url: URL) -> URLSessionWebSocketTask {
        session.webSocketTask(with: authorized(URLRequest(url: url)))
    }
}

// MARK: - Central Real-Time Store & Sync Engine
@Observable
final class NetworkManager {
    static let shared = NetworkManager()
    
    // Fixed Production Vercel Backend URL
    var baseURLString: String {
        productionServerBaseURL
    }
    
    // Live Server Data
    var outings: [OutingDTO] = []
    var friendLocations: [FriendLocationDTO] = []
    var memories: [MemoryDTO] = []
    var highlights: [HighlightDTO] = []
    var registeredUsers: [UserDTO] = []
    var friends: [UserDTO] = []
    var crews: [CrewDTO] = []
    var stories: [StoryDTO] = []
    var exploreSpots: [ExploreSpotDTO] = []
    var pendingFriendRequests: [FriendRequestDTO] = []
    // IDs of users we've sent an outgoing friend request to (via the proximity sheet, the normal
    // Add Friends list, or a QR scan) that the server has confirmed as sent/pending. A single
    // shared set so every screen that shows that same person -- proximity radar, Add Friends list,
    // a future screen -- immediately reflects "already sent" instead of offering Add again, rather
    // than each screen tracking its own local, forgotten-on-dismiss copy of the same fact.
    var sentFriendRequestTargetIds: Set<String> = []
    var incomingProximity: ProximityEventDTO? = nil
    var incomingLiveAlert: LiveHangoutAlertDTO? = nil
    var activeOutingETAs: [String: [String: LiveHangoutAlertDTO]] = [:]
    // Ephemeral presence only — not persisted. outing_id -> set of user_ids currently sitting in
    // that outing's chat screen (per "chat_presence" WS events). Used to drive the heartbeat
    // haptic that tells you someone else is in the chat with you right now.
    var activeChatUsers: [String: Set<String>] = [:]
    var isConnectedToServer: Bool = false
    var lastSyncError: String? = nil
    
    var currentActiveOuting: OutingDTO? {
        outings.first(where: { $0.isCurrentlyActive })
    }
    
    private var webSocketTask: URLSessionWebSocketTask?
    private var pingTimer: Timer?
    private var fallbackPollTimer: Timer?
    private let urlSession: APISession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15.0
        config.timeoutIntervalForResource = 30.0
        config.waitsForConnectivity = true
        return APISession(configuration: config)
    }()
    
    private init() {
        // Force purge any legacy mock cache from previous app versions (Mountain Crew, Squad Laughs, dummy outings)
        let legacyPurgeKey = "v4_legacy_mock_cache_purged"
        if !UserDefaults.standard.bool(forKey: legacyPurgeKey) {
            OutingDiskCache.shared.clearAllCache()
            UserDefaults.standard.set(true, forKey: legacyPurgeKey)
        }
        
        // 1. Instant 0ms Load from Local Offline Disk Cache
        self.outings = OutingDiskCache.shared.load(forKey: "outings", as: [OutingDTO].self) ?? []
        self.friendLocations = OutingDiskCache.shared.load(forKey: "friends", as: [FriendLocationDTO].self) ?? []
        self.memories = OutingDiskCache.shared.load(forKey: "memories", as: [MemoryDTO].self) ?? []
        self.highlights = OutingDiskCache.shared.load(forKey: "highlights", as: [HighlightDTO].self) ?? []
        self.registeredUsers = OutingDiskCache.shared.load(forKey: "users", as: [UserDTO].self) ?? []
        self.friends = OutingDiskCache.shared.load(forKey: "friends_list", as: [UserDTO].self) ?? []
        self.crews = OutingDiskCache.shared.load(forKey: "crews", as: [CrewDTO].self) ?? []
        self.stories = OutingDiskCache.shared.load(forKey: "stories", as: [StoryDTO].self) ?? []
        self.exploreSpots = OutingDiskCache.shared.load(forKey: "explore_spots", as: [ExploreSpotDTO].self) ?? []
        
        // Strictly sanitize and purge any legacy mock data permanently from RAM and Disk
        self.highlights.removeAll { h in
            h.id == "high_1" || h.id == "high_2" || h.id == "high_3" ||
            h.title.lowercased().contains("mountain") ||
            h.title.lowercased().contains("squad") ||
            h.title.lowercased().contains("movie crew")
        }
        self.outings.removeAll { o in
            o.id == "outing_sunset_active" || o.id == "outing_dhurandhar_comp" ||
            o.id == "outing_champ_bday" || o.id == "outing_mussoorie_trip" ||
            o.title.lowercased().contains("dhurandhar") ||
            o.title.lowercased().contains("champ") ||
            o.title.lowercased().contains("mussoorie")
        }
        self.memories.removeAll { m in
            m.id.starts(with: "mem_dhu") || m.id.starts(with: "mem_champ") || m.id.starts(with: "mem_muss") ||
            m.caption.lowercased().contains("dhurandhar") || m.caption.lowercased().contains("champ")
        }
        OutingDiskCache.shared.save(self.highlights, forKey: "highlights")
        OutingDiskCache.shared.save(self.outings, forKey: "outings")
        OutingDiskCache.shared.save(self.memories, forKey: "memories")
        
        // Sanitize any previously cached messages where sender_name was corrupted into a UUID
        for oIndex in self.outings.indices {
            for mIndex in self.outings[oIndex].messages.indices {
                let msg = self.outings[oIndex].messages[mIndex]
                if msg.sender_name.count > 30 && msg.sender_name.contains("-") && UUID(uuidString: msg.sender_name) != nil {
                    let cleanName = (!msg.text.isEmpty && msg.text.count < 30) ? msg.text : "You"
                    self.outings[oIndex].messages[mIndex] = MessageDTO(
                        id: msg.id,
                        outing_id: msg.outing_id,
                        sender_id: msg.sender_name,
                        sender_name: cleanName,
                        text: msg.text,
                        timestamp: msg.timestamp
                    )
                }
            }
        }
        
        // 2. Silent Fresh Sync from Server (only when signed in; the server rejects anonymous requests)
        Task { await refreshAll() }
        connectWebSocket()
    }
    
    /// Full refresh of everything for the signed-in user. Called at launch (if signed in) and right after sign-in.
    func refreshAll() async {
        guard AuthManager.shared.isAuthenticated else { return }
        lastKnownSyncVersion = nil
        await fetchOutings()
        await fetchFriendLocations()
        await fetchMemories()
        await fetchStories()
        await fetchExploreSpots()
        await fetchRegisteredUsers()
        await fetchFriends()
        await fetchCrews()
        await fetchPendingFriendRequests()
    }
    
    // MARK: - Fetch Isolated Real Outings for Current User from SQLite
    @discardableResult
    func fetchOutings(minVersion: Int? = nil) async -> Bool {
        let currentUserId = AuthManager.shared.currentUser?.id
        var urlString = "\(baseURLString)/api/outings"
        if let uid = currentUserId, !uid.isEmpty {
            urlString += "?user_id=\(uid)"
        }
        guard let url = URL(string: urlString) else { return false }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                // Several server copies run at once and can briefly lag behind. If this copy reports an older
                // data version than the one we are syncing to, ignore it (we retry on the next poll).
                if let minVersion = minVersion,
                   let header = http.value(forHTTPHeaderField: "x-sync-version"),
                   let served = Int(header), served < minVersion {
                    return false
                }
                let decoded = try JSONDecoder().decode([OutingDTO].self, from: data)
                await MainActor.run {
                    self.outings = decoded
                    self.isConnectedToServer = true
                    self.lastSyncError = nil
                    OutingDiskCache.shared.save(decoded, forKey: "outings")
                }
                return true
            }
        } catch {
            if (error as? URLError)?.code != .cancelled {
                await MainActor.run {
                    self.lastSyncError = error.localizedDescription
                }
            }
        }
        return false
    }
    
    // MARK: - Fetch Real Mutual Friends from SQLite
    func fetchFriends() async {
        guard let currentUserId = AuthManager.shared.currentUser?.id, !currentUserId.isEmpty else { return }
        guard let url = URL(string: "\(baseURLString)/api/friends?user_id=\(currentUserId)") else { return }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let decoded = try JSONDecoder().decode([UserDTO].self, from: data)
                await MainActor.run {
                    self.friends = decoded
                    OutingDiskCache.shared.save(decoded, forKey: "friends_list")
                }
            }
        } catch {
            // Keep disk cache
        }
    }
    
    // MARK: - Fetch Live Friend Locations from SQLite
    func fetchFriendLocations() async {
        guard let url = URL(string: "\(baseURLString)/api/friends/locations") else { return }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let rows = try JSONDecoder().decode([LossyDecodable<FriendLocationDTO>].self, from: data)
                let decoded = rows.compactMap { $0.value }
                await MainActor.run {
                    self.friendLocations = decoded
                    OutingDiskCache.shared.save(decoded, forKey: "friends")
                }
            }
        } catch {
            // Keep existing state and loaded disk cache
        }
    }
    
    // MARK: - Fetch Real Memories & Photos
    func fetchMemories() async {
        let currentUserId = AuthManager.shared.currentUser?.id
        var urlString = "\(baseURLString)/api/memories"
        if let uid = currentUserId, !uid.isEmpty {
            urlString += "?user_id=\(uid)"
        }
        guard let url = URL(string: urlString) else { return }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let decoded = try JSONDecoder().decode([MemoryDTO].self, from: data)
                await MainActor.run {
                    self.memories = decoded
                    OutingDiskCache.shared.save(decoded, forKey: "memories")
                }
            }
        } catch {
            print("Fetch memories error: \(error)")
        }
    }
    
    // MARK: - Fetch Places Visited from Friend's Shared Memory (Privacy-Guaranteed)
    func fetchMemoryPlaces(memoryId: String) async -> SharedMemoryPlacesDTO? {
        guard let url = URL(string: "\(baseURLString)/api/memories/\(memoryId)/places") else { return nil }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                return try JSONDecoder().decode(SharedMemoryPlacesDTO.self, from: data)
            }
        } catch {
            print("Fetch memory places error: \(error)")
        }
        return nil
    }
    
    // MARK: - Fetch Dynamic Explore Spots from Server
    func fetchExploreSpots() async {
        guard let url = URL(string: "\(baseURLString)/api/explore") else { return }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let decoded = try JSONDecoder().decode([ExploreSpotDTO].self, from: data)
                await MainActor.run {
                    self.exploreSpots = decoded
                    OutingDiskCache.shared.save(decoded, forKey: "explore_spots")
                }
            }
        } catch {
            print("Fetch explore spots error: \(error)")
        }
    }
    
    // MARK: - State Management
    func resetLocalState() {
        self.outings = []
        self.memories = []
        self.highlights = []
        self.friends = []
        self.registeredUsers = []
        self.pendingFriendRequests = []
        self.crews = []
        self.stories = []
        self.friendLocations = []
        self.lastKnownSyncVersion = nil
        OutingDiskCache.shared.clearAllCache()
    }
    
    func addHighlight(title: String, image: UIImage, caption: String) {
        let newId = "high_\(UUID().uuidString.prefix(8))"
        let base64 = image.jpegData(compressionQuality: 0.75)?.base64EncodedString()
        let item = HighlightItemDTO(
            id: "hi_\(UUID().uuidString.prefix(8))",
            image_url: nil,
            image_base64: base64,
            caption: caption,
            created_at: ISO8601DateFormatter().string(from: Date())
        )
        let highlight = HighlightDTO(
            id: newId,
            title: title.isEmpty ? "Highlight" : title,
            cover_image_url: nil,
            cover_image_base64: base64,
            date_text: "Recent",
            items: [item]
        )
        self.highlights.insert(highlight, at: 0)
        OutingDiskCache.shared.save(self.highlights, forKey: "highlights")
    }
    
    // MARK: - Fetch Real Registered Friends & Users
    func fetchRegisteredUsers() async {
        guard let url = URL(string: "\(baseURLString)/api/users") else { return }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let decoded = try JSONDecoder().decode([UserDTO].self, from: data)
                await MainActor.run {
                    self.registeredUsers = decoded
                    OutingDiskCache.shared.save(decoded, forKey: "users")
                }
            }
        } catch {
            print("Fetch registered users error: \(error)")
        }
    }
    
    // MARK: - Update Real User Profile in Database & Server
    func updateUserProfile(userId: String, fullName: String, username: String, city: String, phoneNumber: String? = nil, bio: String, avatarColor: String, profileImageBase64: String?) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/users/profile") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "user_id": userId,
            "full_name": fullName,
            "username": username,
            "city": city,
            "bio": bio,
            "avatar_color": avatarColor
        ]
        if let phone = phoneNumber, !phone.isEmpty {
            body["phone_number"] = phone
        }
        if let base64 = profileImageBase64 {
            body["profile_image_base64"] = base64
        }
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let userData = json["user"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: userData),
                   let updatedUser = try? JSONDecoder().decode(UserDTO.self, from: rawData) {
                    await MainActor.run {
                        if let index = self.registeredUsers.firstIndex(where: { $0.id == updatedUser.id }) {
                            self.registeredUsers[index] = updatedUser
                        } else {
                            self.registeredUsers.append(updatedUser)
                        }
                        OutingDiskCache.shared.save(self.registeredUsers, forKey: "users")
                    }
                }
                return true
            }
        } catch {
            print("Update user profile error: \(error)")
        }
        return false
    }
    
    // MARK: - Real Synced Crews CRUD
    func fetchCrews() async {
        let currentUserId = AuthManager.shared.currentUser?.id
        var urlString = "\(baseURLString)/api/crews"
        if let uid = currentUserId {
            urlString += "?user_id=\(uid)"
        }
        guard let url = URL(string: urlString) else { return }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let decoded = try JSONDecoder().decode([CrewDTO].self, from: data)
                await MainActor.run {
                    self.crews = decoded
                    OutingDiskCache.shared.save(decoded, forKey: "crews")
                }
            }
        } catch {
            print("Fetch crews error: \(error)")
        }
    }
    
    func createCrew(name: String, motto: String, accentEmoji: String, imageUrl: String? = nil, imageBase64: String? = nil, memberIds: [String]? = nil) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/crews") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let creatorId = AuthManager.shared.currentUser?.id
        var body: [String: Any] = [
            "name": name,
            "motto": motto,
            "accent_emoji": accentEmoji,
            "creator_id": creatorId as Any
        ]
        if let imageUrl = imageUrl { body["image_url"] = imageUrl }
        if let imageBase64 = imageBase64 { body["image_base64"] = imageBase64 }
        if let memberIds = memberIds { body["member_ids"] = memberIds }
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let newCrew = try? JSONDecoder().decode(CrewDTO.self, from: data) {
                    await MainActor.run {
                        self.crews.insert(newCrew, at: 0)
                        OutingDiskCache.shared.save(self.crews, forKey: "crews")
                    }
                }
                return true
            }
        } catch {
            print("Create crew error: \(error)")
        }
        return false
    }
    
    // MARK: - Respond to Crew Invite (Accept or Decline)
    func respondCrewInvite(crewId: String, accept: Bool) async -> Bool {
        guard let userId = AuthManager.shared.currentUser?.id else { return false }
        guard let url = URL(string: "\(baseURLString)/api/crews/\(crewId)/respond") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "user_id": userId,
            "status": accept ? "accepted" : "declined"
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                await fetchCrews()
                return true
            }
        } catch {
            print("Respond crew invite error: \(error)")
        }
        return false
    }
    
    func updateCrew(crewId: String, name: String, motto: String, accentEmoji: String, imageUrl: String? = nil, imageBase64: String? = nil) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/crews/\(crewId)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "name": name,
            "motto": motto,
            "accent_emoji": accentEmoji
        ]
        if let imageUrl = imageUrl { body["image_url"] = imageUrl }
        if let imageBase64 = imageBase64 { body["image_base64"] = imageBase64 }
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let updated = try? JSONDecoder().decode(CrewDTO.self, from: data) {
                    await MainActor.run {
                        if let index = self.crews.firstIndex(where: { $0.id == crewId }) {
                            self.crews[index] = updated
                            OutingDiskCache.shared.save(self.crews, forKey: "crews")
                        }
                    }
                }
                return true
            }
        } catch {
            print("Update crew error: \(error)")
        }
        return false
    }
    
    func addCrewMember(crewId: String, userId: String, userName: String) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/crews/\(crewId)/members?user_id=\(userId)&user_name=\(userName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? userName)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                await fetchCrews()
                return true
            }
        } catch {
            print("Add crew member error: \(error)")
        }
        return false
    }
    
    func removeCrewMember(crewId: String, userId: String) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/crews/\(crewId)/members/\(userId)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                await fetchCrews()
                return true
            }
        } catch {
            print("Remove crew member error: \(error)")
        }
        return false
    }
    
    func deleteCrew(crewId: String) async -> Bool {
        // Optimistic 0ms local removal
        await MainActor.run {
            self.crews.removeAll(where: { $0.id == crewId })
            OutingDiskCache.shared.save(self.crews, forKey: "crews")
        }
        
        guard let url = URL(string: "\(baseURLString)/api/crews/\(crewId)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                return true
            }
        } catch {
            print("Delete crew error: \(error)")
        }
        return false
    }
    
    // MARK: - Real Instagram-Style Stories
    func fetchStories() async {
        guard let url = URL(string: "\(baseURLString)/api/stories") else { return }
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let decoded = try JSONDecoder().decode([StoryDTO].self, from: data)
                await MainActor.run {
                    self.stories = decoded
                    OutingDiskCache.shared.save(decoded, forKey: "stories")
                }
            }
        } catch {
            print("Fetch stories error: \(error)")
        }
    }
    
    func createStory(caption: String, imageUrl: String? = nil, imageBase64: String? = nil) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/stories") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let currentUser = AuthManager.shared.currentUser
        let uid = currentUser?.id ?? "local-user"
        let uname = currentUser?.fullName ?? "You"
        
        var body: [String: Any] = [
            "user_id": uid,
            "user_name": uname,
            "caption": caption
        ]
        if let imageUrl = imageUrl { body["image_url"] = imageUrl }
        if let imageBase64 = imageBase64 { body["image_base64"] = imageBase64 }
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let newStory = try? JSONDecoder().decode(StoryDTO.self, from: data) {
                    await MainActor.run {
                        if !self.stories.contains(where: { $0.id == newStory.id }) {
                            self.stories.insert(newStory, at: 0)
                        }
                        OutingDiskCache.shared.save(self.stories, forKey: "stories")
                    }
                }
                return true
            }
        } catch {
            print("Create story error: \(error)")
        }
        return false
    }
    
    func deleteStory(storyId: String) async -> Bool {
        await MainActor.run {
            self.stories.removeAll(where: { $0.id == storyId })
            OutingDiskCache.shared.save(self.stories, forKey: "stories")
        }
        guard let url = URL(string: "\(baseURLString)/api/stories/\(storyId)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        do {
            let (_, response) = try await urlSession.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            print("Delete story error: \(error)")
        }
        return false
    }

    // MARK: - Moment/Story Reactions
    @MainActor
    private func applyStoryReactionLocally(storyId: String, userId: String, userName: String, emoji: String?) {
        guard let idx = stories.firstIndex(where: { $0.id == storyId }) else { return }
        stories[idx].reactions.removeAll(where: { $0.user_id == userId })
        if let emoji = emoji {
            stories[idx].reactions.append(StoryReactionDTO(user_id: userId, user_name: userName, emoji: emoji))
        }
        OutingDiskCache.shared.save(stories, forKey: "stories")
    }

    @discardableResult
    func reactToStory(storyId: String, emoji: String) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/stories/\(storyId)/react") else { return false }
        let currentUser = AuthManager.shared.currentUser
        let uid = currentUser?.id ?? "local-user"
        let uname = currentUser?.fullName ?? "You"

        // Optimistic: reflect the reaction locally right away rather than waiting on the
        // round trip or the WS echo, matching the pattern used for RSVPs/friend requests.
        await applyStoryReactionLocally(storyId: storyId, userId: uid, userName: uname, emoji: emoji)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["user_id": uid, "user_name": uname, "emoji": emoji]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (_, response) = try await urlSession.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            print("React to story error: \(error)")
        }
        return false
    }

    @discardableResult
    func removeStoryReaction(storyId: String) async -> Bool {
        guard let currentUser = AuthManager.shared.currentUser else { return false }
        guard let url = URL(string: "\(baseURLString)/api/stories/\(storyId)/react?user_id=\(currentUser.id)") else { return false }

        await applyStoryReactionLocally(storyId: storyId, userId: currentUser.id, userName: currentUser.fullName, emoji: nil)

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        do {
            let (_, response) = try await urlSession.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            print("Remove story reaction error: \(error)")
        }
        return false
    }

    // MARK: - Outing Edit & Delete
    func updateOuting(outingId: String, title: String, date: String, venueName: String, venueCategory: String, venueAddress: String, notes: String, imageUrl: String? = nil) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "title": title,
            "event_date": date,
            "venue_name": venueName,
            "venue_category": venueCategory,
            "venue_address": venueAddress,
            "notes": notes
        ]
        if let img = imageUrl, !img.isEmpty {
            body["image_url"] = img
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let updated = try? JSONDecoder().decode(OutingDTO.self, from: data) {
                    await MainActor.run {
                        if let index = self.outings.firstIndex(where: { $0.id == outingId }) {
                            self.outings[index].title = updated.title
                            self.outings[index].event_date = updated.event_date
                            self.outings[index].venue_name = updated.venue_name
                            self.outings[index].venue_category = updated.venue_category
                            self.outings[index].venue_address = updated.venue_address
                            self.outings[index].notes = updated.notes
                            self.outings[index].image_url = updated.image_url
                            OutingDiskCache.shared.save(self.outings, forKey: "outings")
                        }
                    }
                }
                return true
            }
        } catch {
            print("Update outing error: \(error)")
        }
        return false
    }
    
    func deleteOuting(outingId: String) async -> Bool {
        // Optimistic 0ms local removal
        await MainActor.run {
            self.outings.removeAll(where: { $0.id == outingId })
            OutingDiskCache.shared.save(self.outings, forKey: "outings")
        }
        
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                return true
            }
        } catch {
            print("Delete outing error: \(error)")
        }
        return false
    }
    
    // MARK: - Leave Outing
    func leaveOuting(outingId: String) async -> Bool {
        guard let currentUser = AuthManager.shared.currentUser else { return false }
        let userId = currentUser.id
        let userName = currentUser.fullName
        
        // Optimistic removal from local outings
        await MainActor.run {
            self.outings.removeAll(where: { $0.id == outingId })
            OutingDiskCache.shared.save(self.outings, forKey: "outings")
        }
        
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/leave") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "user_id": userId,
            "user_name": userName
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                await fetchOutings()
                return true
            }
        } catch {
            print("Leave outing error: \(error)")
        }
        return false
    }
    
    // MARK: - Remove Friend
    func removeFriend(friendId: String) async -> Bool {
        guard let currentUserId = AuthManager.shared.currentUser?.id else { return false }
        // Optimistic removal
        await MainActor.run {
            self.registeredUsers.removeAll(where: { $0.id == friendId })
            self.friendLocations.removeAll(where: { $0.id == friendId })
            OutingDiskCache.shared.save(self.registeredUsers, forKey: "users")
            OutingDiskCache.shared.save(self.friendLocations, forKey: "friends")
        }
        
        guard let url = URL(string: "\(baseURLString)/api/friends/\(friendId)?user_id=\(currentUserId)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                return true
            }
        } catch {
            print("Remove friend error: \(error)")
        }
        return false
    }
    
    // MARK: - Upload Real Memory / Photo to Server
    func uploadMemory(outingId: String, caption: String, image: UIImage) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/memories") else { return false }
        guard let currentUser = AuthManager.shared.currentUser else { return false }
        
        // Compress JPEG to ~150KB for fast, smooth wireless upload
        guard let jpegData = image.jpegData(compressionQuality: 0.5) else { return false }
        let base64String = jpegData.base64EncodedString()
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "user_id": currentUser.id,
            "user_name": currentUser.fullName,
            "caption": caption.trimmingCharacters(in: .whitespaces),
            "image_base64": base64String
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let memory = try? JSONDecoder().decode(MemoryDTO.self, from: data) {
                    await MainActor.run {
                        if !self.memories.contains(where: { $0.id == memory.id }) {
                            self.memories.insert(memory, at: 0)
                        }
                    }
                }
                return true
            }
        } catch {
            print("Upload memory error: \(error)")
        }
        return false
    }
    
    // MARK: - Create Real Outing in Database
    func createOuting(title: String, eventDate: Date, venueName: String, venueCategory: String, venueAddress: String, notes: String, imageUrl: String? = nil) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/outings") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let creatorName = AuthManager.shared.currentUser?.fullName ?? "You"
        let creatorId = AuthManager.shared.currentUser?.id ?? "local-user"
        
        var body: [String: Any] = [
            "creator_id": creatorId,
            "creator_name": creatorName,
            "title": title,
            "event_date": ISO8601DateFormatter().string(from: eventDate),
            "venue_name": venueName,
            "venue_category": venueCategory,
            "venue_address": venueAddress,
            "notes": notes
        ]
        if let img = imageUrl, !img.isEmpty {
            body["image_url"] = img
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                await fetchOutings()
                return true
            }
        } catch {
            print("Create outing error: \(error)")
        }
        return false
    }
    
    // MARK: - Post Real Chat Message to Database (Optimistic & Offline-Safe)
    func postChatMessage(outingId: String, senderName: String, text: String) async {
        let senderId = AuthManager.shared.currentUser?.id ?? "local-user"
        let tempId = UUID().uuidString
        let nowISO = ISO8601DateFormatter().string(from: Date())
        let localMsg = MessageDTO(id: tempId, outing_id: outingId, sender_id: senderId, sender_name: senderName, text: text, timestamp: nowISO)
        
        // 1. Optimistic append locally
        await MainActor.run {
            if let index = self.outings.firstIndex(where: { $0.id == outingId }) {
                if !self.outings[index].messages.contains(where: { $0.id == tempId }) {
                    self.outings[index].messages.append(localMsg)
                    OutingDiskCache.shared.save(self.outings, forKey: "outings")
                }
            }
        }
        
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/messages") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "sender_id": senderId,
            "sender_name": senderName,
            "text": text
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let serverMsg = try? JSONDecoder().decode(MessageDTO.self, from: data) {
                    await MainActor.run {
                        if let index = self.outings.firstIndex(where: { $0.id == outingId }) {
                            if let localIdx = self.outings[index].messages.firstIndex(where: { $0.id == tempId }) {
                                self.outings[index].messages[localIdx] = serverMsg
                            } else if !self.outings[index].messages.contains(where: { $0.id == serverMsg.id }) {
                                self.outings[index].messages.append(serverMsg)
                            }
                            OutingDiskCache.shared.save(self.outings, forKey: "outings")
                        }
                    }
                }
            } else if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                // The server refused the message (e.g. not a member): remove the optimistic copy.
                await MainActor.run {
                    if let index = self.outings.firstIndex(where: { $0.id == outingId }) {
                        self.outings[index].messages.removeAll { $0.id == tempId }
                        OutingDiskCache.shared.save(self.outings, forKey: "outings")
                    }
                    self.lastSyncError = "Message could not be sent."
                }
            }
        } catch {
            print("Post message error: \(error) - message retained in offline cache")
        }
    }
    
    // MARK: - Delete Card / Finalized Decision (Host Controlled)
    func deleteCard(outingId: String, cardId: String, userId: String) async -> Bool {
        await MainActor.run {
            if let outingIndex = self.outings.firstIndex(where: { $0.id == outingId }) {
                self.outings[outingIndex].cards.removeAll(where: { $0.id == cardId })
                if self.outings[outingIndex].locked_card_id == cardId {
                    self.outings[outingIndex].is_locked = 0
                    self.outings[outingIndex].locked_card_id = nil
                    self.outings[outingIndex].venue_name = "Deciding Together"
                    self.outings[outingIndex].venue_address = "Vote on cards below"
                }
                OutingDiskCache.shared.save(self.outings, forKey: "outings")
            }
        }
        
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/cards/\(cardId)?user_id=\(userId)") else { return true }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                return true
            }
        } catch {
            print("Delete card error: \(error)")
        }
        return true
    }
    
    // MARK: - Update Card Details (Editable Decision)
    func updateCard(outingId: String, cardId: String, name: String, category: String, timing: String, locationDescription: String) async -> Bool {
        await MainActor.run {
            if let outingIndex = self.outings.firstIndex(where: { $0.id == outingId }),
               let cardIndex = self.outings[outingIndex].cards.firstIndex(where: { $0.id == cardId }) {
                let old = self.outings[outingIndex].cards[cardIndex]
                let updated = CardDTO(
                    id: old.id,
                    outing_id: old.outing_id,
                    name: name,
                    category: category,
                    location_description: locationDescription,
                    timing: timing,
                    rating: old.rating,
                    votes: old.votes,
                    icon_name: old.icon_name,
                    link_url: old.link_url,
                    link_title: old.link_title,
                    link_image_url: old.link_image_url,
                    is_locked: old.is_locked,
                    voted_by: old.voted_by,
                    locked_by: old.locked_by
                )
                self.outings[outingIndex].cards[cardIndex] = updated
                if old.isLockedBool {
                    self.outings[outingIndex].venue_name = name
                    self.outings[outingIndex].venue_category = category
                    self.outings[outingIndex].venue_address = locationDescription
                }
                OutingDiskCache.shared.save(self.outings, forKey: "outings")
            }
        }
        
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/cards/\(cardId)") else { return true }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "name": name,
            "category": category,
            "location_description": locationDescription,
            "timing": timing
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                return true
            }
        } catch {
            print("Update card error: \(error)")
        }
        return true
    }
    
    // MARK: - Vote Real Card in Database (Optimistic & Reactive)
    func voteCard(outingId: String, cardId: String) async {
        let userId = AuthManager.shared.currentUser?.id ?? "guest"
        let userName = AuthManager.shared.currentUser?.fullName ?? ""
        
        // 1. Instant 0ms Optimistic Local Toggle
        await MainActor.run {
            if let outingIndex = self.outings.firstIndex(where: { $0.id == outingId }),
               let cardIndex = self.outings[outingIndex].cards.firstIndex(where: { $0.id == cardId }) {
                var votesList = self.outings[outingIndex].cards[cardIndex].voted_by ?? []
                let alreadyVoted = votesList.contains(userId) || (!userName.isEmpty && votesList.contains(userName))
                
                if alreadyVoted {
                    votesList.removeAll { $0 == userId || $0 == userName }
                    self.outings[outingIndex].cards[cardIndex].votes = max(0, self.outings[outingIndex].cards[cardIndex].votes - 1)
                } else {
                    votesList.append(userId)
                    self.outings[outingIndex].cards[cardIndex].votes += 1
                }
                self.outings[outingIndex].cards[cardIndex].voted_by = votesList
                OutingDiskCache.shared.save(self.outings, forKey: "outings")
            }
        }
        
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/cards/\(cardId)/vote?user_id=\(userId)") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let updatedCard = try? JSONDecoder().decode(CardDTO.self, from: data) {
                    await MainActor.run {
                        if let outingIndex = self.outings.firstIndex(where: { $0.id == outingId }),
                           let cardIndex = self.outings[outingIndex].cards.firstIndex(where: { $0.id == cardId }) {
                            self.outings[outingIndex].cards[cardIndex].votes = updatedCard.votes
                            if let serverVotedBy = updatedCard.voted_by {
                                self.outings[outingIndex].cards[cardIndex].voted_by = serverVotedBy
                            }
                            if let serverLockedBy = updatedCard.locked_by {
                                self.outings[outingIndex].cards[cardIndex].locked_by = serverLockedBy
                            }
                            OutingDiskCache.shared.save(self.outings, forKey: "outings")
                        }
                    }
                }
            } else if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                // The server refused the vote: replace our optimistic toggle with the server's truth.
                await fetchOutings()
            }
        } catch {
            print("Vote card error: \(error)")
        }
    }
    
    // MARK: - Add Real Card to Database (with on-device Link Metadata)
    @discardableResult
    func addCard(outingId: String, name: String, category: String, timing: String, locationDescription: String = "Location / Link", linkUrl: String? = nil, linkTitle: String? = nil, linkImageUrl: String? = nil) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/cards") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let createdBy = AuthManager.shared.currentUser?.fullName ?? "You"
        var body: [String: Any] = [
            "name": name,
            "category": category,
            "timing": timing,
            "location_description": locationDescription,
            "created_by": createdBy
        ]
        if let linkUrl = linkUrl { body["link_url"] = linkUrl }
        if let linkTitle = linkTitle { body["link_title"] = linkTitle }
        if let linkImageUrl = linkImageUrl { body["link_image_url"] = linkImageUrl }
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                if let newCard = try? JSONDecoder().decode(CardDTO.self, from: data) {
                    await MainActor.run {
                        if let outingIndex = self.outings.firstIndex(where: { $0.id == outingId }) {
                            self.outings[outingIndex].cards.append(newCard)
                            OutingDiskCache.shared.save(self.outings, forKey: "outings")
                        }
                    }
                    return true
                }
            }
        } catch {
            print("Add card error: \(error)")
        }
        return false
    }
    
    // MARK: - Lock Card with Member Consensus ("Swipe to Lock")
    func lockCard(outingId: String, cardId: String, userId: String? = nil) async -> Bool {
        let uid = userId ?? AuthManager.shared.currentUser?.id ?? "local-user"
        
        // Optimistic local update
        await MainActor.run {
            if let outingIndex = self.outings.firstIndex(where: { $0.id == outingId }),
               let cardIndex = self.outings[outingIndex].cards.firstIndex(where: { $0.id == cardId }) {
                var currentLocks = self.outings[outingIndex].cards[cardIndex].locked_by ?? []
                if !currentLocks.contains(uid) {
                    currentLocks.append(uid)
                    self.outings[outingIndex].cards[cardIndex].locked_by = currentLocks
                }
                
                let totalMembers = max(1, self.outings[outingIndex].rsvps.filter { $0.status.lowercased() == "going" || $0.status.lowercased() == "invited" }.count)
                if currentLocks.count >= totalMembers {
                    self.outings[outingIndex].cards[cardIndex].is_locked = 1
                    self.outings[outingIndex].is_locked = 1
                    self.outings[outingIndex].locked_card_id = cardId
                    self.outings[outingIndex].venue_name = self.outings[outingIndex].cards[cardIndex].name
                    self.outings[outingIndex].venue_category = self.outings[outingIndex].cards[cardIndex].category
                    self.outings[outingIndex].venue_address = self.outings[outingIndex].cards[cardIndex].location_description
                }
                OutingDiskCache.shared.save(self.outings, forKey: "outings")
            }
        }
        
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/cards/\(cardId)/lock?user_id=\(uid)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                await self.fetchOutings()
                return true
            }
        } catch {
            print("Lock card error: \(error)")
        }
        return false
    }
    
    // MARK: - Invite Entire Crew to Outing in 1 Tap
    func inviteCrewToOuting(outingId: String, crewId: String) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/invite_crew/\(crewId)") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                await self.fetchOutings()
                return true
            }
        } catch {
            print("Invite crew error: \(error)")
        }
        return false
    }
    
    // MARK: - Add Real Card Directly from Shared Place URL (Zomato / Google Maps / Instagram)
    func addCardFromUrl(outingId: String, url: String, sharedBy: String? = nil) async -> CardDTO? {
        let clean = extractCleanUrl(from: url)
        guard let endpoint = URL(string: "\(baseURLString)/api/outings/\(outingId)/cards/from_url") else { return nil }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 25.0
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "url": clean,
            "shared_by": sharedBy ?? AuthManager.shared.currentUser?.fullName ?? "Friend"
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let card = try JSONDecoder().decode(CardDTO.self, from: data)
                await MainActor.run {
                    if let index = self.outings.firstIndex(where: { $0.id == outingId }) {
                        if let cardIndex = self.outings[index].cards.firstIndex(where: { $0.id == card.id }) {
                            self.outings[index].cards[cardIndex] = card
                        } else {
                            self.outings[index].cards.append(card)
                        }
                        OutingDiskCache.shared.save(self.outings, forKey: "outings")
                    }
                }
                return card
            }
        } catch {
            print("Add card from url error: \(error)")
        }
        return nil
    }

    // MARK: - Smart Place Engine Extraction
    func extractSmartPlace(url: String, sharedBy: String? = nil) async -> SmartPlaceDetailDTO? {
        let clean = extractCleanUrl(from: url)
        guard let endpoint = URL(string: "\(baseURLString)/api/smart-engine/extract") else { return nil }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 25.0
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "url": clean,
            "shared_by": sharedBy ?? AuthManager.shared.currentUser?.fullName ?? "Friend"
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let res = try JSONDecoder().decode(SmartPlaceExtractionResponse.self, from: data)
                return res.place
            }
        } catch {
            print("Smart place extraction error: \(error)")
        }
        return nil
    }

    // MARK: - Configure Smart Engine AI Key (Velona / Gemini)
    func configureSmartEngineAIKey(apiKey: String, provider: String = "gemini") async -> Bool {
        guard let endpoint = URL(string: "\(baseURLString)/api/smart-engine/config") else { return false }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "api_key": apiKey,
            "provider": provider
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (_, response) = try await urlSession.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }
    
    // MARK: - Update Real RSVP in Database
    /// Updates RSVP status. Applies the change to local state immediately (optimistic update) so
    /// the UI reflects it instantly instead of waiting on the round trip, reverts it if the
    /// request actually fails, and reports success/failure so the caller can show real feedback.
    /// Deliberately does NOT follow up with its own fetchOutings(): the server's "rsvp_updated"
    /// broadcast already triggers that for every connected client (this one included), so doing
    /// it again here was just a second, redundant full-list round trip stacked on top of the
    /// first one.
    @discardableResult
    func updateRSVP(outingId: String, userName: String, status: String) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/rsvp") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let userId = AuthManager.shared.currentUser?.id ?? "local-user"
        let body: [String: Any] = [
            "user_id": userId,
            "user_name": userName,
            "status": status
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let previousRSVPs = await MainActor.run { outings.first(where: { $0.id == outingId })?.rsvps }
        await MainActor.run {
            applyRSVPLocally(outingId: outingId, userId: userId, userName: userName, status: status)
        }

        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                if let previousRSVPs = previousRSVPs {
                    await MainActor.run { setRSVPs(outingId: outingId, rsvps: previousRSVPs) }
                }
                return false
            }
            return true
        } catch {
            print("Update RSVP error: \(error)")
            if let previousRSVPs = previousRSVPs {
                await MainActor.run { setRSVPs(outingId: outingId, rsvps: previousRSVPs) }
            }
            return false
        }
    }

    @MainActor
    private func applyRSVPLocally(outingId: String, userId: String, userName: String, status: String) {
        guard let idx = outings.firstIndex(where: { $0.id == outingId }) else { return }
        if let rIdx = outings[idx].rsvps.firstIndex(where: { $0.user_id == userId || $0.user_name.lowercased() == userName.lowercased() }) {
            let existing = outings[idx].rsvps[rIdx]
            outings[idx].rsvps[rIdx] = RSVPDTO(id: existing.id, outing_id: outingId, user_id: userId, user_name: userName, status: status)
        } else {
            outings[idx].rsvps.append(RSVPDTO(id: UUID().uuidString, outing_id: outingId, user_id: userId, user_name: userName, status: status))
        }
    }

    @MainActor
    private func setRSVPs(outingId: String, rsvps: [RSVPDTO]) {
        guard let idx = outings.firstIndex(where: { $0.id == outingId }) else { return }
        outings[idx].rsvps = rsvps
    }
    
    // MARK: - Proximity / Proximity Shake API (Real-Time Nudge & Vibrate)
    // `targetUserName` is optional only for source compatibility with older call sites;
    // pass it whenever the caller has it so a successful outing_invite can be reflected
    // locally right away instead of waiting on a refetch.
    @discardableResult
    func sendProximity(targetUserId: String, targetUserName: String? = nil, actionType: String, outingId: String? = nil, outingTitle: String? = nil) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/proximity/send") else { return false }
        guard let currentUser = AuthManager.shared.currentUser else { return false }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var body: [String: Any] = [
            "sender_id": currentUser.id,
            "sender_name": currentUser.fullName,
            "target_user_id": targetUserId,
            "action_type": actionType
        ]
        if let outingId = outingId { body["outing_id"] = outingId }
        if let outingTitle = outingTitle { body["outing_title"] = outingTitle }

        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await urlSession.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return false
            }
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let status = json?["status"] as? String ?? "sent"

            switch actionType {
            case "friend_request":
                switch status {
                case "sent", "already_requested":
                    await MainActor.run { sentFriendRequestTargetIds.insert(targetUserId) }
                case "already_friends":
                    await fetchFriends()
                default:
                    break
                }
            case "outing_invite":
                if let outingId = outingId, let name = targetUserName,
                   status == "sent" || status == "already_in_outing" {
                    await MainActor.run {
                        applyRSVPLocally(outingId: outingId, userId: targetUserId, userName: name, status: "Invited")
                    }
                }
            default:
                break
            }
            return true
        } catch {
            print("Send proximity error: \(error)")
        }
        return false
    }
    
    func respondProximity(senderId: String, action: String, actionType: String, outingId: String? = nil) async -> Bool {
        guard let url = URL(string: "\(baseURLString)/api/proximity/respond") else { return false }
        guard let currentUser = AuthManager.shared.currentUser else { return false }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "responder_id": currentUser.id,
            "responder_name": currentUser.fullName,
            "sender_id": senderId,
            "action": action,
            "action_type": actionType
        ]
        if let outingId = outingId { body["outing_id"] = outingId }
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                // Run these concurrently (async let) rather than one after another -- they're
                // independent, so awaiting them in sequence only adds up each round trip's
                // latency for no reason and makes the accept feel sluggish.
                async let registeredUsers: () = fetchRegisteredUsers()
                async let outingsFetch: () = fetchOutings()
                if actionType == "friend_request" && action == "accept" {
                    // Accepting here immediately creates a mutual friendship server-side, but
                    // without this the responder's own Friends list never picked up the new
                    // friend until some unrelated screen happened to refetch it.
                    async let friendsFetch: () = fetchFriends()
                    async let pendingFetch: () = fetchPendingFriendRequests()
                    _ = await (registeredUsers, outingsFetch, friendsFetch, pendingFetch)
                } else {
                    _ = await (registeredUsers, outingsFetch)
                }
                return true
            }
        } catch {
            print("Respond proximity error: \(error)")
        }
        return false
    }
    
    // MARK: - Fetch Real Pending Friend Requests
    func fetchPendingFriendRequests() async {
        guard let userId = AuthManager.shared.currentUser?.id else { return }
        guard let url = URL(string: "\(baseURLString)/api/friends/requests?user_id=\(userId)") else { return }
        
        do {
            let (data, response) = try await urlSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                let decoded = try JSONDecoder().decode([FriendRequestDTO].self, from: data)
                await MainActor.run {
                    self.pendingFriendRequests = decoded
                }
            }
        } catch {
            print("Fetch friend requests error: \(error)")
        }
    }
    
    // MARK: - Respond to Friend Request (Accept or Decline)
    func respondFriendRequest(requestId: String, senderId: String, action: String) async -> Bool {
        guard let currentUser = AuthManager.shared.currentUser else { return false }
        guard let url = URL(string: "\(baseURLString)/api/friends/requests/respond") else { return false }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "request_id": requestId,
            "user_id": currentUser.id,
            "user_name": currentUser.fullName,
            "sender_id": senderId,
            "action": action
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                // Fire these together instead of one after another -- same reasoning as
                // respondProximity above, so accepting doesn't feel slower than it needs to.
                async let pendingFetch: () = fetchPendingFriendRequests()
                async let registeredUsers: () = fetchRegisteredUsers()
                if action == "accept" {
                    // The server records the mutual friendship immediately on accept, but this
                    // screen never refreshed net.friends itself -- so the "Your friends" list on
                    // the Social tab wouldn't show the new friend until something unrelated
                    // happened to refetch it. Pull it in right away instead.
                    async let friendsFetch: () = fetchFriends()
                    _ = await (pendingFetch, registeredUsers, friendsFetch)
                } else {
                    _ = await (pendingFetch, registeredUsers)
                }
                return true
            }
        } catch {
            print("Respond friend request error: \(error)")
        }
        return false
    }

    // Returns (success, status). `status` is the server's real status string on success
    // ("sent" / "already_requested" / "already_friends" / "auto_accepted"), or an error
    // message when success is false. Pass `targetUserId` whenever it's known so a
    // successful send is reflected immediately in `sentFriendRequestTargetIds` -- every
    // screen that shows that person then shows "Sent" instead of "Add", and the button
    // can't be clicked again to queue up a duplicate request.
    @discardableResult
    func sendFriendRequest(targetUserId: String? = nil, targetUsernameOrId: String) async -> (Bool, String) {
        guard let url = URL(string: "\(baseURLString)/api/friends/request") else { return (false, "Invalid URL") }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let uid = AuthManager.shared.currentUser?.id ?? "local-user"
        let uname = AuthManager.shared.currentUser?.fullName ?? "You"
        let body: [String: Any] = [
            "sender_id": uid,
            "sender_name": uname,
            "target_username_or_id": targetUsernameOrId
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await urlSession.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                let errStr = String(data: data, encoding: .utf8) ?? "User not found"
                return (false, errStr)
            }
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let status = json?["status"] as? String ?? "sent"
            switch status {
            case "already_friends":
                await fetchFriends()
            case "auto_accepted":
                if let tid = targetUserId { await MainActor.run { sentFriendRequestTargetIds.remove(tid) } }
                await fetchFriends()
            case "already_requested", "sent":
                if let tid = targetUserId { await MainActor.run { sentFriendRequestTargetIds.insert(tid) } }
            default:
                break
            }
            return (true, status)
        } catch {
            return (false, error.localizedDescription)
        }
    }
    
    // MARK: - Update Live Status / ETA in Database
    func updateFriendStatus(name: String, statusText: String = "Active", etaMinutes: Int = 0, isAtVenue: Bool = false, latitude: Double? = nil, longitude: Double? = nil, distanceKm: Double? = nil) async {
        let userId = AuthManager.shared.currentUser?.id ?? "local-user"
        let isGhost = UserDefaults.standard.bool(forKey: "isGhostModeEnabled")
        let nowISO = ISO8601DateFormatter().string(from: Date())
        
        // Optimistic local update uses only REAL coordinates: the ones just measured, or the last known ones.
        // Without either, nothing is invented (the server also stores nothing until a real GPS fix arrives).
        await MainActor.run {
            let existingIdx = self.friendLocations.firstIndex(where: { $0.user_id == userId })
            let lat = latitude ?? existingIdx.map { self.friendLocations[$0].latitude }
            let lon = longitude ?? existingIdx.map { self.friendLocations[$0].longitude }
            guard let lat = lat, let lon = lon else { return }
            // A status-only change keeps the old timestamp; only a real GPS fix refreshes it.
            let stamp = (latitude != nil && longitude != nil) ? nowISO : existingIdx.flatMap { self.friendLocations[$0].updated_at }
            let optimisticLoc = FriendLocationDTO(
                user_id: userId,
                name: name,
                latitude: lat,
                longitude: lon,
                status_text: statusText,
                eta_minutes: etaMinutes,
                distance_km: distanceKm ?? 0.0,
                is_at_venue: isAtVenue ? 1 : 0,
                updated_at: stamp,
                avatar_color: AuthManager.shared.currentUser?.avatarColor,
                profile_image_base64: AuthManager.shared.currentUser?.profileImageBase64
            )
            if let idx = existingIdx {
                self.friendLocations[idx] = optimisticLoc
            } else {
                self.friendLocations.append(optimisticLoc)
            }
            OutingDiskCache.shared.save(self.friendLocations, forKey: "friends")
        }
        
        guard let url = URL(string: "\(baseURLString)/api/friends/status") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "user_id": userId,
            "name": name,
            "status_text": statusText,
            "eta_minutes": etaMinutes,
            "is_at_venue": isAtVenue,
            "is_ghost_mode": isGhost
        ]
        if let lat = latitude { body["latitude"] = lat }
        if let lon = longitude { body["longitude"] = lon }
        if let dist = distanceKm { body["distance_km"] = dist }
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            _ = try await urlSession.data(for: request)
            await fetchFriendLocations()
        } catch {
            print("Update friend status error: \(error)")
        }
    }
    
    // MARK: - Send Real-Time Live Hangout ETA Notification
    func sendOnMyWay(outingId: String, etaMinutes: Int = 20) async {
        guard let currentUserId = AuthManager.shared.currentUser?.id,
              let currentUserName = AuthManager.shared.currentUser?.fullName else { return }
        
        let alert = LiveHangoutAlertDTO(
            outing_id: outingId,
            outing_title: outings.first(where: { $0.id == outingId })?.title ?? "Outing",
            user_id: currentUserId,
            user_name: currentUserName,
            eta_minutes: etaMinutes,
            message: "\(currentUserName) is on their way! Arriving in ~\(etaMinutes) minutes 🚀",
            timestamp: ISO8601DateFormatter().string(from: Date())
        )
        
        await MainActor.run {
            var map = self.activeOutingETAs[outingId] ?? [:]
            map[currentUserId] = alert
            self.activeOutingETAs[outingId] = map
        }
        
        guard let url = URL(string: "\(baseURLString)/api/outings/\(outingId)/on-my-way") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "user_id": currentUserId,
            "user_name": currentUserName,
            "eta_minutes": etaMinutes
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        _ = try? await urlSession.data(for: request)
    }
    
    private var isConnectingWebSocket = false
    private var lastKnownSyncVersion: Int? = nil
    
    // MARK: - Real-Time WebSocket Connection (with Delta Sync Version Polling)
    private var isServerlessHost: Bool {
        baseURLString.lowercased().contains("vercel.app")
    }
    
    /// Checks `/api/sync/version` (~50 bytes) first; skips heavy downloads if `localVersion == serverVersion`.
    func syncIfNeeded(includeFullSync: Bool = false) async {
        guard let url = URL(string: "\(baseURLString)/api/sync/version") else { return }
        do {
            let (data, response) = try await urlSession.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let serverVersion = json["version"] as? Int else {
                return
            }
            
            // Same version on phone & server (e.g. 0 == 0) -> skip downloading!
            if let localVersion = lastKnownSyncVersion, localVersion == serverVersion {
                return
            }
            
            let outingsOK = await fetchOutings(minVersion: serverVersion)
            await fetchCrews()
            await fetchPendingFriendRequests()
            if includeFullSync {
                await fetchMemories()
                await fetchStories()
                await fetchFriends()
                await fetchExploreSpots()
            }
            // Remember the version only after the data really arrived, so a failed or stale fetch is retried.
            if outingsOK {
                lastKnownSyncVersion = serverVersion
            }
        } catch {
            // Silently ignore transient network hiccups during background check
        }
    }
    
    private func startFallbackPolling() {
        stopFallbackPolling()
        DispatchQueue.main.async { [weak self] in
            self?.fallbackPollTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
                guard let self = self, AuthManager.shared.isAuthenticated else { return }
                Task.detached(priority: .utility) { [weak self] in
                    await self?.syncIfNeeded()
                }
            }
        }
    }
    
    private func stopFallbackPolling() {
        DispatchQueue.main.async { [weak self] in
            self?.fallbackPollTimer?.invalidate()
            self?.fallbackPollTimer = nil
        }
    }
    
    func connectWebSocket() {
        // Serverless hosts (e.g. Vercel) do not keep persistent WebSockets open; use 10s HTTP sync instead
        if isServerlessHost {
            stopPingTimer()
            webSocketTask?.cancel(with: .goingAway, reason: nil)
            webSocketTask = nil
            isConnectedToServer = true
            startFallbackPolling()
            return
        }
        
        stopFallbackPolling()
        guard let url = URL(string: baseURLString) else { return }
        
        // Prevent concurrent connection attempts or redundant reconnects
        if isConnectingWebSocket { return }
        if let current = webSocketTask, current.state == .running {
            return
        }
        
        isConnectingWebSocket = true
        
        let wsScheme = url.scheme == "https" ? "wss" : "ws"
        let host = url.host ?? "172.20.10.5"
        let portString = url.port != nil ? ":\(url.port!)" : (url.scheme == "https" ? "" : ":8000")
        let wsURLString = "\(wsScheme)://\(host)\(portString)/ws"
        
        guard let wsURL = URL(string: wsURLString) else {
            isConnectingWebSocket = false
            return
        }
        
        stopPingTimer()
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = urlSession.webSocketTask(with: wsURL)
        webSocketTask?.resume()
        
        isConnectingWebSocket = false
        isConnectedToServer = true
        startPingTimer()
        listenForWebSocketMessages()
    }
    
    func reconnectWebSocket() {
        stopPingTimer()
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        isConnectingWebSocket = false
        connectWebSocket()
    }
    
    private func startPingTimer() {
        stopPingTimer()
        DispatchQueue.main.async { [weak self] in
            // Heartbeat every 15s to keep connections alive across tunnels & cellular
            self?.pingTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
                guard let self = self, let task = self.webSocketTask, task.state == .running else { return }
                task.send(.string("ping")) { error in
                    if let error = error {
                        print("ℹ️ WebSocket text ping: \(error.localizedDescription)")
                    }
                }
            }
        }
    }
    
    private func stopPingTimer() {
        DispatchQueue.main.async { [weak self] in
            self?.pingTimer?.invalidate()
            self?.pingTimer = nil
        }
    }
    
    /// Tells the server "I'm looking at (or just left) this outing's chat right now" so other
    /// members currently in the same chat get a live presence cue. Fire-and-forget, best-effort —
    /// if the socket isn't up there's simply no presence cue this session, which is fine.
    func sendChatPresence(outingId: String, active: Bool) {
        guard let task = webSocketTask, task.state == .running else { return }
        let payload: [String: Any] = [
            "type": "chat_presence",
            "outing_id": outingId,
            "user_name": AuthManager.shared.currentUser?.fullName ?? "",
            "active": active
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else { return }
        task.send(.string(text)) { error in
            if let error = error {
                print("ℹ️ chat_presence send error: \(error.localizedDescription)")
            }
        }
    }

    private func listenForWebSocketMessages() {
        guard let task = webSocketTask, task.state == .running else { return }
        
        task.receive { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    if text == "pong" {
                        // Heartbeat reply received, connection healthy
                        Task { @MainActor in self.isConnectedToServer = true }
                    } else {
                        self.handleIncomingWebSocketMessage(text)
                    }
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        self.handleIncomingWebSocketMessage(text)
                    }
                @unknown default:
                    break
                }
                // Continue listening
                self.listenForWebSocketMessages()
                
            case .failure(let error):
                self.stopPingTimer()
                Task { @MainActor in
                    self.isConnectedToServer = false
                    // The socket is gone, so any "someone's in this chat" cues we were holding
                    // are stale — clear them rather than risk a heartbeat haptic for someone
                    // who's no longer actually there.
                    self.activeChatUsers.removeAll()
                }
                self.startFallbackPolling()
                print("ℹ️ WebSocket paused: \(error.localizedDescription). Using polling fallback & reconnecting in 15s...")
                DispatchQueue.main.asyncAfter(deadline: .now() + 15.0) { [weak self] in
                    self?.connectWebSocket()
                }
            }
        }
    }
    
    private func handleIncomingWebSocketMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else {
            return
        }
        
        Task { @MainActor in
            switch type {
            case "new_message":
                if let msgData = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: msgData),
                   let msg = try? JSONDecoder().decode(MessageDTO.self, from: rawData) {
                    if let index = self.outings.firstIndex(where: { $0.id == msg.outing_id }) {
                        if !self.outings[index].messages.contains(where: { $0.id == msg.id }) {
                            self.outings[index].messages.append(msg)
                            OutingDiskCache.shared.save(self.outings, forKey: "outings")
                            let generator = UINotificationFeedbackGenerator()
                            generator.notificationOccurred(.success)
                        }
                    }
                }
                
            case "card_voted":
                if let cardData = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: cardData),
                   let card = try? JSONDecoder().decode(CardDTO.self, from: rawData) {
                    if let outingIndex = self.outings.firstIndex(where: { $0.id == card.outing_id }),
                       let cardIndex = self.outings[outingIndex].cards.firstIndex(where: { $0.id == card.id }) {
                        self.outings[outingIndex].cards[cardIndex].votes = card.votes
                        if let votedBy = card.voted_by {
                            self.outings[outingIndex].cards[cardIndex].voted_by = votedBy
                        }
                        if let lockedBy = card.locked_by {
                            self.outings[outingIndex].cards[cardIndex].locked_by = lockedBy
                        }
                        OutingDiskCache.shared.save(self.outings, forKey: "outings")
                    }
                }
                
            case "card_added":
                if let cardData = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: cardData),
                   let card = try? JSONDecoder().decode(CardDTO.self, from: rawData) {
                    if let outingIndex = self.outings.firstIndex(where: { $0.id == card.outing_id }) {
                        if !self.outings[outingIndex].cards.contains(where: { $0.id == card.id }) {
                            self.outings[outingIndex].cards.append(card)
                            OutingDiskCache.shared.save(self.outings, forKey: "outings")
                        }
                    }
                }
                
            case "card_deleted":
                if let delData = json["data"] as? [String: Any],
                   let outingId = delData["outing_id"] as? String,
                   let cardId = delData["card_id"] as? String {
                    if let outingIndex = self.outings.firstIndex(where: { $0.id == outingId }) {
                        self.outings[outingIndex].cards.removeAll(where: { $0.id == cardId })
                        if self.outings[outingIndex].locked_card_id == cardId {
                            self.outings[outingIndex].is_locked = 0
                            self.outings[outingIndex].locked_card_id = nil
                            self.outings[outingIndex].venue_name = "Deciding Together"
                            self.outings[outingIndex].venue_address = "Vote on cards below"
                        }
                        OutingDiskCache.shared.save(self.outings, forKey: "outings")
                    }
                }
                
            case "card_updated":
                if let cardData = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: cardData),
                   let updatedCard = try? JSONDecoder().decode(CardDTO.self, from: rawData) {
                    if let outingIndex = self.outings.firstIndex(where: { $0.id == updatedCard.outing_id }),
                       let cardIndex = self.outings[outingIndex].cards.firstIndex(where: { $0.id == updatedCard.id }) {
                        self.outings[outingIndex].cards[cardIndex] = updatedCard
                        if updatedCard.isLockedBool {
                            self.outings[outingIndex].venue_name = updatedCard.name
                            self.outings[outingIndex].venue_category = updatedCard.category
                            self.outings[outingIndex].venue_address = updatedCard.location_description
                        }
                        OutingDiskCache.shared.save(self.outings, forKey: "outings")
                    }
                }
                
            case "card_locked":
                if let lockData = json["data"] as? [String: Any],
                   let outingId = lockData["outing_id"] as? String,
                   let cardId = lockData["card_id"] as? String,
                   let lockedBy = lockData["locked_by"] as? [String],
                   let isFullyLocked = lockData["is_fully_locked"] as? Bool {
                    if let outingIndex = self.outings.firstIndex(where: { $0.id == outingId }),
                       let cardIndex = self.outings[outingIndex].cards.firstIndex(where: { $0.id == cardId }) {
                        self.outings[outingIndex].cards[cardIndex].locked_by = lockedBy
                        if isFullyLocked {
                            self.outings[outingIndex].cards[cardIndex].is_locked = 1
                            self.outings[outingIndex].is_locked = 1
                            self.outings[outingIndex].locked_card_id = cardId
                            self.outings[outingIndex].venue_name = lockData["venue_name"] as? String ?? self.outings[outingIndex].cards[cardIndex].name
                            self.outings[outingIndex].venue_category = lockData["venue_category"] as? String ?? self.outings[outingIndex].cards[cardIndex].category
                            self.outings[outingIndex].venue_address = lockData["venue_address"] as? String ?? self.outings[outingIndex].cards[cardIndex].location_description
                        }
                        OutingDiskCache.shared.save(self.outings, forKey: "outings")
                    }
                }
                
            case "outing_created", "rsvp_updated":
                await self.fetchOutings()

            case "chat_presence":
                if let d = json["data"] as? [String: Any],
                   let outingId = d["outing_id"] as? String,
                   let userId = d["user_id"] as? String {
                    let active = d["active"] as? Bool ?? false
                    var set = self.activeChatUsers[outingId] ?? []
                    if active {
                        set.insert(userId)
                    } else {
                        set.remove(userId)
                    }
                    self.activeChatUsers[outingId] = set
                }
                
            case "friend_status_updated":
                if let dataDict = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: dataDict),
                   let updatedLoc = try? JSONDecoder().decode(FriendLocationDTO.self, from: rawData) {
                    if let idx = self.friendLocations.firstIndex(where: { $0.id == updatedLoc.id }) {
                        self.friendLocations[idx] = updatedLoc
                    } else {
                        self.friendLocations.append(updatedLoc)
                    }
                    OutingDiskCache.shared.save(self.friendLocations, forKey: "friends")
                } else {
                    await self.fetchFriendLocations()
                }
                
            case "new_memory":
                if let memData = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: memData),
                   let memory = try? JSONDecoder().decode(MemoryDTO.self, from: rawData) {
                    if !self.memories.contains(where: { $0.id == memory.id }) {
                        self.memories.insert(memory, at: 0)
                        OutingDiskCache.shared.save(self.memories, forKey: "memories")
                        let generator = UINotificationFeedbackGenerator()
                        generator.notificationOccurred(.success)
                    }
                }

            case "story_created":
                if let storyData = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: storyData),
                   let story = try? JSONDecoder().decode(StoryDTO.self, from: rawData) {
                    if !self.stories.contains(where: { $0.id == story.id }) {
                        self.stories.insert(story, at: 0)
                        OutingDiskCache.shared.save(self.stories, forKey: "stories")
                    }
                }

            case "story_deleted":
                if let delData = json["data"] as? [String: Any],
                   let storyId = delData["id"] as? String {
                    self.stories.removeAll(where: { $0.id == storyId })
                    OutingDiskCache.shared.save(self.stories, forKey: "stories")
                }

            case "story_reaction":
                if let reactData = json["data"] as? [String: Any],
                   let storyId = reactData["story_id"] as? String,
                   let userId = reactData["user_id"] as? String,
                   let action = reactData["action"] as? String,
                   let idx = self.stories.firstIndex(where: { $0.id == storyId }) {
                    self.stories[idx].reactions.removeAll(where: { $0.user_id == userId })
                    if action == "added",
                       let userName = reactData["user_name"] as? String,
                       let emoji = reactData["emoji"] as? String {
                        self.stories[idx].reactions.append(StoryReactionDTO(user_id: userId, user_name: userName, emoji: emoji))
                    }
                    OutingDiskCache.shared.save(self.stories, forKey: "stories")
                }

            case "device_proximity":
                if let proximityData = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: proximityData),
                   let proximity = try? JSONDecoder().decode(ProximityEventDTO.self, from: rawData) {
                    let currentUserId = AuthManager.shared.currentUser?.id
                    if proximity.target_user_id == currentUserId {
                        self.incomingProximity = proximity
                        HapticFeedbackEngine.incomingWavePattern()
                        await self.fetchPendingFriendRequests()
                    }
                }
                
            case "proximity_responded":
                if let respData = json["data"] as? [String: Any],
                   let senderId = respData["sender_id"] as? String,
                   let action = respData["action"] as? String {
                    let currentUserId = AuthManager.shared.currentUser?.id
                    if senderId == currentUserId {
                        if action == "accept" {
                            HapticFeedbackEngine.success()
                        }
                        // All independent reads -- run them together instead of one after
                        // another so this doesn't feel like it's lagging behind the accept.
                        async let registeredUsers: () = self.fetchRegisteredUsers()
                        async let outingsFetch: () = self.fetchOutings()
                        async let pendingFetch: () = self.fetchPendingFriendRequests()
                        if action == "accept" {
                            // This fires on the ORIGINAL SENDER's device when the other person
                            // accepts -- their Friends list needs the new friend too, not just
                            // the responder's.
                            async let friendsFetch: () = self.fetchFriends()
                            _ = await (registeredUsers, outingsFetch, pendingFetch, friendsFetch)
                        } else {
                            _ = await (registeredUsers, outingsFetch, pendingFetch)
                        }
                    }
                }

            case "friend_request_updated", "friend_removed":
                // Covers both directions of a direct (non-proximity) friend-request accept/decline,
                // plus an unfriend -- refresh the actual friends list too, not just pending requests,
                // or an accept silently never shows up for whichever device didn't trigger it.
                // Run all three together: they're independent reads.
                async let friendsFetch2: () = self.fetchFriends()
                async let pendingFetch2: () = self.fetchPendingFriendRequests()
                async let registeredUsers2: () = self.fetchRegisteredUsers()
                async let friendLocations: () = self.fetchFriendLocations()
                _ = await (friendsFetch2, pendingFetch2, registeredUsers2, friendLocations)
                
            case "crew_created", "crew_updated", "crew_deleted":
                await self.fetchCrews()
                
            case "user_profile_updated":
                await self.fetchRegisteredUsers()
                await self.fetchFriendLocations()
                
            case "outing_eta_update":
                if let alertData = json["data"] as? [String: Any],
                   let rawData = try? JSONSerialization.data(withJSONObject: alertData),
                   let alert = try? JSONDecoder().decode(LiveHangoutAlertDTO.self, from: rawData) {
                    
                    var map = self.activeOutingETAs[alert.outing_id] ?? [:]
                    map[alert.user_id] = alert
                    self.activeOutingETAs[alert.outing_id] = map
                    
                    let currentUserId = AuthManager.shared.currentUser?.id
                    if alert.user_id != currentUserId {
                        self.incomingLiveAlert = alert
                        
                        let generator = UINotificationFeedbackGenerator()
                        generator.notificationOccurred(.success)
                        
                        let content = UNMutableNotificationContent()
                        content.title = "\(alert.user_name) is on the way!"
                        content.subtitle = alert.outing_title
                        content.body = alert.message
                        content.sound = .default
                        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
                        let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
                        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
                    }
                }
                
            case "outing_updated", "outing_deleted":
                await self.fetchOutings()
                
            default:
                break
            }
        }
    }
}
