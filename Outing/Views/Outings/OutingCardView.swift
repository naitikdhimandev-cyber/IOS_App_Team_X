import SwiftUI

struct OutingCardView: View {
    let outing: OutingDTO

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Cover photo strip — shows the outing's real theme/photo (the same image the hero
            // card uses) instead of this card previously having no photo at all, just a plain
            // orange category pill. Falls back to nothing (no strip) when there's no photo yet.
            if let imgUrl = outing.image_url, !imgUrl.isEmpty {
                CachedRemoteImage(urlString: imgUrl) {
                    Color.gray.opacity(0.2)
                }
                .frame(height: 110)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(
                    .rect(topLeadingRadius: 20, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 20)
                )
            }

            outingDetails
                .padding(18)
        }
        .background(OutingTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.06), radius: 10, y: 4)
        .overlay(alignment: .topTrailing) {
            // Same red "what's new" badge used on every other outing card, so this list is
            // consistent with the home screen instead of showing no notification at all.
            if outing.updateBadgeCount > 0 {
                Text("\(outing.updateBadgeCount)")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, outing.updateBadgeCount > 9 ? 6 : 0)
                    .frame(minWidth: 20)
                    .frame(height: 20)
                    .background(OutingsHomeConfig.notificationRed)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white, lineWidth: 1.5))
                    .shadow(color: Color.black.opacity(0.3), radius: 3, y: 1)
                    .padding(8)
            }
        }
    }

    private var outingDetails: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header Row: Category Badge & Status / Date
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: categoryIcon(for: outing.venue_category))
                        .font(.caption.bold())
                    Text(outing.venue_category.uppercased())
                        .font(.caption2.bold())
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(OutingTheme.brandOrange.opacity(0.12))
                .foregroundColor(OutingTheme.brandOrange)
                .clipShape(Capsule())
                
                Spacer()
                
                if outing.isToday {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                        Text("TODAY")
                            .font(.caption2.bold())
                            .foregroundColor(.green)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.12))
                    .clipShape(Capsule())
                } else {
                    Text(outing.parsedDate.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.caption.weight(.medium))
                        .foregroundColor(OutingTheme.secondaryText)
                }
            }
            
            // Outing Title
            Text(outing.title)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundColor(OutingTheme.primaryText)
                .lineLimit(2)
            
            // Venue Row
            HStack(spacing: 8) {
                Image(systemName: "mappin.circle.fill")
                    .foregroundColor(OutingTheme.brandOrange)
                    .font(.subheadline)
                Text(outing.venue_name)
                    .font(.subheadline)
                    .foregroundColor(OutingTheme.secondaryText)
                    .lineLimit(1)
            }
            
            Divider()
                .padding(.vertical, 2)
            
            // Footer: Attendee Avatars & Time
            HStack {
                // Stack of Attendee Bubbles
                HStack(spacing: -8) {
                    ForEach(outing.rsvps.prefix(4)) { rsvp in
                        ZStack {
                            Circle()
                                .fill(colorForUser(rsvp.user_name))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle()
                                        .stroke(OutingTheme.cardBackground, lineWidth: 2)
                                )
                            Text(String(rsvp.user_name.prefix(1)).uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    
                    if outing.rsvps.count > 4 {
                        ZStack {
                            Circle()
                                .fill(OutingTheme.charcoal)
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle()
                                        .stroke(OutingTheme.cardBackground, lineWidth: 2)
                                )
                            Text("+\(outing.rsvps.count - 4)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                
                Text("\(outing.goingCount) going")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(OutingTheme.secondaryText)
                    .padding(.leading, 6)
                
                Spacer()
                
                // Event Time
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption)
                    Text(outing.parsedDate.formatted(date: .omitted, time: .shortened))
                        .font(.caption.weight(.semibold))
                }
                .foregroundColor(OutingTheme.secondaryText)
            }
        }
    }

    private func categoryIcon(for category: String) -> String {
        switch category.lowercased() {
        case "cinema", "movie": return "film"
        case "cafe", "coffee": return "cup.and.saucer.fill"
        case "food", "dinner", "restaurant": return "fork.knife"
        case "trip", "trek": return "mountain.2.fill"
        default: return "sparkles"
        }
    }
    
    private func colorForUser(_ name: String) -> Color {
        let colors: [Color] = [
            OutingTheme.brandOrange,
            Color.blue,
            Color.purple,
            Color.teal,
            Color.indigo,
            Color.pink
        ]
        let hash = abs(name.hashValue)
        return colors[hash % colors.count]
    }
}
