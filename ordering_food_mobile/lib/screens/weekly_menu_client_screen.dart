import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../models/menu_item.dart';
import '../services/menu_service.dart';
import '../utils/menu_image_url.dart';
import '../theme/app_tokens.dart';

class WeeklyMenuClientScreen extends StatefulWidget {
  const WeeklyMenuClientScreen({super.key});

  @override
  State<WeeklyMenuClientScreen> createState() => _WeeklyMenuClientScreenState();
}

class _WeeklyMenuClientScreenState extends State<WeeklyMenuClientScreen> {
  int _weekday = 1; // 1..7 Lun..Dim
  late final List<DateTime> _weekDates;
  late Future<List<MenuItem>> _future;

  @override
  void initState() {
    super.initState();
    _weekDates = _computeWeekDates(DateTime.now());
    _future = _loadForWeekday(_weekday);
  }

  List<DateTime> _computeWeekDates(DateTime now) {
    final d = DateTime(now.year, now.month, now.day);
    // DateTime.weekday: 1=Mon..7=Sun
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return List.generate(7, (i) => monday.add(Duration(days: i)));
  }

  String _dateKey(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  String _weekdayLabel(int w) {
    switch (w) {
      case 1:
        return 'Mon';
      case 2:
        return 'Tue';
      case 3:
        return 'Wed';
      case 4:
        return 'Thu';
      case 5:
        return 'Fri';
      case 6:
        return 'Sat';
      case 7:
        return 'Sun';
      default:
        return '$w';
    }
  }

  Future<List<MenuItem>> _loadForWeekday(int weekday) {
    final svc = context.read<MenuService>();
    final date = _dateKey(_weekDates[weekday - 1]);
    return svc.fetchMenuItems(date: date);
  }

  Future<void> _refresh() async {
    final svc = context.read<MenuService>();
    final date = _dateKey(_weekDates[_weekday - 1]);
    svc.clearMenuCache(date: date);
    setState(() {
      _future = _loadForWeekday(_weekday);
    });
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    final currentDate = _weekDates[_weekday - 1];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly Menu'),
        backgroundColor: AppTokens.primary,
      ),
      body: Column(
        children: [
          SizedBox(
            height: 54,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final w = index + 1;
                final isSelected = w == _weekday;
                return ChoiceChip(
                  label: Text(
                    '${_weekdayLabel(w)} ${_weekDates[w - 1].day.toString().padLeft(2, '0')}',
                  ),
                  selected: isSelected,
                  onSelected: (v) {
                    if (!v) return;
                    setState(() {
                      _weekday = w;
                      _future = _loadForWeekday(_weekday);
                    });
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _dateKey(currentDate),
                style: const TextStyle(color: AppTokens.grey600, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: FutureBuilder<List<MenuItem>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('Error loading menu')),
                      ],
                    );
                  }

                  final items = snapshot.data ?? const <MenuItem>[];
                  if (items.isEmpty) {
                    return ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('No items scheduled')),
                      ],
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final it = items[index];

                      Widget? leading;
                      if (it.imageUrl != null && it.imageUrl!.isNotEmpty) {
                        leading = ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: resolveMenuImageUrl(it.imageUrl) ?? it.imageUrl!,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Container(
                              width: 56,
                              height: 56,
                              color: Colors.black12,
                            ),
                            errorWidget: (context, url, error) => Container(
                              width: 56,
                              height: 56,
                              color: Colors.black12,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        );
                      }

                      return Card(
                        elevation: 0,
                        child: ListTile(
                          leading: leading,
                          title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(
                            '${it.categoryName} · ${it.price.toStringAsFixed(0)} FCFA',
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
