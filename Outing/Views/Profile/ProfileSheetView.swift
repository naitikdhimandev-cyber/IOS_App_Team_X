import SwiftUI
import SwiftData

struct ProfileSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @Query private var crews: [Crew]
    
    @AppStorage("isGhostModeEnabled") private var isGhostModeEnabled = false
    @AppStorage("appearanceMode") private var appearanceMode = "System"
    
    @State private var showingGhostModeAlert = false
    @State private var showingAddCrewAlert = false
    @State private var showingLogoutConfirmation = false
    @State private var showingEditProfile = false
    @State private var newCrewName = ""
    
    var user: UserAccount? {
        AuthManager.shared.currentUser
    }
    
    var realFriends: [UserDTO] {
        NetworkManager.shared.registeredUsers.filter { $0.id != user?.id }
    }
    
    var body: some View {
        NavigationStack {
            List {
                // Section 1: Real User Account Header
                Section {
                    HStack(spacing: 16) {
                        if let photo = user?.uiImage {
                            Image(uiImage: photo)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 64, height: 64)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Color(hex: user?.avatarColor ?? "FF5B35"), lineWidth: 2))
                        } else {
                            Circle()
                                .fill(Color(hex: user?.avatarColor ?? "FF5B35"))
                                .frame(width: 64, height: 64)
                                .overlay(
                                    Text(String((user?.fullName ?? "U").prefix(1)).uppercased())
                                        .font(.title2.bold())
                                        .foregroundColor(.white)
                                    )
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(user?.fullName ?? "Guest User")
                                .font(.headline)
                                .foregroundColor(OutingTheme.primaryText)
                            Text("@\(user?.username ?? "username") • \(user?.email ?? "")")
                                .font(.caption2)
                                .foregroundColor(OutingTheme.secondaryText)
                            HStack(spacing: 4) {
                                Image(systemName: "mappin")
                                    .font(.caption2)
                                Text((user?.city.isEmpty ?? true) ? "Add your city" : (user?.city ?? ""))
                                    .font(.caption)
                            }
                            .foregroundColor(OutingTheme.secondaryText)
                            
                            if let phone = user?.phoneNumber, !phone.isEmpty {
                                HStack(spacing: 4) {
                                    Image(systemName: "phone.fill")
                                        .font(.caption2)
                                    Text(phone)
                                        .font(.caption)
                                }
                                .foregroundColor(OutingTheme.secondaryText)
                            }
                            
                            if let bio = user?.bio, !bio.isEmpty {
                                Text(bio)
                                    .font(.caption2)
                                    .foregroundColor(OutingTheme.primaryText)
                                    .lineLimit(2)
                                    .padding(.top, 2)
                            }
                        }
                        
                        Spacer()
                        
                        Button {
                            showingEditProfile = true
                        } label: {
                            Text("Edit")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Color(hex: "FF5B35"))
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.vertical, 6)
                }
                
                // Section 2: Privacy & Display Toggles
                Section(header: Text("PREFERENCES").font(.caption.bold())) {
                    Toggle(isOn: $isGhostModeEnabled) {
                        HStack(spacing: 12) {
                            Image(systemName: "eye.slash.fill")
                                .foregroundColor(OutingTheme.brandOrange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ghost Mode")
                                    .font(.subheadline.bold())
                                Text("Hide your live location from friends")
                                    .font(.caption2)
                                    .foregroundColor(OutingTheme.secondaryText)
                            }
                        }
                    }
                    .tint(OutingTheme.brandOrange)
                    .onChange(of: isGhostModeEnabled) { _, newValue in
                        if newValue {
                            showingGhostModeAlert = true
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Image(systemName: appearanceMode == "Dark" ? "moon.fill" : appearanceMode == "Light" ? "sun.max.fill" : "circle.lefthalf.filled")
                                .foregroundColor(OutingTheme.brandOrange)
                            Text("Theme")
                                .font(.subheadline.bold())
                        }
                        
                        Picker("", selection: $appearanceMode) {
                            Text("System").tag("System")
                            Text("Dark").tag("Dark")
                            Text("Light").tag("Light")
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 4)
                }
                
                // Section 4: My Crews (Figma Group Concept)
                Section(header: HStack {
                    Text("MY CREWS (FRIEND CIRCLES)").font(.caption.bold())
                    Spacer()
                    Button("+ New Crew") {
                        showingAddCrewAlert = true
                    }
                    .font(.caption.bold())
                    .foregroundColor(OutingTheme.brandOrange)
                }) {
                    ForEach(crews) { crew in
                        HStack(spacing: 12) {
                            Text(crew.accentEmoji)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(crew.name)
                                    .font(.subheadline.bold())
                                    .foregroundColor(OutingTheme.primaryText)
                                Text("\(crew.membersCount) members • \(crew.motto)")
                                    .font(.caption2)
                                    .foregroundColor(OutingTheme.secondaryText)
                            }
                            Spacer()
                            Image(systemName: "person.2.fill")
                                .font(.caption)
                                .foregroundColor(OutingTheme.secondaryText)
                        }
                    }
                }
                
                // Section 5: Real Registered Friends List
                Section(header: Text("FRIENDS & CREW MEMBERS (\(realFriends.count))").font(.caption.bold())) {
                    if realFriends.isEmpty {
                        Text("No other registered friends yet. Have your friends create an account from their iPhone to appear here!")
                            .font(.caption)
                            .foregroundColor(OutingTheme.secondaryText)
                            .padding(.vertical, 4)
                    } else {
                        ForEach(realFriends) { friend in
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(OutingTheme.brandOrange.opacity(0.15))
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Text(String(friend.full_name.prefix(1)).uppercased())
                                            .font(.caption.bold())
                                            .foregroundColor(OutingTheme.brandOrange)
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(friend.full_name)
                                        .font(.subheadline.bold())
                                        .foregroundColor(OutingTheme.primaryText)
                                    Text(friend.city.isEmpty ? "@\(friend.username)" : "@\(friend.username) • \(friend.city)")
                                        .font(.caption2)
                                        .foregroundColor(OutingTheme.secondaryText)
                                }
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                    .font(.caption)
                            }
                        }
                    }
                }
                
                // Section 6: Real Account Sign Out
                Section {
                    Button(role: .destructive) {
                        showingLogoutConfirmation = true
                    } label: {
                        HStack {
                            Spacer()
                            Text("Log Out of Outing")
                                .font(.headline.weight(.semibold))
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("Profile & Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.headline)
                    .foregroundColor(OutingTheme.brandOrange)
                }
            }
            .alert("Log Out", isPresented: $showingLogoutConfirmation) {
                Button("Log Out", role: .destructive) {
                    AuthManager.shared.logout()
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Are you sure you want to log out of your account on this device?")
            }
            .alert("Ghost Mode Enabled", isPresented: $showingGhostModeAlert) {
                Button("Got it", role: .cancel) { }
            } message: {
                Text("You won't be able to view friends' live positions on the map while you are in Ghost Mode.")
            }
            .alert("New Crew", isPresented: $showingAddCrewAlert) {
                TextField("Crew Name (e.g. Weekend Warriors)", text: $newCrewName)
                Button("Create") {
                    if !newCrewName.trimmingCharacters(in: .whitespaces).isEmpty {
                        let crew = Crew(name: newCrewName, membersCount: 4, motto: "New Crew", accentEmoji: "✨")
                        modelContext.insert(crew)
                        try? modelContext.save()
                        newCrewName = ""
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Create a saved friend circle for 1-tap outing invitations.")
            }
            .task {
                await NetworkManager.shared.fetchRegisteredUsers()
            }
            .sheet(isPresented: $showingEditProfile) {
                EditProfileView()
            }
        }
    }
}
