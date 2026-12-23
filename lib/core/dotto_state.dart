/// High-level robot states used by the controller for arbitration.
enum DottoState {
  boot,
  neutral,
  loved,
  happy,
  surprised,
  dizzy,
  sleepy,
  ko,
}

/// Visual expression patterns. The controller maps states/events to these.
enum DottoExpression {
  neutral,
  loved,
  happy,
  laugh,
  wink,
  surprised,
  sad,
  angry,
  dizzy,
  sleepy,
  scared,
  ko,
}

enum DottoEvent {
  bootTap,
  poke,
  doubleTapLove,
  petStart,
  petting,
  petEnd,
  shake,
  violentShake,
  extremeTilt,
  tiltLevel,
  faceDown,
  faceUp,
  idleTimeout,
  randomReaction,
  wake,
  appPaused,
  appResumed,
  koFinished,
}

enum DottoPriority {
  suspend,
  ko,
  faceDownSleep,
  activePetting,
  doubleTapLove,
  shake,
  poke,
  tiltReaction,
  randomIdle,
  ambient,
}

extension DottoStateX on DottoState {
  DottoExpression get defaultExpression {
    switch (this) {
      case DottoState.boot:
      case DottoState.neutral:
        return DottoExpression.neutral;
      case DottoState.loved:
        return DottoExpression.loved;
      case DottoState.happy:
        return DottoExpression.happy;
      case DottoState.surprised:
        return DottoExpression.surprised;
      case DottoState.dizzy:
        return DottoExpression.dizzy;
      case DottoState.sleepy:
        return DottoExpression.sleepy;
      case DottoState.ko:
        return DottoExpression.ko;
    }
  }
}
