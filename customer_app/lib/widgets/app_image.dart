import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../api_service.dart';

class AppImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;

  const AppImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    Widget imageWidget = _buildImage(context);
    if (borderRadius != null) {
      imageWidget = ClipRRect(
        borderRadius: borderRadius!,
        child: imageWidget,
      );
    }
    return imageWidget;
  }

  static final Map<String, Uint8List> _base64Cache = {};

  int _computeCacheWidth(BuildContext context) {
    final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 2.0;
    if (width != null && width!.isFinite && width! > 0) {
      return (width! * dpr).round().clamp(120, 1080);
    }
    return 480; // Fast decode for product cards & thumbnails without blowing UI thread
  }

  Widget _buildImage(BuildContext context) {
    final trimmed = imageUrl.trim();

    if (trimmed.isEmpty || trimmed == 'null') {
      return _buildError(context);
    }

    final targetCacheWidth = _computeCacheWidth(context);

    // 1. Base64 Data URI: "data:image/...;base64,..." or standalone base64
    if (trimmed.startsWith('data:image/') || _isRawBase64(trimmed)) {
      final bytes = _decodeBase64(trimmed);
      if (bytes != null && bytes.isNotEmpty) {
        return Image.memory(
          bytes,
          width: width,
          height: height,
          fit: fit,
          cacheWidth: targetCacheWidth,
          gaplessPlayback: true,
          filterQuality: FilterQuality.low,
          isAntiAlias: true,
          errorBuilder: (context, error, stackTrace) => _buildError(context),
        );
      }
    }

    // 2. Resolve relative path (e.g. "/api/products/.../image?v=...")
    String finalUrl = trimmed;
    if (!finalUrl.startsWith('http://') &&
        !finalUrl.startsWith('https://') &&
        !finalUrl.startsWith('blob:') &&
        !finalUrl.startsWith('data:')) {
      final base = ApiService.baseUrl.replaceAll(RegExp(r'/api/?$'), '');
      final cleanPath = finalUrl.startsWith('/') ? finalUrl : '/$finalUrl';
      finalUrl = '$base$cleanPath';
    }

    // 3. Render HTTP / HTTPS network image with downscaled decoding & smooth fade-in
    return Image.network(
      finalUrl,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: targetCacheWidth,
      gaplessPlayback: true,
      filterQuality: FilterQuality.low,
      isAntiAlias: true,
      errorBuilder: (context, error, stackTrace) => _buildError(context),
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        if (frame == null) {
          return placeholder ??
              Container(
                width: width,
                height: height,
                color: const Color(0xFFFFF7ED),
              );
        }
        return AnimatedOpacity(
          opacity: 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: child,
        );
      },
    );
  }

  bool _isRawBase64(String str) {
    if (str.length > 100 && !str.startsWith('http') && !str.startsWith('/')) {
      if (str.startsWith('/9j/') || // JPEG
          str.startsWith('iVBORw') || // PNG
          str.startsWith('R0lGOD') || // GIF
          str.startsWith('UklGR')) { // WebP
        return true;
      }
    }
    return false;
  }

  Uint8List? _decodeBase64(String input) {
    if (_base64Cache.containsKey(input)) {
      return _base64Cache[input];
    }
    try {
      String clean = input;
      final commaIndex = clean.indexOf(',');
      if (commaIndex != -1) {
        clean = clean.substring(commaIndex + 1);
      }
      clean = clean.replaceAll(RegExp(r'\s+'), '');
      final decoded = base64Decode(clean);
      if (_base64Cache.length > 200) {
        _base64Cache.remove(_base64Cache.keys.first);
      }
      _base64Cache[input] = decoded;
      return decoded;
    } catch (e) {
      debugPrint('AppImage base64 decode error: $e');
      return null;
    }
  }

  Widget _buildError(BuildContext context) {
    if (errorWidget != null) return errorWidget!;
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFFFF7ED),
      alignment: Alignment.center,
      child: Icon(
        Icons.image_outlined,
        size: (width != null && width! < 60) ? 22 : 36,
        color: Colors.grey.shade400,
      ),
    );
  }
}
