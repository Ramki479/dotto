import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

/// Procedural audio engine using SoLoud.
/// All sounds are generated (no external assets).
class DottoAudioEngine {
  DottoAudioEngine();

  SoLoud? _soloud;
  bool _initialized = false;
  bool _initializing = false;
  bool _enabled = true;
  bool _available = false;

  bool get isInitialized => _initialized;
  bool get isEnabled => _enabled;
  bool get isAvailable => _available;

  // Cached sources
  AudioSource? _bootSource;
  AudioSource? _pokeSource;
  AudioSource? _loveSource;
  AudioSource? _dizzySource;
  AudioSource? _koSource;
  AudioSource? _wakeSource;
  AudioSource? _purrSource;

  SoundHandle? _purrHandle;
  bool _purrPlaying = false;

  Future<void> init() async {
    if (_initialized || _initializing) return;
    _initializing = true;
    try {
      _soloud = SoLoud.instance;
      await _soloud!.init();
      _available = true;
      await _prepareSources();
      _initialized = true;
    } catch (_) {
      _available = false;
      _initialized = false;
      // Keep app alive; retry later.
    } finally {
      _initializing = false;
    }
  }

  Future<void> _prepareSources() async {
    final s = _soloud;
    if (s == null) return;
    try {
      _bootSource = await s.loadMem('dotto_boot.wav', _synthTone(freqs: [440, 660, 880], ms: 280, square: true));
      _pokeSource = await s.loadMem('dotto_poke.wav', _synthTone(freqs: [760, 520], ms: 110, square: true));
      _loveSource = await s.loadMem('dotto_love.wav', _synthTone(freqs: [523, 659, 784, 1046], ms: 420, square: true));
      _dizzySource = await s.loadMem('dotto_dizzy.wav', _synthTone(freqs: [520, 420, 320, 220], ms: 360, square: true));
      _koSource = await s.loadMem('dotto_ko.wav', _synthTone(freqs: [280, 180, 100], ms: 320, square: true));
      _wakeSource = await s.loadMem('dotto_wake.wav', _synthTone(freqs: [392, 587, 784], ms: 260, square: false));
      _purrSource = await s.loadMem('dotto_purr.wav', _synthPurr(ms: 800));
    } catch (_) {
      _available = false;
    }
  }

  void toggleMute() {
    _enabled = !_enabled;
    if (!_enabled) {
      unawaitedSafe(stopPurr());
    }
  }

  void setEnabled(bool value) {
    _enabled = value;
    if (!_enabled) unawaitedSafe(stopPurr());
  }

  Future<void> playBoot() => _playOneShot(_bootSource, volume: 0.28);
  Future<void> playPoke() => _playOneShot(_pokeSource, volume: 0.30);
  Future<void> playLove() => _playOneShot(_loveSource, volume: 0.24);
  Future<void> playDizzy() => _playOneShot(_dizzySource, volume: 0.22);
  Future<void> playKo() => _playOneShot(_koSource, volume: 0.26);
  Future<void> playWake() => _playOneShot(_wakeSource, volume: 0.22);

  Future<void> _playOneShot(AudioSource? source, {required double volume}) async {
    if (!_enabled || !_initialized || !_available) return;
    final s = _soloud;
    if (s == null || source == null) return;
    try {
      final handle = await s.play(source, volume: 0.0);
      // Short fade-in/out envelope for softness.
      s.fadeVolume(handle, volume, const Duration(milliseconds: 20));
      final len = s.getLength(source);
      final ms = len.inMilliseconds;
      final holdMs = ms > 60 ? ms - 50 : 40;
      Future<void>.delayed(Duration(milliseconds: holdMs), () {
        try {
          s.fadeVolume(handle, 0.0, const Duration(milliseconds: 45));
        } catch (_) {}
      });
    } catch (_) {
      // Ignore audio errors.
    }
  }

  Future<void> startPurr() async {
    if (!_enabled || !_initialized || !_available || _purrPlaying) return;
    final s = _soloud;
    final src = _purrSource;
    if (s == null || src == null) return;
    try {
      _purrHandle = await s.play(src, volume: 0.0, looping: true);
      _purrPlaying = true;
      s.fadeVolume(_purrHandle!, 0.10, const Duration(milliseconds: 180));
      _startPurrModulation();
    } catch (_) {
      _purrPlaying = false;
      _purrHandle = null;
    }
  }

  Timer? _purrModTimer;
  final math.Random _rng = math.Random();

  void _startPurrModulation() {
    _purrModTimer?.cancel();
    _purrModTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (!_purrPlaying || !_enabled) return;
      final s = _soloud;
      final h = _purrHandle;
      if (s == null || h == null) return;
      try {
        final v = 0.07 + _rng.nextDouble() * 0.03;
        s.setVolume(h, v);
      } catch (_) {}
    });
  }

  Future<void> stopPurr() async {
    _purrModTimer?.cancel();
    _purrModTimer = null;
    final s = _soloud;
    final h = _purrHandle;
    _purrHandle = null;
    _purrPlaying = false;
    if (s == null || h == null) return;
    try {
      s.fadeVolume(h, 0.0, const Duration(milliseconds: 120));
      await Future<void>.delayed(const Duration(milliseconds: 130));
      s.stop(h);
    } catch (_) {}
  }

  Future<void> suspend() async {
    await stopPurr();
  }

  Future<void> dispose() async {
    await stopPurr();
    final s = _soloud;
    if (s != null && _initialized) {
      try {
        for (final src in [_bootSource, _pokeSource, _loveSource, _dizzySource, _koSource, _wakeSource, _purrSource]) {
          if (src != null) {
            await s.disposeSource(src);
          }
        }
        s.deinit();
      } catch (_) {}
    }
    _initialized = false;
    _available = false;
  }

  void unawaitedSafe(Future<void> f) {
    f.catchError((_) {});
  }

  // ---- WAV synthesis (16-bit mono PCM) ----

  Uint8List _synthTone({required List<double> freqs, required int ms, required bool square}) {
    const sampleRate = 22050;
    final totalSamples = (sampleRate * ms / 1000).round();
    final data = Int16List(totalSamples);
    final segLen = math.max(1, totalSamples ~/ math.max(1, freqs.length));
    for (int i = 0; i < totalSamples; i++) {
      final f = freqs[(i ~/ segLen).clamp(0, freqs.length - 1)];
      final t = i / sampleRate;
      final phase = 2 * math.pi * f * t;
      double v;
      if (square) {
        v = math.sin(phase) >= 0 ? 1.0 : -1.0;
      } else {
        v = math.sin(phase);
      }
      // simple envelope
      final attackSamples = (sampleRate * 0.01).round().clamp(1, totalSamples);
      final releaseSamples = (sampleRate * 0.04).round().clamp(1, totalSamples);
      final envAttack = math.min(1.0, i / attackSamples);
      final envRelease = math.min(1.0, (totalSamples - i) / releaseSamples);
      final env = math.min(envAttack, envRelease);
      data[i] = (v * 0.25 * env * 32767).round().clamp(-32768, 32767);
    }
    return _wavWrap(data, sampleRate);
  }

  Uint8List _synthPurr({required int ms}) {
    const sampleRate = 22050;
    final totalSamples = (sampleRate * ms / 1000).round();
    final data = Int16List(totalSamples);
    for (int i = 0; i < totalSamples; i++) {
      final t = i / sampleRate;
      final v = math.sin(2 * math.pi * 95 * t) * 0.6 + math.sin(2 * math.pi * 190 * t) * 0.2;
      final envAttack = math.min(1.0, i / (sampleRate * 0.02));
      final envRelease = math.min(1.0, (totalSamples - i) / (sampleRate * 0.03));
      final env = math.min(envAttack, envRelease);
      data[i] = (v * 0.18 * env * 32767).round().clamp(-32768, 32767);
    }
    return _wavWrap(data, sampleRate);
  }

  Uint8List _wavWrap(Int16List pcm, int sampleRate) {
    final byteData = BytesBuilder();
    final dataLen = pcm.length * 2;
    void writeString(String s) => byteData.add(s.codeUnits);
    void writeU32(int v) {
      final b = ByteData(4)..setUint32(0, v, Endian.little);
      byteData.add(b.buffer.asUint8List());
    }
    void writeU16(int v) {
      final b = ByteData(2)..setUint16(0, v, Endian.little);
      byteData.add(b.buffer.asUint8List());
    }

    writeString('RIFF');
    writeU32(36 + dataLen);
    writeString('WAVE');
    writeString('fmt ');
    writeU32(16);
    writeU16(1); // PCM
    writeU16(1); // mono
    writeU32(sampleRate);
    writeU32(sampleRate * 2);
    writeU16(2);
    writeU16(16);
    writeString('data');
    writeU32(dataLen);
    final bytes = pcm.buffer.asUint8List(pcm.offsetInBytes, dataLen);
    byteData.add(bytes);
    return byteData.toBytes();
  }
}
