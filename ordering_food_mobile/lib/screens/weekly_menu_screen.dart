import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../models/menu_item.dart';
import '../services/menu_service.dart';
import '../utils/menu_image_url.dart';

const _navy2  = Color(0xFF001A45);
const _navy   = Color(0xFF002B6B);
const _muted  = Color(0xFF6B7A99);
const _white  = Colors.white;
const _border = Color(0xFFE2E9F5);
const _text   = Color(0xFF0D1B3E);
const _gold   = Color(0xFFF5C518);
const _bg     = Color(0xFFF4F7FC);
const _red    = Color(0xFF8B1A1A);

class WeeklyMenuScreen extends StatefulWidget {
  const WeeklyMenuScreen({super.key});

  @override
  State<WeeklyMenuScreen> createState() => _WeeklyMenuScreenState();
}

class _WeeklyMenuScreenState extends State<WeeklyMenuScreen> {
  late Future<void> _future;

  List<MenuItem> _items = const [];
  final Map<int, Set<String>> _week = {
    1: <String>{}, 2: <String>{}, 3: <String>{}, 4: <String>{}, 
    5: <String>{}, 6: <String>{}, 7: <String>{},
  };

  int _weekday = 1;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _load() async {
    final svc = context.read<MenuService>();
    final results = await Future.wait([
      svc.fetchMenuItemsAdmin(),
      svc.fetchWeeklyMenu(),
    ]);

    final items = results[0] as List<MenuItem>;
    final week = results[1] as Map<int, List<String>>;

    for (final entry in _week.entries) {
      entry.value..clear()..addAll(week[entry.key] ?? const []);
    }

    setState(() {
      _items = items;
    });
  }

  String _weekdayLabel(int w) {
    switch (w) {
      case 1: return 'Monday';
      case 2: return 'Tuesday';
      case 3: return 'Wednesday';
      case 4: return 'Thursday';
      case 5: return 'Friday';
      case 6: return 'Saturday';
      case 7: return 'Sunday';
      default: return '$w';
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      final svc = context.read<MenuService>();
      final payload = <int, List<String>>{};
      for (final entry in _week.entries) {
        payload[entry.key] = entry.value.toList()..sort();
      }
      await svc.updateWeeklyMenu(payload);

      if (!mounted) return;
      _showSnack('Weekly menu saved ✓', success: true);
    } catch (_) {
      if (!mounted) return;
      _showSnack('Error saving menu');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String msg, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      backgroundColor: success ? _navy2 : _red,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final selectedSet = _week[_weekday] ?? <String>{};

    return Container(
      color: _bg,
      child: Column(
        children: [
          /* --- TOP HEADER --- */
          Container(
            padding: const EdgeInsets.all(28),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Weekly Schedule', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _navy2)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(width: 7, height: 7, decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        const Text('Manage the visual menu for students', style: TextStyle(fontSize: 12, color: _muted)),
                      ],
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _gold, foregroundColor: _navy2, elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: _saving ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: _navy2)) : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Save menu', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),

          /* --- WEEKDAY SELECTOR --- */
          Container(
            height: 45,
            margin: const EdgeInsets.symmetric(horizontal: 28),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final w = index + 1;
                final isSelected = w == _weekday;
                return GestureDetector(
                  onTap: () => setState(() => _weekday = w),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: isSelected ? _navy : _white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: isSelected ? _navy : _border),
                      boxShadow: isSelected ? [BoxShadow(color: _navy.withValues(alpha: 0.2), blurRadius: 8, offset: const Offset(0, 2))] : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _weekdayLabel(w),
                      style: TextStyle(
                        color: isSelected ? _white : _muted,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          
          const SizedBox(height: 24),

          /* --- ITEMS GRID --- */
          Expanded(
            child: FutureBuilder<void>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: _navy));
                }
                if (snapshot.hasError) {
                  return Center(child: TextButton(onPressed: () => setState(() => _future = _load()), child: const Text('Error: Retry')));
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final crossAxisCount = constraints.maxWidth > 1000 ? 4 : (constraints.maxWidth > 650 ? 3 : 2);
                    
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(28, 0, 28, 40),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 0.72,
                      ),
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final it = _items[index];
                        final isSelected = selectedSet.contains(it.id);
                        
                        return _SelectionMenuItemCard(
                          item: it,
                          isSelected: isSelected,
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                selectedSet.remove(it.id);
                              } else {
                                selectedSet.add(it.id);
                              }
                            });
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectionMenuItemCard extends StatelessWidget {
  const _SelectionMenuItemCard({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final MenuItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? _gold : _border,
            width: isSelected ? 2.5 : 1,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(color: _gold.withValues(alpha: 0.2), blurRadius: 10, spreadRadius: 1)
            else
              BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image Area
            Expanded(
              flex: 12,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  (item.imageUrl != null && item.imageUrl!.isNotEmpty)
                    ? CachedNetworkImage(
                        imageUrl: resolveMenuImageUrl(item.imageUrl) ?? item.imageUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_,__) => Container(color: _bg),
                        errorWidget: (_,__,___) => const Icon(Icons.fastfood_rounded, color: _muted),
                      )
                    : Container(color: const Color(0xFFFFF0B3), child: const Icon(Icons.restaurant_rounded, color: _gold, size: 30)),
                  
                  // Selection Overlay
                  if (isSelected)
                    Container(
                      color: _navy.withValues(alpha: 0.1),
                      alignment: Alignment.center,
                    ),
                  
                  // Top Selection Badge
                  Positioned(
                    top: 10, right: 10,
                    child: Container(
                      width: 24, height: 24,
                      decoration: BoxDecoration(
                        color: isSelected ? _gold : _white,
                        shape: BoxShape.circle,
                        border: Border.all(color: isSelected ? _gold : _border, width: 2),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4)],
                      ),
                      child: isSelected 
                        ? const Icon(Icons.check, size: 14, color: _navy2) 
                        : null,
                    ),
                  ),
                ],
              ),
            ),
            
            // Info Area
            Expanded(
              flex: 8,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: _text),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(item.categoryName,
                      style: const TextStyle(color: _muted, fontSize: 10, fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${item.price.toInt()} F',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: _navy),
                        ),
                        if (isSelected)
                          const Text('ADDED', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w900, color: _gold, letterSpacing: 0.5)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
