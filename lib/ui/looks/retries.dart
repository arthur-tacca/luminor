import 'dart:async';
import 'dart:math';

import 'look.dart';
import 'looks.dart';

/// Has the looks ask again, by themselves, for whatever did not come.
///
/// A network may lose a picture, or be gone for a while. Each look that was
/// left short of something is asked again a little later, and then after ever
/// longer, until nothing is missing: see [pauses]. A look that has not been
/// asked for anything is left alone.
class Retries {
  /// Sees to [those], which are all the looks there are unless it is told
  /// otherwise.
  Retries([List<Look>? those]) : _looks = those ?? looks {
    Look.arrivals.addListener(_plan);
    _plan();
  }

  /// How long it is from one time to the next, in seconds. The last of them
  /// goes on for as long as anything is missing.
  static const List<int> pauses = [2, 4, 8, 16, 30];

  final List<Look> _looks;
  Timer? _timer;
  int _tries = 0;
  bool _resting = false;

  /// Whether nothing is to be asked for meanwhile, as nobody can see it.
  set resting(bool resting) {
    if (resting == _resting) return;
    _resting = resting;
    _timer?.cancel();
    _timer = null;
    if (resting) return;
    // Whoever comes back may well have a network again.
    _tries = 0;
    _ask();
  }

  Iterable<Look> get _short =>
      _looks.where((look) => look.isReady && look.isShort);

  /// Something has come, or as much of it as did.
  void _plan() {
    if (_short.isEmpty) {
      _timer?.cancel();
      _timer = null;
      _tries = 0;
    } else if (_timer == null && !_resting) {
      final pause = pauses[min(_tries++, pauses.length - 1)];
      _timer = Timer(Duration(seconds: pause), () {
        _timer = null;
        _ask();
      });
    }
  }

  /// Each of them says when it has been answered, which is what plans the next
  /// time.
  void _ask() {
    for (final look in _short.toList()) {
      look.again();
    }
  }

  void dispose() {
    Look.arrivals.removeListener(_plan);
    _timer?.cancel();
  }
}
