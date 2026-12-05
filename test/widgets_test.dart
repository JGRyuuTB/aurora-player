import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xlc_m3_player/widgets/m3_widgets.dart';

void main() {
  group('Widgets Material 3 de XLC', () {
    testWidgets('MorphPlayButton cambia de estado al pulsar', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: MorphPlayButton(
                playing: false,
                tooltip: 'Reproducir',
                onPressed: () => tapped = true,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(MorphPlayButton), findsOneWidget);
      await tester.tap(find.byType(MorphPlayButton));
      await tester.pump(const Duration(milliseconds: 150));
      expect(tapped, isTrue);
    });

    testWidgets('FadeSlideIn, EqualizerBars, M3LinearProgress y XlcLogo renderizan sin errores',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                XlcLogo(size: 48),
                FadeSlideIn(child: Text('Hola XLC')),
                EqualizerBars(animating: true, color: Colors.blue),
                M3LinearProgress(value: 0.5),
              ],
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Hola XLC'), findsOneWidget);
      expect(find.byType(EqualizerBars), findsOneWidget);
      expect(find.byType(M3LinearProgress), findsOneWidget);
      expect(find.byType(XlcLogo), findsOneWidget);
    });
  });
}
