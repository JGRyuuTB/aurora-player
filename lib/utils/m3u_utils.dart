/// Bandas estándar de ecualizador de 10 bandas (Hz).
const kEqFrequencies = <String>[
  '31', '62', '125', '250', '500', '1k', '2k', '4k', '8k', '16k',
];

const kEqPresets = <String, List<double>>{
  'Plano': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  'Música': [3, 2, 1, 0, -1, 0, 2, 3, 3, 2],
  'Cine': [4, 3, 2, 0, -1, 1, 2, 3, 2, 1],
  'Voz': [-2, -2, 0, 2, 4, 4, 3, 1, 0, -1],
  'Graves': [6, 5, 4, 2, 0, 0, 0, 0, 0, 0],
  'Rock': [4, 3, 1, -1, -2, 0, 2, 3, 4, 4],
  'Pop': [-1, 1, 3, 3, 1, -1, 0, 1, 2, 2],
};

/// Parsea el contenido de una lista `.m3u` / `.m3u8` devolviendo rutas o URLs.
List<String> parseM3uContent(String content, {String? baseDir}) {
  final result = <String>[];
  for (final raw in content.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final uri = Uri.tryParse(line);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https' || uri.scheme == 'rtsp')) {
      result.add(line);
      continue;
    }
    if (uri != null && uri.scheme == 'file') {
      result.add(uri.toFilePath());
      continue;
    }
    final isAbsWindows = RegExp(r'^[A-Za-z]:[\\/]').hasMatch(line);
    if (isAbsWindows || line.startsWith('/') || baseDir == null || baseDir.isEmpty) {
      result.add(line);
    } else {
      // M3U es multiplataforma: normaliza las rutas relativas con '/',
      // independientemente de si el proceso se ejecuta en Windows o Linux.
      final separator = String.fromCharCode(92);
      final normalizedBaseDir = baseDir
          .replaceAll(separator, '/')
          .replaceFirst(RegExp(r'/+
  }
  return result;
}

/// Genera el contenido UTF-8 de una lista `.m3u8` a partir de rutas o URLs.
String buildM3uContent(List<String> paths) {
  final buf = StringBuffer('#EXTM3U\n');
  for (final p in paths) {
    final name = p.split(RegExp(r'[\\/]')).last;
    buf.writeln('#EXTINF:-1,$name');
    buf.writeln(p);
  }
  return buf.toString();
}
), '');
      final normalizedLine = line.replaceAll(separator, '/');
      result.add('$normalizedBaseDir/$normalizedLine');
    }
  }
  return result;
}

/// Genera el contenido UTF-8 de una lista `.m3u8` a partir de rutas o URLs.
String buildM3uContent(List<String> paths) {
  final buf = StringBuffer('#EXTM3U\n');
  for (final p in paths) {
    final name = p.split(RegExp(r'[\\/]')).last;
    buf.writeln('#EXTINF:-1,$name');
    buf.writeln(p);
  }
  return buf.toString();
}
