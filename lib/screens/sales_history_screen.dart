import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/date_filter.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/models/sales_history.dart';
import 'package:pos_flutter/screens/activity_log_screen.dart';
import 'package:pos_flutter/screens/reverse_sale_dialog.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/date_range.dart';
import 'package:pos_flutter/utils/order_number.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/date_filter_control.dart';
import 'package:pos_flutter/widgets/owner_approval_dialog.dart';
import 'package:pos_flutter/widgets/receipt_preview_dialog.dart';
import 'package:pos_flutter/widgets/sale_detail_panel.dart';
import 'package:pos_flutter/widgets/sales_table.dart';
import 'package:pos_flutter/widgets/search_field.dart';

/// Sales history (Sales history.png): every order, newest first, with
/// filters. Open to everyone (cashiers look up orders too); voiding and
/// refunding will ask for the owner PIN.
///
/// ```
/// Sales history
/// Today · 24 orders · ₱6,284.50 · 1 voided · 1 refunded
/// [🔍 Order # or name] [Today|Yesterday|This week|Custom] [All payments ▾]
/// | Order  Time      Items  Payment  Discount   Total     Status |
/// | #0024  10:43 AM  4      Cash     Senior     ₱500.00   Paid   |
/// ```
///
/// Rows are loaded a page at a time ([_pageSize]); scrolling near the
/// bottom loads the next page, so a month of sales stays fast.
class SalesHistoryScreen extends StatefulWidget {
  final DatabaseService databaseService;

  /// The app's one PIN service (from the app shell), so wrong PINs here
  /// count towards the same lockout as on the owner PIN screen.
  final StaffService staffService;

  /// The store details and receipt options, for "View receipt".
  final SettingsService settingsService;

  const SalesHistoryScreen({
    super.key,
    required this.databaseService,
    required this.staffService,
    required this.settingsService,
  });

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  static const int _pageSize = 50;

  /// How long to wait after the last keystroke before searching, so typing
  /// "Juan" runs one search instead of four.
  static const Duration _searchDelay = Duration(milliseconds: 300);

  /// Load the next page when the list is this close to its end (pixels).
  static const double _loadMoreThreshold = 400;

  // ----- Filters -----
  DateFilter _dateFilter = DateFilter.today;
  PaymentMethod? _paymentMethod; // null = all payments
  String _search = '';
  Timer? _searchTimer;

  // ----- What's shown -----
  List<SaleListEntry> _entries = const [];
  SalesSummary _summary = SalesSummary.empty;

  /// The filter the shown rows were loaded with. "Load more" uses the same
  /// one, so the next page continues the same list.
  SalesFilter? _loadedFilter;
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _hasMore = false;
  bool _isLoadingMore = false;

  // ----- Detail panel -----

  /// The tapped row's order number, and the full order once loaded.
  int? _selectedId;
  Sale? _selectedSale;
  bool _isLoadingDetail = false;

  /// Goes up with every new load. A slow load that finishes after a newer
  /// one started is ignored, so old results never replace new ones (e.g.
  /// when the filters are changed quickly).
  int _loadGeneration = 0;

  /// The same idea for the detail panel: tapping rows quickly shows the
  /// last one tapped.
  int _detailGeneration = 0;

  final ScrollController _scrollController = ScrollController();

  DatabaseService get _db => widget.databaseService;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // Reload when a sale is made, voided or refunded elsewhere in the app
    // (this screen stays alive in the background).
    _db.salesRevision.addListener(_onSalesChanged);
    _load();
  }

  @override
  void dispose() {
    _db.salesRevision.removeListener(_onSalesChanged);
    _searchTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  /// A sale was saved, voided or refunded: reload the list, and the open
  /// order too (its status may have changed).
  void _onSalesChanged() {
    _load();
    final id = _selectedId;
    if (id != null) _loadDetail(id);
  }

  // ---------- Loading ----------

  /// The date range for the chosen preset, worked out from "now" each
  /// time, so "Today" moves on after midnight.
  DateRange get _range => _dateFilter.rangeAt(_db.now());

  SalesFilter get _filter => SalesFilter(
    range: _range,
    paymentMethod: _paymentMethod,
    search: _search,
  );

  /// Loads the summary and the first page for the current filters.
  Future<void> _load() async {
    final generation = ++_loadGeneration;
    final filter = _filter;
    try {
      final summary = await _db.getSalesSummary(filter);
      final page = await _db.getSalesPage(filter, limit: _pageSize);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _summary = summary;
        _entries = page;
        _loadedFilter = filter;
        _hasMore = page.length == _pageSize;
        _isLoading = false;
        _isLoadingMore = false;
        _loadFailed = false;
      });
      // Back to the top for the new list.
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    } catch (error, stackTrace) {
      debugPrint('Could not load sales: $error\n$stackTrace');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  /// Loads the next page and adds it below the rows already shown.
  Future<void> _loadMore() async {
    final filter = _loadedFilter;
    if (filter == null || !_hasMore || _isLoadingMore || _isLoading) return;
    final generation = _loadGeneration;
    setState(() => _isLoadingMore = true);
    try {
      final page = await _db.getSalesPage(
        filter,
        limit: _pageSize,
        offset: _entries.length,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        // Dart note: `[...a, ...b]` joins two lists, like in JS.
        _entries = [..._entries, ...page];
        _hasMore = page.length == _pageSize;
        _isLoadingMore = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Could not load more sales: $error\n$stackTrace');
      if (!mounted || generation != _loadGeneration) return;
      // Stop trying; changing a filter or a new sale loads again.
      setState(() {
        _isLoadingMore = false;
        _hasMore = false;
      });
    }
  }

  void _onScroll() {
    final position = _scrollController.position;
    if (position.extentAfter < _loadMoreThreshold) _loadMore();
  }

  // ---------- Detail panel ----------

  void _selectSale(int id) {
    if (id == _selectedId) return;
    setState(() {
      _selectedId = id;
      // Clear the old order right away, so the panel never shows one
      // order's details next to another's highlighted row.
      _selectedSale = null;
    });
    _loadDetail(id);
  }

  /// Loads the full order (items, payment, void/refund) for the panel.
  Future<void> _loadDetail(int id) async {
    final generation = ++_detailGeneration;
    setState(() => _isLoadingDetail = true);
    try {
      final sale = await _db.getSale(id);
      if (!mounted || generation != _detailGeneration) return;
      setState(() {
        _selectedSale = sale;
        _isLoadingDetail = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Could not load order #$id: $error\n$stackTrace');
      if (!mounted || generation != _detailGeneration) return;
      setState(() => _isLoadingDetail = false);
      _showMessage('Could not load order #$id.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _viewReceipt() {
    final sale = _selectedSale;
    if (sale == null) return;
    showReceiptPreviewDialog(
      context,
      sale,
      settings: widget.settingsService.current,
    );
  }

  // ---------- Void and refund ----------

  /// Voids or refunds the open order, in three steps:
  ///   1. pick a reason and confirm the amount (ReverseSaleDialog),
  ///   2. the owner approves with the PIN (showOwnerApprovalDialog),
  ///   3. save (DatabaseService.reverseSale, which also writes the
  ///      activity log).
  /// Cancelling step 1 or 2 changes nothing.
  Future<void> _reverse(ReversalType type) async {
    final sale = _selectedSale;
    if (sale == null || sale.status != SaleStatus.paid) return;
    final saleId = sale.id!;
    final orderNumber = formatOrderNumber(saleId);
    final amount = formatPeso(sale.total);

    final choice = await showReverseSaleDialog(
      context: context,
      sale: sale,
      type: type,
    );
    if (choice == null || !mounted) return;

    final approved = await showOwnerApprovalDialog(
      context: context,
      staffService: widget.staffService,
      explanation:
          'Approve ${type.label.toLowerCase()} of order '
          '$orderNumber · $amount',
      approving: '${type.label} order $orderNumber',
    );
    if (!approved || !mounted) return;

    try {
      await _db.reverseSale(
        saleId: saleId,
        type: type,
        reason: choice.reason,
        note: choice.note,
      );
    } on StateError catch (error) {
      // E.g. voided on another screen in the meantime.
      debugPrint('Could not ${type.label} #$saleId: $error');
      _showMessage(
        'Order $orderNumber was already voided or refunded. '
        'Nothing was changed.',
      );
      _loadDetail(saleId);
      return;
    } catch (error, stackTrace) {
      debugPrint('Could not ${type.label} #$saleId: $error\n$stackTrace');
      _showMessage('Could not save. Nothing was changed. Try again.');
      return;
    }

    // The list and the panel reload by themselves (salesRevision).
    final isCashRefund =
        type == ReversalType.refund &&
        sale.payment?.method != PaymentMethod.gcash;
    _showMessage(
      type == ReversalType.voidSale
          ? 'Order $orderNumber voided.'
          : isCashRefund
          ? 'Order $orderNumber refunded. Return $amount to the customer.'
          : 'Order $orderNumber refunded.',
    );
  }

  // ---------- Filter changes ----------

  void _onSearchChanged(String text) {
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDelay, () {
      if (!mounted || text == _search) return;
      setState(() => _search = text);
      _load();
    });
  }

  void _onDateFilterChanged(DateFilter filter) {
    setState(() => _dateFilter = filter);
    _load();
  }

  /// Opens the Activity log after the owner PIN.
  Future<void> _openActivityLog() async {
    final approved = await showOwnerApprovalDialog(
      context: context,
      staffService: widget.staffService,
      explanation: 'The activity log is for the owner only.',
      approving: 'Open activity log',
      submitLabel: 'Open',
    );
    if (!approved || !mounted) return;
    // Flutter note: Navigator.push puts a new full screen on top (it
    // covers the navigation rail); its back arrow pops it off again.
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityLogScreen(databaseService: _db),
      ),
    );
  }

  void _onPaymentChanged(PaymentMethod? method) {
    if (method == _paymentMethod) return;
    setState(() => _paymentMethod = method);
    _load();
  }

  // ---------- Building ----------

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: AppColors.surface,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Sales history', style: AppTextStyles.title),
                              const SizedBox(height: AppSpacing.s4),
                              Text(
                                _summaryText,
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s16),
                        AppButton(
                          label: 'Activity log',
                          icon: Icons.manage_search,
                          variant: AppButtonVariant.secondary,
                          size: AppButtonSize.small,
                          onPressed: _openActivityLog,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    _buildFilters(),
                    const SizedBox(height: AppSpacing.s16),
                    Expanded(child: _buildTableCard()),
                  ],
                ),
              ),
            ),
          ),
          SaleDetailPanel(
            sale: _selectedSale,
            isLoading: _isLoadingDetail,
            onViewReceipt: _viewReceipt,
            onRefund: () => _reverse(ReversalType.refund),
            onVoid: () => _reverse(ReversalType.voidSale),
          ),
        ],
      ),
    );
  }

  /// "Today · 24 orders · ₱6,284.50 · 1 voided · 1 refunded". The voided
  /// and refunded parts only appear when there are some.
  String get _summaryText {
    final rangeLabel = _dateFilter.labelAt(_db.now());
    if (_isLoading || _loadFailed) return rangeLabel;
    final s = _summary;
    final orders = s.paidCount == 1 ? '1 order' : '${s.paidCount} orders';
    return [
      rangeLabel,
      orders,
      formatPeso(s.paidTotal),
      if (s.voidedCount > 0) '${s.voidedCount} voided',
      if (s.refundedCount > 0) '${s.refundedCount} refunded',
    ].join(' · ');
  }

  Widget _buildFilters() {
    return Row(
      children: [
        Expanded(
          child: SearchField(
            hintText: 'Order # or name',
            onChanged: _onSearchChanged,
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        SizedBox(
          width: AppSizes.historyDateFilterWidth,
          child: DateFilterControl(
            value: _dateFilter,
            now: _db.now(),
            onChanged: _onDateFilterChanged,
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        SizedBox(
          width: AppSizes.historyPaymentFilterWidth,
          child: _buildPaymentFilter(),
        ),
      ],
    );
  }

  /// "All payments ▾", same dropdown style as the Edit item panel's
  /// Category field.
  Widget _buildPaymentFilter() {
    // Dart note: `DropdownButtonFormField<PaymentMethod?>` allows null as a
    // value, which here means "All payments".
    return DropdownButtonFormField<PaymentMethod?>(
      key: const ValueKey('payment-filter'),
      initialValue: _paymentMethod,
      isExpanded: true,
      icon: const Icon(Icons.keyboard_arrow_down),
      borderRadius: AppRadius.input,
      dropdownColor: AppColors.surface,
      style: AppTextStyles.item.copyWith(color: AppColors.ink),
      decoration: const InputDecoration(
        constraints: BoxConstraints.tightFor(height: AppSizes.buttonSmall),
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.s16),
      ),
      items: [
        const DropdownMenuItem(value: null, child: Text('All payments')),
        for (final method in PaymentMethod.values)
          DropdownMenuItem(value: method, child: Text(method.label)),
      ],
      onChanged: _onPaymentChanged,
    );
  }

  Widget _buildTableCard() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        border: Border.all(color: AppColors.border),
      ),
      // Flutter note: ClipRRect cuts the children to the rounded corners,
      // so the grey header and the row highlight don't poke out.
      child: ClipRRect(
        borderRadius: AppRadius.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SalesTableHeader(),
            Expanded(child: _buildTableBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildTableBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Could not load sales.', style: AppTextStyles.item),
            const SizedBox(height: AppSpacing.s16),
            AppButton(
              label: 'Try again',
              variant: AppButtonVariant.secondary,
              onPressed: () {
                setState(() => _isLoading = true);
                _load();
              },
            ),
          ],
        ),
      );
    }
    if (_entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('No orders found', style: AppTextStyles.heading),
            const SizedBox(height: AppSpacing.s4),
            Text(
              _search.trim().isNotEmpty || _paymentMethod != null
                  ? 'Try another search or payment filter.'
                  : 'No orders were made in this period.',
              style: AppTextStyles.body.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      );
    }

    // Flutter note: ListView.builder only builds the rows that are on
    // screen (like a virtual list in Vue), so long lists stay smooth.
    return ListView.builder(
      controller: _scrollController,
      itemCount: _entries.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _entries.length) {
          // The last row while more pages remain: a small spinner.
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.s16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final entry = _entries[index];
        return SalesTableRow(
          key: ValueKey(entry.id),
          entry: entry,
          isSelected: entry.id == _selectedId,
          onTap: () => _selectSale(entry.id),
        );
      },
    );
  }
}
