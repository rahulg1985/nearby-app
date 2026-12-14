/// Pure crop-rect math for the square profile-photo cropper, kept separate
/// so it is unit-testable without widgets or image decoding.
library;

import 'dart:math' as math;

/// A crop rectangle in source-image pixel coordinates.
class CropRect {
  const CropRect(this.x, this.y, this.size);
  final int x;
  final int y;
  final int size;
}

/// The image is shown "cover" in a square viewport of [viewport] logical
/// pixels, then the user zooms by [zoom] (≥1) and pans by ([panX], [panY])
/// logical pixels from centre. Returns the square region of the source
/// image that is visible, clamped inside the image.
CropRect squareCropRect({
  required int imageWidth,
  required int imageHeight,
  required double viewport,
  required double zoom,
  required double panX,
  required double panY,
}) {
  final baseScale = viewport / math.min(imageWidth, imageHeight);
  final scale = baseScale * math.max(1.0, zoom);
  final visible = viewport / scale; // source pixels across the viewport
  final size = math.min(visible.round(), math.min(imageWidth, imageHeight));
  final centerX = imageWidth / 2 - panX / scale;
  final centerY = imageHeight / 2 - panY / scale;
  final x = (centerX - size / 2).round().clamp(0, imageWidth - size);
  final y = (centerY - size / 2).round().clamp(0, imageHeight - size);
  return CropRect(x, y, size);
}

/// Largest pan (logical px) that keeps the image covering the viewport.
double maxPan({
  required int imageWidth,
  required int imageHeight,
  required double viewport,
  required double zoom,
  required bool horizontal,
}) {
  final baseScale = viewport / math.min(imageWidth, imageHeight);
  final scale = baseScale * math.max(1.0, zoom);
  final dim = horizontal ? imageWidth : imageHeight;
  return math.max(0, (dim * scale - viewport) / 2);
}
