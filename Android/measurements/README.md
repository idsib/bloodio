# Mediciones locales Android

MacBookPro15,2 Intel Core i7 con 16 GiB, macOS 15.8.5. Emuladores x86_64 con traducción ARM64 y SwiftShader, 2 vCPU y 2048 MiB cada uno. TV API 36 a 1280 × 720 y 213 dpi. Teléfono API 30 a 720 × 1440 y 320 dpi. Los emuladores comparten host con una VM de compilación y el emulador del prototipo.

`Android/scripts/benchmark tv` y `Android/scripts/benchmark mobile` fuerzan un arranque frío de proceso Debug con am start -W, esperan tres segundos, reinician gfxinfo, alternan cinco veces derecha e izquierda con pausas de 300 ms en el selector de perfil y recogen framestats, meminfo y dos muestras de top. Cada fichero incluye SHA-256 del APK, tamaño, ABI, tiempos y contadores brutos. Las secciones duplicadas de gfxinfo se cuentan una sola vez.

| Serie UTC | Variante | Arranque ms | PSS KiB | Fotogramas tardíos | Mediana ms |
| --- | --- | ---: | ---: | ---: | ---: |
| 21:53:42 | TV durante R8 | 5824 | 66859 | 43/43 | 150 |
| 21:54:08 | Móvil durante R8 | 7518 | 62373 | 24/35 | 48 |
| 21:56:02 | TV previa | 2183 | 66297 | 56/57 | 65 |
| 21:56:16 | Móvil previa | 2896 | 63048 | 28/40 | 40 |
| 22:00:09 | TV final | 2385 | 67253 | 50/50 | 77 |
| 22:00:23 | Móvil final | 3233 | 63351 | 26/36 | 32 |

Las últimas compilaciones incorporan reanudación, sugerencias y cambios de foco. Una ejecución por configuración es insuficiente para atribuir diferencias de rendimiento. Los dos muestreos finales de CPU en reposo marcaron 0,0 % por proceso. No miden CPU activa. Los contadores GPU de la emulación no son fiables. La tasa de fotogramas tardíos es alta, especialmente en TV. La prueba no acredita 60/120 FPS, latencia de entrada, consumo en vídeo, ausencia de fugas ni decodificación física. El arranque incluye traducción de ABI y excluye la carga del catálogo.

En ambas variantes se ejecutó además una prueba de reproducción con un patrón H.264 sintético de 480 × 270 a 24 fps y duración de 12 segundos. Se comprobó el primer fotograma y otro tras solicitar un salto a los 6 segundos. No se midió la latencia de ese salto.

## Comparación del 2 de enero de 2027

Mismo Mac y dos AVD de 2 GiB de la prueba anterior. No había un tercer emulador activo en esta sesión. El script instala Debug y recoge en archivos por variante la huella SHA-256, el arranque en frío de proceso, la vuelta desde Inicio con la actividad residente (HOT), diez pulsaciones alternas de derecha e izquierda sin seleccionar un perfil, gfxinfo y dos muestras de CPU en reposo. También se toma una medición aparte con `Android/scripts/benchmark tv --warm` o `Android/scripts/benchmark mobile --warm`. Se solicita recrear la actividad con CLEAR_TOP y se comparan los PID. La etiqueta de Android determina el tipo real de arranque.

Cada compilación tiene dos observaciones por dispositivo. Se usa la media de tiempos y PSS, y la suma de fotogramas tardíos sobre el total. La columna p50 muestra las dos medianas de gfxinfo, sin interpolar entre muestras. Los ficheros de las 08:21 y 08:22 corresponden a una compilación intermedia. Las dos primeras ejecuciones de referencia se hicieron después de arrancar los AVD. La segunda ejecución móvil intermedia coincidió parcialmente con trabajo del compilador. No hay control sobre cachés del sistema, carga del host ni compilación en segundo plano de Android.

El anillo de foco en TV de hasta 2 GiB se pinta de inmediato. Al suprimir la animación de escala en estos equipos se generan menos fotogramas. Las tasas de jank de TV se refieren a distintas cantidades de trabajo. El arranque de actividad no representa el tiempo hasta que las carátulas están disponibles. Estas mediciones no estiman la latencia botón a pantalla ni las tasas de refresco físicas. El vídeo de instrumentación es un patrón local que se vuelve a encolar para comprobar avance manual y automático. No se conectaron cuentas ni proveedores privados.

| Variante | Serie | Frío ms | HOT ms | PSS KiB | Tardíos | p50 ms |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| tv | Base | 7041.5 | 944 | 66202 | 94/96 | 150 / 73 |
| tv | Intermedia | 3060 | 578 | 66132 | 17/20 | 17 / 18 |
| tv | Final | 3570 | 562.5 | 66306.5 | 17/20 | 17 / 17 |
| mobile | Base | 4784.5 | 511 | 54089 | 65/90 | 42 / 40 |
| mobile | Intermedia | 3506.5 | 759 | 59888 | 66/92 | 38 / 53 |
| mobile | Final | 3571.5 | 516.5 | 59785.5 | 68/95 | 38 / 40 |

La recreación WARM final conservó el PID y tardó 181 ms en TV y 457 ms en móvil. No se midió WARM en la referencia. El inicio en frío medio bajó, con variación considerable entre muestras. La memoria PSS media aumentó 0,1 MiB en TV y 5,6 MiB en móvil. La vuelta HOT en móvil no mejoró. El porcentaje de fotogramas tardíos sigue siendo alto en ambos dispositivos. No se acreditaron 60 FPS estables ni reducciones de CPU o GPU activas.

Validación local de las variantes finales en los emuladores. Se verificaron la selección del perfil, la carga de las filas reales y el desplazamiento hasta Anime Kitsu con mando y pantalla táctil. Se observaron carteles que invaden la cabecera de TV al llegar a la última fila. El test de Media3 devolvió `PASS frame + seek + next + autoplay` en los dos dispositivos. Los ensayos no cubren la reproducción remota continuada de episodios reales.
