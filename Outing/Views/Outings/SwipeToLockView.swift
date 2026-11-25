import SwiftUI

struct SwipeToLockView: View {
    let topCardName: String
    let onLocked: () -> Void
    
    @State private var dragOffset: CGFloat = 0
    @State private var isLocked = false
    @State private var isDragging = false
    
    private let knobSize: CGFloat = 52
    private let trackHeight: CGFloat = 60
    
    var body: some View {
        GeometryReader { geo in
            let maxDrag = max(geo.size.width - knobSize - 8, 1)
            
            ZStack(alignment: .leading) {
                // Background Track
                RoundedRectangle(cornerRadius: 30)
                    .fill(Color(hex: "1F1F24"))
                    .overlay(
                        RoundedRectangle(cornerRadius: 30)
                            .stroke(
                                LinearGradient(
                                    colors: [OutingTheme.brandOrange.opacity(0.6), Color.clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                lineWidth: 1.5
                            )
                    )
                
                // Active Fill Track (Orange gradient reveals as you drag)
                RoundedRectangle(cornerRadius: 30)
                    .fill(
                        LinearGradient(
                            colors: [OutingTheme.brandOrange.opacity(0.3), OutingTheme.brandOrange.opacity(0.6)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(knobSize + 8, dragOffset + knobSize + 4))
                
                // Track Label / Instruction
                HStack {
                    Spacer()
                    if isLocked {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("Locked: \(topCardName)")
                                .font(.subheadline.bold())
                                .foregroundColor(.white)
                        }
                    } else {
                        HStack(spacing: 6) {
                            Text("Swipe to Lock Winner")
                                .font(.subheadline.bold())
                                .foregroundColor(Color.white.opacity(0.9))
                            Image(systemName: "chevron.right.2")
                                .font(.caption.bold())
                                .foregroundColor(OutingTheme.brandOrange)
                        }
                        .offset(x: min(dragOffset * 0.2, 20))
                    }
                    Spacer()
                }
                
                // Draggable Lock Knob
                HStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: isLocked ? [Color.green, Color.teal] : [OutingTheme.brandOrange, Color(hex: "FF8F6B")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: knobSize, height: knobSize)
                        .overlay(
                            Image(systemName: isLocked ? "lock.fill" : "lock.open.fill")
                                .font(.title3.bold())
                                .foregroundColor(.white)
                        )
                        .shadow(color: OutingTheme.brandOrange.opacity(0.4), radius: 6, x: 0, y: 3)
                        .offset(x: dragOffset + 4)
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    guard !isLocked else { return }
                                    isDragging = true
                                    let newOffset = value.translation.width
                                    if newOffset > 0 {
                                        dragOffset = min(newOffset, maxDrag)
                                        // Gentle tick haptic as user approaches lock zone
                                        if dragOffset > maxDrag * 0.75 {
                                            let impact = UIImpactFeedbackGenerator(style: .medium)
                                            impact.impactOccurred()
                                        }
                                    }
                                }
                                .onEnded { _ in
                                    guard !isLocked else { return }
                                    isDragging = false
                                    if dragOffset >= maxDrag * 0.85 {
                                        // Success Lock!
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                            dragOffset = maxDrag
                                            isLocked = true
                                        }
                                        let generator = UINotificationFeedbackGenerator()
                                        generator.notificationOccurred(.success)
                                        onLocked()
                                    } else {
                                        // Snap back
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                                            dragOffset = 0
                                        }
                                    }
                                }
                        )
                    Spacer()
                }
            }
        }
        .frame(height: trackHeight)
        .padding(.horizontal)
    }
}
