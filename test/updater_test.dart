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

    test('una versión estable es posterior a su pre-release', () {
      expect(Updater.isNewer('2.0.0', '2.0.0-rc.1'), isTrue);
      expect(Updater.isNewer('2.0.0-rc.1', '2.0.0'), isFalse);
    });

    test('compara identificadores pre-release numéricos', () {
      expect(Updater.isNewer('2.0.0-rc.10', '2.0.0-rc.2'), isTrue);
      expect(Updater.isNewer('2.0.0-rc.2', '2.0.0-rc.10'), isFalse);
    });

    test('ignora build metadata y rechaza versiones inválidas', () {
      expect(Updater.isNewer('2.0.0+build.2', '2.0.0+build.1'), isFalse);
      expect(Updater.isNewer('2.0.x', '2.0.0'), isFalse);
    });
  });
}
