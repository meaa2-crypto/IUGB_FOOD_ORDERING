import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/menu_item_option.dart';
import '../services/menu_service.dart';
import '../theme/app_tokens.dart';

class MenuItemOptionsManagementScreen extends StatefulWidget {
  const MenuItemOptionsManagementScreen({
    super.key,
    required this.menuItemId,
    required this.menuItemName,
  });

  final String menuItemId;
  final String menuItemName;

  @override
  State<MenuItemOptionsManagementScreen> createState() =>
      _MenuItemOptionsManagementScreenState();
}

class _MenuItemOptionsManagementScreenState
    extends State<MenuItemOptionsManagementScreen> {
  late Future<void> _future;
  List<MenuItemOption> _options = const [];

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _load() async {
    final svc = context.read<MenuService>();
    final opts = await svc.fetchMenuItemOptionsAdmin(widget.menuItemId);
    setState(() {
      _options = opts;
    });
  }

  Future<void> _openEditor({MenuItemOption? option}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return _OptionEditorSheet(
          menuItemId: widget.menuItemId,
          option: option,
        );
      },
    );

    if (saved == true) {
      setState(() {
        _future = _load();
      });
      await _future;
    }
  }

  Future<void> _handleOptionAction(String action, MenuItemOption o) async {
    final messenger = ScaffoldMessenger.of(context);
    final svc = context.read<MenuService>();

    if (action == 'edit') {
      await _openEditor(option: o);
      return;
    }

    if (action == 'delete') {
      final ok =
          (await showDialog<bool>(
            context: context,
            builder: (context) {
              return AlertDialog(
                title: const Text('Delete Option'),
                content: Text('Delete "${o.name}"?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Delete'),
                  ),
                ],
              );
            },
          )) ==
          true;
      if (!ok) return;

      try {
        final res = await svc.deleteMenuItemOption(
          menuItemId: widget.menuItemId,
          optionId: o.id,
        );
        if (!mounted) return;
        final archived = res['archived'] == true;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              archived
                  ? 'Option disabled (already in use)'
                  : 'Option deleted',
            ),
          ),
        );
        setState(() {
          _future = _load();
        });
        await _future;
      } catch (_) {
        if (!mounted) return;
        messenger.showSnackBar(
          const SnackBar(content: Text('Error: deletion failed')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Options: ${widget.menuItemName}'),
        backgroundColor: AppTokens.primary,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(),
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<void>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return RefreshIndicator(
              onRefresh: () async {
                setState(() {
                  _future = _load();
                });
                await _future;
              },
              child: ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('Loading error')),
                ],
              ),
            );
          }

          if (_options.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async {
                setState(() {
                  _future = _load();
                });
                await _future;
              },
              child: ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('No options found')),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _future = _load();
              });
              await _future;
            },
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _options.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final o = _options[index];
                return ListTile(
                  title: Text(o.name),
                  subtitle: Text(
                    '${o.priceDelta >= 0 ? '+' : ''}${o.priceDelta.toStringAsFixed(0)} FCFA',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          _handleOptionAction(v, o);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                      Switch(
                        value: o.isActive,
                        onChanged: (v) async {
                          final svc = context.read<MenuService>();
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await svc.updateMenuItemOption(
                              menuItemId: widget.menuItemId,
                              optionId: o.id,
                              name: o.name,
                              priceDelta: o.priceDelta,
                              isActive: v,
                            );
                            if (!mounted) return;
                            setState(() {
                              _options = _options
                                  .map(
                                    (x) => x.id == o.id
                                        ? MenuItemOption(
                                            id: x.id,
                                            menuItemId: x.menuItemId,
                                            name: x.name,
                                            priceDelta: x.priceDelta,
                                            isActive: v,
                                          )
                                        : x,
                                  )
                                  .toList();
                            });
                          } catch (_) {
                            if (!mounted) return;
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Error: update failed'),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _OptionEditorSheet extends StatefulWidget {
  const _OptionEditorSheet({required this.menuItemId, required this.option});

  final String menuItemId;
  final MenuItemOption? option;

  @override
  State<_OptionEditorSheet> createState() => _OptionEditorSheetState();
}

class _OptionEditorSheetState extends State<_OptionEditorSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;

  bool _isActive = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final o = widget.option;
    _nameCtrl = TextEditingController(text: o?.name ?? '');
    _priceCtrl = TextEditingController(
      text: o == null ? '0' : o.priceDelta.toStringAsFixed(0),
    );
    _isActive = o?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    final price = double.tryParse(_priceCtrl.text.trim());
    if (price == null) return;

    setState(() {
      _saving = true;
    });

    try {
      final svc = context.read<MenuService>();
      final o = widget.option;
      if (o == null) {
        await svc.createMenuItemOption(
          menuItemId: widget.menuItemId,
          name: _nameCtrl.text.trim(),
          priceDelta: price,
          isActive: _isActive,
        );
      } else {
        await svc.updateMenuItemOption(
          menuItemId: widget.menuItemId,
          optionId: o.id,
          name: _nameCtrl.text.trim(),
          priceDelta: price,
          isActive: _isActive,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Error: save failed')));
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + bottomInset),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.option == null
                          ? 'New Option'
                          : 'Edit Option',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                  ),
                ],
              ),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Invalid Name';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Price delta (FCFA)',
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final p = double.tryParse((v ?? '').trim());
                  if (p == null) return 'Invalid Price';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                value: _isActive,
                title: const Text('Active'),
                onChanged: (v) {
                  setState(() {
                    _isActive = v;
                  });
                },
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
