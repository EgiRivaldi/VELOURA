// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

class IntroVideoWidget extends StatefulWidget {
  final VoidCallback onFinished;
  final double? width;
  final double? height;

  const IntroVideoWidget({
    super.key,
    required this.onFinished,
    this.width,
    this.height,
  });

  @override
  State<IntroVideoWidget> createState() => _IntroVideoWidgetState();
}

class _IntroVideoWidgetState extends State<IntroVideoWidget> {
  static VoidCallback? _activeOnFinished;
  static bool _registered = false;
  static const String _viewType = 'veloura-intro-video-element';

  @override
  void initState() {
    super.initState();
    _activeOnFinished = widget.onFinished;

    if (!_registered) {
      ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
        final container = html.DivElement()
          ..id = 'veloura_splash_intro_$viewId'
          ..style.width = '100%'
          ..style.height = '100%'
          ..style.display = 'flex'
          ..style.alignItems = 'center'
          ..style.justifyContent = 'center'
          ..style.backgroundColor = 'transparent'
          ..style.border = 'none'
          ..style.outline = 'none'
          ..style.overflow = 'hidden';

        void showStaticLogoFallback() {
          container.children.clear();
          final img = html.ImageElement()
            ..src = 'veloura_logo.png'
            ..alt = 'VELOURA'
            ..style.width = '100%'
            ..style.height = '100%'
            ..style.objectFit = 'contain'
            ..style.backgroundColor = 'transparent'
            ..style.border = 'none';
          container.append(img);
        }

        final video = html.VideoElement()
          ..autoplay = true
          ..muted = true
          ..loop = false
          ..controls = false
          ..setAttribute('playsinline', 'true')
          ..setAttribute('webkit-playsinline', 'true')
          ..setAttribute('preload', 'auto')
          ..style.width = '100%'
          ..style.height = '100%'
          ..style.objectFit = 'contain'
          ..style.backgroundColor = 'transparent'
          ..style.border = 'none'
          ..style.outline = 'none'
          ..style.pointerEvents = 'none';

        final webmSource = html.SourceElement()
          ..src = 'veloura_intro_transparan.webm'
          ..type = 'video/webm';
        final mp4Source = html.SourceElement()
          ..src = 'veloura_intro.mp4'
          ..type = 'video/mp4';

        video.append(webmSource);
        video.append(mp4Source);

        video.onEnded.listen((_) {
          _activeOnFinished?.call();
        });

        video.onError.listen((_) {
          showStaticLogoFallback();
        });

        mp4Source.onError.listen((_) {
          showStaticLogoFallback();
        });

        container.append(video);

        // Mulai pemutaran video intro secara aman; fallback ke logo statis bila autoplay diblokir
        Future.microtask(() async {
          try {
            video.muted = true;
            await video.play();
          } catch (_) {
            showStaticLogoFallback();
          }
        });

        return container;
      });
      _registered = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    _activeOnFinished = widget.onFinished;
    return SizedBox(
      width: widget.width ?? 210,
      height: widget.height ?? 210,
      child: const HtmlElementView(viewType: _viewType),
    );
  }
}

