# Gravity Ball

Gravity Ball es un videojuego arcade desarrollado con Flutter y Dart. El jugador
guía una bolita inclinando el teléfono, recoge objetivos verdes, esquiva
obstáculos rojos y completa cinco niveles antes de que se agote el tiempo. Hay
dos dificultades, Normal y Difícil, y controles táctiles de respaldo para jugar
sin sensores.

## Objetivo del videojuego

Completa la meta de objetivos de cada nivel antes de que el temporizador llegue a
cero. Cada objetivo aumenta la puntuación y puede mejorar el combo si se recoge
en menos de tres segundos. Los obstáculos quitan vidas, salvo que un escudo
absorba el impacto. Perder todas las vidas o el tiempo termina la partida;
completar el quinto nivel da la victoria.

Durante la partida pueden aparecer power-ups coleccionables, con efectos de
cinco segundos:

- **Escudo:** absorbe el siguiente golpe sin perder vida ni combo.
- **Imán:** acerca los objetivos verdes a la bolita.
- **Cámara lenta:** reduce a la mitad la velocidad de los obstáculos móviles.

El récord de puntos, el nivel máximo alcanzado y las preferencias de sonido y
vibración se guardan localmente en el dispositivo.

## Sensores y funcionamiento

El juego utiliza [`sensors_plus`](https://pub.dev/packages/sensors_plus) para
escuchar dos sensores mediante flujos de eventos:

### Acelerómetro

`accelerometerEventStream` proporciona aceleración en los ejes X, Y y Z,
incluyendo la gravedad. Cuando el teléfono se inclina, la componente de gravedad
proyectada sobre X e Y cambia. El juego toma X e Y como inclinación de control y
resta el vector de calibración (`baseTilt`) para que la postura inicial del
teléfono corresponda a movimiento cero. La calibración se realiza al comenzar
una partida y también está disponible desde la interfaz.

### Acelerómetro del usuario

`userAccelerometerEventStream` proporciona aceleración lineal sin la componente
de gravedad. El juego calcula la magnitud de sus tres ejes y, cuando supera
18 m/s², activa el Pulso Repulsor si está disponible. Este pulso desactiva
temporalmente los obstáculos cercanos y tiene ocho segundos de enfriamiento.

Las suscripciones se pausan al enviar la aplicación a segundo plano y se
cancelan al cerrar la pantalla. Si no hay sensores disponibles, se puede activar
el control manual con flechas táctiles.

## Arquitectura

La lógica de juego está separada de la interfaz:

- **`lib/game.dart` — `GravityGame`:** motor independiente de Flutter UI. Maneja
  física, colisiones, vidas, combos, temporizadores, niveles, obstáculos móviles,
  power-ups y estados de victoria o derrota.
- **`lib/main.dart` — `GravityApp` y `GamePage`:** tema, pantallas, HUD, controles,
  ciclo de vida, suscripciones a sensores, preferencias locales, audio y
  retroalimentación háptica.
- **`GamePainter`:** dibuja el tablero con `Canvas` —incluye bolita, objetivos,
  obstáculos, power-ups, estela y partículas— y se repinta mediante el ticker
  para mantener fluida la animación.
- **`shared_preferences`:** persiste récord, nivel máximo y preferencias de
  sonido/vibración en el dispositivo.
- **`audioplayers`:** reproduce sonidos arcade generados localmente. No requiere
  archivos de audio externos.
- **`test/`:** pruebas unitarias del motor y pruebas de widgets para los flujos
  principales.

El ticker calcula el tiempo entre cuadros (`dt`) y avanza el motor. Los cambios
visuales del tablero se aíslan con `RepaintBoundary`; las partículas se limitan
para reducir trabajo por cuadro.

## Instalación y ejecución

### Requisitos

- Flutter estable y Dart compatibles con el rango indicado en `pubspec.yaml`.
- Git.
- Para Android: Android Studio, Android SDK y un dispositivo o emulador.
- Para jugar con inclinación o sacudida, un dispositivo con acelerómetro.

Comprueba la instalación:

```bash
flutter doctor -v
```

### Preparar el proyecto

Clona el repositorio y entra al directorio del juego:

```bash
git clone https://github.com/jzaldumbide/flutter_gravity_ball.git
cd flutter_gravity_ball
flutter pub get
```

### Ejecutar

Lista los dispositivos disponibles y ejecuta la aplicación:

```bash
flutter devices
flutter run
```

Si hay más de un dispositivo conectado, indica su identificador:

```bash
flutter run -d ID_DEL_DISPOSITIVO
```

En Android, habilita la depuración USB y autoriza el equipo si ejecutas en un
teléfono. En un emulador sin sensores, activa **Control manual** dentro del
juego.

### Generar una APK Android

```bash
flutter build apk --debug
```

La APK se genera en
`build/app/outputs/flutter-apk/app-debug.apk`. Para compilar la versión de
distribución:

```bash
flutter build apk --release
```

### Ejecutar las verificaciones

```bash
flutter analyze
flutter test
```
