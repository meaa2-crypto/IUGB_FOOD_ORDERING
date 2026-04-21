import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/delivery_zone.dart';
import '../services/menu_service.dart';

const _navy2  = Color(0xFF001A45);
const _navy   = Color(0xFF002B6B);
const _muted  = Color(0xFF6B7A99);
const _white  = Colors.white;
const _border = Color(0xFFE2E9F5);
const _text   = Color(0xFF0D1B3E);
const _red    = Color(0xFF8B1A1A);
const _redbg  = Color(0xFFFFEAEA);

class DeliveryZonesManagementScreen extends StatefulWidget {
  const DeliveryZonesManagementScreen({super.key});

  @override
  State<DeliveryZonesManagementScreen> createState() =>
      _DeliveryZonesManagementScreenState();
}

class _DeliveryZonesManagementScreenState
    extends State<DeliveryZonesManagementScreen> {
  late Future<void> _future;
  List<DeliveryZone> _zones = const [];
  bool _showInactive = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _load() async {
    final svc = context.read<MenuService>();
    final zones = await svc.fetchDeliveryZones(includeInactive: _showInactive);
    if (!mounted) return;
    setState(() {
      _zones = zones;
    });
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    await _future;
  }

  String _extractBackendMessage(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        if (data['message'] != null) return data['message'].toString();
        final err = data['error'];
        if (err is Map && err['message'] != null) {
          return err['message'].toString();
        }
      }
      if (data is String && data.isNotEmpty) return data;
    }
    return '';
  }

  Future<void> _openEditor({DeliveryZone? zone}) async {
    final svc = context.read<MenuService>();
    final messenger = ScaffoldMessenger.of(context);
    final ctrl = TextEditingController(text: zone?.name ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(zone == null ? 'Add Zone' : 'Edit Zone',
            style: const TextStyle(color: _navy2, fontWeight: FontWeight.w800, fontSize: 16),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              labelText: 'Zone Name',
              labelStyle: const TextStyle(color: _muted, fontSize: 13),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _navy, width: 2)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel', style: TextStyle(color: _muted, fontWeight: FontWeight.w600)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: _white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        );
      },
    );

    final name = ctrl.text.trim();
    if (saved != true || name.isEmpty) return;

    try {
      if (zone == null) {
        await svc.createDeliveryZone(name: name);
      } else {
        await svc.updateDeliveryZone(id: zone.id, name: name);
      }
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: const Text('Zone saved successfully', style: TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: _navy,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
      await _refresh();
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: const Text('Error saving zone', style: TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: _red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  Future<void> _deleteZone(DeliveryZone zone) async {
    final messenger = ScaffoldMessenger.of(context);
    final svc = context.read<MenuService>();

    final ok = (await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              backgroundColor: _white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: const Text('Delete Zone',
                style: TextStyle(color: _red, fontWeight: FontWeight.w800, fontSize: 16),
              ),
              content: Text('Are you sure you want to delete zone "${zone.name}"?',
                style: const TextStyle(color: _text, fontSize: 14),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel', style: TextStyle(color: _muted, fontWeight: FontWeight.w600)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _redbg,
                    foregroundColor: _red,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            );
          },
        )) == true;

    if (!ok) return;

    try {
      await svc.deleteDeliveryZone(id: zone.id);
      messenger.showSnackBar(SnackBar(
        content: Text(
          _showInactive
              ? 'Zone disabled (can be reactivated via switch)'
              : 'Zone removed from list',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: _navy,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
      await _refresh();
    } catch (e) {
      final msg = _extractBackendMessage(e);
      messenger.showSnackBar(SnackBar(
        content: Text(msg.isNotEmpty ? msg : 'Error: deletion failed', style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: _red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      color: _navy,
      child: ListView(
        padding: const EdgeInsets.all(28),
        children: [
          Wrap(
            spacing: 12, runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Delivery Zones',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _navy2),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7, height: 7,
                        decoration: const BoxDecoration(color: Color(0xFF4ADE80), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      const Text('Manage campus delivery locations',
                        style: TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilterChip(
                    label: const Text('Disabled Zones', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                    selected: _showInactive,
                    onSelected: (v) {
                      setState(() {
                        _showInactive = v;
                        _future = _load();
                      });
                    },
                    selectedColor: _border,
                    checkmarkColor: _navy2,
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: () => _openEditor(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _navy2,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Zone',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              color: _white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _border),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12)],
            ),
            child: FutureBuilder<void>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: CircularProgressIndicator(color: _navy)),
                  );
                }
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Column(
                        children: [
                          const Icon(Icons.wifi_off_rounded, color: _muted, size: 36),
                          const SizedBox(height: 10),
                          const Text('Loading error', style: TextStyle(color: _muted, fontSize: 13)),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _refresh,
                            child: const Text('Retry', style: TextStyle(color: _navy)),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (_zones.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: Text('No delivery zones found', style: TextStyle(color: _muted))),
                  );
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final minW = 400.0;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: minW,
                          maxWidth: constraints.maxWidth > minW ? constraints.maxWidth : minW,
                        ),
                        child: Column(
                          children: [
                            Container(
                              color: const Color(0xFFF7F9FF),
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                              child: const Row(
                                children: [
                                  Expanded(flex: 70, child: Text('ZONE NAME', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.5))),
                                  Expanded(flex: 30, child: Text('ACTION', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.5))),
                                ],
                              ),
                            ),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _zones.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, color: _border),
                              itemBuilder: (context, index) {
                                final z = _zones[index];
                                final dimmed = _showInactive && !z.isActive;
                                return Opacity(
                                  opacity: dimmed ? 0.55 : 1,
                                  child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 70,
                                        child: Row(
                                          children: [
                                            Flexible(
                                              child: Text(z.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _text)),
                                            ),
                                            if (dimmed) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: _border,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: const Text('Disabled', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: _muted)),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 30,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Switch(
                                                value: z.isActive,
                                                activeThumbColor: const Color(0xFF4ADE80),
                                                onChanged: (v) async {
                                                  final svc = context.read<MenuService>();
                                                  try {
                                                    await svc.updateDeliveryZone(id: z.id, name: z.name, isActive: v);
                                                    if (!mounted) return;
                                                    setState(() {
                                                      _zones = _zones.map((x) => x.id == z.id
                                                          ? DeliveryZone(id: x.id, name: x.name, isActive: v)
                                                          : x).toList();
                                                    });
                                                  } catch (_) {}
                                                },
                                              ),
                                              const SizedBox(width: 4),
                                              IconButton(
                                                icon: const Icon(Icons.edit_outlined, size: 16, color: _muted),
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(),
                                                onPressed: () => _openEditor(zone: z),
                                              ),
                                              const SizedBox(width: 8),
                                              IconButton(
                                                icon: const Icon(Icons.delete_outline_rounded, size: 16, color: _red),
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(),
                                                onPressed: () => _deleteZone(z),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
