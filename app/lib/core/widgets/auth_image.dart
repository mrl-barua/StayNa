import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../theme/app_colors.dart';
import 'skeleton.dart';

/// Private images (payment proofs) are served behind auth, so
/// CachedNetworkImage cannot load them; fetch the bytes through Dio (which
/// attaches and refreshes the token) and cache them for the session.
final authImageBytesProvider =
    FutureProvider.family<Uint8List, String>((ref, path) async {
  final response = await ref.watch(dioProvider).get<List<int>>(
        '/files/$path',
        options: Options(responseType: ResponseType.bytes),
      );
  return Uint8List.fromList(response.data ?? const []);
});

/// An auth-protected image with a skeleton placeholder (reserves space —
/// give it bounded size, e.g. via AspectRatio or a sized parent).
class AuthImage extends ConsumerWidget {
  const AuthImage({super.key, required this.path, this.fit = BoxFit.cover});

  final String path;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(authImageBytesProvider(path)).when(
          loading: () => const SkeletonBox(
            width: double.infinity,
            height: double.infinity,
            radius: 0,
          ),
          error: (_, __) => ColoredBox(
            color: context.colors.background,
            child: Icon(
              Icons.broken_image_outlined,
              color: context.colors.textSecondary,
            ),
          ),
          data: (bytes) => Image.memory(bytes, fit: fit, gaplessPlayback: true),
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
                tooltip: 'Close',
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
