import SwiftUI

struct RootView: View {
    @State private var auth = AuthManager.shared
    @AppStorage("hasSeenInviteFriendsScreen") private var hasSeenInviteFriendsScreen = true
    @AppStorage("hasPassedServerGateway") private var hasPassedServerGateway = false
    
    // Shared Place handling (from Share Sheet, Shortcuts, or Deep Links)
    @State private var incomingSharedUrl: String? = nil
    @State private var showingShareModal = false
    @State private var detectedClipboardUrl: String? = nil
    @State private var lastProcessedClipboard: String = ""
    
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        Group {
            if !hasPassedServerGateway {
                ServerGatewayView {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        hasPassedServerGateway = true
                    }
                }
                .transition(.opacity)
            } else if auth.isAuthenticated {
                if !hasSeenInviteFriendsScreen {
                    InviteFriendsWelcomeView(
                        onAddFriends: {
                            hasSeenInviteFriendsScreen = true
                        },
                        onSkip: {
                            hasSeenInviteFriendsScreen = true
                        }
                    )
                    .transition(.opacity)
                } else {
                    ZStack(alignment: .top) {
                        MainTabView()
                            .transition(.opacity)
                        
                        // Subtle Clipboard Place Detection Banner
                        if let clipUrl = detectedClipboardUrl {
                            VStack {
                                HStack(spacing: 12) {
                                    Image(systemName: "link.badge.plus")
                                        .font(.title3.bold())
                                        .foregroundColor(OutingTheme.brandOrange)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Place Link Copied")
                                            .font(.caption.bold())
                                            .foregroundColor(OutingTheme.primaryText)
                                        Text("Add to an Outing?")
                                            .font(.caption2)
                                            .foregroundColor(OutingTheme.secondaryText)
                                    }
                                    
                                    Spacer()
                                    
                                    Button {
                                        incomingSharedUrl = clipUrl
                                        detectedClipboardUrl = nil
                                        showingShareModal = true
                                    } label: {
                                        Text("Add")
                                            .font(.caption.bold())
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 6)
                                            .background(OutingTheme.brandOrange)
                                            .clipShape(Capsule())
                                    }
                                    
                                    Button {
                                        withAnimation { detectedClipboardUrl = nil }
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.caption2.bold())
                                            .foregroundColor(OutingTheme.secondaryText)
                                            .padding(6)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(OutingTheme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .shadow(color: Color.black.opacity(0.15), radius: 12, y: 6)
                                .padding(.horizontal, 16)
                                .padding(.top, 50)
                                .transition(.move(edge: .top).combined(with: .opacity))
                                
                                Spacer()
                            }
                        }
                    }
                }
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: hasPassedServerGateway)
        .animation(.easeInOut(duration: 0.3), value: auth.isAuthenticated)
        .animation(.easeInOut(duration: 0.3), value: hasSeenInviteFriendsScreen)
        .onOpenURL { url in
            handleIncomingURL(url)
        }
        .sheet(isPresented: $showingShareModal) {
            if let target = incomingSharedUrl {
                SharePlaceModalView(sharedUrl: target) {
                    incomingSharedUrl = nil
                    showingShareModal = false
                }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active && auth.isAuthenticated {
                checkClipboardForPlaceLink()
            }
        }
        .task {
            await auth.verifySession()
        }
    }
    
    private func handleIncomingURL(_ url: URL) {
        // e.g. outing://share?url=https://zomato.com/...
        if url.scheme == "outing" {
            if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let queryItem = components.queryItems?.first(where: { $0.name == "url" }),
               let targetUrl = queryItem.value, !targetUrl.isEmpty {
                incomingSharedUrl = targetUrl
                showingShareModal = true
                return
            }
        }
        
        // Direct http/https share
        if url.scheme == "http" || url.scheme == "https" {
            incomingSharedUrl = url.absoluteString
            showingShareModal = true
        }
    }
    
    private func checkClipboardForPlaceLink() {
        if let string = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           string != lastProcessedClipboard,
           (string.hasPrefix("http://") || string.hasPrefix("https://")) {
            
            let lower = string.lower()
            // Detect if it's a place link from common apps (Zomato, Google Maps, Apple Maps, Swiggy, Instagram, Cafe)
            let isPlace = lower.contains("zomato") || lower.contains("maps") || lower.contains("swiggy") || lower.contains("instagram.com/p/") || lower.contains("tripadvisor") || lower.contains("cafe") || lower.contains("restaurant")
            
            if isPlace {
                lastProcessedClipboard = string
                withAnimation(.spring()) {
                    detectedClipboardUrl = string
                }
            }
        }
    }
}

private extension String {
    func lower() -> String {
        self.lowercased()
    }
}
