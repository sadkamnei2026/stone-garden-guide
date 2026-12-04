import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

class StoneAudio {
  StoneAudio(String path, {required void Function() onComplete}) {
    // Flutter публикует ресурсы в assets/ относительно base href страницы.
    _audio.src = 'assets/$path';
    _completion = _audio.onEnded.listen((_) => onComplete());
  }

  final web.HTMLAudioElement _audio = web.HTMLAudioElement();
  late final StreamSubscription<web.Event> _completion;

  bool get isPlaying => !_audio.paused && !_audio.ended;

  Future<void> play() async {
    // Вызываем play сразу внутри обработчика жеста, как требует браузер.
    await _audio.play().toDart;
  }

  Future<void> stop() async {
    _audio.pause();
    if (_audio.readyState > 0) _audio.currentTime = 0;
  }

  Future<void> dispose() async {
    await stop();
    await _completion.cancel();
    _audio.removeAttribute('src');
    _audio.load();
  }
}
