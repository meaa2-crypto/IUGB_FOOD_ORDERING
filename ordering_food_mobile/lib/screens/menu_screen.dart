import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'dart:async';

import '../models/menu_item.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/menu_provider.dart';
import '../services/menu_service.dart';
import '../models/menu_item_option.dart';
import '../services/wallet_service.dart';
import '../theme/app_tokens.dart';
import '../utils/menu_image_url.dart';
import '../widgets/menu_item_card.dart';
import 'cart_screen.dart';
import 'my_orders_screen.dart';
import 'weekly_menu_client_screen.dart';
import 'wallet_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  double? _walletBalance;
  StreamSubscription? _stockSub;
  final Map<String, GlobalKey> _itemKeys = {};
  int _tabIndex = 0;

  void _scrollToItem(String menuItemId) {
    final key = _itemKeys[menuItemId];
    final ctx = key?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      alignment: 0.1,
    );
  }

  Future<void> _addWithOptions(MenuItem item) async {
    final menuSvc = context.read<MenuService>();
    List<MenuItemOption> opts;
    try {
      opts = await menuSvc.fetchMenuItemOptions(item.id);
    } catch (_) {
      opts = [];
    }

    if (!mounted) return;
    if (opts.isEmpty) {
      context.read<CartProvider>().add(item);
      return;
    }

    final selected = <int>{};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            final picked = opts.where((o) => selected.contains(o.id)).toList();
            final unitTotal =
                item.price + picked.fold(0.0, (sum, o) => sum + o.priceDelta);

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Customize: ${item.name}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final o in opts)
                            CheckboxListTile(
                              value: selected.contains(o.id),
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    selected.add(o.id);
                                  } else {
                                    selected.remove(o.id);
                                  }
                                });
                              },
                              title: Text(o.name),
                              subtitle: Text(
                                '${o.priceDelta >= 0 ? '+' : ''}${o.priceDelta.toStringAsFixed(0)} FCFA',
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Prix: ${unitTotal.toStringAsFixed(0)} FCFA',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        final cart = this.context.read<CartProvider>();
                        cart.add(item, options: picked);
                      },
                      child: const Text('Add to Cart'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openImagePreview(String imageUrl) {
    final resolved = resolveMenuImageUrl(imageUrl) ?? imageUrl;
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: CachedNetworkImage(
                    imageUrl: resolved,
                    fit: BoxFit.contain,
                    placeholder: (context, url) =>
                        const Center(child: CircularProgressIndicator()),
                    errorWidget: (context, url, error) {
                      return Container(
                        color: Colors.black,
                        alignment: Alignment.center,
                        child: const Text(
                          'Image unavailable',
                          style: TextStyle(color: Colors.white),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final menu = context.read<MenuProvider>();
      menu.loadAll();
      _stockSub ??= menu.stockEvents.listen((evt) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('${evt.name} is out of stock'),
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'View',
                onPressed: () {
                  final provider = context.read<MenuProvider>();
                  final target = provider.items
                      .where((it) => it.id == evt.menuItemId)
                      .toList();
                  if (target.isEmpty) {
                    _scrollToItem(evt.menuItemId);
                    return;
                  }

                  final categories = <Map<String, dynamic>>[];
                  final seen = <String>{};
                  for (final it in provider.items) {
                    if (seen.add(it.categoryId)) {
                      categories.add({
                        'id': it.categoryId,
                        'name': it.categoryName,
                      });
                    }
                  }
                  categories.sort(
                    (a, b) =>
                        (a['name'] as String).compareTo(b['name'] as String),
                  );

                  final catId = target.first.categoryId;
                  final idx = categories.indexWhere((c) => c['id'] == catId);
                  final controller = DefaultTabController.of(context);
                  if (idx >= 0) {
                    controller.animateTo(idx);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      _scrollToItem(evt.menuItemId);
                    });
                    return;
                  }

                  _scrollToItem(evt.menuItemId);
                },
              ),
            ),
          );
      });
      _loadWallet();
    });
  }

  @override
  void dispose() {
    _stockSub?.cancel();
    super.dispose();
  }

  Future<void> _loadWallet() async {
    try {
      final svc = context.read<WalletService>();
      final b = await svc.getMyBalance();
      if (!mounted) return;
      setState(() {
        _walletBalance = b;
      });
    } catch (_) {
      // ignore
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final menu = context.watch<MenuProvider>();
    final cartTotalItems = context.select<CartProvider, int>(
      (c) => c.totalItems,
    );

    final categories = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final it in menu.items) {
      if (seen.add(it.categoryId)) {
        categories.add({'id': it.categoryId, 'name': it.categoryName});
      }
    }
    categories.sort(
      (a, b) => (a['name'] as String).compareTo(b['name'] as String),
    );

    final itemsByCategory = <String, List<MenuItem>>{};
    for (final it in menu.items) {
      (itemsByCategory[it.categoryId] ??= <MenuItem>[]).add(it);
    }

    final initialIndex = categories.isEmpty
        ? 0
        : (_tabIndex >= categories.length ? categories.length - 1 : _tabIndex);

    return DefaultTabController(
      length: categories.length,
      initialIndex: initialIndex,
      child: Scaffold(
        backgroundColor: AppTokens.grey50,
        appBar: AppBar(
          backgroundColor: AppTokens.primary,
          toolbarHeight: 70,
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppTokens.primaryLight,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  auth.user?.name != null && auth.user!.name.length > 1
                      ? auth.user!.name.substring(0, 2).toUpperCase()
                      : 'ME',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Weekly Menu',
                    style: TextStyle(fontSize: 12, color: Color(0xB3FFFFFF)),
                  ),
                  Text(
                    '${auth.user?.name.split(' ').first ?? 'Hey'} ✌️',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Weekly Menu',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const WeeklyMenuClientScreen()),
                );
              },
              icon: const Icon(Icons.calendar_month, color: Colors.white),
            ),
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyOrdersScreen()),
                );
              },
              icon: const Icon(Icons.receipt_long, color: Colors.white),
            ),
            IconButton(
              onPressed: () async {
                await auth.logout();
              },
              icon: const Icon(Icons.logout, color: Colors.white),
            ),
            const SizedBox(width: 8),
          ],
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: cartTotalItems == 0
            ? null
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: FloatingActionButton.extended(
                    backgroundColor: AppTokens.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    elevation: 5,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const CartScreen()),
                      );
                    },
                    label: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.shopping_bag_outlined, size: 24),
                        const SizedBox(width: 12),
                        const Text(
                          'View My Cart',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTokens.accent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$cartTotalItems',
                            style: const TextStyle(
                              color: AppTokens.primaryDark,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

        body: Builder(
          builder: (context) {
            if (menu.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (menu.error != null) {
              return Center(child: Text(menu.error!));
            }
            if (categories.isEmpty) {
              return const Center(child: Text('No categories available'));
            }

            return Column(
              children: [
                // Top Welcome section
                Container(
                  width: double.infinity,
                  color: AppTokens.primary,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'What would you like to eat',
                            style: TextStyle(
                              color: Color(0xB3FFFFFF),
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            "today?",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WalletScreen()));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppTokens.primaryLight,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withValues(alpha: 26)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.account_balance_wallet, color: AppTokens.accent, size: 16),
                              const SizedBox(width: 6),
                              Text(
                                _walletBalance != null ? '${_walletBalance!.toStringAsFixed(0)} F' : '...',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    ],
                  ),
                ),
                // Categories Pills (Horizontal TabBar)
                Container(
                  color: AppTokens.grey50,
                  child: TabBar(
                    tabAlignment: TabAlignment.start,
                    isScrollable: true,
                    onTap: (i) => _tabIndex = i,
                    dividerColor: Colors.transparent,
                    indicator: BoxDecoration(
                      color: AppTokens.primary,
                      borderRadius: BorderRadius.circular(25),
                    ),
                    indicatorPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    labelColor: Colors.white,
                    unselectedLabelColor: AppTokens.grey600,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    tabs: [
                      for (final c in categories) 
                        Tab(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(c['name'] as String),
                          ),
                        ),
                    ],
                  ),
                ),
                // Grid Views
                Expanded(
                  child: TabBarView(
                    children: [
                      for (final c in categories)
                        _CategoryTab(
                          key: PageStorageKey('cat-${c['id']}'),
                          items:
                              itemsByCategory[c['id'] as String] ??
                              const <MenuItem>[],
                          itemKeys: _itemKeys,
                          openImagePreview: _openImagePreview,
                          addWithOptions: _addWithOptions,
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CategoryTab extends StatefulWidget {
  const _CategoryTab({
    super.key,
    required this.items,
    required this.itemKeys,
    required this.openImagePreview,
    required this.addWithOptions,
  });

  final List<MenuItem> items;
  final Map<String, GlobalKey> itemKeys;
  final void Function(String imageUrl) openImagePreview;
  final Future<void> Function(MenuItem item) addWithOptions;

  @override
  State<_CategoryTab> createState() => _CategoryTabState();
}

class _CategoryTabState extends State<_CategoryTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cart = context.read<CartProvider>();

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), // padding bottom for fab
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 15,
        mainAxisSpacing: 15,
        childAspectRatio: 0.65, // Adjust this ratio based on content
      ),
      itemCount: widget.items.length,
      itemBuilder: (context, index) {
        final item = widget.items[index];
        final key = widget.itemKeys.putIfAbsent(item.id, () => GlobalKey());

        return KeyedSubtree(
          key: key,
          child: Selector<CartProvider, int>(
            selector: (_, cart) => cart.getItemQuantity(item.id),
            builder: (context, quantity, _) {
              return MenuItemCard(
                item: item,
                quantity: quantity,
                onImageTap: item.imageUrl == null || item.imageUrl!.isEmpty
                    ? null
                    : () => widget.openImagePreview(item.imageUrl!),
                onRemove: () => cart.remove(item),
                onAdd: () => widget.addWithOptions(item),
              );
            },
          ),
        );
      },
    );
  }
}
