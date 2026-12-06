## 5.0.0
- Mini-reproductor flotante (PiP) siempre visible con restauración automática de ventana.
- Reproducción de URLs y streams de red (`Ctrl+U`, HTTP/HTTPS/RTSP) e importación/exportación de listas `.m3u`/`.m3u8`.
- Ecualizador de audio de 10 bandas con preajustes, ganancia de volumen hasta 200 % y sincronización de audio/subtítulos (+/- ms).
- Bucle A-B, rotación de vídeo (90°/180°/270°), espejo horizontal y captura de fotogramas.
- Temporizador de apagado (Sleep Timer) y panel de estadísticas de reproducción (`Ctrl+I`).
- Prevención nativa de suspensión en Windows durante la reproducción (`SetThreadExecutionState` vía FFI).
- Buscador en la lista de reproducción, búsqueda y agrupación por fecha en Recientes, diccionario multiidioma (`AppStrings`) y publicación automática de `.sha256` en Releases.

## 4.2.0
- Modo «Explorar todo el ordenador en Biblioteca» activable desde Ajustes (desactivado por defecto) para buscar vídeos y música en las unidades del equipo omitiendo carpetas del sistema.
- División de Biblioteca entre **Todo**, **Vídeos** y **Música**, con iconos y contadores específicos por tipo.
- Escaneo de biblioteca en segundo plano (`Isolate`) con caché persistente (`libraryCache`) para apertura instantánea sin bloquear la interfaz.
- Nuevas pruebas unitarias de filtros/exclusiones de biblioteca y pruebas de widgets Material 3.

## 4.1.0
- Primera versión estable de la serie 4.x.
- Instancia única en Windows: al abrir nuevos archivos desde el Explorador, se envían a la ventana ya abierta y se trae al frente.
- Menú contextual con clic derecho sobre el vídeo (reproducir/pausar, pistas, ajuste de vídeo, subtítulos, pantalla completa y preferencias).
- Lista de reproducción reordenable arrastrando elementos desde su indicador, compatible con MPV y VLC, con pruebas unitarias añadidas.
- Atajos de teclado unificados en `Shell` y optimización de `shouldRepaint` en la barra de progreso para evitar repintados innecesarios en pausa.

## 4.0.0
- Persistencia nativa de ventana en Windows: recuerda tamaño, posición y estado maximizado entre sesiones, sincroniza pantalla completa con el sistema y guarda la posición exacta de reproducción al cerrar o pausar.
- Biblioteca multimedia mejorada: usa el indicador de carga Material 3 Expressive, transiciones suaves entre estados y regresa automáticamente al reproductor al abrir un elemento.
- Créditos actualizados: muestra la versión dinámica de la app, protege el avatar del desarrollador ante errores de red y añade animaciones de entrada.
- Animaciones globales unificadas: transiciones con escala y fundido en bienvenida, créditos, indicador de apertura, zona de soltar archivos, carátula y metadatos musicales, respetando el perfil de ahorro («reducir animaciones») en toda la interfaz.

## 3.9.89
- Indicador de carga unificado: círculo y barra de buffering idénticos en MPV y VLC (VLC usa el estado de `VlcPlayerValue`).
- Estilo de subtítulos (tamaño, color, fondo) aplicado también en VLC con las funciones que expone `vlc_player`; MPV conserva el estilo completo.
- Pantalla de bienvenida: el instalador marca cada instalación nueva (`install.id`) y la app reinicia bienvenida/créditos al detectar una instalación distinta; el desinstalador ahora borra la carpeta real de preferencias (`com.aurora\XLC M3 Player`).
- Animaciones suaves de entrada en la biblioteca (se desactivan con «reducir animaciones» del sistema).
- Revisión de exclusión mutua MPV/VLC: ningún callback de VLC puede encender MPV ni recrear VLC.

## 2.1.0
- Espera a que Flutter monte la vista VLC antes de enviar `setPlaylist`, evitando una carrera de inicialización al abrir vídeos o cambiar desde MPV. Amplía a 30 segundos la espera de la superficie nativa como margen para equipos lentos y mejora el diagnóstico del timeout.
- Actualiza el mínimo de Dart a 3.14 y renueva las dependencias compatibles del reproductor, interfaz, selector de archivos y ventana.
- Migra `desktop_drop` a su API actual y conserva la API anterior de `window_manager` mediante su capa de compatibilidad.
- Mantiene `vlc_player` 3.1.0 y `media_kit_libs_windows_video` 1.0.11, que ya estaban en sus versiones actuales consultadas.

## 2.0.96
- Aísla los eventos de VLC y MPV para que el motor inactivo no sobrescriba el estado global.
- Sincroniza volumen, velocidad, pitch, repetición y aleatorio al cambiar de motor.
- Recupera el orden original de la lista al desactivar el aleatorio en VLC.
- Corrige la prioridad de atajos con Ctrl y los mensajes de error de la biblioteca.
- Endurece el actualizador con comparación SemVer y límites para respuestas y descargas.
- Amplía las pruebas de versiones y añade análisis estático al CI.

## 2.0.95
- Serializa los cambios de motor y la restauración de sesión con las operaciones de reproducción.
- Evita aplicar metadatos de pistas VLC de un archivo anterior.
- Conserva la posición y el estado de reproducción al cambiar el modo de repetición.
- Libera los notificadores OSD al cerrar AppState.
- Hace más resistente el escaneo de bibliotecas grandes y carpetas inaccesibles.

# Cambios

## 2.0.94

- Se corrige el bloqueo al abrir vídeos con VLC: ahora se carga primero la lista para inicializar la salida nativa y después se espera a que la superficie esté adjunta antes de reproducir.
- El cambio entre VLC y MPV usa el orden de inicialización adecuado para cada motor y conserva la posición y el estado de reproducción.
- La espera de superficies de vídeo tiene un límite de 12 segundos y muestra un error recuperable en lugar de dejar la apertura bloqueada indefinidamente.

## 2.0.93

- Se sustituyen los indicadores circulares de carga compartidos por VLC y MPV por el indicador de formas dinámicas Material 3 Expressive.
- Se añade selección de idioma persistente con detección automática del idioma de Windows y 19 opciones de idioma.
- Se integra la localización estándar de Flutter para los componentes Material.


## 2.0.92

- Se corrige la reproducción al abrir vídeos con el reproductor cerrado: el autoplay espera a que la salida de vídeo nativa esté realmente montada.
- La espera distingue VLC (controlador adjunto) y MPV (textura registrada) y no introduce retrasos fijos.
- Los archivos de audio no esperan una superficie de vídeo, por lo que conservan su inicio directo.
- Al cambiar de motor se pausa primero el anterior y se espera la salida del nuevo antes de cargar el vídeo.
- Se protege la vista musical frente a carátulas vacías o imágenes incrustadas dañadas.


## 2.0.91

- Se incorpora una experiencia musical automática para archivos de audio, con carátulas incrustadas y fondo desenfocado derivado de la portada.
- Cuando no hay carátula, se muestra una ilustración musical adaptada al tema en lugar de una superficie negra.
- Se muestran título, artista y álbum cuando están disponibles, con controles compartidos para VLC y MPV.
- Se añaden preferencias para el fondo dinámico, los metadatos y las transiciones de la experiencia musical.
- La extracción de metadatos se realiza en segundo plano y se descartan resultados antiguos al cambiar rápidamente de pista.

## 1.11.0

- Se incorpora VLC/libVLC como motor predeterminado mediante `vlc_player`, con MPV/libmpv conservado como alternativa seleccionable desde Ajustes.
- Se añade una superficie de reproducción VLC con controles básicos de transporte, búsqueda, volumen, velocidad y carga de subtítulos externos.
- El cambio de motor intenta conservar el elemento actual, la posición y el estado de reproducción.
- Se eleva el requisito mínimo de Dart a 3.12 para admitir la versión actual del plugin VLC.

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
