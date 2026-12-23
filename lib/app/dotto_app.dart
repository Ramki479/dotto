import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/dotto_controller.dart';
import '../rendering/dotto_painter.dart';

Future<void> bootstrapDottoApp() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  } catch (_) {
    // Keep running; OrientationBuilder gate will still protect portrait.
  }
  try {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  } catch (_) {
    // Immersive mode is best-effort.
  }
}

class DottoApp extends StatelessWidget {
  const DottoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: const Color(0xFF0B1018),
      debugShowCheckedModeBanner: false,
      builder: (context, _) => const DottoHome(),
    );
  }
}

class DottoHome extends StatefulWidget {
  const DottoHome({super.key});

  @override
  State<DottoHome> createState() => _DottoHomeState();
}

class _DottoHomeState extends State<DottoHome> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final DottoController _controller;
  late final AnimationController _portraitAnim;
  bool _wakelockEnabled = false;
  int? _mutePointer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = DottoController();
    _portraitAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
    _controller.start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _portraitAnim.dispose();
    _controller.dispose();
    _disableWakelock();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_handleResumed());
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        unawaited(_handlePaused());
        break;
    }
  }

  Future<void> _handleResumed() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await _controller.onAppResumed();
    if (_controller.booted) {
      await _enableWakelock();
    }
  }

  Future<void> _handlePaused() async {
    await _controller.onAppPaused();
    await _disableWakelock();
  }

  Future<void> _enableWakelock() async {
    if (_wakelockEnabled) return;
    try {
      await WakelockPlus.enable();
      _wakelockEnabled = true;
    } catch (_) {}
  }

  Future<void> _disableWakelock() async {
    if (!_wakelockEnabled) return;
    try {
      await WakelockPlus.disable();
      _wakelockEnabled = false;
    } catch (_) {}
  }

  void _onPointerDown(PointerDownEvent event) {
    final size = context.size ?? MediaQuery.of(context).size;
    final wasBooted = _controller.booted;
    final muteRect = _controller.muteHitRect(size);
    if (muteRect.contains(event.localPosition)) {
      _mutePointer = event.pointer;
      return;
    }
    _mutePointer = null;
    _controller.handlePointerDown(event, size);
    if (!wasBooted && _controller.booted) {
      unawaited(_enableWakelock());
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    final size = context.size ?? MediaQuery.of(context).size;
    if (_mutePointer == event.pointer) return;
    _controller.handlePointerMove(event, size);
  }

  void _onPointerUp(PointerUpEvent event) {
    final size = context.size ?? MediaQuery.of(context).size;
    if (_mutePointer == event.pointer) {
      final muteRect = _controller.muteHitRect(size);
      if (muteRect.contains(event.localPosition)) {
        _controller.toggleMute();
      }
      _mutePointer = null;
      return;
    }
    _controller.handlePointerUp(event, size);
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (_mutePointer == event.pointer) {
      _mutePointer = null;
      return;
    }
    _controller.handlePointerCancel(event);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF0B1018),
      child: OrientationBuilder(
        builder: (context, orientation) {
          if (orientation == Orientation.portrait) {
            return CustomPaint(
              painter: PortraitGatePainter(animation: _portraitAnim),
              child: const SizedBox.expand(),
            );
          }
          return MediaQuery.removePadding(
            context: context,
            removeTop: true,
            removeBottom: true,
            removeLeft: true,
            removeRight: true,
            child: Listener(
              onPointerDown: _onPointerDown,
              onPointerMove: _onPointerMove,
              onPointerUp: _onPointerUp,
              onPointerCancel: _onPointerCancel,
              behavior: HitTestBehavior.opaque,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: DottoPainter(controller: _controller),
                    isComplex: true,
                    willChange: true,
                    child: const SizedBox.expand(),
                  ),
                  // Semantic label for mute button (accessibility). Invisible but tappable area is in painter/gesture.
                  Positioned(
                    top: 8,
                    right: 8,
                    width: 48,
                    height: 48,
                    child: Semantics(
                      button: true,
                      label: _controller.muted ? 'Unmute sound' : 'Mute sound',
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
