import 'package:flutter/material.dart';

import '../config/app_colors.dart';

class HallImage extends StatelessWidget {
  const HallImage({
    super.key,
    this.imageUrl,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.cacheHeight,
  });

  final String? imageUrl;
  final BoxFit fit;
  final int? cacheWidth;
  final int? cacheHeight;

  @override
  Widget build(BuildContext context) {
    final image = imageUrl?.trim() ?? '';
    if (image.startsWith('assets/')) {
      return Image.asset(
        image,
        fit: fit,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
        errorBuilder: (_, __, ___) => _localImage,
      );
    }
    if (image.isNotEmpty) {
      return Image.network(
        image,
        fit: fit,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
        errorBuilder: (_, __, ___) => _localImage,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              _localImage,
              const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                ),
              ),
            ],
          );
        },
      );
    }
    return _localImage;
  }

  Widget get _localImage => Container(
        color: AppColors.primaryLight,
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.apartment_rounded,
              color: AppColors.primary,
              size: 42,
            ),
            SizedBox(height: 8),
            Text(
              'Venue photo not available',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
}
