import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:ren_app/screen/alerts.dart';
import 'package:ren_app/services/notification_service.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _CategoryItem {
  final String label;
  final String icon;

  const _CategoryItem({required this.label, required this.icon});
}

class _ProductItem {
  final String id;
  final String name;
  final double price;
  final String unit;
  final String category;
  final int stock;
  final String? image;

  const _ProductItem({
    required this.id,
    required this.name,
    required this.price,
    required this.unit,
    required this.category,
    required this.stock,
    this.image,
  });
}

class _HomeState extends State<Home> {
  String selectedCategory = 'All';
  String searchQuery = '';
  final searchController = TextEditingController();

  // Edit mode to remove or edit products
  bool isEditMode = false;

  final List<_CategoryItem> _defaultCategories = const [
    _CategoryItem(label: 'All', icon: '▦'),
    _CategoryItem(label: 'Candy', icon: '🍬'),
    _CategoryItem(label: 'Snacks', icon: '🥨'),
    _CategoryItem(label: 'Drinks', icon: '🧃'),
    _CategoryItem(label: 'Cleaning', icon: '🧼'),
    _CategoryItem(label: 'Canned', icon: '🥫'),
    _CategoryItem(label: 'Biscuits', icon: '🍪'),
  ];

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  double toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '0') ?? 0.0;
  }

  int toInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '0') ?? 0;
  }

  String formatPeso(double value, [int decimals = 2]) {
    final parts = value.toStringAsFixed(decimals).split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
    return decimals == 0 ? '₱$whole' : '₱$whole.${parts[1]}';
  }

  // ───────────── Direct Stock Adjustments ─────────────
  Future<void> _updateStock (
    String productId,
    int delta,
    int currentStock, {
    required String productName,
    required String unit,
  }) async {
    final newStock = currentStock + delta;
    if (newStock < 0) return;

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      await FirebaseFirestore.instance
          .collection ('users')
          .doc (uid)
          .collection ('products')
          .doc (productId)
          .update ({'stock': newStock});

      // Automated push alert when stock drops to Low Stock (<= 5) or Out of Stock (0)
      if (delta < 0 && newStock <= 5) {
        await NotificationService.instance.triggerStockAlert (
          productName: productName,
          stock: newStock,
          unit: unit,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update stock: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ───────────── Delete Product ─────────────
  Future<void> _deleteProduct(_ProductItem product) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text('Remove Product'),
          ],
        ),
        content: Text(
          'Are you sure you want to remove "${product.name}" from your inventory?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid == null) return;

        await FirebaseFirestore.instance
            .collection ('users')
            .doc (uid)
            .collection ('products')
            .doc (product.id)
            .delete ();

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${product.name}" removed from inventory.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error removing product: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ───────────── Quick Edit Product Dialog ─────────────
  Future<void> _editProductDialog(_ProductItem product) async {
    final nameCtrl = TextEditingController(text: product.name);
    final priceCtrl = TextEditingController(text: product.price.toStringAsFixed(2));
    final stockCtrl = TextEditingController(text: product.stock.toString());
    final catCtrl = TextEditingController(text: product.category);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.edit_note_rounded, color: Color(0xFFE5412A)),
            SizedBox(width: 8),
            Text('Edit Product'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Item Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(labelText: 'Category'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Price (₱)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: stockCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stock Quantity'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE5412A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              final newName = nameCtrl.text.trim();
              final newCat = catCtrl.text.trim();
              final newPrice = double.tryParse(priceCtrl.text) ?? product.price;
              final newStock = int.tryParse(stockCtrl.text) ?? product.stock;

              if (newName.isEmpty) return;

              Navigator.pop(ctx);
              final uid = FirebaseAuth.instance.currentUser?.uid;
              if (uid != null) {
                await FirebaseFirestore.instance
                    .collection ('users')
                    .doc (uid)
                    .collection ('products')
                    .doc (product.id)
                    .update ({
                  'name': newName,
                  'category': newCat.isEmpty ? 'General' : newCat,
                  'price': newPrice,
                  'stock': newStock,
                });
              }

              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Product updated successfully!'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  // ───────────── Top Header Bar ─────────────
  Widget _buildTopHeader() {
    return Row(
      children: [
        // Store Logo
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFF56652), Color(0xFFE2432D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE2432D).withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            Icons.storefront_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),

        // Titles
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Store Inventory',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E293B),
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 1),
              Text(
                'Products & Stock Overview',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),

        // Notification Bell Button with Unread Badge
        _buildNotificationBell (),
        const SizedBox (width: 8),

        // Edit Mode Toggle Button
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: isEditMode ? const Color(0xFFE5412A) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isEditMode ? const Color(0xFFE5412A) : const Color(0xFFE2E8F0),
            ),
            boxShadow: [
              BoxShadow(
                color: isEditMode
                    ? const Color(0xFFE5412A).withValues(alpha: 0.3)
                    : Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: InkWell(
            onTap: () => setState(() => isEditMode = !isEditMode),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isEditMode ? Icons.check_circle_rounded : Icons.edit_rounded,
                  color: isEditMode ? Colors.white : const Color(0xFFE5412A),
                  size: 16,
                ),
                const SizedBox(width: 5),
                Text(
                  isEditMode ? 'Done' : 'Edit',
                  style: TextStyle(
                    color: isEditMode ? Colors.white : const Color(0xFFE5412A),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ───────────── Notification Bell Button ─────────────
  Widget _buildNotificationBell () {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return StreamBuilder<QuerySnapshot> (
      stream: uid != null
          ? FirebaseFirestore.instance
                .collection ('users')
                .doc (uid)
                .collection ('notifications')
                .where ('isRead', isEqualTo: false)
                .snapshots ()
          : const Stream.empty (),
      builder: (context, snapshot) {
        final unreadCount = snapshot.data?.docs.length ?? 0;

        return GestureDetector (
          onTap: () {
            Navigator.of (context).push (
              MaterialPageRoute (builder: (_) => const Alerts ()),
            );
          },
          child: Stack (
            clipBehavior: Clip.none,
            children: [
              Container (
                width: 38,
                height: 38,
                decoration: BoxDecoration (
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all (color: const Color (0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow (
                      color: Colors.black.withValues (alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset (0, 2),
                    ),
                  ],
                ),
                child: const Icon (
                  Icons.notifications_none_rounded,
                  color: Color (0xFF1E293B),
                  size: 20,
                ),
              ),
              if (unreadCount > 0)
                Positioned (
                  right: -2,
                  top: -2,
                  child: Container (
                    padding: const EdgeInsets.symmetric (
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration (
                      color: const Color (0xFFE5412A),
                      borderRadius: BorderRadius.circular (10),
                      border: Border.all (color: Colors.white, width: 1.5),
                    ),
                    child: Text (
                      unreadCount > 9 ? '9+' : '$unreadCount',
                      style: const TextStyle (
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // ───────────── Search & Filter ─────────────
  Widget _buildSearchFilterRow() {
    return Row(
      children: [
        // Search bar
        Expanded(
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF94A3B8),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    onChanged: (val) => setState(() => searchQuery = val.trim().toLowerCase()),
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF1E293B),
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Search products by name or category...',
                      hintStyle: TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (searchQuery.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      searchController.clear();
                      setState(() => searchQuery = '');
                    },
                    child: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ───────────── Category Chips (Coral Theme) ─────────────
  Widget _buildCategoryChips(int totalProductCount, List<_ProductItem> allProducts) {
    // Collect all dynamic categories from products
    final Map<String, String> catMap = {'All': '▦'};
    for (final p in allProducts) {
      if (p.category.trim().isNotEmpty) {
        catMap[p.category.trim()] = '🏷️';
      }
    }
    for (final c in _defaultCategories) {
      if (!catMap.containsKey(c.label)) {
        catMap[c.label] = c.icon;
      }
    }

    final catList = catMap.entries.toList();

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: catList.length,
        separatorBuilder: (ctx, index) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final cat = catList[i];
          final isSelected = (selectedCategory == cat.key);

          return GestureDetector(
            onTap: () => setState(() => selectedCategory = cat.key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                // THEME COLOR: Coral red gradient when selected
                gradient: isSelected
                    ? const LinearGradient(
                        colors: [Color(0xFFF25A44), Color(0xFFE5412A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isSelected ? null : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? const Color(0xFFE5412A) : const Color(0xFFE2E8F0),
                ),
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? const Color(0xFFE5412A).withValues(alpha: 0.35)
                        : Colors.black.withValues(alpha: 0.03),
                    blurRadius: isSelected ? 8 : 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (cat.key == 'All')
                    Icon(
                      Icons.grid_view_rounded,
                      size: 15,
                      color: isSelected ? Colors.white : const Color(0xFF64748B),
                    )
                  else
                    Text(
                      cat.value,
                      style: const TextStyle(fontSize: 13),
                    ),
                  const SizedBox(width: 6),
                  Text(
                    cat.key,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                  if (cat.key == 'All') ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.28)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$totalProductCount',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ───────────── Catalog Header Row ─────────────
  Widget _buildCatalogHeader(int totalCount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Text(
              'Product Catalog',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '($totalCount items)',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        if (isEditMode)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Tap 🗑 to remove',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFDC2626),
              ),
            ),
          ),
      ],
    );
  }

  // ───────────── Empty State Note (No Products Added Yet) ─────────────
  Widget _buildEmptyInventoryNote() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 24),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFECACA), width: 1.5),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: Color(0xFFE5412A),
              size: 38,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'There is no product here',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your store inventory is currently empty.\nTap the Dagdag tab at the bottom to add your first product.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: Color(0xFF64748B),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F0),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFFCCC7)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline_rounded, size: 15, color: Color(0xFFE5412A)),
                SizedBox(width: 6),
                Text(
                  'No products added yet',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFE5412A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ───────────── Empty State Note (Search Filter Returned Nothing) ─────────────
  Widget _buildNoSearchResultsNote() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 24),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off_rounded,
              color: Color(0xFF64748B),
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'No Matching Products',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'No products match your current search or selected category.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────── Product Card ─────────────
  Widget _buildProductCard(_ProductItem product) {
    // Determine stock status badge
    Widget? stockBadge;
    if (product.stock <= 1) {
      stockBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFEE2E2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '• ${product.stock} left (Low)',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFFDC2626),
          ),
        ),
      );
    } else if (product.stock <= 3) {
      stockBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '• ${product.stock} left',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFFD97706),
          ),
        ),
      );
    }

    // Product Image Widget
    Widget imageWidget;
    if (product.image != null && product.image!.isNotEmpty) {
      if (product.image!.startsWith('http')) {
        imageWidget = Image.network(
          product.image!,
          fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => _buildPlaceholderImage(product.category),
        );
      } else {
        try {
          final bytes = base64Decode(product.image!);
          imageWidget = Image.memory(bytes, fit: BoxFit.cover);
        } catch (_) {
          imageWidget = _buildPlaceholderImage(product.category);
        }
      }
    } else {
      imageWidget = _buildPlaceholderImage(product.category);
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isEditMode ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
          width: isEditMode ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Tag Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  product.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ),
              if (isEditMode)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => _editProductDialog(product),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.edit,
                          size: 14,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => _deleteProduct(product),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          size: 14,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                )
              else if (stockBadge != null)
                stockBadge
              else
                Text(
                  product.unit,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF94A3B8),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Image area
          Expanded(
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: double.infinity,
                  child: imageWidget,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Product Name
          Text(
            product.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 4),

          // Price & Unit
          Row(
            children: [
              Text(
                formatPeso(product.price),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 3),
              Text(
                '/ ${product.unit}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Stock Stepper Controller (Direct Add / Minus to Inventory!)
          Container(
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Minus button -> Reduces stock by 1
                GestureDetector(
                  onTap: () => _updateStock (
                    product.id,
                    -1,
                    product.stock,
                    productName: product.name,
                    unit: product.unit,
                  ),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.remove,
                      size: 16,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),

                // Live Stock Quantity
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${product.stock}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const Text(
                      'stock',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF94A3B8),
                        height: 0.9,
                      ),
                    ),
                  ],
                ),

                // Plus button -> Increases stock by 1
                GestureDetector(
                  onTap: () => _updateStock (
                    product.id,
                    1,
                    product.stock,
                    productName: product.name,
                    unit: product.unit,
                  ),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF25A44), Color(0xFFE5412A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE5412A).withValues(alpha: 0.35),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.add,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderImage(String category) {
    IconData icon = Icons.inventory_2_outlined;
    Color iconColor = const Color(0xFFF97316);

    final catLower = category.toLowerCase();
    if (catLower.contains('candy') || catLower.contains('sweet')) {
      icon = Icons.cookie_outlined;
      iconColor = const Color(0xFFEC4899);
    } else if (catLower.contains('snack')) {
      icon = Icons.fastfood_outlined;
      iconColor = const Color(0xFFF59E0B);
    } else if (catLower.contains('drink') || catLower.contains('beverage') || catLower.contains('inumin')) {
      icon = Icons.local_drink_outlined;
      iconColor = const Color(0xFF3B82F6);
    } else if (catLower.contains('clean') || catLower.contains('linis')) {
      icon = Icons.cleaning_services_outlined;
      iconColor = const Color(0xFF10B981);
    } else if (catLower.contains('can') || catLower.contains('lata')) {
      icon = Icons.takeout_dining_outlined;
      iconColor = const Color(0xFFEF4444);
    }

    return Container(
      color: const Color(0xFFF8FAFC),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 40,
        color: iconColor.withValues(alpha: 0.65),
      ),
    );
  }

  // ───────────── Build Method ─────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FD),
      body: SafeArea(
        bottom: false,
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseAuth.instance.currentUser != null
              ? FirebaseFirestore.instance
                  .collection ('users')
                  .doc (FirebaseAuth.instance.currentUser!.uid)
                  .collection ('products')
                  .snapshots ()
              : const Stream.empty (),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFFE5412A)),
              );
            }

            final List<_ProductItem> products = [];

            if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
              for (final doc in snapshot.data!.docs) {
                final d = (doc.data() as Map<String, dynamic>?) ?? {};
                products.add(
                  _ProductItem(
                    id: doc.id,
                    name: d['name']?.toString() ?? 'Product',
                    price: toDouble(d['price']),
                    unit: d['unit']?.toString() ?? 'pcs',
                    category: d['category']?.toString() ?? 'General',
                    stock: toInt(d['stock']),
                    image: d['image']?.toString(),
                  ),
                );
              }
            }

            // Filter products
            final filtered = products.where((p) {
              final matchCat = (selectedCategory == 'All') ||
                  (p.category.toLowerCase() == selectedCategory.toLowerCase());
              final matchSearch = searchQuery.isEmpty ||
                  p.name.toLowerCase().contains(searchQuery) ||
                  p.category.toLowerCase().contains(searchQuery);
              return matchCat && matchSearch;
            }).toList();

            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTopHeader(),
                        const SizedBox(height: 16),
                        _buildSearchFilterRow(),
                        const SizedBox(height: 14),
                        _buildCategoryChips(products.length, products),
                        const SizedBox(height: 18),
                        _buildCatalogHeader(products.length),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),

                // Note or Product Grid
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: products.isEmpty
                      ? SliverToBoxAdapter(child: _buildEmptyInventoryNote())
                      : filtered.isEmpty
                          ? SliverToBoxAdapter(child: _buildNoSearchResultsNote())
                          : SliverGrid(
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.65,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 14,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  return _buildProductCard(filtered[index]);
                                },
                                childCount: filtered.length,
                              ),
                            ),
                ),

                // Padding at bottom so content is never hidden behind floating navbar
                const SliverToBoxAdapter(
                  child: SizedBox(height: 100),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
