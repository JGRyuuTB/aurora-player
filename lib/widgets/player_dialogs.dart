import 'package:flutter/material.dart';

import '../app_state.dart';
import '../utils/m3u_utils.dart';
import 'm3_widgets.dart';

Future<void> showOpenUrlDialog(BuildContext context, AppState app) async {
  final controller = TextEditingController();
  var append = false;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        icon: const Icon(Icons.link_rounded),
        title: const Text('Abrir ubicación de red'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'URL del vídeo o stream',
                  hintText: 'https://ejemplo.com/video.mp4',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) {
                  Navigator.of(ctx).pop();
                  app.openUrl(controller.text, append: append);
                },
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: append,
                onChanged: (v) => setState(() => append = v ?? false),
                title: const Text('Agregar a la lista actual'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              app.openUrl(controller.text, append: append);
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Abrir'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
}

Future<void> showEqualizerDialog(BuildContext context, AppState app) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: app,
      builder: (ctx, _) {
        final cs = Theme.of(ctx).colorScheme;
        final tt = Theme.of(ctx).textTheme;
        return AlertDialog(
          icon: const Icon(Icons.equalizer_rounded),
          title: const Text('Audio, ecualizador y sincronización'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Preajustes de ecualizador', style: tt.titleSmall),
                  if (app.isVlcEngine) ...[
                    const SizedBox(height: 6),
                    Text(
                      'El ecualizador de 10 bandas solo está disponible con MPV. Cambia a MPV para modificarlo.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final name in kEqPresets.keys)
                        ChoiceChip(
                          label: Text(name),
                          selected: app.eqPreset == name,
                          onSelected: app.isVlcEngine ? null : (_) => app.applyEqPreset(name),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 170,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < 10; i++)
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${app.eqBands[i] >= 0 ? '+' : ''}${app.eqBands[i].round()}',
                                  style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                                ),
                                Expanded(
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: Slider(
                                      min: -12,
                                      max: 12,
                                      value: app.eqBands[i],
                                      onChanged: app.isVlcEngine ? null : (v) => app.setEqBand(i, v),
                                    ),
                                  ),
                                ),
                                Text(kEqFrequencies[i], style: tt.labelSmall),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 24),
                  Text('Sincronización de audio: ${app.audioDelayMs.round()} ms',
                      style: tt.titleSmall),
                  Slider(
                    min: -2000,
                    max: 2000,
                    divisions: 80,
                    value: app.audioDelayMs.clamp(-2000, 2000),
                    onChanged: app.setAudioDelay,
                  ),
                  Text('Sincronización de subtítulos: ${app.subtitleDelayMs.round()} ms',
                      style: tt.titleSmall),
                  Slider(
                    min: -2000,
                    max: 2000,
                    divisions: 80,
                    value: app.subtitleDelayMs.clamp(-2000, 2000),
                    onChanged: app.setSubtitleDelay,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                app.applyEqPreset('Plano');
                app.setAudioDelay(0);
                app.setSubtitleDelay(0);
              },
              child: const Text('Restablecer'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showSleepTimerDialog(BuildContext context, AppState app) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: app,
      builder: (ctx, _) => AlertDialog(
        icon: const Icon(Icons.bedtime_rounded),
        title: const Text('Temporizador de apagado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (app.sleepRemaining != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('Tiempo restante: ${fmtDuration(app.sleepRemaining!)}'),
              )
            else if (app.sleepAfterCurrent)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Se pausará al terminar el elemento actual'),
              ),
            for (final mins in [15, 30, 45, 60])
              ListTile(
                leading: const Icon(Icons.timer_rounded),
                title: Text('$mins minutos'),
                onTap: () {
                  app.setSleepTimer(Duration(minutes: mins));
                  Navigator.of(ctx).pop();
                },
              ),
            ListTile(
              leading: const Icon(Icons.skip_next_rounded),
              title: const Text('Al terminar el elemento actual'),
              onTap: () {
                app.setSleepTimer(null, afterCurrent: true);
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
        actions: [
          if (app.sleepRemaining != null || app.sleepAfterCurrent)
            TextButton(
              onPressed: () {
                app.cancelSleepTimer();
                Navigator.of(ctx).pop();
              },
              child: const Text('Desactivar'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showStatsDialog(BuildContext context, AppState app) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: app,
      builder: (ctx, _) {
        final rows = <(String, String)>[
          ('Motor activo', app.playbackEngine.label),
          ('Archivo / URL', app.currentPath ?? 'Ninguno'),
          ('Posición / Duración', '${fmtDuration(app.currentPosition)} / ${fmtDuration(app.currentDuration)}'),
          ('Volumen', '${app.volume.round()} %'),
          ('Velocidad', speedLabel(app.currentRate)),
          ('Tono (Pitch)', '${app.audioPitch.toStringAsFixed(2)}x'),
          ('Rotación / Espejo', '${app.videoRotation}° · ${app.videoFlipH ? 'Sí' : 'No'}'),
          ('Bucle A-B', app.loopA != null ? '${fmtDuration(app.loopA!)} → ${app.loopB != null ? fmtDuration(app.loopB!) : '...'}' : 'Desactivado'),
          ('Ecualizador', app.eqPreset),
          if (!app.isVlcEngine) ...[
            ('Resolución', '${app.player.state.videoParams.w ?? 0}×${app.player.state.videoParams.h ?? 0}'),
            ('Audio (Hz / Canales)', '${app.player.state.audioParams.sampleRate ?? 0} Hz · ${app.player.state.audioParams.channelCount ?? 0} ch'),
          ],
        ];
        return AlertDialog(
          icon: const Icon(Icons.query_stats_rounded),
          title: const Text('Estadísticas de reproducción'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 155,
                          child: Text(r.$1,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        Expanded(
                          child: Text(r.$2,
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    ),
  );
}
