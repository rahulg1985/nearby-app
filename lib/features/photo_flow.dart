import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../core/photo_crop.dart';
import '../core/theme.dart';

/// Photo pick + square crop flow (V2). Returns the cropped photo as base64
/// JPEG (512×512) for local storage, or null if cancelled. Demo mode keeps
/// it on-device; Firebase mode can upload the same bytes later.
Future<String?> pickAndCropPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from library'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  final picked = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 92,
  );
  if (picked == null || !context.mounted) return null;
  final bytes = await picked.readAsBytes();
  if (!context.mounted) return null;
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => _CropScreen(bytes: bytes),
    ),
  );
}

/// Drag to pan, slider/pinch-free zoom, circular guide. Crops for real with
/// the `image` package so what you frame is what gets stored.
class _CropScreen extends StatefulWidget {
  const _CropScreen({required this.bytes});
  final Uint8List bytes;

  @override
  State<_CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<_CropScreen> {
  double _zoom = 1;
  Offset _pan = Offset.zero;
  bool _saving = false;
  late final img.Image? _decoded = img.decodeImage(widget.bytes);

  Future<void> _save(double viewport) async {
    final decoded = _decoded;
    if (decoded == null) {
      Navigator.pop(context);
      return;
    }
    setState(() => _saving = true);
    final rect = squareCropRect(
      imageWidth: decoded.width,
      imageHeight: decoded.height,
      viewport: viewport,
      zoom: _zoom,
      panX: _pan.dx,
      panY: _pan.dy,
    );
    final cropped = img.copyCrop(
      decoded,
      x: rect.x,
      y: rect.y,
      width: rect.size,
      height: rect.size,
    );
    final resized = img.copyResize(cropped, width: 512, height: 512);
    final jpg = img.encodeJpg(resized, quality: 85);
    if (mounted) Navigator.pop(context, base64Encode(jpg));
  }

  @override
  Widget build(BuildContext context) {
    final decoded = _decoded;
    return Scaffold(
      appBar: AppBar(title: const Text('Crop photo')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Drag to position, use the slider to zoom. '
                'This is how nearby people will see you.',
                style: TextStyle(color: context.tokens.textSecondary),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final viewport =
                          constraints.maxWidth < constraints.maxHeight
                          ? constraints.maxWidth
                          : constraints.maxHeight;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: viewport,
                            height: viewport,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: GestureDetector(
                                onPanUpdate: decoded == null
                                    ? null
                                    : (d) => setState(() {
                                        final mx = maxPan(
                                          imageWidth: decoded.width,
                                          imageHeight: decoded.height,
                                          viewport: viewport,
                                          zoom: _zoom,
                                          horizontal: true,
                                        );
                                        final my = maxPan(
                                          imageWidth: decoded.width,
                                          imageHeight: decoded.height,
                                          viewport: viewport,
                                          zoom: _zoom,
                                          horizontal: false,
                                        );
                                        _pan = Offset(
                                          (_pan.dx + d.delta.dx).clamp(-mx, mx),
                                          (_pan.dy + d.delta.dy).clamp(-my, my),
                                        );
                                      }),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Transform.translate(
                                      offset: _pan,
                                      child: Transform.scale(
                                        scale: _zoom,
                                        child: Image.memory(
                                          widget.bytes,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    IgnorePointer(
                                      child: Center(
                                        child: Container(
                                          width: viewport * 0.92,
                                          height: viewport * 0.92,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white70,
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              const Icon(Icons.zoom_out, size: 20),
                              Expanded(
                                child: Slider(
                                  value: _zoom,
                                  min: 1,
                                  max: 3,
                                  onChanged: (v) => setState(() => _zoom = v),
                                ),
                              ),
                              const Icon(Icons.zoom_in, size: 20),
                            ],
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _saving ? null : () => _save(viewport),
                            child: Text(_saving ? 'Saving…' : 'Use this photo'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancel'),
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

/// Tappable photo avatar with camera badge, used in onboarding + settings.
class PhotoPickerAvatar extends StatelessWidget {
  const PhotoPickerAvatar({
    super.key,
    required this.child,
    required this.onPicked,
    this.size = 96,
  });

  final Widget child;
  final void Function(String base64) onPicked;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add or change profile photo',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () async {
          final result = await pickAndCropPhoto(context);
          if (result != null) onPicked(result);
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            Positioned(
              right: -2,
              bottom: -2,
              child: CircleAvatar(
                radius: 16,
                backgroundColor: context.tokens.accent,
                child: const Icon(
                  Icons.camera_alt,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
