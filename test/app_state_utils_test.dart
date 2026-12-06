import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xlc_m3_player/app_state.dart';
import 'package:xlc_m3_player/l10n/app_strings.dart';
import 'package:xlc_m3_player/pages/library_page.dart';
import 'package:xlc_m3_player/utils/m3u_utils.dart';

void main() {
  group('Utilidades de AppState', () {
    test('extrae el nombre de archivo en rutas Windows y Unix', () {
      expect(fileNameOf(r'C:\\Videos\\pelicula.mkv'), 'pelicula.mkv');
      expect(fileNameOf('/home/user/video.mp4'), 'video.mp4');
    });

    test('formatea velocidades enteras y decimales', () {
      expect(speedLabel(1.0), '1x');
      expect(speedLabel(1.25), '1.25x');
      expect(speedLabel(0.5), '0.5x');
    });

    test('elige el icono de volumen correcto', () {
      expect(volumeIcon(0), Icons.volume_off_rounded);
      expect(volumeIcon(20), Icons.volume_down_rounded);
      expect(volumeIcon(80), Icons.volume_up_rounded);
    });

    test('declara extensiones multimedia conocidas', () {
      expect(kMediaExtensions, contains('mkv'));
      expect(kMediaExtensions, contains('mp4'));
      expect(kMediaExtensions, contains('flac'));
    });

    test('detecta audio sin confundirlo con video', () {
      expect(isAudioFilePath(r'C:\\Music\\tema.MP3'), isTrue);
      expect(isAudioFilePath('/music/tema.flac'), isTrue);
      expect(isAudioFilePath('/music/tema.aac'), isTrue);
      expect(isAudioFilePath('/music/tema.opus'), isTrue);
      expect(isAudioFilePath('/videos/clip.mp4'), isFalse);
    });
  });

  group('Motores de reproducción', () {
    test('VLC y MPV están disponibles', () {
      expect(PlaybackEngine.vlc.label, contains('VLC'));
      expect(PlaybackEngine.mpv.label, contains('MPV'));
    });
  });

  group('Perfiles de reproducción', () {
    test('ofrece nombres y descripciones para los tres perfiles', () {
      expect(PlaybackProfile.batterySaver.label, 'Ahorro');
      expect(PlaybackProfile.balanced.label, 'Equilibrado');
      expect(PlaybackProfile.performance.label, 'Rendimiento');
      expect(PlaybackProfile.batterySaver.description, contains('FPS'));
    });
  });

  group('Reordenación de lista', () {
    test('mueve el elemento activo y actualiza su índice', () {
      final res = computeReorderedPlaylist(['a', 'b', 'c'], 0, 0, 3);
      expect(res.items, ['b', 'c', 'a']);
      expect(res.activeIndex, 2);
    });

    test('ajusta el índice activo cuando otro elemento pasa por encima', () {
      final res = computeReorderedPlaylist(['a', 'b', 'c'], 1, 2, 0);
      expect(res.items, ['c', 'a', 'b']);
      expect(res.activeIndex, 2);
    });
  });

  group('Filtros y exclusiones de biblioteca', () {
    test('excluye carpetas del sistema y ocultas', () {
      expect(isExcludedSystemFolder(r'C:\Windows'), isTrue);
      expect(isExcludedSystemFolder(r'C:\Program Files'), isTrue);
      expect(isExcludedSystemFolder(r'C:\Users\user\.git'), isTrue);
      expect(isExcludedSystemFolder(r'C:\Users\user\Videos'), isFalse);
    });

    test('divide archivos entre Todo, Vídeos y Música', () {
      const files = ['clip.mp4', 'tema.mp3', 'serie.mkv', 'album.flac'];
      expect(filterMediaByKind(files, LibraryMediaFilter.all), files);
      expect(
        filterMediaByKind(files, LibraryMediaFilter.videos),
        ['clip.mp4', 'serie.mkv'],
      );
      expect(
        filterMediaByKind(files, LibraryMediaFilter.music),
        ['tema.mp3', 'album.flac'],
      );
    });
  });

  group('Listas M3U, URLs de red, EQ e i18n', () {
    test('parsea y genera listas M3U8 con rutas y URLs', () {
      const m3u = '#EXTM3U\n#EXTINF:-1,Clip\nclip.mp4\nhttps://example.com/live.m3u8\n';
      final parsed = parseM3uContent(m3u, baseDir: '/videos');
      expect(parsed, ['/videos/clip.mp4', 'https://example.com/live.m3u8']);
      final generated = buildM3uContent(parsed);
      expect(generated, contains('#EXTM3U'));
      expect(generated, contains('https://example.com/live.m3u8'));
    });

    test('detecta URLs de red válidas', () {
      expect(isNetworkUrl('https://example.com/video.mp4'), isTrue);
      expect(isNetworkUrl('rtsp://192.168.1.10/stream'), isTrue);
      expect(isNetworkUrl(r'C:\Videos\clip.mp4'), isFalse);
    });

    test('construye URI de VLC según sea red o ruta local', () {
      final https = mediaUriForPath('https://example.com/live.m3u8');
      final rtsp = mediaUriForPath('rtsp://192.168.1.10/stream');
      final local = mediaUriForPath(r'C:\Videos\clip.mp4');
      expect(https.scheme, 'https');
      expect(https.host, 'example.com');
      expect(rtsp.scheme, 'rtsp');
      expect(local.scheme, 'file');
    });

    test('ofrece presets de ecualizador de 10 bandas y traducciones', () {
      expect(kEqPresets['Plano']?.length, 10);
      expect(kEqPresets['Cine']?.length, 10);
      expect(AppStrings.of('en').openFile, 'Open file');
      expect(AppStrings.of('es').openFile, 'Abrir archivo');
    });
  });
}
