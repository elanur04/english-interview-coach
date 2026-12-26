import 'package:shared_preferences/shared_preferences.dart';

/// Uygulama durumunun tek bir JSON metni olarak saklandığı yer.
abstract class Storage {
  Future<String?> read();
  Future<void> write(String value);
}

class PreferencesStorage implements Storage {
  static const _key = 'parla_state_v1';
  final _prefs = SharedPreferencesAsync();

  @override
  Future<String?> read() => _prefs.getString(_key);

  @override
  Future<void> write(String value) => _prefs.setString(_key, value);
}

/// Testlerde kullanılan, kalıcı olmayan depo.
class MemoryStorage implements Storage {
  MemoryStorage([this.value]);
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;
}
