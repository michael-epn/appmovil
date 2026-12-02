import 'package:flutter/material.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const String appTitle = 'Flutter layout demo';
    return MaterialApp(
      title: appTitle,
      home: Scaffold(
        appBar: AppBar(title: const Text(appTitle)),
        body: const SingleChildScrollView(
          child: Column(
            children: [
              ImageSection(image: 'images/carchi1.jpg'),
              TitleSection(name: 'Cementerio de Tulcán', location: 'Carchi, Ecuador'),
              ButtonSection(),
              TextSection(description: 'El Cementerio de Tulcán es un lugar único e inolvidable situado en las tierras altas del norte de Ecuador, justo en la frontera con Colombia, en la ciudad de Tulcán. Es tan notable que ha sido reconocido como lugar de patrimonio cultural, y su principal atractivo es verdaderamente extraordinario: más de 300 imponentes cipreses que los jardineros locales han esculpido cuidadosamente en hermosas figuras animales y geométricas. El ambiente es tan tranquilo y sereno que parece más un jardín mágico que un cementerio tradicional.'),

              ImageSection(image: 'images/carchi2.jpg'),
              TitleSection(name: 'Bosque de los Arrayanes', location: 'Carchi, Ecuador'),
              ButtonSection(),
              TextSection(description: 'Un sendero mágico y prehistórico en el norte de Ecuador Visitar este bosque es una experiencia totalmente mística. Caminar bajo el dosel que forman las copas de estos árboles centenarios, con sus troncos rojizos y retorcidos cubiertos de musgo, te hace sentir en un cuento de hadas o en un paisaje prehistórico.'),
              
              ImageSection(image: 'images/carchi3.jpg'),
              TitleSection(name: 'Gruta de la Paz', location: 'Carchi, Ecuador'),
              ButtonSection(),
              TextSection(description: 'La Gruta de la paz es un sendero religioso que nos permite conocer a fondo un espectáculo creado por la naturaleza con sus paredes rocosas y el paso del afluente del rio Apaqui.'),
              
              ImageSection(image: 'images/carchi4.jpg'),
              TitleSection(name: 'El Angel Ecological Reserve', location: 'Carchi, Ecuador'),
              ButtonSection(),
              TextSection(description: 'La Reserva Ecológica el Ángel es una reserva natural muy importante, no es considerada un atractivo turístico pero de igual manera reciben a los turistas. Se destaca por proteger y conservar el área, tiene gran variedad de lagunas, flora y fauna y como dato importante no hay la presencia de basureros por lo que debes llevarte la basura para mantener limpia la reserva.'),
              
              ImageSection(image: 'images/carchi5.jpg'),
              TitleSection(name: 'Parque Ayora', location: 'Carchi, Ecuador'),
              ButtonSection(),
              TextSection(description: 'Este es el parque principal en Tulcan (población 53, 000), ciudad a mayor altitud (2950 m) en Ecuador. Mucha gente visita el parque durante el día y temprano en la noche. A partir de entonces, el lugar parece bastante desierto. Hay una estatua de Julio Andrade en un caballo saltando sobre un estanque. Andrade, un militar con opiniones liberales era de la región. Fue asesinado por opositores conservadores en 1912.'),
              
            ],
          ),
        ),
      ),
    );
  }
}

class TitleSection extends StatelessWidget {
  const TitleSection({super.key, required this.name, required this.location});

  final String name;
  final String location;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Row(
        children: [
          Expanded(
            /*1*/
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                /*2*/
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Text(location, style: TextStyle(color: Colors.grey[500])),
              ],
            ),
          ),
          /*3*/
          Icon(Icons.star, color: Colors.red[500]),
          const Text('41'),
        ],
      ),
    );
  }
}

class ButtonSection extends StatelessWidget {
  const ButtonSection({super.key});

  @override
  Widget build(BuildContext context) {
    final Color color = Theme.of(context).primaryColor;
    return SizedBox(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          ButtonWithText(color: color, icon: Icons.call, label: 'CALL'),
          ButtonWithText(color: color, icon: Icons.near_me, label: 'ROUTE'),
          ButtonWithText(color: color, icon: Icons.share, label: 'SHARE'),
        ],
      ),
    );
  }
}

class ButtonWithText extends StatelessWidget {
  const ButtonWithText({
    super.key,
    required this.color,
    required this.icon,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: color),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class TextSection extends StatelessWidget {
  const TextSection({super.key, required this.description});

  final String description;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Text(description, softWrap: true),
    );
  }
}

class ImageSection extends StatelessWidget {
  const ImageSection({super.key, required this.image});

  final String image;

  @override
  Widget build(BuildContext context) {
    return Image.asset(image, width: 600, height: 240, fit: BoxFit.cover);
  }
}
