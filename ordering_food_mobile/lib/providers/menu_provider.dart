import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/delivery_zone.dart';
import '../models/menu_item.dart';
import '../models/time_slot.dart';
import '../services/menu_service.dart';
import '../services/socket_service.dart';

class MenuProvider extends ChangeNotifier {
  MenuProvider({
    required MenuService menuService,
    required SocketService socketService,
  }) : _menuService = menuService,
       _socketService = socketService;

  final MenuService _menuService;
  final SocketService _socketService;

  bool isLoading = false;
  String? error;

  List<MenuItem> items = [];
  List<TimeSlot> timeSlots = [];
  List<DeliveryZone> zones = [];

  final _stockEvents = StreamController<MenuStockEvent>.broadcast();
  Stream<MenuStockEvent> get stockEvents => _stockEvents.stream;

  StreamSubscription? _socketSub;

  Future<void> loadAll() async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _menuService.fetchMenuItems(),
        _menuService.fetchTimeSlots(),
        _menuService.fetchDeliveryZones(),
      ]);

      items = results[0] as List<MenuItem>;
      timeSlots = results[1] as List<TimeSlot>;
      zones = results[2] as List<DeliveryZone>;

      _startStockUpdatesListener();
    } catch (e) {
      error = 'Failed to load menu';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void _startStockUpdatesListener() {
    _socketSub ??= _socketService.events.listen((evt) {
      final type = evt['type']?.toString();
      if (type != 'menu.stock_updated') return;
      final data = evt['data'];
      if (data is! Map) return;
      final itemId = data['menuItemId']?.toString();
      final stock = data['stock'];
      if (itemId != null && itemId.isNotEmpty && stock is num) {
        updateStock(itemId, stock.toInt());
      }
    });
  }

  void updateStock(String menuItemId, int stock) {
    var changed = false;
    MenuItem? previous;
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      if (it.id == menuItemId) {
        previous = it;
        items[i] = MenuItem(
          id: it.id,
          code: it.code,
          name: it.name,
          categoryId: it.categoryId,
          categoryName: it.categoryName,
          price: it.price,
          stock: stock,
          isActive: it.isActive,
          imageUrl: it.imageUrl,
          avgRating: it.avgRating,
          reviewsCount: it.reviewsCount,
        );
        changed = true;
      }
    }

    if (previous != null && previous.stock > 0 && stock == 0) {
      _stockEvents.add(
        MenuStockEvent(
          menuItemId: menuItemId,
          name: previous.name,
          previousStock: previous.stock,
          newStock: stock,
        ),
      );
    }
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _stockEvents.close();
    super.dispose();
  }
}

class MenuStockEvent {
  MenuStockEvent({
    required this.menuItemId,
    required this.name,
    required this.previousStock,
    required this.newStock,
  });

  final String menuItemId;
  final String name;
  final int previousStock;
  final int newStock;
}
