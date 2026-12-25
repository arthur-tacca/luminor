import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// What keeps down the work there is for every frame in which something moves.
// In a browser, everything on the screen is drawn again for each of those, and
// on a phone that is most of what makes a move look less smooth than it could.

/// What [builder] makes, for as long as [of] is the same. Nothing in it is built
/// again meanwhile, but for what goes by something else itself, such as the look.
class Lasting extends StatefulWidget {
  const Lasting({super.key, required this.of, required this.builder});

  /// All that it is made from.
  final Object? of;
  final Widget Function() builder;

  @override
  State<Lasting> createState() => _LastingState();
}

class _LastingState extends State<Lasting> {
  late Widget _made = widget.builder();

  @override
  void didUpdateWidget(Lasting old) {
    super.didUpdateWidget(old);
    if (widget.of != old.of) _made = widget.builder();
  }

  @override
  Widget build(BuildContext context) => _made;
}

/// Its [child] as a picture. That is made when it is first seen and again when
/// anything in it is to look otherwise, and is all there is to draw meanwhile.
///
/// It is for what stays as it is for a good while, or only moves as a whole. For
/// what is changing all the time it would be of no use.
class Pictured extends SingleChildRenderObjectWidget {
  const Pictured({super.key, this.region, required Widget super.child});

  /// The part of the screen to make a picture of, as seen from where this is.
  /// Without one it is the room that this takes up, and nothing is to be drawn
  /// beyond that.
  final Rect? region;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPictured(region, _sharpness(context));

  @override
  void updateRenderObject(BuildContext context, RenderPictured renderObject) =>
      renderObject.set(region, _sharpness(context));

  double _sharpness(BuildContext context) =>
      MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
}

class RenderPictured extends RenderProxyBox {
  RenderPictured(this._region, this._sharpness);

  Rect? _region;

  /// How many pixels there are to a point.
  double _sharpness;

  void set(Rect? region, double sharpness) {
    if (region == _region && sharpness == _sharpness) return;
    _region = region;
    _sharpness = sharpness;
    markNeedsPaint();
  }

  /// What is in it is drawn as it would be anywhere, but into a layer that shows
  /// a picture of that.
  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant OffsetLayer? oldLayer,
  }) {
    var region = _region ?? Offset.zero & size;
    // Where it lies flat on the screen, and not on the table or in the air, its
    // pixels are to be those of the screen, or all of it would be a bit blurred.
    final at = MatrixUtils.getAsTranslation(getTransformTo(null));
    if (at != null) {
      final Rect(:left, :top, :right, :bottom) = region.shift(at);
      region = Rect.fromLTRB(
        (left * _sharpness).floorToDouble() / _sharpness,
        (top * _sharpness).floorToDouble() / _sharpness,
        (right * _sharpness).ceilToDouble() / _sharpness,
        (bottom * _sharpness).ceilToDouble() / _sharpness,
      ).shift(-at);
    }
    return (oldLayer as _PictureLayer? ?? _PictureLayer())
      ..region = region
      ..sharpness = _sharpness
      ..quality = at != null ? FilterQuality.low : FilterQuality.medium;
  }
}

/// Everything that is in this layer, as a picture.
class _PictureLayer extends OffsetLayer {
  Rect region = Rect.zero;
  double sharpness = 1;
  FilterQuality quality = FilterQuality.low;

  ui.Picture? _drawing;

  /// This is only asked for again once something in it has changed, however far
  /// down that is.
  @override
  void addToScene(ui.SceneBuilder builder) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (!region.isEmpty) _drawPicture(canvas);
    _drawing?.dispose();
    final drawing = _drawing = recorder.endRecording();
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    builder
      ..addPicture(Offset.zero, drawing)
      ..pop();
  }

  void _drawPicture(Canvas canvas) {
    final toPixels = Matrix4.diagonal3Values(sharpness, sharpness, 1)
      ..translateByDouble(-region.left, -region.top, 0, 1);
    final inside = ui.SceneBuilder()..pushTransform(toPixels.storage);
    addChildrenToScene(inside);
    final scene = inside.build();
    final Size(:width, :height) = region.size * sharpness;
    final picture = scene.toImageSync(width.ceil(), height.ceil());
    scene.dispose();
    canvas.drawImageRect(
      picture,
      Offset.zero & Size(width, height),
      region,
      Paint()..filterQuality = quality,
    );
    picture.dispose();
  }

  @override
  void dispose() {
    _drawing?.dispose();
    super.dispose();
  }
}
