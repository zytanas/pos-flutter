import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/menu.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/reorder.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/category_list_tile.dart';
import 'package:pos_flutter/widgets/menu_item_row.dart';
import 'package:pos_flutter/widgets/owner_mode_badge.dart';

/// Menu management (Menu management.png), owner only.
///
/// ```
/// | Categories  | Coffee            [Owner mode] [+ Add item] |
/// |  All items  | 6 items · drag to reorder                    |
/// | [Coffee   ] | ⠿ Americano          Available [●  ]         |
/// |  Pastries   | ⠿ Cappuccino          Sold out [  ○]         |
/// ```
///
/// What works in this step: pick a category, mark items available or sold
/// out, and drag items to a new place. Adding and editing items (the right
/// "Edit item" panel) and managing categories come in the next steps.
///
/// Every change is saved to the database right away; the Order screen
/// reloads its menu when it hears about it (DatabaseService.menuRevision).
class MenuManagementScreen extends StatefulWidget {
  final DatabaseService databaseService;

  const MenuManagementScreen({super.key, required this.databaseService});

  @override
  State<MenuManagementScreen> createState() => _MenuManagementScreenState();
}

class _MenuManagementScreenState extends State<MenuManagementScreen> {
  Menu _menu = Menu.empty;
  bool _isLoading = true;
  bool _loadFailed = false;

  /// The selected category's id, or null for "All items".
  String? _selectedCategoryId;

  /// Items whose sold-out switch is being saved, so a second tap can't
  /// race the first. Dart note: `<String>{}` is an empty Set (like JS `new
  /// Set()`).
  final Set<String> _savingIds = <String>{};

  DatabaseService get _db => widget.databaseService;

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  Future<void> _loadMenu() async {
    try {
      final menu = await _db.getMenu();
      if (!mounted) return;
      setState(() {
        _menu = menu;
        _isLoading = false;
        _loadFailed = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Could not load menu: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  // ---------- Computed values ----------

  List<MenuItem> get _visibleItems => [
    for (final item in _menu.items)
      if (_selectedCategoryId == null || item.categoryId == _selectedCategoryId)
        item,
  ];

  int _countIn(String categoryId) =>
      _menu.items.where((item) => item.categoryId == categoryId).length;

  // ---------- Actions ----------

  /// Flips one item between Available and Sold out.
  ///
  /// The switch moves at once (an "optimistic" update) and the change is
  /// saved in the background. If saving fails, it flips back and says so.
  Future<void> _setAvailable(MenuItem item, bool isAvailable) async {
    setState(() {
      _savingIds.add(item.id);
      _replaceItem(item.copyWith(isAvailable: isAvailable));
    });
    try {
      await _db.setItemAvailable(item.id, isAvailable: isAvailable);
    } catch (error, stackTrace) {
      debugPrint('Could not save sold out: $error\n$stackTrace');
      if (!mounted) return;
      setState(() => _replaceItem(item));
      _showError('Could not save "${item.name}". Please try again.');
    } finally {
      // Dart note: `finally` runs whether the try worked or threw, as in JS.
      if (mounted) setState(() => _savingIds.remove(item.id));
    }
  }

  /// Called when a row is dropped at a new place in the visible list.
  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final before = _menu;
    final reordered = moveWithinVisible(
      _menu.items,
      _visibleItems,
      oldIndex,
      newIndex,
    );
    setState(() => _menu = _menu.copyWith(items: reordered));
    try {
      await _db.reorderMenuItems([for (final item in reordered) item.id]);
    } catch (error, stackTrace) {
      debugPrint('Could not save the new order: $error\n$stackTrace');
      if (!mounted) return;
      setState(() => _menu = before);
      _showError('Could not save the new order. Please try again.');
    }
  }

  /// Puts [updated] in place of the item with the same id.
  void _replaceItem(MenuItem updated) {
    _menu = _menu.copyWith(
      items: [
        for (final item in _menu.items) item.id == updated.id ? updated : item,
      ],
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------- Layout ----------

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildCategoryColumn(),
          Expanded(
            child: ColoredBox(
              color: AppColors.surface,
              child: _buildItemsArea(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryColumn() {
    return Container(
      width: AppSizes.categoryColumnWidth,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(
          right: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.s12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s8,
              AppSpacing.s12,
              AppSpacing.s8,
              AppSpacing.s16,
            ),
            child: Text(
              'Categories',
              style: AppTextStyles.label.copyWith(color: AppColors.text2),
            ),
          ),
          CategoryListTile(
            label: 'All items',
            count: _menu.items.length,
            isSelected: _selectedCategoryId == null,
            onTap: () => setState(() => _selectedCategoryId = null),
          ),
          for (final category in _menu.categories) ...[
            const SizedBox(height: AppSpacing.s4),
            CategoryListTile(
              label: category.name,
              count: _countIn(category.id),
              isSelected: _selectedCategoryId == category.id,
              onTap: () => setState(() => _selectedCategoryId = category.id),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsArea() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Could not load the menu.', style: AppTextStyles.item),
            const SizedBox(height: AppSpacing.s16),
            AppButton(
              label: 'Try again',
              variant: AppButtonVariant.secondary,
              onPressed: () {
                setState(() => _isLoading = true);
                _loadMenu();
              },
            ),
          ],
        ),
      );
    }

    final items = _visibleItems;
    final title = _selectedCategoryId == null
        ? 'All items'
        : _menu.categoryName(_selectedCategoryId!);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s24,
        AppSpacing.s24,
        AppSpacing.s24,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.title),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      items.length == 1
                          ? '1 item · drag to reorder'
                          : '${items.length} items · drag to reorder',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const OwnerModeBadge(),
              const SizedBox(width: AppSpacing.s12),
              // Adding items comes with the Edit item panel (next step).
              const AppButton(
                label: 'Add item',
                icon: Icons.add,
                onPressed: null,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      'No items in this category yet.',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  )
                : _buildItemList(items),
          ),
        ],
      ),
    );
  }

  /// The draggable list of item rows.
  ///
  /// Flutter note: ReorderableListView lets the user drag rows to a new
  /// place. Every row needs a unique `key` so Flutter can tell which row
  /// moved. We turn off its default handles and use our own ⠿ handle, so
  /// the rest of the row (the switch) still works normally.
  Widget _buildItemList(List<MenuItem> items) {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: AppSpacing.s24),
      itemCount: items.length,
      onReorderItem: _onReorder,
      itemBuilder: (context, index) {
        final item = items[index];
        return Padding(
          key: ValueKey(item.id),
          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
          child: MenuItemRow(
            item: item,
            dragHandle: ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: 'Drag to reorder ${item.name}',
                child: const SizedBox(
                  width: AppSizes.iconButton,
                  height: AppSizes.iconButton,
                  child: Icon(Icons.drag_indicator, color: AppColors.muted),
                ),
              ),
            ),
            onAvailableChanged: _savingIds.contains(item.id)
                ? null
                : (value) => _setAvailable(item, value),
          ),
        );
      },
    );
  }
}
