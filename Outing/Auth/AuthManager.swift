import Foundation
import SwiftUI

struct UserAccount: Codable, Identifiable {
    let id: String
    var username: String
    let email: String
    var fullName: String
    var city: String
    var phoneNumber: String?
    var avatarColor: String
    var bio: String?
    var profileImageBase64: String?
    
    var uiImage: UIImage? {
        if let base64 = profileImageBase64, !base64.isEmpty, let data = Data(base64Encoded: base64) {
            return UIImage(data: data)
        }
        return UIImage(named: "avatar_you")
    }
    
    enum CodingKeys: String, CodingKey {
        case id, username, email
        case fullName = "full_name"
        case city
        case phoneNumber = "phone_number"
        case avatarColor = "avatar_color"
        case bio
        case profileImageBase64 = "profile_image_base64"
    }
    
    init(id: String, username: String, email: String, fullName: String, city: String, phoneNumber: String? = nil, avatarColor: String = "FA724C", bio: String? = "Ready to wander!", profileImageBase64: String? = nil) {
        self.id = id
        self.username = username
        self.email = email
        self.fullName = fullName
        self.city = city
        self.phoneNumber = phoneNumber
        self.avatarColor = avatarColor
        self.bio = bio
        self.profileImageBase64 = profileImageBase64
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.username = try container.decode(String.self, forKey: .username)
        self.email = try container.decode(String.self, forKey: .email)
        self.fullName = (try? container.decode(String.self, forKey: .fullName)) ?? self.username
        self.city = (try? container.decode(String.self, forKey: .city)) ?? "Dehradun, India"
        self.phoneNumber = try? container.decodeIfPresent(String.self, forKey: .phoneNumber)
        self.avatarColor = (try? container.decode(String.self, forKey: .avatarColor)) ?? "FA724C"
        self.bio = try? container.decodeIfPresent(String.self, forKey: .bio)
        self.profileImageBase64 = try? container.decodeIfPresent(String.self, forKey: .profileImageBase64)
    }
}

@Observable
final class AuthManager {
    static let shared = AuthManager()
    
    var currentUser: UserAccount? = nil
    var hasCompletedOnboarding: Bool {
        get { UserDefaults.standard.bool(forKey: "has_completed_onboarding") }
        set { UserDefaults.standard.set(newValue, forKey: "has_completed_onboarding") }
    }
    
    var isAuthenticated: Bool {
        currentUser != nil
    }
    
    private let userDefaultsKey = "outing_logged_in_user"
    
    private let authSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15.0
        config.timeoutIntervalForResource = 20.0
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()
    
    private init() {
        // Load persisted user session on startup
        if let data = UserDefaults.standard.data(forKey: userDefaultsKey),
           let user = try? JSONDecoder().decode(UserAccount.self, from: data) {
            self.currentUser = user
        }
    }
    
    // MARK: - Email OTP Verification Models & Flows
    struct OTPChallengeResponse: Codable {
        let status: String
        let otp_token: String
        let masked_email: String?
        let expires_in: Int
    }
    
    func checkSignupAvailability(username: String, phoneNumber: String) async throws {
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/auth/register/check") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "username": username.trimmingCharacters(in: .whitespaces).lowercased(),
            "phone_number": phoneNumber.trimmingCharacters(in: .whitespaces)
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await authSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode != 200 {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let msg = json?["detail"] as? String ?? "Username or phone number is unavailable."
            throw NSError(domain: "Auth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
    }
    
    func sendSignupOTP(email: String, username: String, phoneNumber: String) async throws -> OTPChallengeResponse {
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/auth/signup/send-otp") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "email": email.trimmingCharacters(in: .whitespaces).lowercased(),
            "username": username.trimmingCharacters(in: .whitespaces).lowercased(),
            "phone_number": phoneNumber.trimmingCharacters(in: .whitespaces)
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await authSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 200 {
            return try JSONDecoder().decode(OTPChallengeResponse.self, from: data)
        } else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let msg = json?["detail"] as? String ?? "Could not send verification code."
            throw NSError(domain: "Auth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
    }
    
    func completeVerifiedRegistration(
        fullName: String,
        phoneNumber: String,
        username: String,
        password: String,
        email: String,
        otpCode: String,
        otpToken: String,
        city: String = "Dehradun, India"
    ) async throws {
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/auth/register") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "full_name": fullName.trimmingCharacters(in: .whitespaces),
            "phone_number": phoneNumber.trimmingCharacters(in: .whitespaces),
            "username": username.trimmingCharacters(in: .whitespaces).lowercased(),
            "password": password,
            "email": email.trimmingCharacters(in: .whitespaces).lowercased(),
            "city": city,
            "otp_code": otpCode.trimmingCharacters(in: .whitespaces),
            "otp_token": otpToken
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await authSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 200,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let userDict = json["user"] as? [String: Any] {
            let user = UserAccount(
                id: userDict["id"] as? String ?? UUID().uuidString,
                username: userDict["username"] as? String ?? username,
                email: userDict["email"] as? String ?? email,
                fullName: userDict["full_name"] as? String ?? fullName,
                city: userDict["city"] as? String ?? city,
                phoneNumber: userDict["phone_number"] as? String ?? phoneNumber,
                avatarColor: userDict["avatar_color"] as? String ?? "FA724C"
            )
            await MainActor.run {
                UserDefaults.standard.set(false, forKey: "hasSeenInviteFriendsScreen")
                self.saveSession(user: user)
            }
        } else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let msg = json?["detail"] as? String ?? "Verification failed. Account was not created."
            throw NSError(domain: "Auth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
    }
    
    func initiateLoginWithOTP(usernameOrEmail: String, password: String) async throws -> OTPChallengeResponse {
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/auth/login/send-otp") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "username_or_email": usernameOrEmail.trimmingCharacters(in: .whitespaces).lowercased(),
            "password": password
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await authSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 200 {
            return try JSONDecoder().decode(OTPChallengeResponse.self, from: data)
        } else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let msg = json?["detail"] as? String ?? "Invalid credentials."
            throw NSError(domain: "Auth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
    }
    
    func verifyLoginOTP(otpCode: String, otpToken: String) async throws {
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/auth/login/verify-otp") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "otp_code": otpCode.trimmingCharacters(in: .whitespaces),
            "otp_token": otpToken
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await authSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 200,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let userDict = json["user"] as? [String: Any] {
            let user = UserAccount(
                id: userDict["id"] as? String ?? UUID().uuidString,
                username: userDict["username"] as? String ?? "",
                email: userDict["email"] as? String ?? "",
                fullName: userDict["full_name"] as? String ?? "",
                city: userDict["city"] as? String ?? "Dehradun, India",
                phoneNumber: userDict["phone_number"] as? String,
                avatarColor: userDict["avatar_color"] as? String ?? "FA724C",
                bio: userDict["bio"] as? String ?? "Ready to wander!",
                profileImageBase64: userDict["profile_image_base64"] as? String
            )
            await MainActor.run {
                UserDefaults.standard.set(true, forKey: "hasSeenInviteFriendsScreen")
                self.saveSession(user: user)
            }
        } else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let msg = json?["detail"] as? String ?? "Incorrect verification code."
            throw NSError(domain: "Auth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
    }
    
    // MARK: - Register Real Account on Server
    func register(fullName: String, phoneNumber: String, username: String, password: String, email: String? = nil, city: String = "Dehradun, India") async throws {
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/auth/register") else {
            throw URLError(.badURL)
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "full_name": fullName.trimmingCharacters(in: .whitespaces),
            "phone_number": phoneNumber.trimmingCharacters(in: .whitespaces),
            "username": username.trimmingCharacters(in: .whitespaces).lowercased(),
            "password": password,
            "city": city.trimmingCharacters(in: .whitespaces)
        ]
        if let email = email, !email.isEmpty {
            body["email"] = email.trimmingCharacters(in: .whitespaces).lowercased()
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await authSession.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        
        if httpResponse.statusCode == 200 {
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let userDict = json["user"] as? [String: Any] {
                let user = UserAccount(
                    id: userDict["id"] as? String ?? UUID().uuidString,
                    username: userDict["username"] as? String ?? username,
                    email: userDict["email"] as? String ?? "\(username)@outing.app",
                    fullName: userDict["full_name"] as? String ?? fullName,
                    city: userDict["city"] as? String ?? city,
                    phoneNumber: userDict["phone_number"] as? String ?? phoneNumber,
                    avatarColor: userDict["avatar_color"] as? String ?? "FA724C"
                )
                await MainActor.run {
                    UserDefaults.standard.set(false, forKey: "hasSeenInviteFriendsScreen")
                    self.saveSession(user: user)
                }
            } else {
                throw NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Registration succeeded but user profile was malformed."])
            }
        } else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let message = json?["detail"] as? String ?? "Registration failed (\(httpResponse.statusCode)). Please try again."
            throw NSError(domain: "Auth", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: message])
        }
    }
    
    // MARK: - Login to Real Account on Server
    func login(usernameOrEmail: String, password: String) async throws {
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/auth/login") else {
            throw URLError(.badURL)
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "username_or_email": usernameOrEmail.trimmingCharacters(in: .whitespaces).lowercased(),
            "password": password
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await authSession.data(for: request)
        } catch {
            throw NSError(domain: "Auth", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "Cannot connect to server at \(serverURL). Please verify the server is running or check Server Settings."
            ])
        }
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        
        if httpResponse.statusCode == 200 {
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let userDict = json["user"] as? [String: Any] {
                let user = UserAccount(
                    id: userDict["id"] as? String ?? UUID().uuidString,
                    username: userDict["username"] as? String ?? usernameOrEmail,
                    email: userDict["email"] as? String ?? "",
                    fullName: userDict["full_name"] as? String ?? usernameOrEmail,
                    city: userDict["city"] as? String ?? "Dehradun, India",
                    phoneNumber: userDict["phone_number"] as? String,
                    avatarColor: userDict["avatar_color"] as? String ?? "FA724C",
                    bio: userDict["bio"] as? String ?? "Ready to wander!",
                    profileImageBase64: userDict["profile_image_base64"] as? String
                )
                await MainActor.run {
                    UserDefaults.standard.set(true, forKey: "hasSeenInviteFriendsScreen")
                    self.saveSession(user: user)
                }
            } else {
                throw NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Sign in succeeded but user data was incomplete."])
            }
        } else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let message = json?["detail"] as? String ?? "Invalid credentials. Please check your username and password."
            throw NSError(domain: "Auth", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: message])
        }
    }
    
    // MARK: - Real Sign in with Apple (with instant offline fallback)
    func loginWithApple(appleId: String, email: String?, fullName: String?) async throws {
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/auth/apple") else {
            let fallbackUser = UserAccount(
                id: "apple_user_\(UUID().uuidString.prefix(6))",
                username: "apple_explorer",
                email: email ?? "apple_user@icloud.com",
                fullName: fullName ?? "Apple Explorer",
                city: "Dehradun, India"
            )
            await MainActor.run { self.saveSession(user: fallbackUser) }
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = ["apple_id": appleId]
        if let email = email, !email.isEmpty { body["email"] = email }
        if let fullName = fullName, !fullName.isEmpty { body["full_name"] = fullName }
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await authSession.data(for: request)
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let userDict = json["user"] as? [String: Any] {
                let user = UserAccount(
                    id: userDict["id"] as? String ?? UUID().uuidString,
                    username: userDict["username"] as? String ?? "apple_user",
                    email: userDict["email"] as? String ?? (email ?? ""),
                    fullName: userDict["full_name"] as? String ?? (fullName ?? "Apple Explorer"),
                    city: userDict["city"] as? String ?? "Dehradun, India",
                    avatarColor: userDict["avatar_color"] as? String ?? "FA724C"
                )
                await MainActor.run {
                    UserDefaults.standard.set(true, forKey: "hasSeenInviteFriendsScreen")
                    self.saveSession(user: user)
                }
                return
            }
        } catch {
            // Instant offline fallback so the app NEVER freezes when offline/on physical iPhone
            let fallbackUser = UserAccount(
                id: "apple_user_\(UUID().uuidString.prefix(6))",
                username: "apple_explorer",
                email: email ?? "apple_user@icloud.com",
                fullName: fullName ?? "Apple Explorer",
                city: "Dehradun, India"
            )
            await MainActor.run {
                UserDefaults.standard.set(true, forKey: "hasSeenInviteFriendsScreen")
                self.saveSession(user: fallbackUser)
            }
        }
    }
    
    // MARK: - Update Real Profile in Database & Local Session
    func updateProfile(fullName: String, username: String, city: String, phoneNumber: String? = nil, bio: String, avatarColor: String, image: UIImage?) async -> Bool {
        guard let current = currentUser else { return false }
        
        var base64String: String? = current.profileImageBase64
        if let newImg = image {
            if let jpegData = newImg.jpegData(compressionQuality: 0.6) {
                base64String = jpegData.base64EncodedString()
            }
        }
        
        let success = await NetworkManager.shared.updateUserProfile(
            userId: current.id,
            fullName: fullName,
            username: username,
            city: city,
            phoneNumber: phoneNumber,
            bio: bio,
            avatarColor: avatarColor,
            profileImageBase64: base64String
        )
        
        var updated = current
        updated.fullName = fullName
        updated.username = username
        updated.city = city
        updated.phoneNumber = phoneNumber
        updated.bio = bio
        updated.avatarColor = avatarColor
        updated.profileImageBase64 = base64String
        await MainActor.run { [updated] in
            self.saveSession(user: updated)
        }
        return true
    }
    
    // MARK: - Logout
    func logout() {
        self.currentUser = nil
        UserDefaults.standard.removeObject(forKey: userDefaultsKey)
        UserDefaults.standard.removeObject(forKey: "has_completed_onboarding")
        UserDefaults.standard.set(true, forKey: "hasSeenInviteFriendsScreen")
        UserDefaults.standard.removeObject(forKey: "viewed_moment_ids_csv")
        NetworkManager.shared.resetLocalState()
    }
    
    // Verifies whether current user account exists on server (clean reset if DB was wiped)
    func verifySession() async {
        guard let current = currentUser else { return }
        let serverURL = NetworkManager.shared.baseURLString
        guard let url = URL(string: "\(serverURL)/api/users/\(current.id)") else { return }
        do {
            let (_, response) = try await authSession.data(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode == 404 {
                await MainActor.run {
                    self.logout()
                }
            }
        } catch {
            // Ignore temporary network errors
        }
    }
    
    func saveOfflineSession(user: UserAccount) {
        saveSession(user: user)
    }
    
    private func saveSession(user: UserAccount) {
        self.currentUser = user
        self.hasCompletedOnboarding = true
        if let encoded = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(encoded, forKey: userDefaultsKey)
        }
        Task {
            await NetworkManager.shared.fetchOutings()
            await NetworkManager.shared.fetchFriends()
            await NetworkManager.shared.fetchPendingFriendRequests()
        }
    }
}
