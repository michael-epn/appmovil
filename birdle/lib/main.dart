import 'package:flutter/material.dart';
import 'game.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Align(
            alignment: Alignment.centerLeft,
            child: Text('Birdle'),
          ),
        ),
        body: const Center(child: GamePage()),
      ),
    );
  }
}

class Tile extends StatelessWidget {
  const Tile(this.letter, this.hitType, {super.key});

  final String letter;
  final HitType hitType;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.bounceIn,
      height: 60,
      width: 60,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        color: switch (hitType) {
          HitType.hit => Colors.green,
          HitType.partial => Colors.yellow,
          HitType.miss => Colors.grey,
          _ => Colors.white,
        },
      ),
      child: Center(
        child: Text(
          letter.toUpperCase(),
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  Game _game = Game();
  String? _statusMessage;

  bool get _didWin => _game.guesses.any(
        (row) => row.every((letter) => letter.type == HitType.hit),
      );

  bool get _noAttemptsLeft => _game.guesses.every(
        (row) => row.every((letter) => letter.char.isNotEmpty),
      );

  bool _handleGuess(String rawGuess) {
    final guess = rawGuess.trim().toLowerCase();

    if (_didWin || _noAttemptsLeft) {
      setState(() {
        _statusMessage = 'La partida terminó. Presiona "Nueva partida".';
      });
      return false;
    }

    if (guess.length != 5) {
      setState(() {
        _statusMessage = 'Escribe exactamente 5 letras.';
      });
      return false;
    }

    if (!legalWords.contains(guess)) {
      setState(() {
        _statusMessage =
            '"$guess" no está en el diccionario.';
      });
      return false;
    }

    setState(() {
      _game.guess(guess);
      if (_didWin) {
        _statusMessage = '¡Ganaste! Adivinaste la palabra.';
      } else if (_noAttemptsLeft) {
        _statusMessage = 'Sin intentos disponibles.';
      } else {
        _statusMessage = null;
      }
    });
    return true;
  }

  void _resetGame() {
    setState(() {
      _game = Game();
      _statusMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_statusMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(
                _statusMessage!,
                style: TextStyle(
                  color: _didWin ? Colors.green.shade700 : Colors.red.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          for (var guess in _game.guesses)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var letter in guess)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2.5,
                      vertical: 2.5,
                    ),
                    child: Tile(letter.char, letter.type),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: GuessInput(onSubmitGuess: _handleGuess),
          ),
          if (_didWin || _noAttemptsLeft)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: ElevatedButton(
                onPressed: _resetGame,
                child: const Text('Nueva partida'),
              ),
            ),
        ],
      ),
    );
  }
}

class GuessInput extends StatefulWidget {
  const GuessInput({super.key, required this.onSubmitGuess});

  final bool Function(String) onSubmitGuess;

  @override
  State<GuessInput> createState() => _GuessInputState();
}

class _GuessInputState extends State<GuessInput> {
  final TextEditingController _textEditingController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _textEditingController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onSubmit() {
    if (widget.onSubmitGuess(_textEditingController.text)) {
      _textEditingController.clear();
    }
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            maxLength: 5,
            focusNode: _focusNode,
            autofocus: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(35)),
              ),
            ),
            controller: _textEditingController,
            onSubmitted: (_) => _onSubmit(),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.arrow_circle_up, size: 32),
          onPressed: _onSubmit,
        ),
      ],
    );
  }
}