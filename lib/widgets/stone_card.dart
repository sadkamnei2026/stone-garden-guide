import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/stone_audio.dart';
import '../models/stone.dart';

class StoneCard extends StatefulWidget {
  const StoneCard({
    super.key,
    required this.stone,
    this.onPrevious,
    this.onNext,
    this.onShowOnMap,
    this.shareUrl,
  });

  final Stone stone;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onShowOnMap;
  final Uri? shareUrl;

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
  bool _linkCopied = false;
  bool _sharing = false;

  Future<void> _share(Uri url) async {
    if (_sharing) return;
    _sharing = true;
    final link = url.toString();
    try {
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted && !_closing) setState(() => _linkCopied = true);
    } catch (_) {
      if (!mounted || _closing || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Ссылка на экспонат'),
          content: SelectionArea(child: Text(link)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Готово'),
            ),
          ],
        ),
      );
    } finally {
      _sharing = false;
    }
  }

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
    unawaited(_releaseAudio());
  }

  Future<void> _navigate(VoidCallback changeCard) async {
    if (_closing) return;
    setState(() => _closing = true);
    await _releaseAudio();
    if (mounted && ModalRoute.of(context)?.isCurrent == true) changeCard();
  }

  Future<void> _releaseAudio() async {
    final player = _player;
    if (player == null) return;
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
    final previous = widget.onPrevious;
    final next = widget.onNext;
    return PopScope<Stone>(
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
                              : _PhotoThumbnail(
                                  path: imagePath,
                                  title: stone.title,
                                  enabled: !_closing,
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
                      if (widget.onShowOnMap != null || widget.shareUrl != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 4,
                            children: [
                              if (widget.onShowOnMap case final show?)
                                TextButton.icon(
                                  onPressed: _closing ? null : show,
                                  icon: const Icon(Icons.place_outlined),
                                  label: const Text('Показать на схеме'),
                                ),
                              if (widget.shareUrl case final url?)
                                TextButton.icon(
                                  onPressed: _closing
                                      ? null
                                      : () => _share(url),
                                  icon: Icon(
                                    _linkCopied ? Icons.check : Icons.ios_share,
                                  ),
                                  label: Text(
                                    _linkCopied
                                        ? 'Ссылка скопирована'
                                        : 'Поделиться',
                                  ),
                                ),
                            ],
                          ),
                        ),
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
                          onPressed: _busy || _closing ? null : _toggleAudio,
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
            if (previous != null || next != null) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 3, 12, 3),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: previous == null || _closing
                            ? null
                            : () => _navigate(previous),
                        child: const Text('Предыдущий'),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: next == null || _closing
                            ? null
                            : () => _navigate(next),
                        child: const Text('Следующий'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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

class _PhotoThumbnail extends StatelessWidget {
  const _PhotoThumbnail({
    required this.path,
    required this.title,
    required this.enabled,
  });

  final String path;
  final String title;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const label = 'Открыть фото на весь экран';
    return Image.asset(
      path,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const _MissingPhoto(),
      frameBuilder: (context, image, frame, synchronouslyLoaded) {
        if (frame == null && !synchronouslyLoaded) return image;
        return Material(
          color: theme.colorScheme.surfaceContainerHighest,
          child: Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: Semantics(
              label: label,
              button: true,
              enabled: enabled,
              child: InkWell(
                onTap: !enabled
                    ? null
                    : () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          fullscreenDialog: true,
                          builder: (context) =>
                              _PhotoViewer(path: path, title: title),
                        ),
                      ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    image,
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.fullscreen),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.path, required this.title});

  final String path;
  final String title;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  static const _maxZoom = 5.0;
  final _view = TransformationController();

  void _zoom(Size viewport, double factor) {
    final zoom = (_view.value.getMaxScaleOnAxis() * factor).clamp(
      1.0,
      _maxZoom,
    );
    final center = viewport.center(Offset.zero);
    final scene = _view.toScene(center);
    final x = (center.dx - scene.dx * zoom).clamp(
      viewport.width * (1 - zoom),
      0.0,
    );
    final y = (center.dy - scene.dy * zoom).clamp(
      viewport.height * (1 - zoom),
      0.0,
    );
    _view.value = Matrix4.diagonal3Values(zoom, zoom, 1)
      ..setTranslationRaw(x, y, 0);
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Закрыть фото',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
      backgroundColor: const Color(0xff141c16),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => Stack(
            fit: StackFit.expand,
            children: [
              InteractiveViewer(
                transformationController: _view,
                minScale: 1,
                maxScale: _maxZoom,
                child: Image.asset(
                  widget.path,
                  fit: BoxFit.contain,
                  semanticLabel: 'Фото · ${widget.title}',
                  errorBuilder: (_, _, _) => const _MissingPhoto(),
                ),
              ),
              Positioned(
                bottom: 12,
                right: 12,
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  child: AnimatedBuilder(
                    animation: _view,
                    builder: (context, _) {
                      final zoom = _view.value.getMaxScaleOnAxis();
                      return Row(
                        children: [
                          IconButton(
                            tooltip: 'Уменьшить фото',
                            onPressed: zoom > 1.001
                                ? () => _zoom(bounds.biggest, 1 / 1.5)
                                : null,
                            icon: const Icon(Icons.remove),
                          ),
                          IconButton(
                            tooltip: 'Приблизить фото',
                            onPressed: zoom < _maxZoom
                                ? () => _zoom(bounds.biggest, 1.5)
                                : null,
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
