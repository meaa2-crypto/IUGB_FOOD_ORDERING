import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/menu_item.dart';
import '../services/menu_service.dart';
import '../utils/menu_image_url.dart';
import 'menu_item_options_management_screen.dart';

const _navy2  = Color(0xFF001A45);
const _navy   = Color(0xFF002B6B);
const _muted  = Color(0xFF6B7A99);
const _white  = Colors.white;
const _border = Color(0xFFE2E9F5);
const _text   = Color(0xFF0D1B3E);
const _red    = Color(0xFF8B1A1A);
const _bg     = Color(0xFFF4F7FC);

class MenuItemsManagementScreen extends StatefulWidget {
  const MenuItemsManagementScreen({super.key});

  @override
  State<MenuItemsManagementScreen> createState() =>
      _MenuItemsManagementScreenState();
}

class _MenuItemsManagementScreenState extends State<MenuItemsManagementScreen> {
  late Future<void> _future;

  List<MenuItem> _items = const [];
  List<Map<String, dynamic>> _categories = const [];
  /// When false, API hides soft-deleted (inactive) dishes so "Delete" looks like a real removal.
  bool _showInactive = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _load() async {
    final svc = context.read<MenuService>();
    final results = await Future.wait([
      svc.fetchMenuItemsAdmin(includeInactive: _showInactive),
      svc.fetchCategories(),
    ]);

    setState(() {
      _items = results[0] as List<MenuItem>;
      _categories = results[1] as List<Map<String, dynamic>>;
    });
  }

  Future<void> _openEditor({MenuItem? item}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            _MenuItemEditorScreen(item: item, categories: _categories),
      ),
    );

    if (saved == true) {
      setState(() {
        _future = _load();
      });
      await _future;
    }
  }

  Future<void> _handleItemAction(String action, MenuItem it) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final svc = context.read<MenuService>();

    if (action == 'edit') {
      await _openEditor(item: it);
      return;
    }

    if (action == 'options') {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => MenuItemOptionsManagementScreen(
            menuItemId: it.id,
            menuItemName: it.name,
          ),
        ),
      );
      return;
    }

    if (action == 'delete') {
      final ok =
          (await showDialog<bool>(
            context: context,
            builder: (context) {
              return AlertDialog(
                backgroundColor: _white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                title: const Text('Delete Dish', style: TextStyle(color: _red, fontWeight: FontWeight.w800, fontSize: 16)),
                content: Text('Delete "${it.name}"?', style: const TextStyle(fontSize: 14)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel', style: TextStyle(color: _muted, fontWeight: FontWeight.w600)),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFEAEA), foregroundColor: _red, elevation: 0),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              );
            },
          )) ==
          true;
      if (!ok) return;

      try {
        await svc.deleteMenuItem(id: it.id);
        if (!mounted) return;
        messenger.showSnackBar(SnackBar(
          content: Text(
            _showInactive
                ? 'Dish disabled (can be reactivated via switch)'
                : 'Dish removed from catalog',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: _navy, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
        setState(() {
          _future = _load();
        });
        await _future;
      } catch (_) {
        if (!mounted) return;
        messenger.showSnackBar(const SnackBar(content: Text('Error: deletion failed')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        setState(() { _future = _load(); });
        await _future;
      },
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
                  const Text('Menu & Dishes',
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
                      const Text('Manage dish catalog',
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
                    label: const Text('Disabled Dishes', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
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
                    label: const Text('New Dish',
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
                        ],
                      ),
                    ),
                  );
                }

                final items = _items;
                if (items.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: Text('No dishes found', style: TextStyle(color: _muted))),
                  );
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final minW = 600.0;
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
                                  Expanded(flex: 30, child: Text('DISH', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.5))),
                                  Expanded(flex: 20, child: Text('CATEGORY', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.5))),
                                  Expanded(flex: 20, child: Text('PRICE / STOCK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.5))),
                                  Expanded(flex: 30, child: Text('ACTION', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.5))),
                                ],
                              ),
                            ),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: items.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, color: _border),
                              itemBuilder: (context, index) {
                                final it = items[index];
                                final dimmed = _showInactive && !it.isActive;
                                return Opacity(
                                  opacity: dimmed ? 0.55 : 1,
                                  child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 30,
                                        child: Row(
                                          children: [
                                            Flexible(
                                              child: Text(it.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _text)),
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
                                        flex: 20,
                                        child: Text(it.categoryName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _muted)),
                                      ),
                                      Expanded(
                                        flex: 20,
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('${it.price.toStringAsFixed(0)} FCFA', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _navy2)),
                                            Text('Stock: ${it.stock}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _muted)),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 30,
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.end,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Switch(
                                              value: it.isActive,
                                              activeThumbColor: const Color(0xFF4ADE80),
                                              onChanged: (v) async {
                                                final svc = context.read<MenuService>();
                                                try {
                                                  await svc.updateMenuItem(
                                                    id: it.id, code: it.code, name: it.name, categoryId: it.categoryId,
                                                    price: it.price, stock: it.stock, isActive: v, imageUrl: it.imageUrl,
                                                  );
                                                  if (!mounted) return;
                                                  setState(() {
                                                    _items = _items.map((x) => x.id == it.id ? MenuItem(
                                                      id: x.id, code: x.code, name: x.name, categoryId: x.categoryId, categoryName: x.categoryName,
                                                      price: x.price, stock: x.stock, isActive: v, imageUrl: x.imageUrl, avgRating: x.avgRating, reviewsCount: x.reviewsCount,
                                                    ) : x).toList();
                                                  });
                                                } catch (_) {}
                                              },
                                            ),
                                            PopupMenuButton<String>(
                                              icon: const Icon(Icons.more_vert_rounded, color: _muted),
                                              onSelected: (v) => _handleItemAction(v, it),
                                              itemBuilder: (context) => const [
                                                PopupMenuItem(value: 'edit', child: Text('Edit')),
                                                PopupMenuItem(value: 'options', child: Text('Manage Options')),
                                                PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: _red))),
                                              ],
                                            ),
                                          ],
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

class _MenuItemEditorScreen extends StatefulWidget {
  const _MenuItemEditorScreen({required this.item, required this.categories});

  final MenuItem? item;
  final List<Map<String, dynamic>> categories;

  @override
  State<_MenuItemEditorScreen> createState() => _MenuItemEditorScreenState();
}

class _MenuItemEditorScreenState extends State<_MenuItemEditorScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _imageUrlCtrl;

  String? _categoryId;
  bool _isActive = true;
  bool _saving = false;
  XFile? _imageFile;
  Uint8List? _imageBytes;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _codeCtrl = TextEditingController(text: it?.code ?? '');
    _nameCtrl = TextEditingController(text: it?.name ?? '');
    _priceCtrl = TextEditingController(text: it == null ? '' : it.price.toStringAsFixed(0));
    _stockCtrl = TextEditingController(text: it == null ? '0' : '${it.stock}');
    _imageUrlCtrl = TextEditingController(text: it?.imageUrl ?? '');

    _categoryId = it?.categoryId ?? (widget.categories.isNotEmpty ? widget.categories.first['id'] as String : null);
    _isActive = it?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _imageUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _imageFile = picked;
        _imageBytes = bytes;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null) return;

    final price = double.tryParse(_priceCtrl.text.trim());
    final stock = int.tryParse(_stockCtrl.text.trim());
    if (price == null || price <= 0) return;
    if (stock == null || stock < 0) return;

    setState(() => _saving = true);

    try {
      final svc = context.read<MenuService>();
      String? imageUrl = _imageUrlCtrl.text.trim().isEmpty ? null : _imageUrlCtrl.text.trim();

      if (_imageFile != null) {
        imageUrl = await svc.uploadImage(_imageFile!);
      }

      final it = widget.item;
      if (it == null) {
        await svc.createMenuItem(code: _codeCtrl.text.trim(), name: _nameCtrl.text.trim(), categoryId: _categoryId!, price: price, stock: stock, isActive: _isActive, imageUrl: imageUrl);
      } else {
        await svc.updateMenuItem(id: it.id, code: _codeCtrl.text.trim(), name: _nameCtrl.text.trim(), categoryId: _categoryId!, price: price, stock: stock, isActive: _isActive, imageUrl: imageUrl);
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error: save failed')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.item != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Dish' : 'New Dish', style: const TextStyle(fontWeight: FontWeight.w800, color: _navy2, fontSize: 16)),
        backgroundColor: _white,
        elevation: 0,
        iconTheme: const IconThemeData(color: _navy2),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(backgroundColor: _navy, foregroundColor: _white, elevation: 0),
              icon: _saving ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: _white)) : const Icon(Icons.check, size: 16),
              label: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          margin: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: _white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _border)),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _buildField('Code', _codeCtrl, 'Ext: P_001'),
                const SizedBox(height: 16),
                _buildField('Dish Name', _nameCtrl, 'Ex: Hamburger'),
                const SizedBox(height: 16),
                const Text('Category', style: TextStyle(fontWeight: FontWeight.w800, color: _navy2, fontSize: 13)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  items: widget.categories.map((c) => DropdownMenuItem<String>(value: c['id'] as String, child: Text(c['name']?.toString() ?? ''))).toList(),
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildField('Price (FCFA)', _priceCtrl, '0', isNumber: true)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildField('Stock', _stockCtrl, '0', isNumber: true)),
                  ],
                ),
                const SizedBox(height: 16),
                const SizedBox(height: 16),
                const Text('Dish Image', style: TextStyle(fontWeight: FontWeight.w800, color: _navy2, fontSize: 13)),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    height: 160,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: _bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _border),
                    ),
                    child: _imageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                          )
                        : (_imageUrlCtrl.text.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  resolveMenuImageUrl(_imageUrlCtrl.text) ?? _imageUrlCtrl.text,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.image_not_supported_rounded, color: _muted, size: 40)),
                                ),
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.add_a_photo_rounded, color: _navy, size: 32),
                                  const SizedBox(height: 8),
                                  const Text('Tap to choose an image', style: TextStyle(color: _muted, fontSize: 12)),
                                ],
                              )),
                  ),
                ),
                const SizedBox(height: 16),
                _buildField('Image URL (optional)', _imageUrlCtrl, 'https://...'),
                const SizedBox(height: 24),
                SwitchListTile(
                  value: _isActive,
                  title: const Text('Active (visible to clients)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _text)),
                  activeThumbColor: const Color(0xFF4ADE80),
                  contentPadding: EdgeInsets.zero,
                  onChanged: (v) => setState(() => _isActive = v),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(String label, TextEditingController ctrl, String hint, {bool isNumber = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800, color: _navy2, fontSize: 13)),
        const SizedBox(height: 8),
        TextFormField(
          controller: ctrl,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          validator: (v) {
            if (isNumber) {
              final val = double.tryParse((v ?? '').trim());
              if (val == null || val < 0) return 'Invalid';
            } else if ((v ?? '').trim().length < 2) {
              return 'Invalid';
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: _border),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _navy, width: 2)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),
      ],
    );
  }
}
