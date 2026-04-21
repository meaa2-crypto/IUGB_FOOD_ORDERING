import 'package:flutter/material.dart';

class AppTokens {
  AppTokens._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  static const double radiusSm = 10;
  static const double radiusMd = 16;
  static const double radiusFull = 999;

  static const Color primary = Color(0xFF002B6B);
  static const Color primaryLight = Color(0xFF0A3B8C);
  static const Color primaryDark = Color(0xFF001A45);

  static const Color accent = Color(0xFFF5C518);
  static const Color accentDark = Color(0xFFC89A00);
  static const Color warning = Color(0xFFFF9800);
  static const Color success = Color(0xFF0A5C38);
  static const Color error = Color(0xFF8B1A1A);

  static const Color grey50 = Color(0xFFF0F3FA);
  static const Color grey100 = Color(0xFFEEF4FF);
  static const Color grey200 = Color(0xFFE2E9F5);
  static const Color grey400 = Color(0xFFD4DCEE);
  static const Color grey600 = Color(0xFF6B7A99);
  static const Color grey900 = Color(0xFF0D1B3E);

  static Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFFFF3E0);
      case 'confirmed':
        return const Color(0xFFE3F2FD);
      case 'preparing':
        return const Color(0xFFF3E5F5);
      case 'ready':
        return const Color(0xFFE8F5E9);
      case 'picked_up':
        return const Color(0xFFE0F7FA);
      case 'out_for_delivery':
        return const Color(0xFFE0F7FA);
      case 'delivered':
        return const Color(0xFFE8F5E9);
      case 'cancelled':
        return const Color(0xFFFFEBEE);
      default:
        return grey100;
    }
  }

  static Color statusForeground(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFE65100);
      case 'confirmed':
        return const Color(0xFF0D47A1);
      case 'preparing':
        return const Color(0xFF6A1B9A);
      case 'ready':
        return const Color(0xFF1B5E20);
      case 'picked_up':
        return const Color(0xFF006064);
      case 'out_for_delivery':
        return const Color(0xFF006064);
      case 'delivered':
        return const Color(0xFF1B5E20);
      case 'cancelled':
        return const Color(0xFFB71C1C);
      default:
        return grey600;
    }
  }

  static IconData statusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Icons.hourglass_empty_rounded;
      case 'confirmed':
        return Icons.check_circle_outline_rounded;
      case 'preparing':
        return Icons.restaurant_rounded;
      case 'ready':
        return Icons.inventory_2_outlined;
      case 'picked_up':
        return Icons.shopping_bag_outlined;
      case 'out_for_delivery':
        return Icons.delivery_dining_rounded;
      case 'delivered':
        return Icons.done_all_rounded;
      case 'cancelled':
        return Icons.cancel_outlined;
      default:
        return Icons.help_outline_rounded;
    }
  }

  static String statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'preparing':
        return 'Preparing';
      case 'ready':
        return 'Ready';
      case 'picked_up':
        return 'Picked Up';
      case 'out_for_delivery':
        return 'Out for Delivery';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }
}
