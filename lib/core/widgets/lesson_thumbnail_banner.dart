import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../theme/app_theme.dart';

/// YouTube-style Lesson Thumbnail Banner:
/// 1. Uses Admin custom/auto-uploaded `thumbnailUrl` image if present.
/// 2. If `videoUrl` is on Cloudinary, derives the instant `.jpg` frame URL.
/// 3. Otherwise automatically seeks `videoUrl` to 1.2s (muted, paused) to show
///    an actual frame from the video — just like YouTube when no thumbnail was uploaded.
/// 4. Gracefully shows the styled gradient cover while loading or for non-video modules.
class LessonThumbnailBanner extends StatefulWidget {
  const LessonThumbnailBanner({
    super.key,
    required this.height,
    required this.borderRadius,
    required this.palette,
    required this.fallbackIcon,
    required this.topLeftBadge,
    this.topRightDuration,
    required this.isCompleted,
    this.showPlayFloatingButton = true,
    this.thumbnailUrl,
    this.videoUrl,
  });

  final double height;
  final double borderRadius;
  final List<Color> palette;
  final IconData fallbackIcon;
  final String topLeftBadge;
  final String? topRightDuration;
  final bool isCompleted;
  final bool showPlayFloatingButton;
  final String? thumbnailUrl;
  final String? videoUrl;

  @override
  State<LessonThumbnailBanner> createState() => _LessonThumbnailBannerState();
}

class _LessonThumbnailBannerState extends State<LessonThumbnailBanner> {
  VideoPlayerController? _frameController;
  bool _videoFrameReady = false;
  bool _imageFailed = false;

  bool get _isRunningTest {
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  String? _resolveImageThumbnailUrl() {
    if (_imageFailed) return null;
    final direct = (widget.thumbnailUrl ?? '').trim();
    if (direct.isNotEmpty) return direct;

    final vid = (widget.videoUrl ?? '').trim();
    if (vid.contains('res.cloudinary.com') && vid.contains('/video/upload/')) {
      final replacedExt = vid.replaceFirst(
        RegExp(r'\.(mp4|webm|mov|mkv)(\?.*)?$', caseSensitive: false),
        '.jpg',
      );
      if (replacedExt != vid) {
        return replacedExt.replaceFirst(
          '/video/upload/',
          '/video/upload/so_1/',
        );
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _maybeInitAutoVideoFrame();
  }

  @override
  void didUpdateWidget(covariant LessonThumbnailBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl ||
        oldWidget.thumbnailUrl != widget.thumbnailUrl) {
      _imageFailed = false;
      _disposeFrameController();
      _maybeInitAutoVideoFrame();
    }
  }

  Future<void> _maybeInitAutoVideoFrame() async {
    if (_isRunningTest) return;
    if (_resolveImageThumbnailUrl() != null) return;
    final vid = (widget.videoUrl ?? '').trim();
    if (vid.isEmpty || (!vid.startsWith('http://') && !vid.startsWith('https://'))) {
      return;
    }

    final ctrl = VideoPlayerController.networkUrl(Uri.parse(vid));
    _frameController = ctrl;
    try {
      await ctrl.initialize();
      await ctrl.setVolume(0);
      final dur = ctrl.value.duration;
      final seekTarget = dur.inMilliseconds > 1500
          ? const Duration(milliseconds: 1200)
          : Duration(milliseconds: (dur.inMilliseconds * 0.25).round());
      await ctrl.seekTo(seekTarget);
      await ctrl.pause();
      if (mounted && _frameController == ctrl) {
        setState(() => _videoFrameReady = true);
      }
    } catch (_) {
      if (_frameController == ctrl) {
        _disposeFrameController();
      }
    }
  }

  void _disposeFrameController() {
    final prev = _frameController;
    _frameController = null;
    _videoFrameReady = false;
    prev?.dispose();
  }

  @override
  void dispose() {
    _disposeFrameController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedImgUrl = _resolveImageThumbnailUrl();
    final hasVisualMedia = resolvedImgUrl != null || _videoFrameReady;

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Container(
        height: widget.height,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: widget.palette,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Fallback decorative orbs + icon when no image/video frame yet
            if (!hasVisualMedia) ...[
              Positioned(
                right: -22,
                top: -24,
                child: Container(
                  width: 105,
                  height: 105,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.11),
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: widget.height > 115 ? 58 : 46,
                  height: widget.height > 115 ? 58 : 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Icon(
                    widget.fallbackIcon,
                    color: Colors.white,
                    size: widget.height > 115 ? 30 : 24,
                  ),
                ),
              ),
            ],

            // Priority 1 & 2: Custom Admin Thumbnail or Cloudinary Frame JPG
            if (resolvedImgUrl != null && !_isRunningTest)
              Image.network(
                resolvedImgUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && !_imageFailed) {
                      setState(() => _imageFailed = true);
                      _maybeInitAutoVideoFrame();
                    }
                  });
                  return const SizedBox.shrink();
                },
              )
            // Priority 3: Real Paused Frame from Video URL
            else if (_videoFrameReady &&
                _frameController != null &&
                _frameController!.value.isInitialized)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: _frameController!.value.size.width <= 0
                      ? 320
                      : _frameController!.value.size.width,
                  height: _frameController!.value.size.height <= 0
                      ? 180
                      : _frameController!.value.size.height,
                  child: VideoPlayer(_frameController!),
                ),
              ),

            // Subtle top/bottom gradient scrim over real photo/video thumbnails
            if (hasVisualMedia)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.38),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.42),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),

            // Top-left Lesson Badge
            Positioned(
              top: 9,
              left: 9,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.48),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  widget.topLeftBadge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),

            // Top-right Duration Pill
            if (widget.topRightDuration != null)
              Positioned(
                top: 9,
                right: 9,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.48),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 11.5,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 3.5),
                      Text(
                        widget.topRightDuration!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Bottom-right Play or Completed Badge
            if (widget.showPlayFloatingButton)
              Positioned(
                bottom: 9,
                right: 9,
                child: Container(
                  width: widget.height > 115 ? 36 : 30,
                  height: widget.height > 115 ? 36 : 30,
                  decoration: BoxDecoration(
                    color: widget.isCompleted
                        ? AppColors.success
                        : Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Icon(
                    widget.isCompleted
                        ? Icons.check_rounded
                        : Icons.play_arrow_rounded,
                    color: widget.isCompleted
                        ? Colors.white
                        : widget.palette.first,
                    size: widget.height > 115 ? 21 : 18,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
