// Platform klasörlerini (android, ios) oluşturur ve uygulamaya göre ayarlar.
// Kullanım: dart run tool/kurulum.dart
import 'dart:io';

Future<void> main() async {
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Bu komutu projenin ana klasöründe çalıştır.');
    exit(1);
  }

  stdout.writeln('Android ve iOS klasörleri oluşturuluyor...');
  await _run('flutter', [
    'create',
    '--platforms=android,ios',
    '--org=com.parla',
    '--project-name=parla',
    '.',
  ]);

  _removeTemplateTest();
  _patchManifest();
  _patchInfoPlist();
  _copyIcons();
  await _run('flutter', ['pub', 'get']);

  stdout.writeln(
    '\nHazır. Telefonu bağla ya da emülatörü aç, sonra: flutter run',
  );
}

Future<void> _run(String command, List<String> args) async {
  final process = await Process.start(
    command,
    args,
    runInShell: true,
    mode: ProcessStartMode.inheritStdio,
  );
  final code = await process.exitCode;
  if (code != 0) {
    stderr.writeln('"$command ${args.join(' ')}" başarısız oldu.');
    exit(code);
  }
}

/// flutter create, örnek sayaç uygulamasının testini ekler; burada işe yaramaz.
void _removeTemplateTest() {
  final file = File('test/widget_test.dart');
  if (file.existsSync() && file.readAsStringSync().contains('MyApp')) {
    file.deleteSync();
  }
}

void _patchManifest() {
  final file = File('android/app/src/main/AndroidManifest.xml');
  file.writeAsStringSync(patchManifest(file.readAsStringSync()));
}

/// İnternet ve mikrofon izni, Android 11+ için ses ve konuşma tanıma erişimi.
String patchManifest(String xml) {
  if (!xml.contains('android.permission.INTERNET')) {
    xml = xml.replaceFirst(
      RegExp(r'\s*<application'),
      '\n    <uses-permission android:name="android.permission.INTERNET"/>\n'
      '    <application',
    );
  }
  if (!xml.contains('android.permission.RECORD_AUDIO')) {
    xml = xml.replaceFirst(
      RegExp(r'\s*<application'),
      '\n    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n'
      '    <application',
    );
  }
  if (!xml.contains('android.speech.RecognitionService')) {
    xml = xml.replaceFirst(
      '<queries>',
      '<queries>\n'
          '        <intent>\n'
          '            <action android:name="android.speech.RecognitionService"/>\n'
          '        </intent>',
    );
  }
  if (!xml.contains('android.intent.action.TTS_SERVICE')) {
    xml = xml.replaceFirst(
      '<queries>',
      '<queries>\n'
          '        <intent>\n'
          '            <action android:name="android.intent.action.TTS_SERVICE"/>\n'
          '        </intent>',
    );
  }
  return xml.replaceFirst(
    RegExp('android:label="[^"]*"'),
    'android:label="Parla"',
  );
}

void _patchInfoPlist() {
  final file = File('ios/Runner/Info.plist');
  if (!file.existsSync()) return;
  file.writeAsStringSync(patchInfoPlist(file.readAsStringSync()));
}

/// Uygulama adı ile mikrofon ve konuşma tanıma izin metinleri.
String patchInfoPlist(String plist) {
  plist = plist.replaceFirst(
    RegExp(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*'),
    '<key>CFBundleDisplayName</key>\n\t<string>Parla',
  );
  const texts = {
    'NSMicrophoneUsageDescription':
        'Stella ile konuşman ve mülakat cevaplarını sesli vermen için.',
    'NSSpeechRecognitionUsageDescription':
        'Söylediklerini yazıya çevirmek için.',
  };
  for (final MapEntry(:key, :value) in texts.entries) {
    if (plist.contains(key)) continue;
    plist = plist.replaceFirst(
      '<dict>',
      '<dict>\n\t<key>$key</key>\n\t<string>$value</string>',
    );
  }
  return plist;
}

void _copyIcons() {
  void copyInto(String from, String to) {
    final source = Directory(from);
    if (!source.existsSync() || !Directory(to).existsSync()) return;
    for (final f in source.listSync(recursive: true).whereType<File>()) {
      final relative = f.path
          .substring(source.path.length + 1)
          .replaceAll(r'\', '/');
      final target = File('$to/$relative');
      target.parent.createSync(recursive: true);
      f.copySync(target.path);
    }
  }

  copyInto('tool/icons/android', 'android/app/src/main/res');
  copyInto('tool/icons/ios', 'ios/Runner/Assets.xcassets/AppIcon.appiconset');
}
