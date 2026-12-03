import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const RickAndMortyApp());
}

class RickAndMortyApp extends StatelessWidget {
  const RickAndMortyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Rick and Morty',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const CharacterList(),
    );
  }
}

class CharacterList extends StatefulWidget {
  const CharacterList({super.key, this.client});

  final http.Client? client;

  @override
  State<CharacterList> createState() => _CharacterListState();
}

class _CharacterListState extends State<CharacterList> {
  static final Uri _firstPage =
      Uri.parse('https://rickandmortyapi.com/api/character');
  static const double _paginationThreshold = 300;

  final ScrollController _scrollController = ScrollController();
  final List<RickAndMortyCharacter> _characters = [];
  late final http.Client _client;
  late final bool _ownsClient;

  Uri? _nextPage;
  String? _errorMessage;
  String? _loadMoreError;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _client = widget.client ?? http.Client();
    _ownsClient = widget.client == null;
    _scrollController.addListener(_onScroll);
    _fetchCharacters(reset: true);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    if (_ownsClient) {
      _client.close();
    }
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < _paginationThreshold) {
      _fetchCharacters();
    }
  }

  Future<void> _fetchCharacters({bool reset = false}) async {
    if (_isLoading) return;

    final url = reset ? _firstPage : _nextPage;
    if (url == null) return;

    setState(() {
      _isLoading = true;
      if (reset) {
        _characters.clear();
        _nextPage = _firstPage;
        _errorMessage = null;
      }
      _loadMoreError = null;
    });

    try {
      final response = await _client.get(url);
      if (response.statusCode != 200) {
        throw Exception('La API respondió con código ${response.statusCode}.');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> ||
          decoded['info'] is! Map<String, dynamic> ||
          decoded['results'] is! List) {
        throw const FormatException(
            'La respuesta de la API no tiene el formato esperado.');
      }

      final info = decoded['info'] as Map<String, dynamic>;
      final results = decoded['results'] as List;
      final next = info['next'];
      if (next != null && next is! String) {
        throw const FormatException(
            'La URL de la siguiente página es inválida.');
      }
      final characters = results.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException(
              'Un personaje tiene un formato inválido.');
        }
        return RickAndMortyCharacter.fromJson(item);
      }).toList();

      if (!mounted) return;

      setState(() {
        _characters.addAll(characters);
        _nextPage = next == null ? null : Uri.parse(next);
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error al cargar personajes: $error');
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        if (reset) {
          _errorMessage =
              'No se pudieron cargar los personajes. Inténtalo de nuevo.';
        } else {
          _loadMoreError = 'No se pudieron cargar más personajes.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rick and Morty'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _isLoading ? null : () => _fetchCharacters(reset: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_errorMessage != null && _characters.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _fetchCharacters(reset: true),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    if (_characters.isEmpty && _isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final showFooter =
        _isLoading || _loadMoreError != null || _nextPage != null;
    return ListView.builder(
      controller: _scrollController,
      itemCount: _characters.length + (showFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _characters.length) {
          if (_loadMoreError != null) {
            return Center(
              child: TextButton(
                onPressed: _fetchCharacters,
                child: Text('$_loadMoreError Toca para reintentar.'),
              ),
            );
          }
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final character = _characters[index];
        return ListTile(
          leading: Image.network(
            character.image,
            width: 60,
            height: 60,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return const SizedBox(
                width: 60,
                height: 60,
                child: Icon(Icons.image_not_supported),
              );
            },
          ),
          title: Text(character.name),
          subtitle: Text(
            '${character.species} · ${character.status}'
            '${character.origin.isNotEmpty ? ' · ${character.origin}' : ''}',
          ),
        );
      },
    );
  }
}

class RickAndMortyCharacter {
  const RickAndMortyCharacter({
    required this.name,
    required this.status,
    required this.species,
    required this.origin,
    required this.image,
  });

  final String name;
  final String status;
  final String species;
  final String origin;
  final String image;

  factory RickAndMortyCharacter.fromJson(Map<String, dynamic> json) {
    final origin = json['origin'];
    return RickAndMortyCharacter(
      name: json['name'] as String,
      status: json['status'] as String,
      species: json['species'] as String,
      origin: origin is Map<String, dynamic> ? origin['name'] as String : '',
      image: json['image'] as String,
    );
  }
}
