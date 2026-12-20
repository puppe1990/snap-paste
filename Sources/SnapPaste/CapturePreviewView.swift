import SnapPasteCore
import SwiftUI

struct CapturePreviewView: View {
  @ObservedObject var controller: CaptureController

  var body: some View {
    VStack(spacing: 0) {
      CameraPreviewView(session: controller.previewSession)
        .frame(width: 400, height: 224)
        .clipped()
      footer
    }
    .frame(width: 400, height: 280)
    .background(Color(red: 0.07, green: 0.07, blue: 0.09))
    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
    )
  }

  private var footer: some View {
    HStack(spacing: 10) {
      indicator
      Text(statusText)
        .font(.system(size: 13, weight: .semibold, design: .rounded))
        .foregroundStyle(.white.opacity(0.92))
      Spacer(minLength: 8)
      Text("\(controller.settings.shortcut.displayString) snaps now")
        .font(.system(size: 11, weight: .medium, design: .rounded))
        .foregroundStyle(.white.opacity(0.45))
    }
    .padding(.horizontal, 14)
    .frame(height: 56)
  }

  @ViewBuilder
  private var indicator: some View {
    switch controller.phase {
    case .countdown(let remaining):
      ring(remaining: remaining)
    case .warming, .capturing:
      ProgressView()
        .controlSize(.small)
        .tint(.white)
        .frame(width: 18, height: 18)
    case .idle:
      EmptyView()
    }
  }

  private func ring(remaining: TimeInterval) -> some View {
    let progress = CountdownTimeline(duration: controller.settings.countdown)
      .progress(remaining: remaining)
    return ZStack {
      Circle()
        .stroke(Color.white.opacity(0.18), lineWidth: 3)
      Circle()
        .trim(from: 0, to: progress)
        .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        .rotationEffect(.degrees(-90))
    }
    .frame(width: 18, height: 18)
  }

  private var statusText: String {
    switch controller.phase {
    case .warming:
      return "Starting camera…"
    case .countdown(let remaining):
      let timeline = CountdownTimeline(duration: controller.settings.countdown)
      return "Snapping in \(timeline.label(remaining: remaining))"
    case .capturing:
      return "Snapping…"
    case .idle:
      return ""
    }
  }
}
