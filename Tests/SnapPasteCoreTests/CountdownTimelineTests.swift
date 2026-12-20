import SnapPasteCore
import Testing

@Suite("CountdownTimeline")
struct CountdownTimelineTests {
  @Test("progress runs from 0 to 1 and clamps out-of-range values")
  func progress() {
    let timeline = CountdownTimeline(duration: 2)
    #expect(timeline.progress(remaining: 2) == 0)
    #expect(timeline.progress(remaining: 1.5) == 0.25)
    #expect(timeline.progress(remaining: 1) == 0.5)
    #expect(timeline.progress(remaining: 0) == 1)
    #expect(timeline.progress(remaining: -1) == 1)
    #expect(timeline.progress(remaining: 5) == 0)
    #expect(CountdownTimeline(duration: 0).progress(remaining: 0) == 1)
    #expect(CountdownTimeline(duration: -3).progress(remaining: -3) == 1)
  }

  @Test("label renders one decimal and clamps negatives")
  func label() {
    let timeline = CountdownTimeline(duration: 3)
    #expect(timeline.label(remaining: 1.5) == "1.5s")
    #expect(timeline.label(remaining: 0.04) == "0.0s")
    #expect(timeline.label(remaining: -2) == "0.0s")
    #expect(timeline.label(remaining: 9) == "3.0s")
    #expect(CountdownTimeline(duration: 0).label(remaining: 5) == "0.0s")
  }

  @Test("seeded property: progress is monotonic and bounded across 100 random values")
  func monotonicProperty() {
    var rng = SeededRNG(seed: 99)
    for _ in 0..<100 {
      let duration = Double.random(in: 0.05...5, using: &rng)
      let timeline = CountdownTimeline(duration: duration)
      let remaining = Double.random(in: -1...(duration + 1), using: &rng)
      let smallerRemaining = remaining - Double.random(in: 0...0.2, using: &rng)
      let progress = timeline.progress(remaining: remaining)
      #expect(progress >= 0 && progress <= 1)
      #expect(timeline.progress(remaining: smallerRemaining) >= progress - 1e-12)
    }
  }
}
