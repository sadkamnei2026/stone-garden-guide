import 'dart:async';

import 'package:flutter/material.dart';

import '../audio/stone_audio.dart';
import '../models/stone.dart';

class StoneCard extends StatefulWidget {
  const StoneCard({super.key, required this.stone});

  final Stone stone;

  @override
  State<StoneCard> createState() => _StoneCardState();
}

class _StoneCardState extends State<StoneCard> {
  StoneAudio? _player;
  Future<void>? _operation;
  bool _playing = false;
  bool _busy = false;
  bool _closing = false;
  bool _audioError = false;

  void _toggleAudio() {
    final path = widget.stone.audio;
    if (path == null || _busy || _closing) return;
    setState(() {
      _busy = true;
      _audioError = false;
    });
    _operation = _changePlayback(path);
  }

  Future<void> _changePlayback(String path) async {
    try {
      final player = _player ??= StoneAudio(
        path,
        onComplete: () {
          if (mounted && !_closing) setState(() => _playing = false);
        },
      );
      if (_playing) {
        await player.stop();
      } else {
        await player.play();
      }
      if (mounted && !_closing) {
        setState(() => _playing = player.isPlaying);
      }
    } catch (_) {
      if (mounted && !_closing) {
        setState(() {
          _playing = false;
          _audioError = true;
        });
      }
    } finally {
      if (mounted && !_closing) setState(() => _busy = false);
    }
  }

  void _closeAudio() {
    if (_closing) return;
    _closing = true;
    final player = _player;
    if (player != null) unawaited(_disposePlayer(player));
  }

  Future<void> _disposePlayer(StoneAudio player) async {
    try {
      // stop меняет желаемое состояние даже при незавершённом play.
      await player.stop();
    } catch (_) {
      // При закрытии карточки достаточно освободить плеер.
    }
    await _operation;
    try {
      await player.dispose();
    } catch (_) {
      // Ошибка платформы при освобождении ресурсов не влияет на экран сада.
    }
  }

  @override
  void dispose() {
    _closeAudio();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stone = widget.stone;
    final theme = Theme.of(context);
    final imagePath = stone.image;
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _closeAudio();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        constraints: const BoxConstraints(maxWidth: 510),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 3, 6, 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _collectionLabel(stone),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Закрыть карточку',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 4 / 3,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: imagePath == null
                              ? const _MissingPhoto()
                              : ColoredBox(
                                  color:
                                      theme.colorScheme.surfaceContainerHighest,
                                  child: Image.asset(
                                    imagePath,
                                    fit: BoxFit.contain,
                                    semanticLabel: 'Фото экспоната',
                                    errorBuilder: (_, _, _) =>
                                        const _MissingPhoto(),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Semantics(
                        header: true,
                        child: Text(
                          stone.title,
                          style: theme.textTheme.headlineSmall!.copyWith(
                            fontFamily: 'PT Serif',
                            fontSize: 27,
                            height: 1.16,
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(stone.description, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 12),
                      const Divider(),
                      if (stone.audio == null)
                        const Text('Звуковой образ пока недоступен.')
                      else ...[
                        Text(
                          stone.soundTitle ?? 'Звуковой образ',
                          style: theme.textTheme.titleMedium,
                        ),
                        if (stone.soundNote case final note?) ...[
                          const SizedBox(height: 4),
                          Text(note, style: theme.textTheme.bodyMedium),
                        ],
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const ValueKey('audio-toggle'),
                          onPressed: _busy ? null : _toggleAudio,
                          icon: Icon(_playing ? Icons.stop : Icons.play_arrow),
                          label: Text(
                            _busy
                                ? 'Подождите…'
                                : (_playing ? 'Остановить' : 'Послушать'),
                          ),
                        ),
                        if (_audioError)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text(
                              'Не удалось воспроизвести звук. Попробуйте ещё раз.',
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _collectionLabel(Stone stone) {
    if (collectionNumber(stone.collectionId) == null) return 'Экспонат';
    final label = collectionLabel(stone.collectionId);
    final catalogNumber = stone.catalogNumber;
    return catalogNumber == null ? label : '$label · №$catalogNumber';
  }
}

class _MissingPhoto extends StatelessWidget {
  const _MissingPhoto();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xffe3e6d6),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.image_outlined),
            Text(
              'Фото недоступно',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
