/// The things to do in a face scan, in order: look straight, then what the server asked for.
List<String> scanSteps(List<String> actions) => ['straight', ...actions];

/// How fast a face scan goes. Without a hold, a photo would be taken in the middle of a turn: blurred, and too quick to
/// follow. With these times four steps take about twelve seconds, and one step about two.
class ScanPace {
  const ScanPace({
    this.read = const Duration(milliseconds: 800),
    this.ask = const Duration(milliseconds: 350),
    this.hold = const Duration(milliseconds: 800),
    this.good = const Duration(milliseconds: 700),
  });

  /// No waiting at all, for tests.
  static const none = ScanPace(
    read: Duration.zero,
    ask: Duration.zero,
    hold: Duration.zero,
    good: Duration.zero,
  );

  /// To read what to do, before the first question about it.
  final Duration read;

  /// From one question to the server to the next. It allows 200 a minute.
  final Duration ask;

  /// To stay in the pose once the server has seen it.
  final Duration hold;

  /// To see that the step is done.
  final Duration good;
}
