import 'package:flutter_test/flutter_test.dart';
import 'package:xlc_m3_player/updater.dart';

void main() {
  group('Updater.isNewer', () {
    test('detecta una versión mayor', () {
      expect(Updater.isNewer('1.6.0', '1.5.9'), isTrue);
    });

    test('detecta una versión de parche mayor', () {
      expect(Updater.isNewer('1.5.10', '1.5.9'), isTrue);
    });

    test('acepta el prefijo v en etiquetas de GitHub', () {
      expect(Updater.isNewer('v2.0.0', '1.9.9'), isTrue);
    });

    test('no considera una versión igual como actualización', () {
      expect(Updater.isNewer('1.5.9', '1.5.9'), isFalse);
    });

    test('no considera una versión anterior como actualización', () {
      expect(Updater.isNewer('1.5.8', '1.5.9'), isFalse);
    });
  });
}
