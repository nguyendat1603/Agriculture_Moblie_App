import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Visual particle categories emitted along tab swipes and tab transitions.
enum SwipeParticleKind {
  emeraldLeaf,
  mintLeaf,
  limeLeaf,
  strawberry,
  cherryTomato,
  citrus,
  blossom,
  sproutBud,
  goldFirefly,
  emeraldFirefly,
  lightSparkle,
}

/// Controller driving the 60fps [TabSwipeParticleOverlay].
///
/// Feed live horizontal drag deltas with [emitDragDelta] and emit celebratory
/// directional bursts on tab changes with [emitTabSwitchBurst].
class TabSwipeParticleController {
  _TabSwipeParticleOverlayState? _state;

  void _attach(_TabSwipeParticleOverlayState state) {
    _state = state;
  }

  void _detach(_TabSwipeParticleOverlayState state) {
    if (_state == state) {
      _state = null;
    }
  }

  /// Spawns particles proportionally to live horizontal swipe distance/velocity.
  ///
  /// [deltaX] is horizontal screen-space movement in logical pixels:
  /// positive values travel left-to-right; negative values travel right-to-left.
  /// [pointerYFraction] optionally focuses spawning near the finger's vertical
  /// coordinate (`0.0` top .. `1.0` bottom).
  void emitDragDelta({
    required double deltaX,
    double? pointerYFraction,
    double velocity = 0.0,
  }) {
    _state?._handleDragDelta(
      deltaX: deltaX,
      pointerYFraction: pointerYFraction,
      velocity: velocity,
    );
  }

  /// Emits a graceful directional burst of leaves, mini fruits/blossoms,
  /// and glowing fireflies when switching tabs.
  ///
  /// [direction] should be `-1` (breeze sweeping right-to-left, e.g. advancing
  /// to a higher tab index) or `+1` (breeze sweeping left-to-right, e.g. going
  /// to a lower tab index).
  /// [dockOriginXFraction] optionally spawns rising dock sparks from the tapped
  /// bottom-navigation slot (`0.0` .. `1.0`).
  void emitTabSwitchBurst({
    required int direction,
    double? dockOriginXFraction,
    double intensity = 1.0,
  }) {
    _state?._handleTabSwitchBurst(
      direction: direction >= 0 ? 1 : -1,
      dockOriginXFraction: dockOriginXFraction,
      intensity: intensity,
    );
  }

  /// Immediately clears all active particles and pauses the animation ticker.
  void clear() {
    _state?._clearAll();
  }

  /// Active particle count, exposed for testing and diagnostics.
  @visibleForTesting
  int get activeParticleCount => _state?._particles.length ?? 0;

  /// Whether the internal 60fps ticker is currently running (`false` at idle).
  @visibleForTesting
  bool get isTickerActive => _state?._isTickerRunning ?? false;
}

/// Non-interactive full-viewport 60fps particle overlay rendering tumbling
/// 3D-shaded leaves, cute stylized mini fruits & blossoms, and glowing
/// fireflies with curved luminous trails.
///
/// Uses a self-pausing [Ticker] so idle CPU usage is 0% when no particles are
/// alive, and paints via a dedicated repaint [ChangeNotifier] with zero widget
/// tree rebuilds per frame.
class TabSwipeParticleOverlay extends StatefulWidget {
  final TabSwipeParticleController controller;
  final int maxParticles;

  const TabSwipeParticleOverlay({
    super.key,
    required this.controller,
    this.maxParticles = 76,
  });

  @override
  State<TabSwipeParticleOverlay> createState() =>
      _TabSwipeParticleOverlayState();
}

class _TabSwipeParticleOverlayState extends State<TabSwipeParticleOverlay>
    with SingleTickerProviderStateMixin {
  final List<_SwipeParticle> _particles = <_SwipeParticle>[];
  final math.Random _rng = math.Random();
  final _ParticleRepaintNotifier _repaintNotifier = _ParticleRepaintNotifier();

  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  Size _viewportSize = const Size(390, 844);
  double _dragDistanceAccumulator = 0.0;
  bool _isTickerRunning = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    widget.controller._attach(this);
  }

  @override
  void didUpdateWidget(covariant TabSwipeParticleOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detach(this);
      widget.controller._attach(this);
    }
  }

  @override
  void dispose() {
    widget.controller._detach(this);
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _ticker.dispose();
    _repaintNotifier.dispose();
    super.dispose();
  }

  bool get _animationsDisabled =>
      mounted && (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _ensureTickerRunning() {
    if (_isTickerRunning || !mounted || _particles.isEmpty) return;
    _lastElapsed = Duration.zero;
    _isTickerRunning = true;
    _ticker.start();
  }

  void _stopTickerIfIdle() {
    if (!_isTickerRunning) return;
    if (_particles.isEmpty) {
      _ticker.stop();
      _isTickerRunning = false;
      _lastElapsed = Duration.zero;
      _repaintNotifier.notify();
    }
  }

  void _clearAll() {
    if (_particles.isEmpty && !_isTickerRunning) return;
    _particles.clear();
    _dragDistanceAccumulator = 0.0;
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _isTickerRunning = false;
    _lastElapsed = Duration.zero;
    _repaintNotifier.notify();
  }

  void _handleDragDelta({
    required double deltaX,
    double? pointerYFraction,
    double velocity = 0.0,
  }) {
    if (!mounted || _animationsDisabled) return;
    final absDelta = deltaX.abs();
    if (absDelta < 0.4) return;

    _dragDistanceAccumulator += absDelta;
    const double spawnStepPx = 15.0;
    if (_dragDistanceAccumulator < spawnStepPx) return;

    final int direction = deltaX >= 0 ? 1 : -1;
    final double speedFactor =
        (absDelta / 18.0 + velocity.abs() / 1100.0).clamp(0.45, 2.2);
    final int count =
        (_dragDistanceAccumulator / spawnStepPx).floor().clamp(1, 4);
    _dragDistanceAccumulator = _dragDistanceAccumulator % spawnStepPx;

    final double width = _viewportSize.width > 0 ? _viewportSize.width : 390.0;
    final double height =
        _viewportSize.height > 0 ? _viewportSize.height : 844.0;
    final double focusY =
        ((pointerYFraction ?? (0.28 + _rng.nextDouble() * 0.46))
                .clamp(0.10, 0.88)) *
            height;

    for (int i = 0; i < count; i++) {
      final kind = _pickWeightedKind(preferLightMix: true);
      final double spawnX = direction < 0
          ? width * (0.48 + _rng.nextDouble() * 0.50)
          : width * (0.02 + _rng.nextDouble() * 0.50);
      final double spreadY = (_rng.nextDouble() - 0.5) * height * 0.58;
      final double spawnY =
          (focusY + spreadY).clamp(height * 0.08, height * 0.88);

      _spawnParticle(
        kind: kind,
        x: spawnX,
        y: spawnY,
        direction: direction,
        speedMultiplier: speedFactor * (0.85 + _rng.nextDouble() * 0.45),
        upwardBias: -18.0 - _rng.nextDouble() * 34.0,
      );
    }

    _ensureTickerRunning();
    _repaintNotifier.notify();
  }

  void _handleTabSwitchBurst({
    required int direction,
    double? dockOriginXFraction,
    double intensity = 1.0,
  }) {
    if (!mounted || _animationsDisabled) return;
    final double clampedIntensity = intensity.clamp(0.45, 1.6);
    final double width = _viewportSize.width > 0 ? _viewportSize.width : 390.0;
    final double height =
        _viewportSize.height > 0 ? _viewportSize.height : 844.0;

    // 1. Main sweeping botanical breeze across the viewport.
    final int sweepCount = (18 * clampedIntensity).round().clamp(10, 26);
    for (int i = 0; i < sweepCount; i++) {
      final SwipeParticleKind kind = _pickGuaranteedBurstKind(i);
      final double band = i / math.max(1, sweepCount - 1);
      final double spawnX = direction < 0
          ? width * (0.42 + _rng.nextDouble() * 0.58)
          : width * (_rng.nextDouble() * 0.58);
      final double spawnY =
          height * (0.11 + band * 0.72 + (_rng.nextDouble() - 0.5) * 0.09);

      _spawnParticle(
        kind: kind,
        x: spawnX.clamp(8.0, width - 8.0),
        y: spawnY.clamp(height * 0.08, height * 0.90),
        direction: direction,
        speedMultiplier: (0.95 + _rng.nextDouble() * 0.72) * clampedIntensity,
        upwardBias: -24.0 - _rng.nextDouble() * 44.0,
      );
    }

    // 2. Delicate rising fireflies + sprout/leaf sparks from the active dock pill.
    if (dockOriginXFraction != null) {
      final double originX =
          (dockOriginXFraction.clamp(0.08, 0.92)) * width;
      final double originY = (height - 54.0).clamp(height * 0.75, height - 18.0);
      final int dockCount = (6 * clampedIntensity).round().clamp(4, 9);
      for (int i = 0; i < dockCount; i++) {
        final SwipeParticleKind kind;
        if (i % 3 == 0) {
          kind = SwipeParticleKind.goldFirefly;
        } else if (i % 3 == 1) {
          kind = SwipeParticleKind.emeraldFirefly;
        } else {
          kind = i.isEven
              ? SwipeParticleKind.mintLeaf
              : SwipeParticleKind.sproutBud;
        }

        final double fanAngle = (_rng.nextDouble() - 0.5) * 0.95;
        final double speed = 95.0 + _rng.nextDouble() * 110.0;
        final double vx =
            direction * (45.0 + _rng.nextDouble() * 80.0) + math.sin(fanAngle) * speed * 0.5;
        final double vy = -math.cos(fanAngle).abs() * speed - 45.0;

        _addParticle(
          _createParticle(
            kind: kind,
            x: originX + (_rng.nextDouble() - 0.5) * 34.0,
            y: originY + (_rng.nextDouble() - 0.5) * 14.0,
            vx: vx,
            vy: vy,
            scaleBoost: 0.92,
          ),
        );
      }
    }

    _ensureTickerRunning();
    _repaintNotifier.notify();
  }

  /// Guarantees every tab-switch burst contains leaves, fruits/blossoms, and
  /// luminous fireflies/sparkles in balanced harmony.
  SwipeParticleKind _pickGuaranteedBurstKind(int index) {
    switch (index % 9) {
      case 0:
        return SwipeParticleKind.emeraldLeaf;
      case 1:
        return SwipeParticleKind.goldFirefly;
      case 2:
        return SwipeParticleKind.mintLeaf;
      case 3:
        return SwipeParticleKind.emeraldFirefly;
      case 4:
        return _pickFruitOrBlossom();
      case 5:
        return SwipeParticleKind.limeLeaf;
      case 6:
        return SwipeParticleKind.lightSparkle;
      case 7:
        return _rng.nextBool()
            ? SwipeParticleKind.sproutBud
            : SwipeParticleKind.blossom;
      default:
        return _pickWeightedKind(preferLightMix: false);
    }
  }

  SwipeParticleKind _pickFruitOrBlossom() {
    final double r = _rng.nextDouble();
    if (r < 0.28) return SwipeParticleKind.strawberry;
    if (r < 0.52) return SwipeParticleKind.cherryTomato;
    if (r < 0.72) return SwipeParticleKind.citrus;
    if (r < 0.88) return SwipeParticleKind.blossom;
    return SwipeParticleKind.sproutBud;
  }

  SwipeParticleKind _pickWeightedKind({required bool preferLightMix}) {
    final double r = _rng.nextDouble();
    if (preferLightMix) {
      if (r < 0.18) return SwipeParticleKind.emeraldLeaf;
      if (r < 0.32) return SwipeParticleKind.mintLeaf;
      if (r < 0.42) return SwipeParticleKind.limeLeaf;
      if (r < 0.60) return SwipeParticleKind.goldFirefly;
      if (r < 0.74) return SwipeParticleKind.emeraldFirefly;
      if (r < 0.84) return SwipeParticleKind.lightSparkle;
      return _pickFruitOrBlossom();
    }
    if (r < 0.16) return SwipeParticleKind.emeraldLeaf;
    if (r < 0.30) return SwipeParticleKind.mintLeaf;
    if (r < 0.40) return SwipeParticleKind.limeLeaf;
    if (r < 0.57) return SwipeParticleKind.goldFirefly;
    if (r < 0.70) return SwipeParticleKind.emeraldFirefly;
    if (r < 0.79) return SwipeParticleKind.lightSparkle;
    return _pickFruitOrBlossom();
  }

  void _spawnParticle({
    required SwipeParticleKind kind,
    required double x,
    required double y,
    required int direction,
    required double speedMultiplier,
    required double upwardBias,
  }) {
    final bool isFirefly = kind == SwipeParticleKind.goldFirefly ||
        kind == SwipeParticleKind.emeraldFirefly ||
        kind == SwipeParticleKind.lightSparkle;
    final bool isFruit = kind == SwipeParticleKind.strawberry ||
        kind == SwipeParticleKind.cherryTomato ||
        kind == SwipeParticleKind.citrus;

    final double baseHorizontal = isFirefly
        ? (135.0 + _rng.nextDouble() * 140.0)
        : isFruit
            ? (145.0 + _rng.nextDouble() * 125.0)
            : (165.0 + _rng.nextDouble() * 160.0);

    final double vx = direction * baseHorizontal * speedMultiplier;
    final double vy =
        upwardBias + (_rng.nextDouble() - 0.5) * (isFirefly ? 95.0 : 75.0);

    _addParticle(
      _createParticle(
        kind: kind,
        x: x,
        y: y,
        vx: vx,
        vy: vy,
      ),
    );
  }

  _SwipeParticle _createParticle({
    required SwipeParticleKind kind,
    required double x,
    required double y,
    required double vx,
    required double vy,
    double scaleBoost = 1.0,
  }) {
    final bool isFirefly = kind == SwipeParticleKind.goldFirefly ||
        kind == SwipeParticleKind.emeraldFirefly;
    final bool isSparkle = kind == SwipeParticleKind.lightSparkle;
    final bool isFruit = kind == SwipeParticleKind.strawberry ||
        kind == SwipeParticleKind.cherryTomato ||
        kind == SwipeParticleKind.citrus;

    final double baseRadius;
    if (isSparkle) {
      baseRadius = 4.2 + _rng.nextDouble() * 3.2;
    } else if (isFirefly) {
      baseRadius = 4.0 + _rng.nextDouble() * 2.8;
    } else if (isFruit) {
      baseRadius = 7.2 + _rng.nextDouble() * 3.4;
    } else if (kind == SwipeParticleKind.blossom ||
        kind == SwipeParticleKind.sproutBud) {
      baseRadius = 7.4 + _rng.nextDouble() * 3.4;
    } else {
      // Leaves
      baseRadius = 8.4 + _rng.nextDouble() * 5.2;
    }

    final double lifetime = isFirefly
        ? (1.30 + _rng.nextDouble() * 0.70)
        : isSparkle
            ? (0.85 + _rng.nextDouble() * 0.55)
            : (1.10 + _rng.nextDouble() * 0.65);

    final double gravity = isFirefly || isSparkle
        ? (-16.0 - _rng.nextDouble() * 18.0) // Buoyant upward drift
        : isFruit
            ? (46.0 + _rng.nextDouble() * 34.0) // Soft buoyant arc
            : (24.0 + _rng.nextDouble() * 26.0); // Fluttering air-cushion fall

    final double drag = isFirefly
        ? (0.968 + _rng.nextDouble() * 0.014)
        : (0.960 + _rng.nextDouble() * 0.016);

    final double swayAmp = isFirefly
        ? (48.0 + _rng.nextDouble() * 52.0)
        : (32.0 + _rng.nextDouble() * 44.0);

    final double swayFreq = isFirefly
        ? (3.6 + _rng.nextDouble() * 3.2)
        : (2.6 + _rng.nextDouble() * 2.8);

    return _SwipeParticle(
      kind: kind,
      x: x,
      y: y,
      vx: vx,
      vy: vy,
      radius: baseRadius * scaleBoost,
      lifetime: lifetime,
      gravity: gravity,
      drag: drag,
      swayAmp: swayAmp,
      swayFreq: swayFreq,
      phase: _rng.nextDouble() * math.pi * 2.0,
      rotation: _rng.nextDouble() * math.pi * 2.0,
      angularVelocity: (_rng.nextDouble() - 0.5) * (isFruit ? 3.2 : 5.4),
      tiltPhase: _rng.nextDouble() * math.pi * 2.0,
      tiltSpeed: 3.4 + _rng.nextDouble() * 4.8,
      pulseFreq: 5.0 + _rng.nextDouble() * 4.5,
    );
  }

  void _addParticle(_SwipeParticle particle) {
    if (_particles.length >= widget.maxParticles) {
      // Drop the oldest particle so recent gestures always look responsive.
      _particles.removeAt(0);
    }
    _particles.add(particle);
  }

  void _onTick(Duration elapsed) {
    final double dt;
    if (_lastElapsed == Duration.zero) {
      dt = 1.0 / 60.0;
    } else {
      final rawDt = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
      dt = rawDt.clamp(0.001, 0.05);
    }
    _lastElapsed = elapsed;

    final double width = _viewportSize.width > 0 ? _viewportSize.width : 390.0;
    final double height =
        _viewportSize.height > 0 ? _viewportSize.height : 844.0;
    const double cullMargin = 64.0;

    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.age += dt;
      if (p.age >= p.lifetime) {
        _particles.removeAt(i);
        continue;
      }

      // Smooth exponential air drag normalized to 60fps.
      final double dragFactor = math.pow(p.drag, dt * 60.0).toDouble();
      p.vx *= dragFactor;
      p.vy *= dragFactor;

      // Curved organic wind current + buoyancy/gravity.
      final double wave = p.age * p.swayFreq + p.phase;
      p.vy += (p.gravity + math.sin(wave) * p.swayAmp) * dt;
      p.vx += math.cos(wave * 0.72) * (p.swayAmp * 0.42) * dt;

      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rotation += p.angularVelocity * dt;
      p.tiltPhase += p.tiltSpeed * dt;

      // Record curved light trail points for glowing fireflies.
      if (p.hasTrail) {
        p.trailTimer += dt;
        if (p.trailTimer >= 0.016) {
          p.trailTimer = 0.0;
          p.trail.add(Offset(p.x, p.y));
          if (p.trail.length > 9) {
            p.trail.removeAt(0);
          }
        }
      }

      if (p.x < -cullMargin ||
          p.x > width + cullMargin ||
          p.y < -cullMargin ||
          p.y > height + cullMargin) {
        _particles.removeAt(i);
      }
    }

    if (_particles.isEmpty) {
      _stopTickerIfIdle();
    } else {
      _repaintNotifier.notify();
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            if (size.width.isFinite &&
                size.height.isFinite &&
                size.width > 0 &&
                size.height > 0) {
              _viewportSize = size;
            }
            return CustomPaint(
              size: Size.infinite,
              painter: _TabSwipeParticlePainter(
                particles: _particles,
                repaint: _repaintNotifier,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ParticleRepaintNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

class _SwipeParticle {
  final SwipeParticleKind kind;
  double x;
  double y;
  double vx;
  double vy;
  final double radius;
  final double lifetime;
  final double gravity;
  final double drag;
  final double swayAmp;
  final double swayFreq;
  final double phase;
  double rotation;
  final double angularVelocity;
  double tiltPhase;
  final double tiltSpeed;
  final double pulseFreq;

  double age = 0.0;
  double trailTimer = 0.0;
  final List<Offset> trail = <Offset>[];

  _SwipeParticle({
    required this.kind,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.lifetime,
    required this.gravity,
    required this.drag,
    required this.swayAmp,
    required this.swayFreq,
    required this.phase,
    required this.rotation,
    required this.angularVelocity,
    required this.tiltPhase,
    required this.tiltSpeed,
    required this.pulseFreq,
  }) {
    if (hasTrail) {
      trail.add(Offset(x, y));
    }
  }

  bool get hasTrail =>
      kind == SwipeParticleKind.goldFirefly ||
      kind == SwipeParticleKind.emeraldFirefly;

  double get progress => (age / lifetime).clamp(0.0, 1.0);

  /// Smooth fade-in over first 12% and silky ease-out fade over final 38%.
  double get alpha {
    final p = progress;
    if (p < 0.12) {
      final t = p / 0.12;
      return t * t * (3.0 - 2.0 * t);
    }
    if (p > 0.62) {
      final t = (1.0 - p) / 0.38;
      return (t * t * (3.0 - 2.0 * t)).clamp(0.0, 1.0);
    }
    return 1.0;
  }

  /// Gentle pop-in scale and whisper-soft shrink as particle dissolves.
  double get scale {
    final p = progress;
    if (p < 0.16) {
      final t = p / 0.16;
      return 0.55 + 0.52 * Curves.easeOutBack.transform(t).clamp(0.0, 1.15);
    }
    if (p > 0.72) {
      final t = (p - 0.72) / 0.28;
      return 1.07 - 0.25 * t;
    }
    return 1.07;
  }
}

class _TabSwipeParticlePainter extends CustomPainter {
  final List<_SwipeParticle> particles;

  _TabSwipeParticlePainter({
    required this.particles,
    required Listenable repaint,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;

    for (final p in particles) {
      final double a = p.alpha;
      if (a <= 0.01) continue;

      switch (p.kind) {
        case SwipeParticleKind.emeraldLeaf:
          _drawLeaf(
            canvas,
            p,
            a,
            litColor: const Color(0xFF34B36A),
            shadeColor: const Color(0xFF1A5D38),
            veinColor: const Color(0xFFC8F7DC),
            ovate: false,
          );
          break;
        case SwipeParticleKind.mintLeaf:
          _drawLeaf(
            canvas,
            p,
            a,
            litColor: const Color(0xFF6EE7B7),
            shadeColor: const Color(0xFF10B981),
            veinColor: const Color(0xFFECFDF5),
            ovate: true,
          );
          break;
        case SwipeParticleKind.limeLeaf:
          _drawLeaf(
            canvas,
            p,
            a,
            litColor: const Color(0xFFA3E635),
            shadeColor: const Color(0xFF4D7C0F),
            veinColor: const Color(0xFFECFCCB),
            ovate: false,
          );
          break;
        case SwipeParticleKind.strawberry:
          _drawStrawberry(canvas, p, a);
          break;
        case SwipeParticleKind.cherryTomato:
          _drawCherryTomato(canvas, p, a);
          break;
        case SwipeParticleKind.citrus:
          _drawCitrus(canvas, p, a);
          break;
        case SwipeParticleKind.blossom:
          _drawBlossom(canvas, p, a);
          break;
        case SwipeParticleKind.sproutBud:
          _drawSproutBud(canvas, p, a);
          break;
        case SwipeParticleKind.goldFirefly:
          _drawFirefly(
            canvas,
            p,
            a,
            outerColor: const Color(0xFFF59E0B),
            midColor: const Color(0xFFFDE047),
            coreColor: const Color(0xFFFFFBEB),
          );
          break;
        case SwipeParticleKind.emeraldFirefly:
          _drawFirefly(
            canvas,
            p,
            a,
            outerColor: const Color(0xFF10B981),
            midColor: const Color(0xFF5EEAD4),
            coreColor: const Color(0xFFF0FDFA),
          );
          break;
        case SwipeParticleKind.lightSparkle:
          _drawLightSparkle(canvas, p, a);
          break;
      }
    }
  }

  void _drawLeaf(
    Canvas canvas,
    _SwipeParticle p,
    double alpha, {
    required Color litColor,
    required Color shadeColor,
    required Color veinColor,
    required bool ovate,
  }) {
    final double r = p.radius * p.scale;
    final double cosTilt = math.cos(p.tiltPhase);
    final double pitchScaleY = (0.34 + 0.66 * cosTilt.abs()).clamp(0.34, 1.0);
    final double sunGlint = 0.5 + 0.5 * math.sin(p.tiltPhase);
    final double w = ovate ? r * 0.72 : r * 0.54;

    canvas.save();
    canvas.translate(p.x, p.y);
    canvas.rotate(p.rotation);
    canvas.scale(1.0, pitchScaleY);

    final Path leafPath = Path()
      ..moveTo(-r * 0.92, 0.0)
      ..cubicTo(
        -r * 0.45,
        -w * 1.15,
        r * 0.42,
        -w * 0.98,
        r * 1.04,
        -r * 0.04,
      )
      ..cubicTo(
        r * 0.42,
        w * 0.98,
        -r * 0.45,
        w * 1.12,
        -r * 0.92,
        0.0,
      )
      ..close();

    // Soft floating drop shadow for clear contrast on light surfaces.
    canvas.save();
    canvas.translate(1.2, 2.2);
    canvas.drawPath(
      leafPath,
      Paint()
        ..color = const Color(0xFF0E2A1A).withValues(alpha: 0.14 * alpha),
    );
    canvas.restore();

    // 3D two-tone shaded leaf blade.
    final Rect bounds = Rect.fromLTRB(-r, -w, r * 1.05, w);
    final Color topTone = Color.lerp(litColor, Colors.white, 0.16 * sunGlint)!;
    final Paint bladePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          topTone.withValues(alpha: 0.94 * alpha),
          litColor.withValues(alpha: 0.94 * alpha),
          shadeColor.withValues(alpha: 0.96 * alpha),
        ],
        stops: const [0.0, 0.46, 1.0],
      ).createShader(bounds);
    canvas.drawPath(leafPath, bladePaint);

    // Subtle sunlit rim edge.
    canvas.drawPath(
      leafPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = Colors.white.withValues(alpha: (0.28 + 0.25 * sunGlint) * alpha),
    );

    // Tiny curved petiole stem.
    final Path stemPath = Path()
      ..moveTo(-r * 1.24, r * 0.12)
      ..quadraticBezierTo(-r * 1.06, 0.04, -r * 0.88, 0.0);
    canvas.drawPath(
      stemPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..strokeCap = StrokeCap.round
        ..color = shadeColor.withValues(alpha: 0.90 * alpha),
    );

    // Central midrib vein.
    final Path midrib = Path()
      ..moveTo(-r * 0.86, 0.0)
      ..quadraticBezierTo(0.0, -r * 0.06, r * 0.84, -r * 0.03);
    final Paint veinPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05
      ..strokeCap = StrokeCap.round
      ..color = veinColor.withValues(alpha: 0.72 * alpha);
    canvas.drawPath(midrib, veinPaint);

    // Delicate lateral veins.
    final Paint sideVeinPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..strokeCap = StrokeCap.round
      ..color = veinColor.withValues(alpha: 0.48 * alpha);
    for (int i = 0; i < 3; i++) {
      final double t = -0.35 + i * 0.36;
      final double vx0 = r * t;
      final double vy0 = -r * 0.03;
      final double vx1 = vx0 + r * 0.26;
      canvas.drawLine(
        Offset(vx0, vy0),
        Offset(vx1, vy0 - w * 0.48),
        sideVeinPaint,
      );
      canvas.drawLine(
        Offset(vx0, vy0),
        Offset(vx1, vy0 + w * 0.46),
        sideVeinPaint,
      );
    }

    canvas.restore();
  }

  void _drawStrawberry(Canvas canvas, _SwipeParticle p, double alpha) {
    final double r = p.radius * p.scale;

    canvas.save();
    canvas.translate(p.x, p.y);
    canvas.rotate(math.sin(p.rotation) * 0.48);

    final Path berryPath = Path()
      ..moveTo(0.0, -r * 0.74)
      ..cubicTo(r * 0.92, -r * 0.78, r * 0.96, r * 0.14, 0.0, r * 0.96)
      ..cubicTo(-r * 0.96, r * 0.14, -r * 0.92, -r * 0.78, 0.0, -r * 0.74)
      ..close();

    // Soft shadow.
    canvas.save();
    canvas.translate(1.2, 2.0);
    canvas.drawPath(
      berryPath,
      Paint()..color = const Color(0xFF3F0D12).withValues(alpha: 0.16 * alpha),
    );
    canvas.restore();

    // Plump glossy red berry body.
    final Rect bounds = Rect.fromCircle(center: Offset.zero, radius: r);
    canvas.drawPath(
      berryPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFF6B6B).withValues(alpha: 0.96 * alpha),
            const Color(0xFFEF4444).withValues(alpha: 0.96 * alpha),
            const Color(0xFFB91C1C).withValues(alpha: 0.96 * alpha),
          ],
        ).createShader(bounds),
    );

    // Cute pale-gold seeds.
    final Paint seedPaint = Paint()
      ..color = const Color(0xFFFEF08A).withValues(alpha: 0.86 * alpha);
    final List<Offset> seeds = <Offset>[
      Offset(-r * 0.30, -r * 0.12),
      Offset(r * 0.28, -r * 0.10),
      Offset(0.0, r * 0.16),
      Offset(-r * 0.22, r * 0.34),
      Offset(r * 0.22, r * 0.34),
    ];
    for (final s in seeds) {
      canvas.drawCircle(s, r * 0.075, seedPaint);
    }

    // Specular shine dot.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-r * 0.28, -r * 0.32),
        width: r * 0.28,
        height: r * 0.16,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.65 * alpha),
    );

    // Fresh green calyx crown.
    final Path calyx = Path()
      ..moveTo(-r * 0.54, -r * 0.62)
      ..quadraticBezierTo(-r * 0.22, -r * 0.94, 0.0, -r * 0.68)
      ..quadraticBezierTo(r * 0.22, -r * 0.94, r * 0.54, -r * 0.62)
      ..quadraticBezierTo(r * 0.22, -r * 0.54, 0.0, -r * 0.42)
      ..quadraticBezierTo(-r * 0.22, -r * 0.54, -r * 0.54, -r * 0.62)
      ..close();
    canvas.drawPath(
      calyx,
      Paint()..color = const Color(0xFF16A34A).withValues(alpha: 0.96 * alpha),
    );

    canvas.restore();
  }

  void _drawCherryTomato(Canvas canvas, _SwipeParticle p, double alpha) {
    final double r = p.radius * p.scale;

    canvas.save();
    canvas.translate(p.x, p.y);
    canvas.rotate(math.sin(p.rotation) * 0.42);

    final Rect oval = Rect.fromCenter(
      center: Offset(0.0, r * 0.06),
      width: r * 1.82,
      height: r * 1.62,
    );

    // Shadow.
    canvas.drawOval(
      oval.shift(const Offset(1.2, 2.0)),
      Paint()..color = const Color(0xFF3F120D).withValues(alpha: 0.15 * alpha),
    );

    // Glossy scarlet tomato sphere.
    canvas.drawOval(
      oval,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.38),
          radius: 0.95,
          colors: [
            const Color(0xFFFF8A65).withValues(alpha: 0.97 * alpha),
            const Color(0xFFEF4444).withValues(alpha: 0.97 * alpha),
            const Color(0xFFB91C1C).withValues(alpha: 0.97 * alpha),
          ],
        ).createShader(oval),
    );

    // Juicy specular crescent.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-r * 0.34, -r * 0.26),
        width: r * 0.40,
        height: r * 0.22,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.68 * alpha),
    );

    // Star calyx + little stem.
    final Paint calyxPaint = Paint()
      ..color = const Color(0xFF15803D).withValues(alpha: 0.96 * alpha)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0.0, -r * 0.66), Offset(0.0, -r * 0.96), calyxPaint);
    canvas.drawLine(
      Offset(-r * 0.36, -r * 0.56),
      Offset(r * 0.36, -r * 0.56),
      calyxPaint,
    );
    canvas.drawLine(
      Offset(-r * 0.22, -r * 0.72),
      Offset(r * 0.24, -r * 0.44),
      calyxPaint,
    );

    canvas.restore();
  }

  void _drawCitrus(Canvas canvas, _SwipeParticle p, double alpha) {
    final double r = p.radius * p.scale;

    canvas.save();
    canvas.translate(p.x, p.y);
    canvas.rotate(math.sin(p.rotation) * 0.45);

    final Rect orb = Rect.fromCircle(center: Offset(0.0, r * 0.08), radius: r * 0.82);

    // Shadow.
    canvas.drawOval(
      orb.shift(const Offset(1.1, 1.9)),
      Paint()..color = const Color(0xFF451A03).withValues(alpha: 0.14 * alpha),
    );

    // Golden citrus fruit.
    canvas.drawOval(
      orb,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          radius: 0.95,
          colors: [
            const Color(0xFFFEF08A).withValues(alpha: 0.96 * alpha),
            const Color(0xFFF59E0B).withValues(alpha: 0.96 * alpha),
            const Color(0xFFD97706).withValues(alpha: 0.96 * alpha),
          ],
        ).createShader(orb),
    );

    // Shine highlight.
    canvas.drawCircle(
      Offset(-r * 0.28, -r * 0.20),
      r * 0.17,
      Paint()..color = Colors.white.withValues(alpha: 0.62 * alpha),
    );

    // Perky miniature leaf on top.
    final Path tinyLeaf = Path()
      ..moveTo(0.0, -r * 0.68)
      ..quadraticBezierTo(r * 0.38, -r * 1.08, r * 0.66, -r * 0.76)
      ..quadraticBezierTo(r * 0.28, -r * 0.56, 0.0, -r * 0.68)
      ..close();
    canvas.drawPath(
      tinyLeaf,
      Paint()..color = const Color(0xFF22C55E).withValues(alpha: 0.95 * alpha),
    );

    canvas.restore();
  }

  void _drawBlossom(Canvas canvas, _SwipeParticle p, double alpha) {
    final double r = p.radius * p.scale;
    final double pitch = (0.58 + 0.42 * math.cos(p.tiltPhase).abs()).clamp(0.58, 1.0);

    canvas.save();
    canvas.translate(p.x, p.y);
    canvas.rotate(p.rotation);
    canvas.scale(1.0, pitch);

    // Soft halo behind blossom so cream petals pop cleanly on light canvas.
    canvas.drawCircle(
      Offset.zero,
      r * 1.08,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFBBF24).withValues(alpha: 0.22 * alpha),
            const Color(0xFFFBBF24).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 1.08)),
    );

    // Five rounded blossom petals.
    final Paint petalFill = Paint()
      ..color = const Color(0xFFFFFBEB).withValues(alpha: 0.96 * alpha);
    final Paint petalStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = const Color(0xFFF59E0B).withValues(alpha: 0.45 * alpha);

    for (int i = 0; i < 5; i++) {
      final double angle = (i * math.pi * 2.0) / 5.0;
      canvas.save();
      canvas.rotate(angle);
      final Rect petalRect = Rect.fromCenter(
        center: Offset(0.0, -r * 0.50),
        width: r * 0.58,
        height: r * 0.74,
      );
      canvas.drawOval(petalRect, petalFill);
      canvas.drawOval(petalRect, petalStroke);
      canvas.restore();
    }

    // Warm golden pollen center.
    canvas.drawCircle(
      Offset.zero,
      r * 0.30,
      Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.95 * alpha),
    );
    canvas.drawCircle(
      Offset(-r * 0.08, -r * 0.08),
      r * 0.11,
      Paint()..color = const Color(0xFFFEF9C3).withValues(alpha: 0.90 * alpha),
    );

    canvas.restore();
  }

  void _drawSproutBud(Canvas canvas, _SwipeParticle p, double alpha) {
    final double r = p.radius * p.scale;

    canvas.save();
    canvas.translate(p.x, p.y);
    canvas.rotate(math.sin(p.rotation) * 0.50);

    // Tender curved stem.
    final Path stem = Path()
      ..moveTo(0.0, r * 0.86)
      ..quadraticBezierTo(-r * 0.12, r * 0.30, 0.0, -r * 0.10);
    canvas.drawPath(
      stem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF1F5E3B).withValues(alpha: 0.94 * alpha),
    );

    // Left baby leaf.
    final Path leftLeaf = Path()
      ..moveTo(0.0, -r * 0.06)
      ..cubicTo(-r * 0.36, -r * 0.82, -r * 1.06, -r * 0.54, -r * 0.86, -r * 0.06)
      ..cubicTo(-r * 0.62, r * 0.24, -r * 0.22, r * 0.12, 0.0, -r * 0.06)
      ..close();
    canvas.drawPath(
      leftLeaf,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF4ADE80).withValues(alpha: 0.96 * alpha),
            const Color(0xFF1F5E3B).withValues(alpha: 0.96 * alpha),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
    );

    // Right baby leaf (slightly brighter).
    final Path rightLeaf = Path()
      ..moveTo(0.0, -r * 0.08)
      ..cubicTo(r * 0.32, -r * 0.90, r * 1.04, -r * 0.60, r * 0.84, -r * 0.08)
      ..cubicTo(r * 0.60, r * 0.22, r * 0.20, r * 0.12, 0.0, -r * 0.08)
      ..close();
    canvas.drawPath(
      rightLeaf,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            const Color(0xFF86EFAC).withValues(alpha: 0.96 * alpha),
            const Color(0xFF2B8A57).withValues(alpha: 0.96 * alpha),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
    );

    // Tiny morning dewdrop spark at the center notch.
    canvas.drawCircle(
      Offset(0.0, -r * 0.14),
      r * 0.13,
      Paint()..color = const Color(0xFFECFDF5).withValues(alpha: 0.88 * alpha),
    );

    canvas.restore();
  }

  void _drawFirefly(
    Canvas canvas,
    _SwipeParticle p,
    double alpha, {
    required Color outerColor,
    required Color midColor,
    required Color coreColor,
  }) {
    final double pulse =
        0.58 + 0.42 * math.sin(p.age * p.pulseFreq + p.phase);
    final double r = p.radius * p.scale;

    // 1. Delicate curved luminous light trail behind the firefly.
    if (p.trail.length >= 2) {
      final int count = p.trail.length;
      for (int i = 1; i < count; i++) {
        final double frac = i / count;
        final Offset prev = p.trail[i - 1];
        final Offset curr = p.trail[i];

        // Outer glowing trail ribbon.
        canvas.drawLine(
          prev,
          curr,
          Paint()
            ..color = outerColor.withValues(alpha: 0.30 * frac * pulse * alpha)
            ..strokeWidth = (r * 0.95 * frac).clamp(0.7, 5.0)
            ..strokeCap = StrokeCap.round,
        );
        // Inner incandescent filament.
        canvas.drawLine(
          prev,
          curr,
          Paint()
            ..color = midColor.withValues(alpha: 0.62 * frac * pulse * alpha)
            ..strokeWidth = (r * 0.36 * frac).clamp(0.4, 2.2)
            ..strokeCap = StrokeCap.round,
        );
      }

      // Connect last trail sample smoothly to live head position.
      final Offset tailHead = p.trail.last;
      final Offset head = Offset(p.x, p.y);
      canvas.drawLine(
        tailHead,
        head,
        Paint()
          ..color = outerColor.withValues(alpha: 0.34 * pulse * alpha)
          ..strokeWidth = (r * 0.92).clamp(0.8, 5.2)
          ..strokeCap = StrokeCap.round,
      );
    }

    // 2. Soft multi-layer radial luminescence halo (rich contrast on light UI).
    final Offset center = Offset(p.x, p.y);
    final double haloRadius = r * (2.8 + 0.95 * pulse);
    canvas.drawCircle(
      center,
      haloRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            midColor.withValues(alpha: 0.56 * pulse * alpha),
            outerColor.withValues(alpha: 0.32 * pulse * alpha),
            outerColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: haloRadius)),
    );

    // 3. Crisp bright mid aura + incandescent core.
    canvas.drawCircle(
      center,
      r * (0.95 + 0.25 * pulse),
      Paint()..color = outerColor.withValues(alpha: 0.55 * alpha),
    );
    canvas.drawCircle(
      center,
      r * (0.58 + 0.16 * pulse),
      Paint()..color = coreColor.withValues(alpha: 0.98 * alpha),
    );

    // 4. Delicate rotating 4-point star glint.
    _drawFourPointStar(
      canvas,
      center: center,
      outerRadius: r * (1.75 + 0.55 * pulse),
      innerRadius: r * 0.24,
      rotation: p.rotation * 0.35,
      color: coreColor.withValues(alpha: 0.82 * pulse * alpha),
      outlineColor: outerColor.withValues(alpha: 0.36 * pulse * alpha),
    );
  }

  void _drawLightSparkle(Canvas canvas, _SwipeParticle p, double alpha) {
    final double twinkle =
        0.42 + 0.58 * math.sin(p.age * (p.pulseFreq * 1.25) + p.phase).abs();
    final double r = p.radius * p.scale * (0.75 + 0.40 * twinkle);
    final Offset center = Offset(p.x, p.y);

    final bool warmGold = p.phase > math.pi;
    final Color halo =
        warmGold ? const Color(0xFFF59E0B) : const Color(0xFF10B981);
    final Color core =
        warmGold ? const Color(0xFFFFFBEB) : const Color(0xFFECFDF5);

    // Soft glowing mist dot behind the sparkle.
    canvas.drawCircle(
      center,
      r * 2.2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            halo.withValues(alpha: 0.36 * twinkle * alpha),
            halo.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 2.2)),
    );

    _drawFourPointStar(
      canvas,
      center: center,
      outerRadius: r * 1.45,
      innerRadius: r * 0.28,
      rotation: p.rotation * 0.45,
      color: core.withValues(alpha: 0.95 * twinkle * alpha),
      outlineColor: halo.withValues(alpha: 0.55 * twinkle * alpha),
    );
  }

  void _drawFourPointStar(
    Canvas canvas, {
    required Offset center,
    required double outerRadius,
    required double innerRadius,
    required double rotation,
    required Color color,
    required Color outlineColor,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    final Path star = Path();
    for (int i = 0; i < 8; i++) {
      final double angle = (i * math.pi) / 4.0;
      final double rad = i.isEven ? outerRadius : innerRadius;
      final double px = math.cos(angle) * rad;
      final double py = math.sin(angle) * rad;
      if (i == 0) {
        star.moveTo(px, py);
      } else {
        star.lineTo(px, py);
      }
    }
    star.close();

    canvas.drawPath(star, Paint()..color = color);
    canvas.drawPath(
      star,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..color = outlineColor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TabSwipeParticlePainter oldDelegate) =>
      oldDelegate.particles != particles;
}
