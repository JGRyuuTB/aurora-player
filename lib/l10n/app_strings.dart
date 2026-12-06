/// Diccionario multiidioma ligero para los textos principales del reproductor.
class AppStrings {
  const AppStrings._(this.lang);
  final String lang;

  static AppStrings of(String languageCode) {
    final code = languageCode == 'system' ? 'es' : languageCode.split('_').first;
    return AppStrings._(code);
  }

  String _pick(Map<String, String> map) => map[lang] ?? map['es']!;

  String get openFile => _pick({
        'es': 'Abrir archivo',
        'en': 'Open file',
        'pt': 'Abrir arquivo',
        'fr': 'Ouvrir un fichier',
        'de': 'Datei öffnen',
        'it': 'Apri file',
      });

  String get openFolder => _pick({
        'es': 'Abrir carpeta',
        'en': 'Open folder',
        'pt': 'Abrir pasta',
        'fr': 'Ouvrir un dossier',
        'de': 'Ordner öffnen',
        'it': 'Apri cartella',
      });

  String get preferences => _pick({
        'es': 'Preferencias',
        'en': 'Preferences',
        'pt': 'Preferências',
        'fr': 'Préférences',
        'de': 'Einstellungen',
        'it': 'Preferenze',
      });

  String get playlist => _pick({
        'es': 'Lista de reproducción',
        'en': 'Playlist',
        'pt': 'Lista de reprodução',
        'fr': 'Liste de lecture',
        'de': 'Wiedergabeliste',
        'it': 'Scaletta',
      });

  String get recents => _pick({
        'es': 'Recientes',
        'en': 'Recent',
        'pt': 'Recentes',
        'fr': 'Récents',
        'de': 'Zuletzt',
        'it': 'Recenti',
      });

  String get library => _pick({
        'es': 'Biblioteca multimedia',
        'en': 'Media library',
        'pt': 'Biblioteca de mídia',
        'fr': 'Médiathèque',
        'de': 'Mediathek',
        'it': 'Libreria multimediale',
      });
}
