import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The pictures that a look draws with, each by the name of its file in
/// [folder], without the ending.
///
/// Any of them may be missing: before they have been fetched, in a widget
/// test, or because the network failed. Whoever draws with them has to have
/// something else to draw then.
class Pictures {
  Pictures(this.folder) : _others = null, _isOwn = null;

  /// The pictures of another look, but for some that are in a folder of their
  /// own: those whose names [isOwn] is true of. The rest are shared, so that
  /// none is there twice.
  Pictures.over(Pictures others, this.folder, bool Function(String name) isOwn)
    : _others = others,
      _isOwn = isOwn;

  final String folder;
  final Pictures? _others;
  final bool Function(String name)? _isOwn;

  final Map<String, ui.Image> _all = {};
  final Map<String, Future<void>> _asked = {};

  /// Those that were asked for and did not come.
  final Set<String> _lost = {};

  /// Whether any that was asked for did not come.
  bool get isShort => _lost.isNotEmpty || (_others?.isShort ?? false);

  /// How many of them are there.
  int get held => _all.length + (_others?.held ?? 0);

  /// Those that a picture of this name is among.
  Pictures _with(String name) =>
      (_isOwn?.call(name) ?? true) ? this : _others!._with(name);

  /// Fetches all of these, at the same time, but for any that are there or on
  /// their way already.
  ///
  /// Where more than one of them did not come the last time, one is asked for
  /// by itself first, and the others only if that one comes. So a network that
  /// is still down is asked for one picture, and not for hundreds.
  Future<void> fetch(Iterable<String> names) async {
    final all = names.toList();
    bool isLost(String name) => _with(name)._lost.contains(name);
    final lost = all.where(isLost).toList();
    if (lost.length > 1) {
      await _ask(lost.first);
      if (isLost(lost.first)) return;
    }
    await all.map(_ask).wait;
  }

  Future<void> _ask(String name) {
    final these = _with(name);
    return these._asked[name] ??= these._fetch(name);
  }

  Future<void> _fetch(String name) async {
    try {
      final file = await rootBundle.load('$folder/$name.webp');
      final codec = await ui.instantiateImageCodecFromBuffer(
        await ui.ImmutableBuffer.fromUint8List(Uint8List.sublistView(file)),
      );
      _all[name] = (await codec.getNextFrame()).image;
      codec.dispose();
      _lost.remove(name);
    } on Object {
      // It is drawn without this one, but can be asked for again.
      _asked.remove(name);
      _lost.add(name);
    }
  }

  ui.Image? operator [](String name) => _with(name)._all[name];

  /// Draws a whole picture so that it fills [place], and says whether it was
  /// there. One of a light is given the [strength] of that, and is added to
  /// what is there, as light is.
  ///
  /// With a [tint] there is only as much of each colour in it as there is in
  /// that. With a [shade] it is all of that colour, and as clear as it was.
  bool draw(
    Canvas canvas,
    String name,
    Rect place, {
    double? strength,
    Color? tint,
    Color? shade,
  }) {
    final picture = this[name];
    if (picture == null) return false;
    canvas.drawImageRect(
      picture,
      Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
      place,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(0, 0, 0, strength ?? 1)
        ..colorFilter = tint != null
            ? ColorFilter.mode(tint, BlendMode.modulate)
            : shade != null
            ? ColorFilter.mode(shade, BlendMode.srcIn)
            : null
        ..blendMode = strength == null ? BlendMode.srcOver : BlendMode.plus,
    );
    return true;
  }

  /// Paint that has a picture on it, laid out so that it fills [place], or
  /// null when it is not there. Whatever shape is drawn with this has smooth
  /// edges, which one cut out of the picture would not have when it is seen
  /// at an angle.
  Paint? on(String name, Rect place) {
    final picture = this[name];
    if (picture == null) return null;
    return _paint(
      picture,
      place.topLeft,
      place.width / picture.width,
      place.height / picture.height,
      TileMode.clamp,
    );
  }

  /// Paint that has a picture on it over and over, each time [width] wide,
  /// or null when it is not there.
  Paint? repeated(String name, Offset from, double width) {
    final picture = this[name];
    if (picture == null) return null;
    final scale = width / picture.width;
    return _paint(picture, from, scale, scale, TileMode.repeated);
  }

  static Paint _paint(
    ui.Image picture,
    Offset from,
    double across,
    double down,
    TileMode beyond,
  ) => Paint()
    ..shader = ImageShader(
      picture,
      beyond,
      beyond,
      Float64List.fromList([
        across, 0, 0, 0, //
        0, down, 0, 0, //
        0, 0, 1, 0, //
        from.dx, from.dy, 0, 1, //
      ]),
      filterQuality: FilterQuality.medium,
    );
}
