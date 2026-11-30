# XLC M3 Player

Reproductor de video para Windows hecho con **Flutter + Material Design 3**
y motor de reproducción **libmpv** (vía `media_kit`): MP4, MKV, AVI, WEBM, MOV, FLV y más, con aceleración por hardware.

## Características
- Interfaz estilo **VLC** con componentes **Material 3**: barra de menús (Medio, Reproducción, Audio, Video, Subtítulos, Herramientas, Vista, Ayuda), área de video, barra de búsqueda, fila de controles y panel lateral de lista de reproducción
- Barra de progreso **ondulada** (M3 Expressive) con búfer, vista previa de tiempo al pasar el mouse y onda que se aplana al pausar; slider de volumen M3; indicadores de progreso lineal/circular
- Botón play/pausa con morfismo de forma e icono animado; botones filled, tonal y outlined; iconos que cambian con animación
- OSD animado (volumen, saltos, velocidad…), icono central al pausar/reanudar, ecualizador animado en la lista, entradas escalonadas, diálogos con transición
- Lista de reproducción (agregar archivos/carpetas, quitar, vaciar), recientes, repetir (no/lista/uno), aleatorio, anterior/detener/siguiente
- Pistas de audio y subtítulos, cargar subtítulos externos, velocidad, ajuste del video, siempre visible, interfaz mínima, pantalla completa con controles flotantes
- Color dinámico (acento de Windows) o paleta propia; tema claro/oscuro/sistema
- Arrastrar y soltar (varios archivos), "Abrir con…", rueda del mouse para el volumen
- Atajos: `Espacio`, `← →`, `Ctrl+← →`, `↑ ↓`, `M`, `N`, `P`, `S`, `L`, `R`, `[` `]`, `F`, `Esc`, `Ctrl+O`, `Ctrl+F`, `Ctrl+L`, `Ctrl+H`, `Ctrl+P`

## Compilar con GitHub Actions
1. Sube esta carpeta a un repositorio de GitHub (rama `main`).
2. Ve a la pestaña **Actions**: el workflow *Build Windows* se ejecuta solo (o con "Run workflow").
3. Al terminar, descarga `XLC-M3-Player-windows-x64.zip` desde **Artifacts**.
4. Descomprime y ejecuta `xlc_m3_player.exe`.

Para publicar un Release automático: `git tag v1.0.0 && git push --tags`.

## Compilar en local
```
flutter create --platforms=windows .   # solo la primera vez
flutter pub get
flutter run -d windows
```

## Actualizaciones
La app busca versiones nuevas en los Releases de GitHub (al iniciar y desde *Ayuda → Buscar actualizaciones*), descarga el instalador y se actualiza sola. Para publicar una versión: sube `version:` en `pubspec.yaml` y crea un tag `vX.Y.Z`.

## Instalador
El workflow genera además `XLC-M3-Player-Setup.exe` (Inno Setup): instala en Archivos de programa, crea accesos directos, desinstalador y la opción "Abrir con". Descárgalo desde **Artifacts → XLC-M3-Player-Setup** o desde el Release.
