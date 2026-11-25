import SwiftUI
import SwiftData
import UserNotifications

class OutingAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        return true
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
}

@main
struct OutingApp: App {
    @UIApplicationDelegateAdaptor(OutingAppDelegate.self) var appDelegate
    let container: ModelContainer
    @AppStorage("appearanceMode") private var appearanceMode = "System"
    
    private var resolvedColorScheme: ColorScheme? {
        switch appearanceMode {
        case "Dark": return .dark
        case "Light": return .light
        default: return nil  // System default
        }
    }
    
    init() {
        do {
            let schema = Schema([
                Outing.self,
                RSVP.self,
                VenueCandidate.self,
                ChatMessage.self,
                OutingMemory.self,
                Crew.self
            ])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(resolvedColorScheme)
        }
        .modelContainer(container)
    }
}
