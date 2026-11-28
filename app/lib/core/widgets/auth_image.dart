import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../api/api_client.dart';
import '../theme/app_colors.dart';
import 'skeleton.dart';

/// Private images (payment proofs) are served behind auth, so
/// CachedNetworkImage cannot load them; fetch the bytes through Dio (which
/// attaches and refreshes the token).
///
/// `autoDispose`: the decoded bytes are freed as soon as no widget watches the
/// image, instead of being held for the whole session. This avoids unbounded
/// memory growth on long proof lists and removes a cross-user leak vector (the
/// previous user's image bytes lingering after a sign-out).
final authImageBytesProvider =
    FutureProvider.autoDispose.family<Uint8List, String>((ref, path) async {
  // URL-encode each path segment but keep the `/` separators, so a path like
  // `proofs/2026 06/a b.jpg` is transmitted safely without corrupting the route.
  final safePath = path.split('/').map(Uri.encodeComponent).join('/');
  final response = await ref.watch(dioProvider).get<List<int>>(
        '/files/$safePath',
        options: Options(responseType: ResponseType.bytes),
      );
  return Uint8List.fromList(response.data ?? const []);
});

/// An auth-protected image with a skeleton placeholder (reserves space —
/// give it bounded size, e.g. via AspectRatio or a sized parent).
///
/// For small tiles (avatars, proof thumbnails) pass [cacheWidth]/[cacheHeight]
/// (logical px — devicePixelRatio is applied here) so the bytes decode at tile
/// size instead of full camera resolution. Leave both null for full-screen
/// viewing.
class AuthImage extends ConsumerWidget {
  const AuthImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.cacheHeight,
  });

  final String path;
  final BoxFit fit;
  final int? cacheWidth;
  final int? cacheHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ref.watch(authImageBytesProvider(path)).when(
          loading: () => const SkeletonBox(
            width: double.infinity,
            height: double.infinity,
            radius: 0,
          ),
          // A missing or unreadable photo is an empty state, not a broken
          // image: a sunk placeholder that says what belongs here. Small
          // thumbnails have no room for the sentence and show the icon alone.
          error: (_, __) => ColoredBox(
            color: context.colors.sunk,
            child: LayoutBuilder(
              builder: (context, box) {
                final roomy = box.maxWidth >= 160 && box.maxHeight >= 96;
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.photo_camera_outlined,
                        color: context.colors.textSecondary,
                        semanticLabel:
                            roomy ? null : context.l10n.imageUnavailable,
                      ),
                      if (roomy) ...[
                        const SizedBox(height: 8),
                        Text(
                          context.l10n.imageUnavailable,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          data: (bytes) => Image.memory(
            bytes,
            fit: fit,
            gaplessPlayback: true,
            cacheWidth:
                cacheWidth == null ? null : (cacheWidth! * dpr).round(),
            cacheHeight:
                cacheHeight == null ? null : (cacheHeight! * dpr).round(),
          ),
        );
  }
}

/// Full-screen pinch-to-zoom viewer for a private image.
void showAuthImageViewer(BuildContext context, String path) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 5,
              child: AuthImage(path: path, fit: BoxFit.contain),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: SafeArea(
              child: IconButton(
                tooltip: dialogContext.l10n.commonClose,
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
