import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/menu.dart';
import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/screens/add_on_editor.dart';
import 'package:pos_flutter/screens/category_dialog.dart';
import 'package:pos_flutter/screens/menu_item_editor.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/reorder.dart';
import 'package:pos_flutter/widgets/add_on_row.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/confirm_dialog.dart';
import 'package:pos_flutter/widgets/menu_category_column.dart';
import 'package:pos_flutter/widgets/menu_item_row.dart';
import 'package:pos_flutter/widgets/owner_mode_badge.dart';

/// Menu management (Menu management.png), owner only.
///
/// ```
/// | Categories  | Coffee [✎]        [Owner mode] [+ Add item] | Edit item |
/// |  All items  | 6 items · drag to reorder                    | ...       |
/// | [Coffee   ] | ⠿ Americano          Available [●  ]         |           |
/// |  Pastries   | ⠿ Cappuccino          Sold out [  ○]         |           |
/// |  Add-ons    |                                              |           |
/// ```
///
/// - Left: categories (tap to filter, hold and drag to reorder, "Add
///   category"), and the Add-ons list.
/// - Middle: the items of the chosen category (or the add-ons). Drag ⠿ to
///   reorder, flip the switch for sold out, tap a row to edit it. ✎ next
///   to a category's name renames or deletes it.
/// - Right: the Edit item (MenuItemEditor) or Edit add-on (AddOnEditor)
///   panel, when one is open.
///
/// Every change is saved to the database right away; the Order screen
/// reloads its menu when it hears about it (DatabaseService.menuRevision).
class MenuManagementScreen extends StatefulWidget {
  final DatabaseService databaseService;

  const MenuManagementScreen({super.key, required this.databaseService});

  @override
  State<MenuManagementScreen> createState() => _MenuManagementScreenState();
}

/// Which kind of side panel is open.
enum _PanelKind { item, addOn }

class _MenuManagementScreenState extends State<MenuManagementScreen> {
  Menu _menu = Menu.empty;
  bool _isLoading = true;
  bool _loadFailed = false;

  /// True while the Add-ons list is shown instead of items.
  bool _showingAddOns = false;

  /// The selected category's id, or null for "All items".
  String? _selectedCategoryId;

  /// Items whose sold-out switch is being saved, so a second tap can't
  /// race the first. Dart note: `<String>{}` is an empty Set (like JS `new
  /// Set()`).
  final Set<String> _savingIds = <String>{};

  /// The open side panel, or null when none is open.
  _PanelKind? _panel;

  /// The id of the item or add-on open in the panel; null for a new one.
  String? _editingId;

  /// True once something was typed or picked in the panel, so closing it
  /// asks "Discard changes?" first.
  bool _panelHasChanges = false;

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
        // The selected category may have just been deleted.
        if (!menu.categories.any((c) => c.id == _selectedCategoryId)) {
          _selectedCategoryId = null;
        }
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

  /// How many items each category has, by category id.
  Map<String, int> get _itemCounts {
    final counts = <String, int>{};
    for (final item in _menu.items) {
      counts[item.categoryId] = (counts[item.categoryId] ?? 0) + 1;
    }
    return counts;
  }

  /// How many items offer [addOn].
  int _itemsOffering(AddOn addOn) =>
      _menu.items.where((item) => item.addOnIds.contains(addOn.id)).length;

  /// The item open in the panel, as it is now (null for a new item).
  MenuItem? get _editingItem {
    for (final item in _menu.items) {
      if (item.id == _editingId) return item;
    }
    return null;
  }

  /// The add-on open in the panel (null for a new add-on).
  AddOn? get _editingAddOn {
    for (final addOn in _menu.addOns) {
      if (addOn.id == _editingId) return addOn;
    }
    return null;
  }

  /// A category from an older version of the app that holds add-ons as
  /// ordinary items ("Add-ons", "Addons", "Add on"...), if it still has
  /// items. Null when there is none.
  MenuCategory? get _oldAddOnsCategory {
    final looksLikeAddOns = RegExp(r'^add[\s-]?ons?$', caseSensitive: false);
    final counts = _itemCounts;
    for (final category in _menu.categories) {
      if (looksLikeAddOns.hasMatch(category.name.trim()) &&
          (counts[category.id] ?? 0) > 0) {
        return category;
      }
    }
    return null;
  }

  // ---------- Choosing what to show ----------

  /// Shows a category (null = All items), or the Add-ons list.
  ///
  /// Switching between items and add-ons closes the side panel, since it
  /// belongs to the other list (asking first if it has unsaved changes).
  Future<void> _selectView({String? categoryId, bool addOns = false}) async {
    final switchingList = addOns != _showingAddOns;
    if (switchingList && !await _mayLeavePanel()) return;
    if (!mounted) return;
    setState(() {
      if (switchingList) _closePanelNow();
      _showingAddOns = addOns;
      _selectedCategoryId = categoryId;
    });
  }

  // ---------- Sold out and order ----------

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
      _showMessage('Could not save "${item.name}". Please try again.');
    } finally {
      // Dart note: `finally` runs whether the try worked or threw, as in JS.
      if (mounted) setState(() => _savingIds.remove(item.id));
    }
  }

  /// The switch callback for [item], or null (disabled) while it saves.
  ValueChanged<bool>? _availableHandler(MenuItem item) {
    if (_savingIds.contains(item.id)) return null;
    return (value) => _setAvailable(item, value);
  }

  /// Puts [updated] in place of the item with the same id.
  void _replaceItem(MenuItem updated) {
    _menu = _menu.copyWith(
      items: [
        for (final item in _menu.items) item.id == updated.id ? updated : item,
      ],
    );
  }

  /// Shows [reordered] at once, then saves it with [save]. If saving
  /// fails, puts the old order back and says so.
  Future<void> _applyNewOrder(
    Menu reordered,
    Future<void> Function() save,
  ) async {
    final before = _menu;
    setState(() => _menu = reordered);
    try {
      await save();
    } catch (error, stackTrace) {
      debugPrint('Could not save the new order: $error\n$stackTrace');
      if (!mounted) return;
      setState(() => _menu = before);
      _showMessage('Could not save the new order. Please try again.');
    }
  }

  /// An item row was dropped at a new place in the visible list.
  Future<void> _onReorderItems(int oldIndex, int newIndex) {
    final items = moveWithinVisible(
      _menu.items,
      _visibleItems,
      oldIndex,
      newIndex,
    );
    return _applyNewOrder(
      _menu.copyWith(items: items),
      () => _db.reorderMenuItems([for (final item in items) item.id]),
    );
  }

  Future<void> _onReorderCategories(int oldIndex, int newIndex) {
    final categories = moveWithinVisible(
      _menu.categories,
      _menu.categories,
      oldIndex,
      newIndex,
    );
    return _applyNewOrder(
      _menu.copyWith(categories: categories),
      () => _db.reorderCategories([for (final c in categories) c.id]),
    );
  }

  Future<void> _onReorderAddOns(int oldIndex, int newIndex) {
    final addOns = moveWithinVisible(
      _menu.addOns,
      _menu.addOns,
      oldIndex,
      newIndex,
    );
    return _applyNewOrder(
      _menu.copyWith(addOns: addOns),
      () => _db.reorderAddOns([for (final a in addOns) a.id]),
    );
  }

  // ---------- Saving changes ----------

  /// Runs a database [change]. When it works: optionally closes the side
  /// panel, reloads the menu and shows [done]. When it fails: shows
  /// [failed] and leaves everything open, so nothing typed is lost.
  /// Returns whether it worked.
  Future<bool> _saveChange(
    Future<void> Function() change, {
    required String done,
    required String failed,
    bool closePanel = true,
  }) async {
    try {
      await change();
    } catch (error, stackTrace) {
      debugPrint('$failed $error\n$stackTrace');
      if (mounted) _showMessage(failed);
      return false;
    }
    if (!mounted) return true;
    if (closePanel) setState(_closePanelNow);
    await _loadMenu();
    if (mounted) _showMessage(done);
    return true;
  }

  /// A short message at the bottom of the screen (a "snackbar").
  /// A new message replaces the one showing, instead of waiting in line.
  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------- Side panel ----------

  /// If the panel has unsaved changes, asks whether to throw them away.
  /// Returns true when it's fine to close or switch the panel.
  Future<bool> _mayLeavePanel() async {
    if (_panel == null || !_panelHasChanges) return true;
    return showConfirmDialog(
      context: context,
      title: 'Discard changes?',
      message: "Your changes haven't been saved.",
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
    );
  }

  /// Opens the [kind] panel for the item or add-on with [id], or for a new
  /// one when [id] is null.
  Future<void> _openPanel(_PanelKind kind, String? id) async {
    final alreadyOpen = _panel == kind && id != null && _editingId == id;
    if (alreadyOpen) return;
    if (!await _mayLeavePanel() || !mounted) return;
    setState(() {
      _panel = kind;
      _editingId = id;
      _panelHasChanges = false;
    });
  }

  Future<void> _closePanel() async {
    if (!await _mayLeavePanel() || !mounted) return;
    setState(_closePanelNow);
  }

  /// Call inside setState.
  void _closePanelNow() {
    _panel = null;
    _editingId = null;
    _panelHasChanges = false;
  }

  void _markPanelChanged() {
    if (!_panelHasChanges) setState(() => _panelHasChanges = true);
  }

  // ---------- Items ----------

  Future<void> _saveItem(MenuItem item) async {
    final isNew = _editingId == null;
    await _saveChange(
      () => isNew ? _db.addMenuItem(item) : _db.updateMenuItem(item),
      done: isNew ? '${item.name} added to the menu.' : '${item.name} saved.',
      failed: 'Could not save "${item.name}". Please try again.',
    );
  }

  /// Asks, then deletes [item] from the menu. Past sales keep their copy.
  Future<void> _deleteItem(MenuItem item) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete ${item.name}?',
      message:
          'It will be removed from the menu. Past sales still show it.\n\n'
          'Only out of stock for now? Turn off "Available today" instead.',
      confirmLabel: 'Delete item',
    );
    if (!confirmed || !mounted) return;
    await _saveChange(
      () => _db.deleteMenuItem(item.id),
      done: '${item.name} deleted.',
      failed: 'Could not delete "${item.name}". Please try again.',
    );
  }

  // ---------- Add-ons ----------

  Future<void> _saveAddOn(AddOn addOn) async {
    final isNew = _editingId == null;
    await _saveChange(
      () => isNew ? _db.addAddOn(addOn) : _db.updateAddOn(addOn),
      done: isNew
          ? '${addOn.name} added to the add-ons.'
          : '${addOn.name} saved.',
      failed: 'Could not save "${addOn.name}". Please try again.',
    );
  }

  Future<void> _deleteAddOn(AddOn addOn) async {
    final count = _itemsOffering(addOn);
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete ${addOn.name}?',
      message: count == 0
          ? 'It will be removed from the add-on list. Past sales still show '
                'it.'
          : 'It will be removed from the add-on list, and the '
                '${count == 1 ? 'item' : '$count items'} offering it will '
                'stop offering it. Past sales still show it.',
      confirmLabel: 'Delete add-on',
    );
    if (!confirmed || !mounted) return;
    await _saveChange(
      () => _db.deleteAddOn(addOn.id),
      done: '${addOn.name} deleted.',
      failed: 'Could not delete "${addOn.name}". Please try again.',
    );
  }

  /// Turns the items of an old "Add-ons" category into add-ons (see
  /// DatabaseService.moveCategoryToAddOns), after asking.
  Future<void> _moveToAddOns(MenuCategory category) async {
    final items = [
      for (final item in _menu.items)
        if (item.categoryId == category.id) item,
    ];
    final count = items.length == 1 ? '1 item' : '${items.length} items';
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Move $count to the add-on list?',
      message:
          '${items.map((i) => i.name).join(', ')} will become add-ons that '
          'customers pick with a drink, at the same prices. They leave the '
          'menu, and the "${category.name}" category is removed.\n\n'
          'Afterwards, open each drink and tick the add-ons it offers. '
          'Past sales are not changed.',
      confirmLabel: 'Move to add-ons',
      isDestructive: false,
    );
    if (!confirmed || !await _mayLeavePanel() || !mounted) return;
    final moved = await _saveChange(
      () => _db.moveCategoryToAddOns(category.id),
      done:
          '${items.length == 1 ? '1 add-on' : '${items.length} add-ons'} moved. '
          'Now open each drink and tick the ones it offers.',
      failed: 'Could not move the add-ons. Please try again.',
    );
    if (moved && mounted) {
      setState(() {
        _showingAddOns = true;
        _selectedCategoryId = null;
      });
    }
  }

  // ---------- Categories ----------

  Future<void> _addCategory() async {
    final result = await showCategoryDialog(
      context: context,
      otherNames: [for (final c in _menu.categories) c.name],
    );
    if (result is! CategorySaved || !mounted) return;
    MenuCategory? added;
    final saved = await _saveChange(
      () async => added = await _db.addCategory(result.name),
      done: '"${result.name}" added. Use "Add item" to fill it.',
      failed: 'Could not add "${result.name}". Please try again.',
      closePanel: false,
    );
    if (saved && added != null) {
      await _selectView(categoryId: added!.id);
    }
  }

  Future<void> _editCategory(MenuCategory category) async {
    final result = await showCategoryDialog(
      context: context,
      category: category,
      otherNames: [
        for (final c in _menu.categories)
          if (c.id != category.id) c.name,
      ],
      itemCount: _itemCounts[category.id] ?? 0,
    );
    if (!mounted) return;

    // Dart note: a `switch` on the sealed result must handle every kind.
    // `CategorySaved(:final name)` checks the type and pulls out its
    // `name` field in one step, like `const {name} = result` in JS.
    switch (result) {
      case null:
        return;
      case CategorySaved(:final name):
        if (name == category.name) return;
        await _saveChange(
          () => _db.renameCategory(category.id, name),
          done: 'Renamed to "$name".',
          failed: 'Could not rename "${category.name}". Please try again.',
          closePanel: false,
        );
      case CategoryDeleted():
        // A new item being added may have this category picked.
        if (!await _mayLeavePanel() || !mounted) return;
        setState(_closePanelNow);
        await _saveChange(
          () => _db.deleteCategory(category.id),
          done: '"${category.name}" deleted.',
          failed: 'Could not delete "${category.name}". Please try again.',
        );
    }
  }

  // ---------- Layout ----------

  @override
  Widget build(BuildContext context) {
    final ready = !_isLoading && !_loadFailed;
    return SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MenuCategoryColumn(
            categories: _menu.categories,
            itemCounts: _itemCounts,
            totalItemCount: _menu.items.length,
            addOnCount: _menu.addOns.length,
            selectedCategoryId: _selectedCategoryId,
            addOnsSelected: _showingAddOns,
            onAllItems: () => _selectView(),
            onCategory: (id) => _selectView(categoryId: id),
            onAddOns: () => _selectView(addOns: true),
            onAddCategory: _addCategory,
            onReorder: _onReorderCategories,
          ),
          Expanded(
            child: ColoredBox(
              color: AppColors.surface,
              child: ready ? _buildMiddle() : _buildLoadingOrError(),
            ),
          ),
          if (ready && _panel == _PanelKind.item) _buildItemEditor(),
          if (ready && _panel == _PanelKind.addOn) _buildAddOnEditor(),
        ],
      ),
    );
  }

  Widget _buildLoadingOrError() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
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

  /// The middle column: a header, then the items or the add-ons.
  Widget _buildMiddle() {
    final oldAddOns = _oldAddOnsCategory;
    final showBanner =
        oldAddOns != null &&
        !_showingAddOns &&
        (_selectedCategoryId == null || _selectedCategoryId == oldAddOns.id);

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
          _showingAddOns ? _buildAddOnsHeader() : _buildItemsHeader(),
          const SizedBox(height: AppSpacing.s16),
          if (showBanner) ...[
            _buildOldAddOnsBanner(oldAddOns),
            const SizedBox(height: AppSpacing.s16),
          ],
          Expanded(
            child: _showingAddOns ? _buildAddOnList() : _buildItemList(),
          ),
        ],
      ),
    );
  }

  /// Title, subtitle and the buttons on the right.
  Widget _buildHeader({
    required String title,
    Widget? titleAction,
    required String subtitle,
    required Widget button,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: AppTextStyles.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (titleAction != null) ...[
                    const SizedBox(width: AppSpacing.s8),
                    titleAction,
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                subtitle,
                style: AppTextStyles.body.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
        const OwnerModeBadge(),
        const SizedBox(width: AppSpacing.s12),
        button,
      ],
    );
  }

  Widget _buildItemsHeader() {
    final count = _visibleItems.length;
    final categoryId = _selectedCategoryId;
    MenuCategory? category;
    for (final c in _menu.categories) {
      if (c.id == categoryId) category = c;
    }

    return _buildHeader(
      title: category?.name ?? 'All items',
      // Dart note: `category` can't be promoted to non-null inside the
      // closure below, so a local `final` copy is made for it.
      titleAction: switch (category) {
        null => null,
        final c => AppIconButton(
          icon: Icons.edit_outlined,
          variant: AppIconButtonVariant.outlined,
          semanticLabel: 'Edit category',
          onPressed: () => _editCategory(c),
        ),
      },
      subtitle: count == 1
          ? '1 item · drag to reorder'
          : '$count items · drag to reorder',
      button: AppButton(
        label: 'Add item',
        icon: Icons.add,
        // A new item needs a category to go in.
        onPressed: _menu.categories.isEmpty
            ? null
            : () => _openPanel(_PanelKind.item, null),
      ),
    );
  }

  Widget _buildAddOnsHeader() {
    final count = _menu.addOns.length;
    return _buildHeader(
      title: 'Add-ons',
      subtitle: count == 1
          ? '1 add-on · drag to reorder'
          : '$count add-ons · drag to reorder',
      button: AppButton(
        label: 'Add add-on',
        icon: Icons.add,
        onPressed: () => _openPanel(_PanelKind.addOn, null),
      ),
    );
  }

  /// Offers to move an old "Add-ons" category into the add-on list.
  Widget _buildOldAddOnsBanner(MenuCategory category) {
    final count = _itemCounts[category.id] ?? 0;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.infoSoft,
        borderRadius: AppRadius.card,
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.info),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Text(
              '"${category.name}" has $count '
              '${count == 1 ? 'item' : 'items'} from an older version. Add-ons '
              'are now picked with a drink ("Oat milk +₱35") instead of sold '
              'as separate items.',
              style: AppTextStyles.body,
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          AppButton(
            label: 'Move to add-ons',
            variant: AppButtonVariant.secondary,
            onPressed: () => _moveToAddOns(category),
          ),
        ],
      ),
    );
  }

  /// The ⠿ handle that starts dragging row [index].
  Widget _dragHandle(int index, String name) {
    return ReorderableDragStartListener(
      index: index,
      child: Semantics(
        label: 'Drag to reorder $name',
        child: const SizedBox(
          width: AppSizes.iconButton,
          height: AppSizes.iconButton,
          child: Icon(Icons.drag_indicator, color: AppColors.muted),
        ),
      ),
    );
  }

  Widget _emptyMessage(String text) {
    return Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTextStyles.body.copyWith(color: AppColors.muted),
      ),
    );
  }

  /// The draggable list of item rows.
  ///
  /// Flutter note: ReorderableListView lets the user drag rows to a new
  /// place. Every row needs a unique `key` so Flutter can tell which row
  /// moved. We turn off its default handles and use our own ⠿ handle, so
  /// the rest of the row (the switch) still works normally.
  Widget _buildItemList() {
    final items = _visibleItems;
    if (items.isEmpty) {
      return _emptyMessage('No items in this category yet.');
    }
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: AppSpacing.s24),
      itemCount: items.length,
      onReorderItem: _onReorderItems,
      itemBuilder: (context, index) {
        final item = items[index];
        return Padding(
          key: ValueKey(item.id),
          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
          child: MenuItemRow(
            item: item,
            dragHandle: _dragHandle(index, item.name),
            onAvailableChanged: _availableHandler(item),
            onTap: () => _openPanel(_PanelKind.item, item.id),
            isSelected: _panel == _PanelKind.item && _editingId == item.id,
          ),
        );
      },
    );
  }

  Widget _buildAddOnList() {
    final addOns = _menu.addOns;
    if (addOns.isEmpty) {
      return _emptyMessage(
        'No add-ons yet.\nAdd one, like "Extra shot" or "Pearls".',
      );
    }
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: AppSpacing.s24),
      itemCount: addOns.length,
      onReorderItem: _onReorderAddOns,
      itemBuilder: (context, index) {
        final addOn = addOns[index];
        return Padding(
          key: ValueKey(addOn.id),
          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
          child: AddOnRow(
            addOn: addOn,
            itemCount: _itemsOffering(addOn),
            dragHandle: _dragHandle(index, addOn.name),
            onTap: () => _openPanel(_PanelKind.addOn, addOn.id),
            isSelected: _panel == _PanelKind.addOn && _editingId == addOn.id,
          ),
        );
      },
    );
  }

  Widget _buildItemEditor() {
    final item = _editingItem;
    return MenuItemEditor(
      // A new key per item: opening another item builds a fresh panel with
      // that item's values, instead of keeping the old typed text.
      key: ValueKey('item-${item?.id ?? 'new'}'),
      item: item,
      categories: _menu.categories,
      addOns: _menu.addOns,
      initialCategoryId: _selectedCategoryId ?? _menu.categories.first.id,
      onSave: _saveItem,
      onDelete: item == null ? null : () => _deleteItem(item),
      onAvailableChanged: item == null ? null : _availableHandler(item),
      onClose: _closePanel,
      onEdited: _markPanelChanged,
    );
  }

  Widget _buildAddOnEditor() {
    final addOn = _editingAddOn;
    return AddOnEditor(
      key: ValueKey('addon-${addOn?.id ?? 'new'}'),
      addOn: addOn,
      otherNames: [
        for (final other in _menu.addOns)
          if (other.id != addOn?.id) other.name,
      ],
      itemCount: addOn == null ? 0 : _itemsOffering(addOn),
      onSave: _saveAddOn,
      onDelete: addOn == null ? null : () => _deleteAddOn(addOn),
      onClose: _closePanel,
      onEdited: _markPanelChanged,
    );
  }
}
