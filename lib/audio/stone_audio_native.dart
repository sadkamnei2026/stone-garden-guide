import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

class StoneAudio {
  StoneAudio(this.path, {required void Function() onComplete}) {
    _completion = _player.onPlayerComplete.listen((_) => onComplete());
  }

  final String path;
  final AudioPlayer _player = AudioPlayer();
  late final StreamSubscription<void> _completion;

  bool get isPlaying => _player.state == PlayerState.playing;

  Future<void> play() =>
      _player.play(AssetSource(path.substring('assets/'.length)));

  Future<void> stop() => _player.stop();

  Future<void> dispose() async {
    await _completion.cancel();
    await _player.dispose();
  }
}
