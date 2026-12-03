# Rick and Morty API – Flutter

Aplicación multiplataforma desarrollada con Flutter que consulta la API pública
de Rick and Morty y muestra una lista paginada de personajes.

## Funcionalidades

- Consulta personajes desde `https://rickandmortyapi.com/api/character`.
- Muestra imagen, nombre, especie, estado y planeta de origen.
- Carga la página siguiente automáticamente al acercarse al final de la lista.
- Permite actualizar la lista y reintentar si ocurre un error.
- Conserva los personajes ya cargados si falla una página adicional.

## Tecnologías

- Flutter y Dart
- HTTP para las solicitudes REST
- Rick and Morty API

## Ejecutar

Requiere Flutter SDK y conexión a Internet.

```bash
flutter pub get
flutter run
```

Para validar el proyecto:

```bash
flutter analyze
flutter test
```

## Paginación

La respuesta del endpoint incluye los personajes en `results` y la URL de la
siguiente página en `info.next`. Cuando el usuario se aproxima al final de la
lista, la aplicación solicita esa URL y agrega sus resultados. La paginación
termina cuando `info.next` es `null`.

La pantalla, el modelo de personaje y la gestión de las solicitudes se
encuentran en [lib/main.dart](lib/main.dart). La prueba de widgets comprueba que
la segunda página se solicita al desplazarse por la lista.

## Recursos

- [Documentación de Flutter](https://docs.flutter.dev/)
- [Rick and Morty API](https://rickandmortyapi.com/documentation)
- [Paquete HTTP](https://pub.dev/packages/http)
