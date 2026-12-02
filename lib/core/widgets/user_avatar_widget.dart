import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class UserAvatarWidget extends StatelessWidget {
  final String? avatarUrl;
  final String initial;
  final double radius;
  final Color backgroundColor;
  final BoxBorder? border;
  final double? fontSize;
  final double? emojiSize;

  const UserAvatarWidget({
    super.key,
    required this.avatarUrl,
    required this.initial,
    this.radius = 46,
    this.backgroundColor = AppColors.lightPink,
    this.border,
    this.fontSize,
    this.emojiSize,
  });

  @override
  Widget build(BuildContext context) {
    final double computedFontSize = fontSize ?? (radius * 0.75);
    final double computedEmojiSize = emojiSize ?? (radius * 0.95);

    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        border: border,
      ),
      child: _buildContent(computedFontSize, computedEmojiSize),
    );
  }

  Widget _buildContent(double computedFontSize, double computedEmojiSize) {
    if (avatarUrl != null && avatarUrl!.trim().isNotEmpty) {
      final trimmed = avatarUrl!.trim();

      // 1. Emoji Preset (misal: 🌸, 🎀, 💎, dsb.)
      if (trimmed.length <= 4) {
        return Center(
          child: Text(
            trimmed,
            style: TextStyle(fontSize: computedEmojiSize),
          ),
        );
      }

      // 2. Base64 Data URL dari file picker perangkat
      if (trimmed.startsWith('data:image') || trimmed.contains('base64,')) {
        try {
          final base64Content = trimmed.contains('base64,')
              ? trimmed.split('base64,').last
              : trimmed;
          final bytes = base64Decode(base64Content.trim());
          return ClipOval(
            child: Image.memory(
              bytes,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  _buildInitialText(computedFontSize),
            ),
          );
        } catch (_) {
          return _buildInitialText(computedFontSize);
        }
      }

      // 3. Regular HTTP / HTTPS Image URL
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        return ClipOval(
          child: Image.network(
            trimmed,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                _buildInitialText(computedFontSize),
          ),
        );
      }
    }

    // 4. Default: Huruf inisial nama
    return _buildInitialText(computedFontSize);
  }

  Widget _buildInitialText(double computedFontSize) {
    return Center(
      child: Text(
        initial.toUpperCase(),
        style: TextStyle(
          fontSize: computedFontSize,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

