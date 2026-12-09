import SwiftUI

struct StoryViewerModalView: View {
    let stories: [StoryDTO]
    var userName: String? = nil
    var userAvatar: String? = nil
    @Binding var currentIndex: Int
    var onMomentViewed: ((String) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    
    @State private var net = NetworkManager.shared
    @State private var progress: Double = 0.0
    @State private var isPaused: Bool = false
    @State private var timer: Timer? = nil
    @State private var showDeleteConfirm = false

    private var currentStory: StoryDTO? {
        guard currentIndex >= 0 && currentIndex < stories.count else { return nil }
        return stories[currentIndex]
    }

    private var isOwnStory: Bool {
        currentStory?.user_id == AuthManager.shared.currentUser?.id
    }

    private var hasReacted: Bool {
        guard let uid = AuthManager.shared.currentUser?.id, let story = currentStory else { return false }
        return story.reactions.contains(where: { $0.user_id == uid })
    }

    private func toggleReaction() {
        guard let story = currentStory else { return }
        HapticFeedbackEngine.impact(.light)
        let alreadyReacted = hasReacted
        Task {
            if alreadyReacted {
                await net.removeStoryReaction(storyId: story.id)
            } else {
                await net.reactToStory(storyId: story.id, emoji: "❤️")
            }
        }
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            if let story = currentStory {
                // Background Moment Photo
                ZStack {
                    if let uiImg = story.uiImage {
                        Image(uiImage: uiImg)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if let imgUrl = story.image_url, !imgUrl.isEmpty {
                        CachedRemoteImage(urlString: imgUrl) {
                            Color.black
                        }
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "photo")
                                .font(.system(size: 60))
                                .foregroundColor(.white.opacity(0.3))
                            Text("No Image")
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                }
                .ignoresSafeArea()
                
                // Top Gradient Scrim
                LinearGradient(
                    colors: [Color.black.opacity(0.8), Color.black.opacity(0.3), Color.clear],
                    startPoint: .top,
                    endPoint: .center
                )
                .ignoresSafeArea()
                
                // Bottom Gradient Scrim
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.4), Color.black.opacity(0.85)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                // Interactive Tap Zones (Left: Previous, Right: Next)
                HStack(spacing: 0) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            goToPreviousStory()
                        }
                    
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            goToNextStory()
                        }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in isPaused = true }
                        .onEnded { value in
                            isPaused = false
                            if value.translation.height > 100 {
                                dismiss()
                            }
                        }
                )
                
                // Content Overlay
                VStack(spacing: 0) {
                    // Top Multi-Segment Progress Bars (1 bar per moment in this user's group)
                    HStack(spacing: 4) {
                        ForEach(0..<stories.count, id: \.self) { idx in
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.white.opacity(0.35))
                                    
                                    if idx < currentIndex {
                                        Capsule()
                                            .fill(Color.white)
                                    } else if idx == currentIndex {
                                        Capsule()
                                            .fill(Color.white)
                                            .frame(width: geo.size.width * progress)
                                    }
                                }
                            }
                            .frame(height: 3)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    
                    // Header: User Info & Close Button
                    HStack(spacing: 12) {
                        // User Avatar
                        Group {
                            if let avatar = userAvatar, !avatar.isEmpty {
                                if let data = Data(base64Encoded: avatar), let img = UIImage(data: data) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                } else {
                                    CachedRemoteImage(urlString: avatar) {
                                        Circle().fill(OutingTheme.brandOrange)
                                    }
                                    .aspectRatio(contentMode: .fill)
                                }
                            } else if let uiImg = story.uiImage {
                                Image(uiImage: uiImg)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            } else {
                                Circle()
                                    .fill(OutingTheme.brandOrange)
                                    .overlay(
                                        Text(String((userName ?? story.user_name).prefix(1)).uppercased())
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(.white)
                                    )
                            }
                        }
                        .frame(width: 38, height: 38)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(userName ?? story.user_name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                            
                            HStack(spacing: 6) {
                                Text(story.timeAgoFormatted)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.white.opacity(0.75))
                                
                                if stories.count > 1 {
                                    Text("• \(currentIndex + 1) of \(stories.count)")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(.white.opacity(0.65))
                                }
                            }
                        }
                        
                        Spacer()

                        // Delete Button (own moments only)
                        if isOwnStory {
                            Button {
                                isPaused = true
                                showDeleteConfirm = true
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(8)
                                    .background(Color.white.opacity(0.2))
                                    .clipShape(Circle())
                            }
                        }

                        // Close Button
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .padding(8)
                                .background(Color.white.opacity(0.2))
                                .clipShape(Circle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    
                    Spacer()

                    // Reaction Row (heart + count) -- sits in the same bottom-anchored block as
                    // the caption below it, rather than as a separate overlay, so it can't drift
                    // out of place the way the caption once did.
                    HStack {
                        Spacer()
                        Button {
                            toggleReaction()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: hasReacted ? "heart.fill" : "heart")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundColor(hasReacted ? Color(red: 1, green: 0.27, blue: 0.4) : .white)
                                if !story.reactions.isEmpty {
                                    Text("\(story.reactions.count)")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(.white)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Color.black.opacity(0.5))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)

                    // Bottom Caption (if any)
                    if let caption = story.caption, !caption.isEmpty {
                        HStack {
                            Text(caption)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.leading)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 14)
                                .background(Color.black.opacity(0.6))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 36)
                    }
                }
            }
        }
        .onAppear {
            startTimer()
            if let s = currentStory {
                onMomentViewed?(s.id)
            }
        }
        .onDisappear {
            stopTimer()
        }
        .alert("Delete this moment?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {
                isPaused = false
            }
            Button("Delete", role: .destructive) {
                if let story = currentStory {
                    Task {
                        _ = await net.deleteStory(storyId: story.id)
                    }
                }
                dismiss()
            }
        } message: {
            Text("This can't be undone.")
        }
    }
    
    // MARK: - Timer Logic
    private func startTimer() {
        progress = 0.0
        timer?.invalidate()
        let step = 0.02
        let totalDuration = 5.0
        let interval = totalDuration * step
        
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            guard !isPaused else { return }
            progress += step
            if progress >= 1.0 {
                goToNextStory()
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    private func goToNextStory() {
        if currentIndex + 1 < stories.count {
            currentIndex += 1
            if let s = currentStory {
                onMomentViewed?(s.id)
            }
            startTimer()
        } else {
            dismiss()
        }
    }
    
    private func goToPreviousStory() {
        if progress > 0.25 || currentIndex == 0 {
            startTimer()
        } else if currentIndex > 0 {
            currentIndex -= 1
            if let s = currentStory {
                onMomentViewed?(s.id)
            }
            startTimer()
        }
    }
}
