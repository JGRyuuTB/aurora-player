# Aurora Player

Reproductor de video para Windows hecho con **Flutter + Material Design 3**
y motor de reproducción **libmpv** (vía `media_kit`): MP4, MKV, AVI, WEBM, MOV, FLV y más, con aceleración por hardware.

## Características
- Material 3 completo: `NavigationRail`, `FloatingActionButton.extended`, `SegmentedButton`, `MenuAnchor`, `ChoiceChip`, botones filled/tonal/outlined, `Slider`, `SnackBar`, `Card`…
- Color dinámico (usa el color de acento de Windows) o paleta propia; tema claro/oscuro/sistema
- Arrastrar y soltar, "Abrir con…", historial de recientes
- Velocidad, repetir, volumen, pantalla completa, controles que se ocultan solos
- Atajos: `Espacio`, `← →`, `↑ ↓`, `M`, `F`, `Esc`, `Ctrl+O`

## Compilar con GitHub Actions
1. Sube esta carpeta a un repositorio de GitHub (rama `main`).
2. Ve a la pestaña **Actions**: el workflow *Build Windows* se ejecuta solo (o con "Run workflow").
3. Al terminar, descarga `AuroraPlayer-windows-x64.zip` desde **Artifacts**.
4. Descomprime y ejecuta `aurora_player.exe`.

Para publicar un Release automático: `git tag v1.0.0 && git push --tags`.

## Compilar en local
```
flutter create --platforms=windows .   # solo la primera vez
flutter pub get
flutter run -d windows
```
