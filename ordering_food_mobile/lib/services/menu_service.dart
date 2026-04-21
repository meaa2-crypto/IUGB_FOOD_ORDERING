import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_client.dart';
import '../models/menu_item.dart';
import '../models/menu_item_option.dart';
import '../models/time_slot.dart';
import '../models/delivery_zone.dart';

class MenuService {
  MenuService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  final Map<String, String?> _menuItemsETagByKey = {};
  final Map<String, List<MenuItem>?> _menuItemsCacheByKey = {};

  String _menuKey({String? date}) => date == null ? 'today' : 'date:$date';

  void clearMenuCache({String? date}) {
    final key = _menuKey(date: date);
    _menuItemsETagByKey.remove(key);
    _menuItemsCacheByKey.remove(key);
  }

  Future<List<MenuItem>> fetchMenuItems({String? date}) async {
    final key = _menuKey(date: date);
    final etag = _menuItemsETagByKey[key];

    final res = await _api.dio.get(
      '/api/menu-items',
      queryParameters: date == null ? null : {'date': date},
      options: Options(
        headers: {if (etag != null) 'If-None-Match': etag},
        validateStatus: (s) => s != null && s < 500,
      ),
    );

    if (res.statusCode == 304) {
      final cached = _menuItemsCacheByKey[key];
      if (cached != null) return cached;
      final res2 = await _api.dio.get(
        '/api/menu-items',
        queryParameters: date == null ? null : {'date': date},
      );
      final data2 = res2.data as Map<String, dynamic>;
      final items2 = (data2['items'] as List).cast<Map<String, dynamic>>();
      _menuItemsCacheByKey[key] = items2.map(MenuItem.fromJson).toList();
      _menuItemsETagByKey[key] = res2.headers.value('etag');
      return _menuItemsCacheByKey[key]!;
    }

    final data = res.data as Map<String, dynamic>;
    final items = (data['items'] as List).cast<Map<String, dynamic>>();
    _menuItemsCacheByKey[key] = items.map(MenuItem.fromJson).toList();
    _menuItemsETagByKey[key] = res.headers.value('etag');
    return _menuItemsCacheByKey[key]!;
  }

  Future<List<MenuItemOption>> fetchMenuItemOptions(String menuItemId) async {
    final res = await _api.dio.get('/api/menu-items/$menuItemId/options');
    final data = res.data as Map<String, dynamic>;
    final opts = (data['options'] as List).cast<Map<String, dynamic>>();
    return opts.map(MenuItemOption.fromJson).toList();
  }

  Future<List<MenuItemOption>> fetchMenuItemOptionsAdmin(String menuItemId) async {
    final res = await _api.dio.get('/api/menu-items/$menuItemId/options/admin');
    final data = res.data as Map<String, dynamic>;
    final opts = (data['options'] as List).cast<Map<String, dynamic>>();
    return opts.map(MenuItemOption.fromJson).toList();
  }

  Future<String> createMenuItemOption({
    required String menuItemId,
    required String name,
    required double priceDelta,
    required bool isActive,
  }) async {
    final res = await _api.dio.post(
      '/api/menu-items/$menuItemId/options',
      data: {'name': name, 'priceDelta': priceDelta, 'isActive': isActive},
    );
    final data = res.data as Map<String, dynamic>;
    return data['id']?.toString() ?? '';
  }

  Future<void> updateMenuItemOption({
    required String menuItemId,
    required int optionId,
    required String name,
    required double priceDelta,
    required bool isActive,
  }) async {
    await _api.dio.patch(
      '/api/menu-items/$menuItemId/options/$optionId',
      data: {'name': name, 'priceDelta': priceDelta, 'isActive': isActive},
    );
  }

  Future<List<MenuItem>> fetchMenuItemsAdmin({bool includeInactive = false}) async {
    final res = await _api.dio.get(
      '/api/menu-items/admin',
      queryParameters: includeInactive ? {'includeInactive': '1'} : null,
    );
    final data = res.data as Map<String, dynamic>;
    final items = (data['items'] as List).cast<Map<String, dynamic>>();
    return items.map(MenuItem.fromJson).toList();
  }

  Future<List<Map<String, dynamic>>> fetchCategories() async {
    final res = await _api.dio.get('/api/categories');
    final data = res.data as Map<String, dynamic>;
    final cats = (data['categories'] as List).cast<Map<String, dynamic>>();
    return cats
        .map(
          (c) => {
            'id': c['id']?.toString() ?? c['menuID']?.toString() ?? '',
            'name': c['name']?.toString() ?? '',
          },
        )
        .toList();
  }

  Future<String> createMenuItem({
    required String code,
    required String name,
    required String categoryId,
    required double price,
    required int stock,
    required bool isActive,
    String? imageUrl,
  }) async {
    final res = await _api.dio.post(
      '/api/menu-items',
      data: {
        'code': code,
        'name': name,
        'menuID': categoryId,
        'price': price,
        'imageUrl': imageUrl,
        'stock': stock,
        'isActive': isActive,
      },
    );
    final data = res.data as Map<String, dynamic>;
    return data['id']?.toString() ?? '';
  }

  Future<String> uploadImage(XFile imageFile) async {
    final fileName = imageFile.name;
    
    FormData formData;
    if (kIsWeb) {
      final bytes = await imageFile.readAsBytes();
      formData = FormData.fromMap({
        'image': MultipartFile.fromBytes(bytes, filename: fileName),
      });
    } else {
      formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(imageFile.path, filename: fileName),
      });
    }
    
    final res = await _api.dio.post(
      '/api/upload',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    
    final data = res.data as Map<String, dynamic>;
    return data['url']?.toString() ?? '';
  }

  Future<void> updateMenuItem({
    required String id,
    required String code,
    required String name,
    required String categoryId,
    required double price,
    required int stock,
    required bool isActive,
    String? imageUrl,
  }) async {
    await _api.dio.patch(
      '/api/menu-items/$id',
      data: {
        'code': code,
        'name': name,
        'menuID': categoryId,
        'price': price,
        'imageUrl': imageUrl,
        'stock': stock,
        'isActive': isActive,
      },
    );
  }

  Future<void> updateMenuItemStock({
    required String id,
    required int stock,
  }) async {
    await _api.dio.patch('/api/menu-items/$id/stock', data: {'stock': stock});
  }

  Future<Map<String, dynamic>> deleteMenuItem({required String id}) async {
    final res = await _api.dio.delete('/api/menu-items/$id');
    return (res.data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> deleteMenuItemOption({
    required String menuItemId,
    required int optionId,
  }) async {
    final res = await _api.dio.delete(
      '/api/menu-items/$menuItemId/options/$optionId',
    );
    return (res.data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> fetchLowStockMenuItems({int? threshold}) async {
    final res = await _api.dio.get(
      '/api/menu-items/low-stock',
      queryParameters: threshold == null ? null : {'threshold': threshold},
    );
    final data = res.data as Map<String, dynamic>;
    final items = (data['items'] as List).cast<Map<String, dynamic>>();
    return {
      'threshold': (data['threshold'] as num).toInt(),
      'items': items.map(MenuItem.fromJson).toList(),
    };
  }

  Future<List<TimeSlot>> fetchTimeSlots() async {
    final res = await _api.dio.get('/api/time-slots');
    final data = res.data as Map<String, dynamic>;
    final raw = data['timeSlots'] ?? data['slots'];
    final slots = (raw as List).cast<Map<String, dynamic>>();
    return slots.map(TimeSlot.fromJson).toList();
  }

  Future<List<DeliveryZone>> fetchDeliveryZones({bool includeInactive = false}) async {
    final res = await _api.dio.get(
      '/api/delivery-zones',
      queryParameters: includeInactive ? {'includeInactive': '1'} : null,
    );
    final data = res.data as Map<String, dynamic>;
    final zones = (data['zones'] as List).cast<Map<String, dynamic>>();
    return zones.map(DeliveryZone.fromJson).toList();
  }

  Future<String> createDeliveryZone({required String name}) async {
    final res = await _api.dio.post(
      '/api/delivery-zones',
      data: {'name': name},
    );
    final data = res.data as Map<String, dynamic>;
    return data['id']?.toString() ?? '';
  }

  Future<void> updateDeliveryZone({
    required String id,
    required String name,
    bool? isActive,
  }) async {
    final data = <String, dynamic>{'name': name};
    if (isActive != null) data['isActive'] = isActive;
    await _api.dio.patch('/api/delivery-zones/$id', data: data);
  }

  Future<Map<String, dynamic>> deleteDeliveryZone({required String id}) async {
    final res = await _api.dio.delete('/api/delivery-zones/$id');
    return (res.data as Map<String, dynamic>);
  }

  Future<Map<int, List<String>>> fetchWeeklyMenu() async {
    final res = await _api.dio.get('/api/menu-schedule/week');
    final data = res.data as Map<String, dynamic>;
    final week = (data['week'] as Map).cast<String, dynamic>();

    final out = <int, List<String>>{};
    for (final entry in week.entries) {
      final weekday = int.tryParse(entry.key);
      if (weekday == null) continue;
      final v = entry.value;
      if (v is List) {
        out[weekday] = v.map((e) => e.toString()).toList();
      }
    }
    return out;
  }

  Future<void> updateWeeklyMenu(Map<int, List<String>> week) async {
    final payload = <String, dynamic>{};
    for (final entry in week.entries) {
      payload[entry.key.toString()] = entry.value;
    }
    await _api.dio.put('/api/menu-schedule/week', data: {'week': payload});
  }
}
