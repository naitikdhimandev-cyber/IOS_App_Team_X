import SwiftUI
import AuthenticationServices
import Combine

// MARK: - ⚙️ Customizable Layout, Fonts, Colors & Spacings
// You can manually adjust any font size, position, spacing, or color right here!
enum OnboardingConfig {
    // 🔤 Typography & Font Sizes
    static let headlineFontSize: CGFloat = 48       // "Your People" font size
    static let subtitleFontSize: CGFloat = 18       // Subtitle font size
    static let buttonFontSize: CGFloat = 16.5        // Button text size
    static let footerFontSize: CGFloat = 15          // "Already a member? Sign in" size
    
    // 🔘 Middle Text & Dots Spacing
    static let headlineToDotsSpacing: CGFloat = 36   // Gap between headline and dots
    static let dotsToSubtitleSpacing: CGFloat = 28   // Gap between dots and subtitle
    static let dotsSize: CGFloat = 7.5               // Indicator dots diameter
    static let dotsSpacing: CGFloat = 8              // Gap between dots
    static let middleToButtonsSpacing: CGFloat = 72  // Distance between subtitle and top button
    
    // 🔲 Buttons Sizing & Spacing
    static let buttonHeight: CGFloat = 52            // Height of Apple & Create Account buttons
    static let buttonsSpacing: CGFloat = 26          // Vertical gap between the two buttons
    static let buttonsHorizontalPadding: CGFloat = 24 // Side margin of buttons
    static let buttonCornerRadius: CGFloat = 18      // Continuous rounded corner radius
    
    // 🎨 Brand Colors
    static let coralAccent = Color(hex: "FA4A38")    // "People", "Memories", "Places" color
    static let createAccountGradient = [Color(hex: "FF6542"), Color(hex: "FF855D")]
}

struct OnboardingView: View {
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var currentSlide: Int = 0
    @State private var showingSignUp = false
    @State private var showingSignIn = false
    
    // Auto-looping timer: smooth transition every 3.2s in loop (1 -> 2 -> 3 -> 1)
    private let timer = Timer.publish(every: 3.2, on: .main, in: .common).autoconnect()
    
    var isDarkMode: Bool {
        colorScheme == .dark
    }
    
    struct SlideData {
        let imageName: String
        let firstWord: String
        let secondWord: String
        let subtitle: String
    }
    
    // The 3 exact scenes matching your design
    let slides: [SlideData] = [
        SlideData(
            imageName: "onboarding_bg_1",
            firstWord: "Your",
            secondWord: "People",
            subtitle: "Closer to the people\nwho matter!"
        ),
        SlideData(
            imageName: "onboarding_bg_2",
            firstWord: "Your",
            secondWord: "Memories",
            subtitle: "Moments you’ll want\nto remember!"
        ),
        SlideData(
            imageName: "onboarding_bg_3",
            firstWord: "Your",
            secondWord: "Places",
            subtitle: "Know who’s nearby and\nwhat’s around you!"
        )
    ]
    
    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack {
                    // MARK: - Solid Deep Black Base
                    // Guarantees zero white seams or flashing on any device
                    Color.black
                        .ignoresSafeArea()
                    
                    // MARK: - 1. Full-Screen Dynamically Fitting Background Image
                    ZStack {
                        ForEach(0..<slides.count, id: \.self) { index in
                            if currentSlide == index {
                                Image(slides[index].imageName)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: geo.size.width, height: geo.size.height)
                                    .clipped()
                                    .transition(.opacity)
                            }
                        }
                    }
                    .animation(.easeInOut(duration: 0.6), value: currentSlide)
                    
                    // MARK: - 2. Top Smooth Black Vignette Fade
                    // Melts the top notch / Dynamic Island seamlessly into deep black
                    // Extended slightly deeper on Slide 0 to dissolve concert lights seamlessly
                    VStack {
                        LinearGradient(
                            colors: [
                                Color.black,
                                Color.black.opacity(currentSlide == 0 ? 0.95 : 0.85),
                                Color.black.opacity(currentSlide == 0 ? 0.68 : 0.50),
                                Color.black.opacity(currentSlide == 0 ? 0.32 : 0.18),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: currentSlide == 0 ? max(geo.safeAreaInsets.top + 115, 195) : max(geo.safeAreaInsets.top + 70, 145))
                        Spacer()
                    }
                    .allowsHitTesting(false)
                    .animation(.easeInOut(duration: 0.5), value: currentSlide)
                    
                    // MARK: - 3. Bottom Smooth Black Gradient Fade
                    // Melts smoothly from clear into solid deep black under text and buttons
                    VStack {
                        Spacer()
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.black.opacity(0.20),
                                Color.black.opacity(0.60),
                                Color.black.opacity(0.88),
                                Color.black
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: geo.size.height * 0.62)
                    }
                    .allowsHitTesting(false)
                    
                    // MARK: - 3. UI Content (Middle Text & Stationary Buttons)
                    VStack(spacing: 0) {
                        Spacer()
                        
                        // MARK: - Middle Content (Headline, 3 Dots, Subtitle)
                        VStack(spacing: 0) {
                            // Headline: "Your People" / "Your Memories" / "Your Places"
                            HStack(spacing: 7) {
                                Text(slides[currentSlide].firstWord)
                                    .font(.system(size: OnboardingConfig.headlineFontSize, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                                
                                Text(slides[currentSlide].secondWord)
                                    .font(.system(size: OnboardingConfig.headlineFontSize, weight: .heavy, design: .rounded))
                                    .foregroundColor(OnboardingConfig.coralAccent)
                            }
                            .id("headline_\(currentSlide)")
                            .transition(.opacity)
                            .padding(.bottom, OnboardingConfig.headlineToDotsSpacing)
                            
                            // 3 Dots Indicator: Marks active scene with filled white dot
                            HStack(spacing: OnboardingConfig.dotsSpacing) {
                                ForEach(0..<slides.count, id: \.self) { index in
                                    Circle()
                                        .fill(currentSlide == index ? Color.white : Color.white.opacity(0.35))
                                        .frame(width: OnboardingConfig.dotsSize, height: OnboardingConfig.dotsSize)
                                        .animation(.easeInOut(duration: 0.3), value: currentSlide)
                                }
                            }
                            .padding(.bottom, OnboardingConfig.dotsToSubtitleSpacing)
                            
                            // Subtitle: Exact copy from Figma
                            Text(slides[currentSlide].subtitle)
                                .font(.system(size: OnboardingConfig.subtitleFontSize, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .lineSpacing(3.5)
                                .id("subtitle_\(currentSlide)")
                                .transition(.opacity)
                        }
                        .padding(.horizontal, 28)
                        .padding(.bottom, OnboardingConfig.middleToButtonsSpacing)
                        .animation(.easeInOut(duration: 0.4), value: currentSlide)
                        
                        // MARK: - Stationary Bottom Buttons
                        // Fixed in place, never moves or jumps across scenes
                        VStack(spacing: OnboardingConfig.buttonsSpacing) {
                            // 1. Continue with Apple
                            // Adapts dynamically: Light Theme (Solid White) vs Dark Theme (Translucent Glass with White Border)
                            Button {
                                handleAppleSignIn()
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "apple.logo")
                                        .font(.system(size: 19, weight: .semibold))
                                        .foregroundColor(isDarkMode ? .white : .black)
                                    
                                    Text("Continue with Apple")
                                        .font(.system(size: OnboardingConfig.buttonFontSize, weight: .bold, design: .rounded))
                                        .foregroundColor(isDarkMode ? .white : .black)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: OnboardingConfig.buttonHeight)
                                .background(
                                    Group {
                                        if isDarkMode {
                                            // Image 2: Translucent Glass in Dark Theme
                                            Color.white.opacity(0.12)
                                        } else {
                                            // Image 1: Solid Crisp White in Light Theme
                                            Color.white
                                        }
                                    }
                                )
                                .clipShape(RoundedRectangle(cornerRadius: OnboardingConfig.buttonCornerRadius, style: .continuous))
                                .overlay(
                                    Group {
                                        if isDarkMode {
                                            // Subtle crisp white stroke outline for Dark Theme glass look
                                            RoundedRectangle(cornerRadius: OnboardingConfig.buttonCornerRadius, style: .continuous)
                                                .stroke(Color.white.opacity(0.38), lineWidth: 1.2)
                                        }
                                    }
                                )
                                .shadow(color: isDarkMode ? Color.clear : Color.black.opacity(0.12), radius: 6, y: 3)
                            }
                            
                            // 2. Create Account (Orange-Coral Gradient Button)
                            Button {
                                showingSignUp = true
                            } label: {
                                Text("Create Account")
                                    .font(.system(size: OnboardingConfig.buttonFontSize, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: OnboardingConfig.buttonHeight)
                                    .background(
                                        LinearGradient(
                                            colors: OnboardingConfig.createAccountGradient,
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: OnboardingConfig.buttonCornerRadius, style: .continuous))
                                    .shadow(color: Color(hex: "FF6542").opacity(0.38), radius: 10, y: 4)
                            }
                            
                            // 3. Footer: Already a member? Sign in
                            HStack(spacing: 4) {
                                Text("Already a member?")
                                    .foregroundColor(.white.opacity(0.85))
                                Button {
                                    showingSignIn = true
                                } label: {
                                    Text("Sign in")
                                        .foregroundColor(Color(hex: "FF6542"))
                                        .fontWeight(.bold)
                                }
                            }
                            .font(.system(size: OnboardingConfig.footerFontSize, weight: .medium))
                            .padding(.top, 4)
                            .padding(.bottom, 6)
                        }
                        .padding(.horizontal, OnboardingConfig.buttonsHorizontalPadding)
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 14))
                    }
                }
                .ignoresSafeArea()
            }
            // Auto-looping cycle: 0 -> 1 -> 2 -> 0 every 2.4 seconds
            .onReceive(timer) { _ in
                withAnimation(.easeInOut(duration: 0.6)) {
                    currentSlide = (currentSlide + 1) % slides.count
                }
            }
            .navigationDestination(isPresented: $showingSignUp) {
                SignUpView()
            }
            .navigationDestination(isPresented: $showingSignIn) {
                SignInView()
            }
        }
    }
    
    // MARK: - Sign-In Handlers
    @State private var appleSignInCoordinator = AppleSignInCoordinator()
    
    private func handleAppleSignIn() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        
        appleSignInCoordinator.startSignIn { result in
            switch result {
            case .success(let cred):
                let nameParts = [cred.fullName?.givenName, cred.fullName?.familyName].compactMap { $0 }.filter { !$0.isEmpty }
                let resolvedName = nameParts.isEmpty ? nil : nameParts.joined(separator: " ")
                guard let tokenData = cred.identityToken,
                      let identityToken = String(data: tokenData, encoding: .utf8) else {
                    print("Apple sign in error: missing identity token")
                    return
                }
                Task {
                    do {
                        try await AuthManager.shared.loginWithApple(
                            identityToken: identityToken,
                            fullName: resolvedName
                        )
                    } catch {
                        print("Apple sign in error: \(error)")
                    }
                }
            case .failure(let error):
                print("Apple authorization cancelled or failed: \(error.localizedDescription)")
            }
        }
    }
}

final class AppleSignInCoordinator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var onComplete: ((Result<ASAuthorizationAppleIDCredential, Error>) -> Void)?
    
    func startSignIn(onComplete: @escaping (Result<ASAuthorizationAppleIDCredential, Error>) -> Void) {
        self.onComplete = onComplete
        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        request.requestedScopes = [.fullName, .email]
        
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }
    
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow } ?? UIWindow()
    }
    
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        if let cred = authorization.credential as? ASAuthorizationAppleIDCredential {
            onComplete?(.success(cred))
        }
    }
    
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        onComplete?(.failure(error))
    }
}

// MARK: - 📱 Live Xcode Previews (Light & Dark Themes)
#Preview("Light Theme") {
    OnboardingView()
        .preferredColorScheme(.light)
}

#Preview("Dark Theme") {
    OnboardingView()
        .preferredColorScheme(.dark)
}
