import 'package:flutter/foundation.dart';

import '../models/delivery_zone.dart';
import '../models/menu_item.dart';
import '../models/menu_item_option.dart';
import '../models/time_slot.dart';

class CartLine {
  CartLine({required this.item, required this.quantity, required this.options});

  final MenuItem item;
  int quantity;
  final List<MenuItemOption> options;

  double get unitTotal =>
      item.price + options.fold(0.0, (sum, o) => sum + o.priceDelta);

  double get lineTotal => unitTotal * quantity;

  List<int> get optionIds {
    final ids = options.map((o) => o.id).toList()..sort();
    return ids;
  }

  String get optionsLabel {
    if (options.isEmpty) return '';
    return options.map((o) => o.name).join(', ');
  }
}

class CartProvider extends ChangeNotifier {
  final Map<String, CartLine> _lines = {};

  String deliveryType = 'delivery';
  TimeSlot? selectedTimeSlot;
  DeliveryZone? selectedZone;

  List<CartLine> get lines => _lines.values.toList();

  int get totalItems => _lines.values.fold(0, (sum, l) => sum + l.quantity);

  double get totalPrice =>
      _lines.values.fold(0.0, (sum, l) => sum + l.lineTotal);

  String _keyFor(MenuItem item, List<MenuItemOption> options) {
    final ids = options.map((o) => o.id).toList()..sort();
    return '${item.id}:${ids.join('-')}';
  }

  void add(MenuItem item, {List<MenuItemOption> options = const []}) {
    final key = _keyFor(item, options);
    final existing = _lines[key];
    if (existing == null) {
      _lines[key] = CartLine(
        item: item,
        quantity: 1,
        options: List.of(options),
      );
    } else {
      existing.quantity += 1;
    }
    notifyListeners();
  }

  void updateLineOptions(CartLine line, List<MenuItemOption> newOptions) {
    final oldKey = _keyFor(line.item, line.options);
    final existing = _lines[oldKey];
    if (existing == null) return;

    final newKey = _keyFor(line.item, newOptions);
    if (newKey == oldKey) return;

    final qty = existing.quantity;
    _lines.remove(oldKey);

    final target = _lines[newKey];
    if (target == null) {
      _lines[newKey] = CartLine(
        item: line.item,
        quantity: qty,
        options: List.of(newOptions),
      );
    } else {
      target.quantity += qty;
    }

    notifyListeners();
  }

  void remove(MenuItem item) {
    // Backward-compatible helper used by MenuScreen: remove one unit.
    // Prefer removing the "no options" line if present.
    final emptyKey = _keyFor(item, const []);
    final emptyLine = _lines[emptyKey];
    if (emptyLine != null) {
      removeLine(emptyLine);
      return;
    }

    // Otherwise remove the first matching line.
    for (final line in _lines.values) {
      if (line.item.id == item.id) {
        removeLine(line);
        return;
      }
    }
  }

  int getItemQuantity(String itemId) {
    return _lines.values
        .where((l) => l.item.id == itemId)
        .fold(0, (sum, l) => sum + l.quantity);
  }

  void incrementLine(CartLine line) {
    final key = _keyFor(line.item, line.options);
    final existing = _lines[key];
    if (existing != null) {
      existing.quantity += 1;
      notifyListeners();
    }
  }

  void removeLine(CartLine line) {
    final key = _keyFor(line.item, line.options);
    final existing = _lines[key];
    if (existing == null) return;

    existing.quantity -= 1;
    if (existing.quantity <= 0) {
      _lines.remove(key);
    }
    notifyListeners();
  }

  void deleteLine(CartLine line) {
    final key = _keyFor(line.item, line.options);
    if (_lines.remove(key) != null) {
      notifyListeners();
    }
  }

  void clear() {
    _lines.clear();
    selectedTimeSlot = null;
    selectedZone = null;
    deliveryType = 'delivery';
    notifyListeners();
  }

  void setDeliveryType(String type) {
    deliveryType = type;
    if (deliveryType == 'pickup') {
      selectedZone = null;
    }
    notifyListeners();
  }

  void setTimeSlot(TimeSlot? slot) {
    selectedTimeSlot = slot;
    notifyListeners();
  }

  void setZone(DeliveryZone? zone) {
    selectedZone = zone;
    notifyListeners();
  }

  List<Map<String, dynamic>> toOrderItemsPayload() {
    return _lines.values
        .map(
          (l) => {
            'menuItemId': l.item.id,
            'quantity': l.quantity,
            'options': l.optionIds,
            'unitPrice': l.unitTotal,
          },
        )
        .toList();
  }
}
