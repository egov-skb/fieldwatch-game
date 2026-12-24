import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The phone's and the dashboard's screens, read a few steps ahead of the player.
abstract final class PhoneImages {
  static AssetImage of(String name) => AssetImage(name);

  /// Done when the image can be drawn at once. One that cannot be read is
  /// reported by Flutter, and does not hold the game up.
  static Future<void> ready(String name) {
    final done = Completer<void>();
    final stream = of(name).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    void finish() {
      stream.removeListener(listener);
      if (!done.isCompleted) done.complete();
    }

    listener = ImageStreamListener(
      (info, _) {
        info.dispose();
        finish();
      },
      onError: (error, _) {
        debugPrint('No screen $name: $error');
        finish();
      },
    );
    stream.addListener(listener);
    return done.future;
  }
}
