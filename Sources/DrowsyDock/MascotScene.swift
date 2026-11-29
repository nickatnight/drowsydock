import DockOverlayKit
import DrowsyDockCore
import SpriteKit

/// The SpriteKit scene that holds the cat.
@MainActor
final class MascotScene: SKScene, HostedScene {
  static let oneShotFramesPerSecond = 30
  static let loopFramesPerSecond = 12

  weak var host: SceneHostView?

  private let cat = CatRenderer()
  private(set) var director = AnimationDirector()
  private var facing = DockPerch.Facing.left
  private var isActive = false
  private var isQuiet = false
  private var isPlayingGestureOrLoop = false
  private var nextGesture: Task<Void, Never>?
  // Bumped whenever running work stops. SpriteKit can deliver a completion after its action was
  // removed, and a sleeping task can wake after it was cancelled, so each checks this first.
  private var generation = 0
  private let clock: any Clock<Duration>
  private var generator: any RandomNumberGenerator

  init(
    clock: any Clock<Duration> = ContinuousClock(),
    generator: any RandomNumberGenerator = SystemRandomNumberGenerator()
  ) {
    self.clock = clock
    self.generator = generator
    super.init(size: CatRenderer.canvasSize)
    backgroundColor = .clear
    anchorPoint = .zero
    scaleMode = .fill
    cat.face(facing)
    addChild(cat.node)
  }

  required init?(coder: NSCoder) {
    nil
  }

  func show(_ mood: MascotMood, facing: DockPerch.Facing?, animated: Bool = true) {
    if let facing, facing != self.facing {
      self.facing = facing
      cat.face(facing)
      redraw()
    }
    // A resync after sleep jumps, as a hidden cat does: nobody watched the battery change.
    if isActive, animated {
      if let step = director.request(mood, quietHours: isQuiet) {
        perform(step)
      }
    } else if mood != director.target {
      perform(director.jump(to: mood))
    }
  }

  /// Runs animations while the cat is visible. While it is hidden or faded out, any animation
  /// jumps to its end, ambient behaviour stops and the view pauses.
  func setActive(_ isActive: Bool) {
    guard isActive != self.isActive else { return }
    self.isActive = isActive
    updatePlayback()
  }

  /// In quiet hours the cat holds its pose: changes cut, and nothing plays between them.
  func setQuiet(_ isQuiet: Bool) {
    guard isQuiet != self.isQuiet else { return }
    self.isQuiet = isQuiet
    updatePlayback()
  }

  var needsAnotherFrame: Bool {
    isPlayingGestureOrLoop || director.isAnimating
  }

  // MARK: - Playback

  // Stops or starts what plays to match `isActive` and `isQuiet`, whichever changed. Hiding the
  // cat stops a loop without its pose's "z"s, so a cat that may not move gets its whole pose back.
  private func updatePlayback() {
    if !isActive {
      if director.isAnimating, let target = director.target {
        perform(director.jump(to: target))
      }
      stopEverything(before: nil)
      host?.isPaused = true
    } else if isQuiet, let target = director.target {
      perform(director.jump(to: target))
    } else {
      redraw()
      startAmbient()
    }
  }

  // MARK: - Transitions

  private func perform(_ step: AnimationDirector.Step) {
    stopEverything(before: step.animation)
    let pose = MascotPose(for: step.target.settledState)
    guard let animation = step.animation else {
      cat.apply(pose)
      redraw()
      startAmbient()
      return
    }
    run(atFramesPerSecond: Self.oneShotFramesPerSecond)
    let generation = self.generation
    cat.play(animation, to: pose) { [weak self] in
      guard let self, self.generation == generation else { return }
      animationFinished()
    }
  }

  private func animationFinished() {
    if let next = director.finishAnimation(quietHours: isQuiet) {
      perform(next)
    } else {
      redraw()
      startAmbient()
    }
  }

  // MARK: - Ambient behaviour

  private func startAmbient() {
    nextGesture?.cancel()
    nextGesture = nil
    guard isActive, !director.isAnimating, case .drowsiness(let state) = director.shown else {
      return
    }
    switch AmbientSchedule.next(for: state, quietHours: isQuiet, using: &generator) {
    case .oneShot(let gesture, let pause):
      nextGesture = Task { [weak self, generation, clock] in
        guard (try? await clock.sleep(for: pause)) != nil, !Task.isCancelled else { return }
        guard let self, self.generation == generation else { return }
        play(gesture)
      }
    case .loop(let loop):
      isPlayingGestureOrLoop = true
      cat.loop(loop)
      run(atFramesPerSecond: Self.loopFramesPerSecond)
    case .hold:
      break
    }
  }

  private func play(_ gesture: AmbientGesture) {
    guard isActive, !director.isAnimating, !isPlayingGestureOrLoop else { return }
    isPlayingGestureOrLoop = true
    run(atFramesPerSecond: Self.oneShotFramesPerSecond)
    let generation = self.generation
    cat.play(gesture) { [weak self] in
      guard let self, self.generation == generation else { return }
      isPlayingGestureOrLoop = false
      redraw()
      startAmbient()
    }
  }

  private func stopEverything(before next: MascotAnimation?) {
    generation += 1
    nextGesture?.cancel()
    nextGesture = nil
    isPlayingGestureOrLoop = false
    cat.stopAnimations(before: next)
  }

  private func redraw() {
    host?.isPaused = false
  }

  private func run(atFramesPerSecond rate: Int) {
    host?.framesPerSecond = rate
    host?.isPaused = false
  }
}
