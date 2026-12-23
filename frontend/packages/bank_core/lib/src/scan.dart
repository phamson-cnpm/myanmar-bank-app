/// One stretch of the face scan: what the person is told, and for how long.
class ScanCue {
  const ScanCue(this.key, this.length, {this.photo = false, this.move = 0});
  final String key;
  final Duration length;

  /// Take a still at the end of this stretch (photo scans only).
  final bool photo;

  /// Which action this is, counted from 1. 0 for looking straight.
  final int move;
}

/// The video: about a second straight, then each action with a look straight again in between.
/// Well under the 30 seconds that the server takes.
List<ScanCue> videoCues(List<String> actions) => [
  const ScanCue('straight', Duration(milliseconds: 1800)),
  for (final (i, a) in actions.indexed) ...[
    ScanCue(a, const Duration(milliseconds: 2200), move: i + 1),
    const ScanCue('then_straight', Duration(milliseconds: 1400)),
  ],
];

/// The photos: one looking straight, then one for each action, in the order asked.
List<ScanCue> photoCues(List<String> actions) => [
  const ScanCue('straight', Duration(milliseconds: 2000), photo: true),
  for (final (i, a) in actions.indexed)
    ScanCue(a, const Duration(milliseconds: 2400), photo: true, move: i + 1),
];

Duration cueTotal(List<ScanCue> c) =>
    c.fold(Duration.zero, (n, x) => n + x.length);
