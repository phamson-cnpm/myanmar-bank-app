// Run once, in the folder of the app:  dart tool/setup.dart com.yourname
// Makes the ios/ and android/ folders with your own Flutter, then adds the permissions the app needs.
// The name is the start of the app's id. Apple refuses an id that someone else has taken, such as com.example.
import 'dart:io';

Future<void> main(List<String> args) async {
  final win = Platform.isWindows, org = args.isEmpty ? 'com.example' : args.first;
  if (!RegExp(r'^[a-z][a-z0-9]*(\.[a-z][a-z0-9]*)+$').hasMatch(org)) {
    stderr.writeln('"$org" cannot start an app id. Small letters and digits with a dot, for example: com.yourname');
    exit(1);
  }
  Future<void> run(List<String> args) async {
    stdout.writeln('> flutter ${args.join(' ')}');
    try {
      final p = await Process.start('flutter', args, runInShell: win, mode: ProcessStartMode.inheritStdio);
      if (await p.exitCode != 0) exit(1);
    } on ProcessException {
      stderr.writeln('Flutter was not found. Install it, open a new terminal, and check with: flutter --version');
      exit(1);
    }
  }

  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Run this in the folder that holds pubspec.yaml.');
    exit(1);
  }
  if (args.isNotEmpty && (Directory('ios').existsSync() || Directory('android').existsSync())) {
    stdout.writeln('ios/ and android/ are there already and keep their app id. Delete both to use $org.');
  }
  final hadTest = File('test/widget_test.dart').existsSync();
  await run(['create', '--platforms=ios,android', '--org', org, '--project-name', 'myanmar_bank', '.']);
  // The sample test of Flutter is about its counter app.
  if (!hadTest && File('test/widget_test.dart').existsSync()) File('test/widget_test.dart').deleteSync();

  change('ios/Runner/Info.plist', plist);
  change('android/app/src/main/AndroidManifest.xml', manifest);
  if (win) change('android/gradle.properties', gradle);
  for (final f in Directory('android/app/src/main').listSync(recursive: true).whereType<File>()) {
    final p = f.path.replaceAll(r'\', '/');
    if (p.endsWith('/MainActivity.kt') || p.endsWith('/MainActivity.java')) change(f.path, activity);
    if (p.contains('/values') && p.endsWith('/styles.xml')) change(f.path, styles);
  }
  await run(['pub', 'get']);
  stdout.writeln('\nReady. Try it without a server first:\n  flutter run --release --dart-define=DEMO=true');
}

void change(String path, String Function(String) f) {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Not found: $path. See README.md, "By hand".');
    return;
  }
  final before = file.readAsStringSync(), after = f(before);
  if (after != before) file.writeAsStringSync(after);
  stdout.writeln('${after == before ? 'unchanged' : 'changed  '} $path');
}

/// The words that iPhone shows when it asks for the camera and for Face ID.
String plist(String s) {
  const words = {
    'NSCameraUsageDescription': 'The camera takes photos of your NRC card and scans your face to check who you are.',
    'NSFaceIDUsageDescription': 'Face ID opens the app without typing your PIN.',
    'NSPhotoLibraryUsageDescription': 'You choose a photo with a QR code to send money. Other photos stay private.',
    // The camera plugin can record sound, so Apple asks for this line. The app records without sound and never asks.
    'NSMicrophoneUsageDescription': 'The face scan is recorded without sound. The microphone is not used.',
  };
  final add = [
    for (final e in words.entries)
      if (!s.contains(e.key)) '\t<key>${e.key}</key>\n\t<string>${e.value}</string>\n',
  ].join();
  return add.isEmpty ? s : s.replaceFirst(RegExp(r'<dict>\r?\n'), '<dict>\n$add');
}

String manifest(String s) {
  final add = [
    for (final p in ['INTERNET', 'CAMERA', 'USE_BIOMETRIC'])
      if (!s.contains('android.permission.$p"')) '    <uses-permission android:name="android.permission.$p"/>\n',
  ].join();
  if (add.isNotEmpty) {
    s = s.replaceFirstMapped(RegExp(r'<manifest[^>]*>\r?\n'), (m) => '${m[0]}$add');
  }
  // Tokens must not leave the phone in a backup.
  if (!s.contains('android:allowBackup'))
    s = s.replaceFirst('<application', '<application\n        android:allowBackup="false"');
  return s;
}

/// On Windows the build stops with "this and base files have different roots" when the app and the packages of Flutter
/// are on different drives. The app has one Kotlin file, so compiling it in full each time costs nothing.
String gradle(String s) =>
    s.contains('kotlin.incremental=') ? s : '$s${s.isEmpty || s.endsWith('\n') ? '' : '\n'}kotlin.incremental=false\n';

/// The fingerprint window needs this kind of activity.
String activity(String s) =>
    s.contains('FlutterFragmentActivity') ? s : s.replaceAll('FlutterActivity', 'FlutterFragmentActivity');

/// Without it the fingerprint window crashes on Android 8 and older.
String styles(String s) => s.replaceFirstMapped(
  RegExp(r'(<style name="LaunchTheme" parent=")[^"]*(")'),
  (m) => '${m[1]}Theme.AppCompat.DayNight${m[2]}',
);
