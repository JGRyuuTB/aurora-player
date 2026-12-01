# XLC M3 Player

**Versión 1.9.0** · Reproductor multimedia para Windows.

Reproductor de video para Windows hecho con **Flutter + Material Design 3**
y motor de reproducción **libmpv** (vía `media_kit`): MP4, MKV, AVI, WEBM, MOV, FLV y más, con aceleración por hardware.

## Características
- Interfaz estilo **VLC** con componentes **Material 3**: barra de menús (Medio, Reproducción, Audio, Video, Subtítulos, Herramientas, Vista, Ayuda), área de video, barra de búsqueda, fila de controles y panel lateral de lista de reproducción
- Barra de progreso **ondulada** (M3 Expressive) con búfer, vista previa de tiempo al pasar el mouse y onda que se aplana al pausar; slider de volumen M3; indicadores de progreso lineal/circular
- Botón play/pausa con morfismo de forma e icono animado; botones filled, tonal y outlined; iconos que cambian con animación
- OSD animado (volumen, saltos, velocidad…), icono central al pausar/reanudar, ecualizador animado en la lista, entradas escalonadas, diálogos con transición
- Lista de reproducción (agregar archivos/carpetas, quitar, vaciar), recientes, repetir (no/lista/uno), aleatorio, anterior/detener/siguiente
- Barra de controles **flotante y translúcida sobre el video** (se oculta sola; configurable en Ajustes) o barra fija inferior; el video rellena la ventana sin franjas negras
- Pistas de audio y subtítulos, cargar subtítulos externos, personalización de tamaño/color/fondo de subtítulos, velocidad, ajuste del video, siempre visible, interfaz mínima y pantalla completa con controles flotantes
- Exploración recursiva opcional de carpetas y restauración de la lista de reproducción al iniciar
- Reanudación opcional de la última posición (se guarda aproximadamente cada cinco segundos)
- Actualizador con comprobación de tamaño y SHA-256 del instalador publicado en GitHub; bloquea la instalación si no puede verificar el hash
- Color dinámico (acento de Windows) o paleta propia; tema claro/oscuro/sistema
- Arrastrar y soltar (varios archivos), "Abrir con…", rueda del mouse para el volumen
- Atajos: `Espacio`, `← →`, `Ctrl+← →`, `↑ ↓`, `M`, `N`, `P`, `S`, `L`, `R`, `[` `]`, `F`, `Esc`, `Ctrl+O`, `Ctrl+F`, `Ctrl+L`, `Ctrl+H`, `Ctrl+P`

## Compilar con GitHub Actions
1. Sube esta carpeta a un repositorio de GitHub (rama `main`).
2. El workflow *Build Windows* obtiene dependencias, ejecuta pruebas automatizadas, compila la app, crea el instalador con **NSIS** y publica el **Release** `v<version>` (versión de `pubspec.yaml`) con un único archivo: `XLC-M3-Player-Setup.exe`.
3. Descarga el `.exe` desde **Releases**, ejecútalo y sigue el asistente (Siguiente → Instalar → Finalizar).

## Compilar en local
```
flutter create --platforms=windows .   # solo la primera vez
flutter pub get
flutter run -d windows
```

## Actualizaciones
La app busca versiones nuevas en los Releases de GitHub (al iniciar y desde *Ayuda → Buscar actualizaciones*), descarga `XLC-M3-Player-Setup.exe`, verifica el tamaño y el SHA-256 anunciado por la API de GitHub y solo entonces lo ejecuta en silencio (`/S /RUN`). Si el Release no ofrece un SHA-256 verificable, la instalación se bloquea. Para publicar una versión: sube `version:` en `pubspec.yaml` y haz push a `main`.

## Instalador (NSIS)
`installer/xlc_m3_player.nsi` genera un instalador clásico por usuario (sin permisos de administrador) en `%LOCALAPPDATA%\Programs\XLC M3 Player`, con accesos directos en Escritorio y Menú Inicio, desinstalador registrado en Windows y asociación "Abrir con" para video y audio.
