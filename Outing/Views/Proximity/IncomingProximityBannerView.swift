import SwiftUI

struct IncomingProximityBannerView: View {
    let proximity: ProximityEventDTO
    let onDismiss: () -> Void
    
    private let net = NetworkManager.shared
    @State private var isResponding = false
    @State private var dragOffsetY: CGFloat = 0
    @State private var autoDismissTask: Task<Void, Never>?
    
    var body: some View {
        VStack(spacing: 14) {
            // Drag indicator pill
            Capsule()
                .fill(Color.black.opacity(0.18))
                .frame(width: 36, height: 4.5)
                .padding(.top, 4)
            
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "FF6B4A"), Color(hex: "FF8E53")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: proximity.action_type == "friend_request" ? "person.badge.plus.fill" : "sparkles")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(.white)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(proximity.action_type == "friend_request" ? "Friend Request Nearby" : "Outing Invitation Nearby")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: "FF6B4A"))
                    
                    if proximity.action_type == "friend_request" {
                        Text("**\(proximity.sender_name)** is nearby and sent a Wave to connect!")
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: "1F2937"))
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("**\(proximity.sender_name)** invited you to **\(proximity.outing_title ?? "an Outing")**!")
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: "1F2937"))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                Spacer()
                
                // Quick Dismiss X button
                Button {
                    dismissBanner()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Color.black.opacity(0.25))
                }
            }
            
            HStack(spacing: 12) {
                Button {
                    respond(action: "decline")
                } label: {
                    Text("Decline")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(hex: "6B7280"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Color.black.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(isResponding)
                
                Button {
                    respond(action: "accept")
                } label: {
                    HStack(spacing: 6) {
                        if isResponding {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                            Text("Accept")
                                .font(.system(size: 14, weight: .bold))
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(Color(hex: "FF6B4A"))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(isResponding)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.16), radius: 22, y: 8)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.black.opacity(0.06), lineWidth: 1)
                )
        )
        .padding(.horizontal, 16)
        .offset(y: min(0, dragOffsetY))
        .gesture(
            DragGesture()
                .onChanged { value in
                    if value.translation.height < 0 {
                        dragOffsetY = value.translation.height
                    }
                }
                .onEnded { value in
                    if value.translation.height < -40 || value.predictedEndTranslation.height < -60 {
                        // Dismiss banner on swipe up without declining on backend
                        dismissBanner()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                            dragOffsetY = 0
                        }
                    }
                }
        )
        .transition(.asymmetric(
            insertion: .move(edge: .top).combined(with: .opacity),
            removal: .move(edge: .top).combined(with: .opacity)
        ))
        .onAppear {
            HapticFeedbackEngine.incomingWavePattern()
            // Auto dismiss after 4.5 seconds if user ignores
            autoDismissTask = Task {
                try? await Task.sleep(nanoseconds: 4_500_000_000)
                await MainActor.run {
                    dismissBanner()
                }
            }
        }
        .onDisappear {
            autoDismissTask?.cancel()
        }
    }
    
    private func dismissBanner() {
        autoDismissTask?.cancel()
        withAnimation(.easeOut(duration: 0.25)) {
            dragOffsetY = -150
            net.incomingProximity = nil
            onDismiss()
        }
    }
    
    private func respond(action: String) {
        autoDismissTask?.cancel()
        isResponding = true
        Task {
            _ = await net.respondProximity(
                senderId: proximity.sender_id,
                action: action,
                actionType: proximity.action_type,
                outingId: proximity.outing_id
            )
            await MainActor.run {
                if action == "accept" {
                    HapticFeedbackEngine.success()
                }
                net.incomingProximity = nil
                onDismiss()
            }
        }
    }
}
