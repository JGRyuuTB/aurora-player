# Cambios

## 1.10.0

- Serialización de apertura, selección, salto, eliminación, detención y vaciado de la lista para reducir condiciones de carrera.
- Perfiles de caché demuxer de 16, 32 y 64 MB; el tamaño elegido se aplica al iniciar el reproductor.
- Perfil de ahorro con animaciones de interfaz reducidas, sin reducir la calidad ni los FPS del vídeo.
- Diagnóstico de reproducción: resolución, búfer, frecuencia de muestreo, canales y bitrate de audio cuando el motor los informa.
- Exploración de biblioteca con resolución de carátulas en lotes limitados para evitar ráfagas de operaciones de disco.
- Guardado de posición agrupado cada quince segundos y al pausar, reduciendo escrituras frecuentes de preferencias.

## 1.9.0

- Apertura de archivos más robusta: validación asíncrona, cola de operaciones y manejo de errores.
- Indicador visual mientras se prepara un archivo multimedia.
- Restauración de sesión sin comprobaciones síncronas de archivos en el hilo de interfaz.
- Comportamiento de pantalla completa más seguro ante errores del sistema.
- Transiciones más suaves al cambiar entre el estado vacío y el reproductor.
- Exploración de biblioteca sin comprobaciones síncronas de carátulas y con protección frente a exploraciones simultáneas.
- Inicio más ágil al reducir esperas fijas antes de mostrar la ventana.
- Pruebas unitarias para utilidades principales.
