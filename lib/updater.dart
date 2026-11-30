import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Repositorio de GitHub del que se obtienen las actualizaciones.
const kRepo = 'JGRyuuTB/aurora-player';
const kInstallerAsset = 'XLC-M3-Player-Setup.exe';
const _kUserAgent = 'XLC-M3-Player-Updater';

enum UpdateStatus { idle, checking, upToDate, available, downloading, error }

/// Actualizaciones OTA desde los Releases de GitHub.
class Updater extends ChangeNotifier {
  UpdateStatus status = UpdateStatus.idle;
  String currentVersion = '';
  String? latestVersion;
  String? notes;
  String? assetUrl;
  String? assetSha256;
  int? assetSize;
  String? releaseUrl;
  String? error;
  double progress = 0;

  Future<void> init() async {
    try {
      currentVersion = (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      currentVersion = '0.0.0';
    }
    notifyListeners();
  }

  static List<int> _parse(String v) {
    final clean = v.trim().replaceFirst(RegExp(r'^[vV]'), '').split(RegExp(r'[+-]')).first;
    return clean.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  }

  static bool isNewer(String a, String b) {
    final x = _parse(a);
    final y = _parse(b);
    for (var i = 0; i < 3; i++) {
      final xi = i < x.length ? x[i] : 0;
      final yi = i < y.length ? y[i] : 0;
      if (xi != yi) return xi > yi;
    }
    return false;
  }

  Future<void> check() async {
    if (status == UpdateStatus.checking || status == UpdateStatus.downloading) {
      return;
    }
    if (currentVersion.isEmpty) await init();
    status = UpdateStatus.checking;
    error = null;
    notifyListeners();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(
          Uri.parse('https://api.github.com/repos/$kRepo/releases/latest'));
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', _kUserAgent);
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode == 404) {
        // Aún no hay releases publicados.
        latestVersion = currentVersion;
        status = UpdateStatus.upToDate;
        notifyListeners();
        return;
      }
      if (res.statusCode != 200) {
        throw HttpException('GitHub respondió ${res.statusCode}');
      }
      final json =
          jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
      final tag = (json['tag_name'] as String?) ?? '';
      latestVersion = tag.replaceFirst(RegExp(r'^[vV]'), '');
      notes = (json['body'] as String?)?.trim();
      releaseUrl = json['html_url'] as String?;
      assetUrl = null;
      assetSha256 = null;
      assetSize = null;
      for (final a in (json['assets'] as List? ?? const [])) {
        if (a is Map && a['name'] == kInstallerAsset) {
          assetUrl = a['browser_download_url'] as String?;
          assetSize = a['size'] is int ? a['size'] as int : null;
          final digest = a['digest'] as String?;
          if (digest != null && digest.toLowerCase().startsWith('sha256:')) {
            assetSha256 = digest.substring('sha256:'.length).toLowerCase();
          }
        }
      }
      if (latestVersion!.isNotEmpty && isNewer(latestVersion!, currentVersion)) {
        if (assetUrl == null) {
          error = 'La versión $latestVersion no incluye el instalador.';
          status = UpdateStatus.error;
        } else if (assetSha256 == null) {
          error = 'El Release no publica el SHA-256 del instalador. La actualización se bloqueó por seguridad.';
          status = UpdateStatus.error;
        } else {
          status = UpdateStatus.available;
        }
      } else {
        status = UpdateStatus.upToDate;
      }
    } catch (e) {
      error = 'No se pudo buscar actualizaciones.\n$e';
      status = UpdateStatus.error;
    } finally {
      client.close();
    }
    notifyListeners();
  }

  /// Descarga el instalador (.exe) del Release y lo ejecuta en modo silencioso
  /// (`/S /RUN`): se instala encima de la versión actual y la app se vuelve a
  /// abrir sola. La app se cierra para que el instalador pueda reemplazarla.
  Future<void> downloadAndInstall() async {
    final url = assetUrl;
    if (url == null || status == UpdateStatus.downloading) return;
    status = UpdateStatus.downloading;
    progress = 0;
    error = null;
    notifyListeners();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    File? partialFile;
    try {
      final uri = Uri.parse(url);
      if (uri.scheme != 'https' || uri.host != 'github.com') {
        throw const FormatException('La URL del instalador no es de un origen HTTPS permitido.');
      }
      final expectedHash = assetSha256;
      if (expectedHash == null || !RegExp(r'^[a-f0-9]{64}$').hasMatch(expectedHash)) {
        throw const FormatException(
          'El Release no publica un SHA-256 verificable para el instalador. No se instalará un archivo sin verificar.',
        );
      }
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', _kUserAgent);
      req.headers.set('Accept', 'application/octet-stream');
      final res = await req.close().timeout(const Duration(minutes: 3));
      if (res.statusCode != 200) {
        throw HttpException('Descarga fallida (${res.statusCode})');
      }
      final total = res.contentLength;
      if (assetSize != null && total > 0 && total != assetSize) {
        throw HttpException('El tamaño anunciado por GitHub no coincide con la descarga.');
      }
      final file = File('${Directory.systemTemp.path}\\$kInstallerAsset.part');
      partialFile = file;
      final sink = file.openWrite();
      var got = 0;
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 60))) {
          sink.add(chunk);
          got += chunk.length;
          if (total > 0) {
            progress = got / total;
            notifyListeners();
          }
        }
      } finally {
        await sink.close();
      }
      final downloadedSize = await file.length();
      if (assetSize != null && downloadedSize != assetSize) {
        await file.delete();
        throw HttpException('La descarga está incompleta (tamaño incorrecto).');
      }
      final actualHash = (await file.openRead().transform(sha256).first).toString();
      if (actualHash.toLowerCase() != expectedHash) {
        await file.delete();
        throw const FormatException('La verificación SHA-256 del instalador ha fallado.');
      }
      final installer = File('${Directory.systemTemp.path}\\$kInstallerAsset');
      if (await installer.exists()) await installer.delete();
      await file.rename(installer.path);
      await Process.start(
        installer.path,
        ['/S', '/RUN'],
        mode: ProcessStartMode.detached,
      );
      exit(0);
    } catch (e) {
      if (partialFile != null) {
        try {
          if (await partialFile.exists()) await partialFile.delete();
        } catch (_) {}
      }
      error = 'No se pudo descargar la actualización.\n$e';
      status = UpdateStatus.error;
      notifyListeners();
    } finally {
      client.close();
    }
  }

  Future<void> openReleasePage() async {
    final url = releaseUrl ?? 'https://github.com/$kRepo/releases';
    await Process.run('rundll32', ['url.dll,FileProtocolHandler', url]);
  }
}
