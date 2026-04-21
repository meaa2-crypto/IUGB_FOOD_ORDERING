import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/menu_item.dart';
import '../services/menu_service.dart';
import '../services/settings_service.dart';
import '../theme/app_tokens.dart';

class StockManagementScreen extends StatefulWidget {
  const StockManagementScreen({super.key, this.initialLowOnly = false});

  final bool initialLowOnly;

  @override
  State<StockManagementScreen> createState() => _StockManagementScreenState();
}

class _StockManagementScreenState extends State<StockManagementScreen> {
  late Future<List<MenuItem>> _future;
  int _threshold = 5;
  bool _lowOnly = false;

  @override
  void initState() {
    super.initState();
    _lowOnly = widget.initialLowOnly;
    _future = _load();
    _loadThreshold();
  }

  Future<void> _loadThreshold() async {
    try {
      final svc = context.read<SettingsService>();
      final t = await svc.getLowStockThreshold();
      if (!mounted) return;
      setState(() {
        _threshold = t;
      });
    } catch (_) {
      // keep default
    }
  }

  Future<List<MenuItem>> _load() {
    final svc = context.read<MenuService>();
    return svc.fetchMenuItemsAdmin();
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    await _future;
    await _loadThreshold();
  }

  Future<void> _editThreshold() async {
    final controller = TextEditingController(text: _threshold.toString());

    final result = await showDialog<int?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Low stock threshold'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Threshold'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final v = int.tryParse(controller.text.trim());
                Navigator.of(context).pop(v);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (result == null) return;
    if (result < 0) return;
    if (!mounted) return;

    try {
      final svc = context.read<SettingsService>();
      await svc.updateLowStockThreshold(result);
      if (!mounted) return;
      setState(() {
        _threshold = result;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Threshold updated')));
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error: threshold update failed')),
      );
    }
  }

  Future<void> _editStock(MenuItem item) async {
    final controller = TextEditingController(text: item.stock.toString());

    final result = await showDialog<int?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Stock - ${item.code}'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'New stock'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final v = int.tryParse(controller.text.trim());
                Navigator.of(context).pop(v);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (result == null) return;
    if (!mounted) return;

    final newStock = result;
    if (newStock < 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Invalid stock')));
      return;
    }

    try {
      final svc = context.read<MenuService>();
      await svc.updateMenuItemStock(id: item.id, stock: newStock);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Stock updated')));
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error: stock update failed')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Stock management (threshold $_threshold)'),
        backgroundColor: AppTokens.primary,
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _lowOnly = !_lowOnly;
              });
            },
            icon: Icon(_lowOnly ? Icons.filter_alt : Icons.filter_alt_outlined),
          ),
          IconButton(onPressed: _editThreshold, icon: const Icon(Icons.tune)),
        ],
      ),
      body: FutureBuilder<List<MenuItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('Loading error')),
                ],
              ),
            );
          }

          final items = snapshot.data ?? const [];
          if (items.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('No items')),
                ],
              ),
            );
          }

          final visible = _lowOnly
              ? items.where((e) => e.stock <= _threshold).toList()
              : items;

          if (visible.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('No items in low stock')),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: visible.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final it = visible[index];

                final lowStock = it.stock <= _threshold;

                return ListTile(
                  title: Text('${it.code} - ${it.name}'),
                  subtitle: lowStock ? const Text('Low stock') : null,
                  trailing: Text(it.stock.toString()),
                  onTap: () => _editStock(it),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
