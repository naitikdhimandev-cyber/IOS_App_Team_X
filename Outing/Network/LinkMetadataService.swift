import Foundation
import LinkPresentation
import UIKit

// MARK: - Link Metadata & Smart Place Engine Service
struct ParsedLinkMetadata: Codable, Identifiable {
    var id: String { originalUrl }
    let originalUrl: String
    let title: String
    let domain: String
    let imageBase64: String?
    var imageUrl: String?
    var smartPlace: SmartPlaceDetailDTO?
}

/// Utility to check if an extracted link title is gibberish/URL slug
public func isGibberishTitle(_ text: String) -> Bool {
    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if clean.isEmpty { return true }
    let alpha = clean.filter { $0.isLetter }
    if alpha.count < 3 { return true }
    let vowels = Set("aeiouAEIOU")
    let vowelCount = alpha.filter { vowels.contains($0) }.count
    let ratio = Double(vowelCount) / Double(alpha.count)
    if alpha.count >= 6 && ratio < 0.22 { return true }
    if clean.count >= 8 && !clean.contains(" ") {
        let upperCount = clean.filter { $0.isUppercase }.count
        if Double(upperCount) / Double(clean.count) > 0.3 {
            return true
        }
    }
    return false
}

/// Utility to extract a clean URL even if the user pasted text containing an embedded link
public func extractCleanUrl(from text: String) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue),
       let match = detector.firstMatch(in: trimmed, options: [], range: NSRange(location: 0, length: trimmed.utf16.count)),
       let range = Range(match.range, in: trimmed) {
        return String(trimmed[range])
    }
    if !trimmed.hasPrefix("http://") && !trimmed.hasPrefix("https://") && trimmed.contains(".") {
        return "https://" + trimmed
    }
    return trimmed
}

@MainActor
final class LinkMetadataService {
    static let shared = LinkMetadataService()
    
    // In-memory cache for 0ms lookup
    private var memoryCache: [String: ParsedLinkMetadata] = [:]
    
    private init() {}
    
    /// Extract rich metadata using Server Smart Engine with on-device LinkPresentation fallback
    func fetchMetadata(for urlString: String) async -> ParsedLinkMetadata? {
        let cleaned = extractCleanUrl(from: urlString)
        guard let url = URL(string: cleaned), url.scheme != nil else { return nil }
        
        let key = "link_\(cleaned.hashValue)"
        
        // 1. Check in-memory cache
        if let cached = memoryCache[cleaned] {
            return cached
        }
        
        // 2. Check offline disk cache
        if let diskCached = OutingDiskCache.shared.load(forKey: key, as: ParsedLinkMetadata.self) {
            memoryCache[cleaned] = diskCached
            return diskCached
        }
        
        // 3. Try Server Smart Place Engine (Velona AI + Canonical Scraping)
        if let smart = await NetworkManager.shared.extractSmartPlace(url: cleaned) {
            let host = smart.domain ?? url.host?.replacingOccurrences(of: "www.", with: "") ?? "Place"
            let parsed = ParsedLinkMetadata(
                originalUrl: cleaned,
                title: smart.name,
                domain: host,
                imageBase64: nil,
                imageUrl: smart.link_image_url,
                smartPlace: smart
            )
            memoryCache[cleaned] = parsed
            OutingDiskCache.shared.save(parsed, forKey: key)
            return parsed
        }
        
        // 4. Fallback to on-device LPMetadataProvider
        let provider = LPMetadataProvider()
        provider.timeout = 6.0
        
        do {
            let metadata = try await provider.startFetchingMetadata(for: url)
            let host = url.host?.replacingOccurrences(of: "www.", with: "") ?? "Web Link"
            let rawTitle = metadata.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let resolvedTitle = (rawTitle.isEmpty || isGibberishTitle(rawTitle)) ? "Shared Place via \(host)" : rawTitle
            
            var base64Image: String? = nil
            if let imageProvider = metadata.imageProvider {
                base64Image = await withCheckedContinuation { continuation in
                    imageProvider.loadObject(ofClass: UIImage.self) { object, _ in
                        if let uiImage = object as? UIImage,
                           let jpeg = uiImage.jpegData(compressionQuality: 0.6) {
                            continuation.resume(returning: jpeg.base64EncodedString())
                        } else {
                            continuation.resume(returning: nil)
                        }
                    }
                }
            }
            
            let parsed = ParsedLinkMetadata(
                originalUrl: cleaned,
                title: resolvedTitle.isEmpty ? host : resolvedTitle,
                domain: host,
                imageBase64: base64Image,
                imageUrl: nil,
                smartPlace: nil
            )
            
            memoryCache[cleaned] = parsed
            OutingDiskCache.shared.save(parsed, forKey: key)
            return parsed
        } catch {
            let host = url.host?.replacingOccurrences(of: "www.", with: "") ?? "Web Link"
            let fallback = ParsedLinkMetadata(
                originalUrl: cleaned,
                title: host.capitalized,
                domain: host,
                imageBase64: nil,
                imageUrl: nil,
                smartPlace: nil
            )
            memoryCache[cleaned] = fallback
            return fallback
        }
    }
}
