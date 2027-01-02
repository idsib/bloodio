# Bloodio Android · vista previa local

La app de TV incluye Google TV y la variante táctil adapta el mismo árbol a teléfonos y tabletas. Son paquetes independientes del prototipo `AndroidTV/`. Se necesita Android 9 o superior con ARM64 o traducción ARM64. Compruébalo con `adb shell getprop ro.product.cpu.abilist`. No se generan bibliotecas x86_64 ni ARMv7.

## Probar los APK ya compilados

Desde la raíz, usa dos terminales para los emuladores si no están abiertos. En este Mac el SDK y Java se detectan automáticamente.

```sh
Android/scripts/emulator tv
# en otra terminal
Android/scripts/emulator mobile
```

En una tercera terminal instala sin borrar perfiles y abre las aplicaciones.

```sh
export PATH="$PWD/.build/tv-sdk/platform-tools:$PATH"
adb devices
Android/scripts/install-tv
adb -s emulator-5576 shell am start -W -n io.github.idsib.bloodio.plasma.tv/dev.bloodnative.tour.MainActivity
Android/scripts/install-mobile
adb -s emulator-5578 shell am start -W -n io.github.idsib.bloodio.plasma.mobile/dev.bloodnative.tour.MainActivity
```

Si el teléfono virtual no tiene red, ejecuta `adb -s emulator-5578 shell cmd wifi connect-network AndroidWifi open` y pulsa Retry. Para un equipo físico USB usa `ANDROID_SERIAL=SERIE Android/scripts/install-tv` o su equivalente móvil. Para depuración inalámbrica, activa la opción en Android y usa los puertos de emparejamiento y conexión que muestra el dispositivo. Introduce el código solo cuando ADB lo solicite.

```sh
adb pair IP:PUERTO_DE_EMPAREJAMIENTO
adb connect IP:PUERTO_DE_CONEXION
ANDROID_SERIAL=IP:PUERTO_DE_CONEXION Android/scripts/install-mobile
```

## Compilar

En este Mac Intel ya se preparó una VM Linux sin interfaz de red en `.build/port-ref/vm` porque la versión de Blood usada no distribuye compilador Darwin Intel. Si se ha detenido, abre `Android/scripts/intel-vm` en otra terminal y espera a que `cat .build/port-ref/vm/share/status` devuelva 0. Solo se comparte su carpeta `share`. Ese script reinicia la VM local ya preparada. Para reproducir desde cero usa Linux x86_64 con JDK 21, Android SDK, Python 3, curl, unzip, shasum y Bash. El script también contempla macOS arm64, pendiente de validación.

```sh
# En un entorno nuevo define ANDROID_HOME y JAVA_HOME con tus rutas instaladas.
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "platform-tools" "platforms;android-36" "build-tools;36.0.0" "ndk;27.1.12297006"
# Solo para emular en Intel
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "emulator" "system-images;android-36;android-tv;x86_64" "system-images;android-30;google_apis;x86_64"
Android/scripts/bootstrap
Android/scripts/build-tv
Android/scripts/build-mobile
Android/scripts/build-release
```

La primera compilación descarga dependencias de Gradle. Ejecuta las órdenes en serie porque comparten la generación nativa. Los scripts reutilizan bibliotecas si no cambia el código Blood. `run-tv` y `run-mobile` recompilan, instalan y lanzan. Los Debug firmados localmente quedan en `dist/bloodio-{tv,mobile}-debug.apk`. Las cuatro salidas optimizadas sin firma quedan en `dist/release/bloodio-{tv,mobile}.{apk,aab}` para evitar colisión con `dist/Bloodio-TV.apk` en macOS. El workflow manual no publica artefactos. Requiere que estén presentes los archivos de este árbol, incluido el transporte de la vista previa anterior.

## Validación

1. Elige un perfil. Desplázate por Home o Library y pulsa la lupa o la tecla de búsqueda del mando. Escribe al menos tres caracteres para las sugerencias remotas. Intro muestra las coincidencias sobre la página actual. Atrás o Esc cierran la búsqueda. Comprueba el desplazamiento y el foco. En móvil también puedes pulsar ×.
2. En ••• abre Interface, Theme, Content, Player, Playback o Manage Profiles. Revisa idioma, pantalla inicial, carteles, Spotlight, historial, pistas, salto y preferencias de reproducción. En App icon elige Classic, Crimson o Pearl. Vuelve a abrir desde el launcher. La apariencia monocroma depende del launcher y del ajuste de iconos temáticos del dispositivo. Puede tardar en actualizarse. Las tres alternativas se basan en la marca original.
3. En ••• → Addons puedes instalar o reconectar Cinemeta, Anime Kitsu y OpenSubtitles. Usa Install from URL con un manifiesto de confianza HTTPS terminado en /manifest.json. Verifica versión, estado y eliminación con confirmación. La app guarda los registros de instalación junto al resto de preferencias mediante Android Keystore. No compartas direcciones privadas, registros ni capturas con datos de cuenta. Un proveedor recibe las consultas de su catálogo o los identificadores de los títulos solicitados. Desactiva Find subtitles si no quieres consultar los proveedores de subtítulos.
   Streaming admite un servidor HTTPS sin credenciales ni parámetros. Save & check consulta sus ajustes, red y dispositivo. Al pulsar una opción del servidor se envía el cambio. Usa solo un servidor propio de prueba. El búfer de Media3 es local e independiente del servidor.
4. En Android 10+ ejecuta las pruebas con FFmpeg y libx264 para generar un patrón sintético sin audio. El MP4 pertenece al paquete de instrumentación. Cada prueba crea y retira su propia entrada temporal de MediaStore. La prueba de vídeo comprueba salto, avance manual y reproducción automática dentro de una actividad. El script de métricas usa el selector de perfil, fuerza un arranque frío de proceso y vuelve a la app desde Inicio.

```sh
# En este Mac. En Linux basta ffmpeg en PATH.
export FFMPEG="$PWD/.build/benchmark/imageio_ffmpeg/binaries/ffmpeg-macos-x86_64-v7.1"
Android/scripts/test-ui tv
Android/scripts/test-ui mobile
Android/scripts/test-video tv
Android/scripts/test-video mobile
Android/scripts/benchmark tv
Android/scripts/benchmark mobile
Android/scripts/logs tv
# Para móvil, en otra terminal
Android/scripts/logs mobile
```

Logcat se limita a avisos de Bloodio sin direcciones ni contenido privado. Los datos brutos están en [measurements](measurements/). Usa Android Studio Profiler o System Trace con el proceso Debug para analizar memoria y fotogramas. No compartas capturas con datos de perfiles.

## Implementación y límites

- [Blood 0.0.30](https://github.com/anomalyco/blood/tree/c28f09053cb2fdabfd3bd6ee6aa8222ad3614309) aporta el compilador, `ui.Box`, insets y tokens. `core/src/views.blood` adapta esas restricciones a [Plasma standalone](https://github.com/erkamyaman/blood-native/tree/a646914a31dc358779a226ef25539e18e63555cb/standalone). Solo Plasma calcula el layout y monta las vistas Android. No se activa un segundo renderer Vulkan o GLES. El adaptador de Blood UI es parcial.
- `scripts/stage.py` extrae de Desktop modelos, paginación, normalización, identificadores, codificación y reloj. `core/src/main.blood` gestiona estado, comandos, perfiles, búsqueda y navegación. Las pruebas del núcleo se aíslan del host FFI de escritorio y usan el motor VM del compilador. La app sí se compila nativa.
- `scripts/host.py` especializa copias generadas del host Plasma y del transporte HTTPS anterior. Reutiliza imágenes oficiales de Desktop. Los recursos de Plasma y Blood conservan sus licencias. [BloodTV](https://github.com/isbkch/bloodtv/tree/545ba274f68908386eab33b10f05ed5a29b77776) solo sirvió para estudiar la arquitectura. No se incorporó código de ese proyecto.
- El puente Java gestiona Android, navegación espacial, caché pública de imágenes, persistencia privada y reproducción. Media3 1.8.0 usa SurfaceView, selección de códec del dispositivo, MediaSession, HLS, DASH y extractores progresivos. La prueba automática cubre MP4 H.264, salto y transiciones en la cola. Aún hay que validar formatos de red, pistas, PiP, recuperación y decodificación física en hardware real.
- Queda pendiente la paridad con Desktop en torrents, gestión completa de extensiones y proveedores, sincronización, generación de subtítulos, idiomas e integración completa de cuentas. La interfaz en español cubre principalmente ajustes y búsqueda. Se usa el primer catálogo de películas o series compatible con IMDb de los complementos personalizados y el proveedor de streams seleccionado. Las pistas externas están limitadas a WebVTT y SubRip HTTPS. La carga incremental de All admite hasta 500 títulos por tipo de Cinemeta. La búsqueda y Anime Kitsu muestran la primera página. El avance automático se ha probado con vídeo local, sin validación de proveedores privados. Falta validar navegación exhaustiva, accesibilidad con TalkBack, pantallas 4K, tabletas, mandos Bluetooth y tasas altas de refresco. La prueba de perfil no certifica el rendimiento durante vídeo ni descarta fugas.

### Reproducción en 5.0.0

En Player puedes elegir Inter, Open Sans o Roboto, aplicar negrita y ajustar
la intensidad y el desenfoque de la sombra de los subtítulos de texto.
Android sustituye las fuentes de escritorio no incluidas. Activa IntroDB
para ver los botones de salto en episodios con identificador IMDb y tiempos
compatibles. El reproductor descarga una lista pública semanal y compara
los identificadores en el dispositivo. Datos de [IntroDB](https://introdb.app)
bajo [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
