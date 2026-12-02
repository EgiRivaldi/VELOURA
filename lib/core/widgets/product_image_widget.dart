import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class ProductImageWidget extends StatelessWidget {
  final String imageUrl;
  final String? category;
  final double? iconSize;
  final BorderRadius? borderRadius;
  final bool isOutOfStock;

  const ProductImageWidget({
    super.key,
    required this.imageUrl,
    this.category,
    this.iconSize = 48,
    this.borderRadius,
    this.isOutOfStock = false,
  });

  IconData _getCategoryIcon(String? cat) {
    switch (cat?.toLowerCase()) {
      case 'tas':
        return Icons.shopping_bag_outlined;
      case 'sepatu':
        return Icons.directions_walk_outlined;
      case 'sandal':
        return Icons.flip_to_back_outlined;
      case 'dompet':
        return Icons.account_balance_wallet_outlined;
      default:
        return Icons.style_outlined;
    }
  }

  Widget _buildPlaceholder() {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: isOutOfStock
            ? AppColors.grey300.withValues(alpha: 0.5)
            : AppColors.lightPink.withValues(alpha: 0.5),
        borderRadius: borderRadius,
      ),
      child: Center(
        child: Icon(
          _getCategoryIcon(category),
          size: iconSize,
          color: isOutOfStock
              ? AppColors.grey500
              : AppColors.primary.withValues(alpha: 0.8),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleanUrl = imageUrl.trim();

    if (cleanUrl.startsWith('data:image') ||
        cleanUrl.startsWith('/9j/') ||
        cleanUrl.startsWith('iVBORw') ||
        cleanUrl.contains('base64,')) {
      try {
        final content = cleanUrl.contains('base64,')
            ? cleanUrl.split('base64,').last
            : cleanUrl;
        final bytes = base64Decode(content.trim());
        return ClipRRect(
          borderRadius: borderRadius ?? BorderRadius.zero,
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (context, error, stackTrace) {
              return _buildPlaceholder();
            },
          ),
        );
      } catch (_) {
        return _buildPlaceholder();
      }
    }

    if (cleanUrl.startsWith('http://') || cleanUrl.startsWith('https://')) {
      return ClipRRect(
        borderRadius: borderRadius ?? BorderRadius.zero,
        child: Image.network(
          cleanUrl,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return _buildPlaceholder();
          },
          errorBuilder: (context, error, stackTrace) {
            return _buildPlaceholder();
          },
        ),
      );
    }

    if (cleanUrl.startsWith('assets/')) {
      return ClipRRect(
        borderRadius: borderRadius ?? BorderRadius.zero,
        child: Image.asset(
          cleanUrl,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (context, error, stackTrace) {
            return _buildPlaceholder();
          },
        ),
      );
    }

    return _buildPlaceholder();
  }
}

