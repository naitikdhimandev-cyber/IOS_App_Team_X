import Foundation
import SwiftData

// MARK: - SwiftData Outing Model
@Model
final class Outing {
    var id: UUID = UUID()
    var title: String = ""
    var eventDate: Date = Date()
    var venueName: String = ""
    var venueCategory: String = "Hangout" // Cafe, Cinema, Nightout, Trip, Food
    var venueAddress: String = ""
    var notes: String = ""
    var isArchived: Bool = false
    
    // Relationships
    @Relationship(deleteRule: .cascade, inverse: \RSVP.outing)
    var rsvps: [RSVP] = []
    
    @Relationship(deleteRule: .cascade, inverse: \VenueCandidate.outing)
    var candidateVenues: [VenueCandidate] = []
    
    @Relationship(deleteRule: .cascade, inverse: \OutingMemory.outing)
    var memories: [OutingMemory] = []
    
    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.outing)
    var messages: [ChatMessage] = []
    
    init(title: String, eventDate: Date, venueName: String, venueCategory: String = "Hangout", venueAddress: String = "", notes: String = "") {
        self.id = UUID()
        self.title = title
        self.eventDate = eventDate
        self.venueName = venueName
        self.venueCategory = venueCategory
        self.venueAddress = venueAddress
        self.notes = notes
        self.isArchived = false
    }
    
    var isToday: Bool {
        Calendar.current.isDateInToday(eventDate)
    }
    
    var isUpcoming: Bool {
        eventDate >= Calendar.current.startOfDay(for: Date())
    }
    
    var goingCount: Int {
        rsvps.filter { $0.status == .going }.count
    }
    
    var maybeCount: Int {
        rsvps.filter { $0.status == .maybe }.count
    }
}

// MARK: - RSVP Model
enum RSVPStatus: String, Codable, CaseIterable {
    case going = "Going"
    case maybe = "Maybe"
    case notGoing = "Can't Go"
    
    var icon: String {
        switch self {
        case .going: return "checkmark.circle.fill"
        case .maybe: return "questionmark.circle.fill"
        case .notGoing: return "xmark.circle.fill"
        }
    }
}

@Model
final class RSVP {
    var id: UUID = UUID()
    var userName: String = ""
    var statusRaw: String = RSVPStatus.going.rawValue
    var avatarColorHex: String = "FA724C"
    var isCurrentUser: Bool = false
    var outing: Outing?
    
    var status: RSVPStatus {
        get { RSVPStatus(rawValue: statusRaw) ?? .going }
        set { statusRaw = newValue.rawValue }
    }
    
    init(userName: String, status: RSVPStatus, avatarColorHex: String = "FA724C", isCurrentUser: Bool = false) {
        self.id = UUID()
        self.userName = userName
        self.statusRaw = status.rawValue
        self.avatarColorHex = avatarColorHex
        self.isCurrentUser = isCurrentUser
    }
}

// MARK: - Dynamic Cards Model (Figma Page 22)
@Model
final class VenueCandidate {
    var id: UUID = UUID()
    var name: String = ""
    var category: String = "Cafe"
    var locationDescription: String = "Uttarakhand"
    var timing: String = "10:00 AM – 11:00 PM"
    var rating: Double = 4.5
    var votes: Int = 0
    var isVotedByMe: Bool = false
    var iconName: String = "mappin.circle.fill"
    var outing: Outing?
    
    init(name: String, category: String, locationDescription: String = "Uttarakhand", timing: String = "10:00 AM – 11:00 PM", rating: Double = 4.5, votes: Int = 0, isVotedByMe: Bool = false, iconName: String = "mappin.circle.fill") {
        self.id = UUID()
        self.name = name
        self.category = category
        self.locationDescription = locationDescription
        self.timing = timing
        self.rating = rating
        self.votes = votes
        self.isVotedByMe = isVotedByMe
        self.iconName = iconName
    }
}

// MARK: - In-Outing Chat Message Model (Figma Page 21)
@Model
final class ChatMessage {
    var id: UUID = UUID()
    var senderName: String = ""
    var text: String = ""
    var timestamp: Date = Date()
    var isFromCurrentUser: Bool = false
    var outing: Outing?
    
    init(senderName: String, text: String, timestamp: Date = Date(), isFromCurrentUser: Bool = false) {
        self.id = UUID()
        self.senderName = senderName
        self.text = text
        self.timestamp = timestamp
        self.isFromCurrentUser = isFromCurrentUser
    }
}

// MARK: - Memory / Photo Model
@Model
final class OutingMemory {
    var id: UUID = UUID()
    var photoSystemName: String = "photo.fill"
    var caption: String = ""
    var uploadedBy: String = ""
    var dateAdded: Date = Date()
    var outing: Outing?
    
    init(photoSystemName: String, caption: String, uploadedBy: String) {
        self.id = UUID()
        self.photoSystemName = photoSystemName
        self.caption = caption
        self.uploadedBy = uploadedBy
        self.dateAdded = Date()
    }
}

// MARK: - Crew Model (Saved Friend Circles)
@Model
final class Crew {
    var id: UUID = UUID()
    var name: String = ""
    var membersCount: Int = 4
    var motto: String = ""
    var accentEmoji: String = "⚡️"
    
    init(name: String, membersCount: Int, motto: String, accentEmoji: String = "⚡️") {
        self.id = UUID()
        self.name = name
        self.membersCount = membersCount
        self.motto = motto
        self.accentEmoji = accentEmoji
    }
}
