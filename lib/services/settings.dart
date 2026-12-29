import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Settings extends ChangeNotifier {
  Settings(this._saved);

  final SharedPreferences _saved;

  String get personName => _saved.getString('personName') ?? '';
  set personName(String value) => _save('personName', value.trim());

  /// Who gets the reports. The Zap reads this mailbox.
  String get reportEmail => _saved.getString('reportEmail') ?? '';
  set reportEmail(String value) => _save('reportEmail', value.trim());

  /// The language spoken to the app: es or en.
  String get dictationLanguage => _saved.getString('dictationLanguage') ?? 'es';
  set dictationLanguage(String value) => _save('dictationLanguage', value);

  /// Whether what is said in Spanish goes out in English. Keeps the last choice.
  bool get reportInEnglish => _saved.getBool('reportInEnglish') ?? true;
  set reportInEnglish(bool value) {
    _saved.setBool('reportInEnglish', value);
    notifyListeners();
  }

  /// Names and words that the dictation should expect, as the person wrote them.
  String get ownWords => _saved.getString('ownWords') ?? '';
  set ownWords(String value) => _save('ownWords', value.trim());

  bool get isReady => personName.isNotEmpty && reportEmail.contains('@');

  void _save(String key, String value) {
    _saved.setString(key, value);
    notifyListeners();
  }
}
