import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Repositorio de GitHub del que se obtienen las actualizaciones.
const kRepo = 'JGRyuuTB/aurora-player';
const kInstallerAsset = 'XLC-M3-Player.msix';

/// Identidad del paquete MSIX (debe coincidir con `identity_name` del pubspec).
const kMsixIdentity = 'JGRyuuTB.XLCM3Player';
const _kUserAgent = 'XLC-M3-Player-Updater';

enum UpdateStatus { idle, checking, upToDate, available, downloading, error }

/// Actualizaciones OTA desde los Releases de GitHub.
class Updater extends ChangeNotifier {
  UpdateStatus status = UpdateStatus.idle;
  String currentVersion = '';
  String? latestVersion;
  String? notes;
  String? assetUrl;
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
      for (final a in (json['assets'] as List? ?? const [])) {
        if (a is Map && a['name'] == kInstallerAsset) {
          assetUrl = a['browser_download_url'] as String?;
        }
      }
      if (latestVersion!.isNotEmpty && isNewer(latestVersion!, currentVersion)) {
        if (assetUrl == null) {
          error = 'La versión $latestVersion no incluye el instalador.';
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

  /// Descarga el paquete MSIX y lo instala con PowerShell; la app se cierra
  /// y se vuelve a abrir al terminar.
  Future<void> downloadAndInstall() async {
    final url = assetUrl;
    if (url == null || status == UpdateStatus.downloading) return;
    status = UpdateStatus.downloading;
    progress = 0;
    error = null;
    notifyListeners();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', _kUserAgent);
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('Descarga fallida (${res.statusCode})');
      }
      final total = res.contentLength;
      final file = File('${Directory.systemTemp.path}\\$kInstallerAsset');
      final sink = file.openWrite();
      var got = 0;
      await for (final chunk in res) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          progress = got / total;
          notifyListeners();
        }
      }
      await sink.close();
      final path = file.path.replaceAll("'", "''");
      final script = r"""
$ErrorActionPreference = 'Stop'
Start-Sleep -Seconds 1
try {
  Add-AppxPackage -Path 'PATH' -ForceApplicationShutdown
} catch {
  Add-Type -AssemblyName PresentationFramework
  [void][System.Windows.MessageBox]::Show('No se pudo instalar la actualización: ' + $_.Exception.Message, 'XLC M3 Player')
}
$p = Get-AppxPackage -Name 'IDENTITY' | Select-Object -First 1
if ($p) {
  $id = (Get-AppxPackageManifest $p).Package.Applications.Application.Id
  Start-Process ('shell:AppsFolder\' + $p.PackageFamilyName + '!' + $id)
}
"""
          .replaceAll('PATH', path)
          .replaceAll('IDENTITY', kMsixIdentity);
      await Process.start(
        'powershell.exe',
        ['-NoProfile', '-WindowStyle', 'Hidden', '-Command', script],
        mode: ProcessStartMode.detached,
      );
      exit(0);
    } catch (e) {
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
