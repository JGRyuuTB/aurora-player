import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';

class _Contributor {
  const _Contributor(this.name, this.handle, this.avatar, this.url, this.role);
  final String name;
  final String handle;
  final String avatar;
  final String url;
  final String role;
}

const _collaborators = <_Contributor>[
  _Contributor('VideoLAN', '@VideoLAN', 'https://github.com/VideoLAN.png?size=96', 'https://github.com/VideoLAN', 'VLC/libVLC · motor de reproducción predeterminado.'),
  _Contributor('mpv', '@mpv-player', 'https://github.com/mpv-player.png?size=96', 'https://github.com/mpv-player', 'libmpv · motor de reproducción alternativo.'),
  _Contributor('Flutter', '@flutter', 'https://github.com/flutter.png?size=96', 'https://github.com/flutter', 'Framework de interfaz y aplicación de escritorio.'),
  _Contributor('media-kit', '@media-kit', 'https://github.com/media-kit.png?size=96', 'https://github.com/media-kit', 'Integración de reproducción multimedia con Flutter.'),
  _Contributor('LeanFlutter', '@leanflutter', 'https://github.com/leanflutter.png?size=96', 'https://github.com/leanflutter', 'Plugins de escritorio: ventanas y arrastrar/soltar.'),
  _Contributor('Flutter File Picker', '@miguelpruivo', 'https://github.com/miguelpruivo.png?size=96', 'https://github.com/miguelpruivo/flutter_file_picker', 'Selección de archivos y carpetas.'),
  _Contributor('Flutter Community', '@fluttercommunity', 'https://github.com/fluttercommunity.png?size=96', 'https://github.com/fluttercommunity', 'Paquetes comunitarios del ecosistema Flutter.'),
  _Contributor('Dart', '@dart-lang', 'https://github.com/dart-lang.png?size=96', 'https://github.com/dart-lang', 'Lenguaje y bibliotecas base.'),
  _Contributor('Google', '@google', 'https://github.com/google.png?size=96', 'https://github.com/google', 'Color dinámico y herramientas del ecosistema.'),
];

Future<void> _open(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class CreditsPage extends StatelessWidget {
  const CreditsPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Material(
      color: cs.surface,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
              child: Column(
                children: [
                  Row(children: [
                    const XlcLogo(size: 38),
                    const SizedBox(width: 12),
                    Text('XLC M3 Player', style: tt.titleLarge),
                    const Spacer(),
                    Text(
                      app.updater.currentVersion.isNotEmpty
                          ? 'v${app.updater.currentVersion}'
                          : 'v4.0.0',
                      style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  Expanded(
                    child: ListView(
                      children: [
                        const SizedBox(height: 8),
                        FadeSlideIn(
                          from: const Offset(0, 14),
                          child: Icon(Icons.diversity_3_rounded, size: 48, color: cs.primary),
                        ),
                        const SizedBox(height: 10),
                        FadeSlideIn(
                          index: 1,
                          from: const Offset(0, 14),
                          child: Text('Hecho por la comunidad, para la comunidad',
                            textAlign: TextAlign.center, style: tt.headlineSmall),
                        ),
                        const SizedBox(height: 8),
                        FadeSlideIn(
                          index: 2,
                          from: const Offset(0, 14),
                          child: Text('Un proyecto independiente que integra herramientas y proyectos de código abierto.',
                            textAlign: TextAlign.center,
                            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                        ),
                        const SizedBox(height: 24),
                        FadeSlideIn(
                          index: 3,
                          from: const Offset(0, 14),
                          child: Text('Desarrollador principal', style: tt.titleLarge),
                        ),
                        const SizedBox(height: 10),
                        FadeSlideIn(
                          index: 4,
                          from: const Offset(0, 14),
                          child: Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => _open('https://github.com/JGRyuuTB'),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(children: [
                                  CircleAvatar(
                                    radius: 30,
                                    backgroundColor: cs.primaryContainer,
                                    backgroundImage: const NetworkImage('https://avatars.githubusercontent.com/u/268086204?v=4'),
                                    onBackgroundImageError: (_, __) {},
                                    child: Icon(Icons.person_rounded, color: cs.onPrimaryContainer),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('# WaguriRyu', style: tt.titleMedium),
                                    Text('@JGRyuuTB · Dirección y desarrollo de XLC M3 Player',
                                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                                  ])),
                                  const Icon(Icons.open_in_new_rounded),
                                ]),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text('Colaboradores tecnológicos', style: tt.titleLarge),
                        const SizedBox(height: 4),
                        Text('Agradecimiento a los proyectos y autores de las herramientas utilizadas.',
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        const SizedBox(height: 8),
                        for (var i = 0; i < _collaborators.length; i++)
                          FadeSlideIn(
                            index: i + 5,
                            from: const Offset(0, 14),
                            child: Card(
                              child: ListTile(
                                onTap: () => _open(_collaborators[i].url),
                                leading: CircleAvatar(
                                  backgroundColor: cs.surfaceContainerHighest,
                                  backgroundImage: NetworkImage(_collaborators[i].avatar),
                                  onBackgroundImageError: (_, __) {},
                                  child: const Icon(Icons.code_rounded),
                                ),
                                title: Text(_collaborators[i].name),
                                subtitle: Text('${_collaborators[i].handle} · ${_collaborators[i].role}'),
                                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        Text('Los créditos reconocen las tecnologías integradas; no implican afiliación ni participación directa de sus autores en este proyecto.',
                          textAlign: TextAlign.center,
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: app.finishCredits,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Continuar a la configuración'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
