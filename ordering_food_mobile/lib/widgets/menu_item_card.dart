import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shimmer/shimmer.dart';

import '../models/menu_item.dart';
import '../theme/app_tokens.dart';
import '../utils/menu_image_url.dart';

class MenuItemCard extends StatelessWidget {
  const MenuItemCard({
    super.key,
    required this.item,
    required this.onAdd,
    required this.onRemove,
    this.quantity = 0,
    this.onImageTap,
  });

  final MenuItem item;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final int quantity;
  final VoidCallback? onImageTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outOfStock = item.stock <= 0;

    return Semantics(
      label: '${item.name}, ${item.price.toStringAsFixed(0)} FCFA, stock ${item.stock}',
      button: true,
      child: GestureDetector(
        onTap: outOfStock ? null : () {
          HapticFeedback.lightImpact();
          onAdd();
        },
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.03),
                blurRadius: 15,
                offset: Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image Section
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _MenuItemImage(
                      imageUrl: item.imageUrl,
                      outOfStock: outOfStock,
                      onTap: onImageTap,
                    ),
                    // Stock Badge
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 51),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Stock: ${item.stock}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Info Section
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.categoryName} · ${item.code}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTokens.grey600,
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${item.price.toStringAsFixed(0)} F',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: AppTokens.primary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (quantity > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _CircleButton(
                                icon: Icons.remove,
                                onTap: onRemove,
                                color: AppTokens.grey200,
                                iconColor: AppTokens.primary,
                                size: 28,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '$quantity',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              _CircleButton(
                                icon: Icons.add,
                                onTap: outOfStock ? null : onAdd,
                                color: outOfStock ? AppTokens.grey200 : AppTokens.primary,
                                iconColor: outOfStock ? AppTokens.grey600 : Colors.white,
                                size: 28,
                              ),
                            ],
                          )
                        else
                          _CircleButton(
                            icon: Icons.add,
                            onTap: outOfStock ? null : onAdd,
                            color: outOfStock ? AppTokens.grey200 : AppTokens.primary,
                            iconColor: outOfStock ? AppTokens.grey600 : Colors.white,
                            size: 32,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuItemImage extends StatelessWidget {
  const _MenuItemImage({this.imageUrl, required this.outOfStock, this.onTap});

  final String? imageUrl;
  final bool outOfStock;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget imageContent;

    if (imageUrl != null && imageUrl!.isNotEmpty) {
      imageContent = CachedNetworkImage(
        imageUrl: resolveMenuImageUrl(imageUrl) ?? imageUrl!,
        fit: BoxFit.cover,
        placeholder: (_, __) => Shimmer.fromColors(
          baseColor: AppTokens.grey200,
          highlightColor: AppTokens.grey100,
          child: Container(color: AppTokens.grey200),
        ),
        errorWidget: (_, __, ___) => _fallback(),
      );
    } else {
      imageContent = _fallback();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        imageContent,
        if (outOfStock)
          Container(
            color: Colors.black.withValues(alpha: 153),
            alignment: Alignment.center,
            child: const Text(
              'Out of stock',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _fallback() {
    return Container(
      color: const Color(0xFFFFF0B3), // Matches background:#FFF0B3 from HTML
      alignment: Alignment.center,
      child: Icon(Icons.restaurant_rounded, color: AppTokens.accentDark, size: 40),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.onTap,
    required this.color,
    required this.iconColor,
    this.size = 32,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final Color iconColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap == null ? null : () {
        HapticFeedback.lightImpact();
        onTap!();
      },
      borderRadius: BorderRadius.circular(size / 2),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: iconColor,
          size: size * 0.56,
        ),
      ),
    );
  }
}
