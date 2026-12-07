import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/date_filter.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/date_range.dart';
import 'package:pos_flutter/utils/date_time_format.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/date_filter_control.dart';

/// The activity log (owner only): who did what, and when. Opened from the
/// "Activity log" button in Sales history after the owner PIN; phase 9's
/// Settings will link here too.
///
/// ```
/// [←] Activity log                [Today|Yesterday|This week|Custom]
///     Today · newest first
/// | When      Who      What               Details                     |
/// | 3:02 PM   Owner    Sale refunded      Order #24, ₱500.00: Wrong…  |
/// | 2:58 PM   Cashier  Wrong owner PIN    Attempt 1 of 5              |
/// ```
///
/// A simple list for now, loaded a page at a time like Sales history.
class ActivityLogScreen extends StatefulWidget {
  final DatabaseService databaseService;

  const ActivityLogScreen({super.key, required this.databaseService});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  static const int _pageSize = 50;
  static const double _loadMoreThreshold = 400;

  DateFilter _dateFilter = DateFilter.today;

  /// The range the shown entries were loaded for (used by "load more").
  DateRange? _loadedRange;
  List<AuditEntry> _entries = const [];
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _hasMore = false;
  bool _isLoadingMore = false;

  /// Ignores a slow load that finishes after a newer one started.
  int _loadGeneration = 0;

  final ScrollController _scrollController = ScrollController();

  DatabaseService get _db => widget.databaseService;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    final range = _dateFilter.rangeAt(_db.now());
    try {
      final page = await _db.getAuditLog(
        from: range.from,
        to: range.to,
        limit: _pageSize,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _entries = page;
        _loadedRange = range;
        _hasMore = page.length == _pageSize;
        _isLoading = false;
        _isLoadingMore = false;
        _loadFailed = false;
      });
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    } catch (error, stackTrace) {
      debugPrint('Could not load the activity log: $error\n$stackTrace');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _loadMore() async {
    final range = _loadedRange;
    if (range == null || !_hasMore || _isLoadingMore || _isLoading) return;
    final generation = _loadGeneration;
    setState(() => _isLoadingMore = true);
    try {
      final page = await _db.getAuditLog(
        from: range.from,
        to: range.to,
        limit: _pageSize,
        offset: _entries.length,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _entries = [..._entries, ...page];
        _hasMore = page.length == _pageSize;
        _isLoadingMore = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Could not load more activity: $error\n$stackTrace');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _isLoadingMore = false;
        _hasMore = false;
      });
    }
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter < _loadMoreThreshold) {
      _loadMore();
    }
  }

  void _onDateFilterChanged(DateFilter filter) {
    setState(() => _dateFilter = filter);
    _load();
  }

  // ---------- Building ----------

  @override
  Widget build(BuildContext context) {
    final now = _db.now();
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AppIconButton(
                    icon: Icons.arrow_back,
                    variant: AppIconButtonVariant.outlined,
                    semanticLabel: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AppSpacing.s16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Activity log', style: AppTextStyles.title),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          '${_dateFilter.labelAt(now)} · newest first',
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s16),
                  SizedBox(
                    width: AppSizes.historyDateFilterWidth,
                    child: DateFilterControl(
                      value: _dateFilter,
                      now: now,
                      onChanged: _onDateFilterChanged,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              Expanded(child: _buildTableCard()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTableCard() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: AppRadius.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: AppSizes.tableHeaderHeight,
              decoration: const BoxDecoration(
                color: AppColors.panel,
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: _columns(
                when: Text('When', style: AppTextStyles.tableHeader),
                who: Text('Who', style: AppTextStyles.tableHeader),
                what: Text('What', style: AppTextStyles.tableHeader),
                details: Text('Details', style: AppTextStyles.tableHeader),
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Could not load the activity log.', style: AppTextStyles.item),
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
        child: Text(
          'No activity in this period.',
          style: AppTextStyles.body.copyWith(color: AppColors.muted),
        ),
      );
    }

    // Over more than one day, each row also shows its date.
    final showDate = !(_loadedRange?.isSingleDay ?? true);
    return ListView.builder(
      controller: _scrollController,
      itemCount: _entries.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _entries.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.s16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _buildRow(_entries[index], showDate: showDate);
      },
    );
  }

  Widget _buildRow(AuditEntry entry, {required bool showDate}) {
    final time = formatTime(entry.createdAt);
    final when = showDate
        ? '${monthNames[entry.createdAt.month - 1]} '
              '${entry.createdAt.day} · $time'
        : time;
    return Container(
      constraints: const BoxConstraints(minHeight: AppSizes.tableRowHeight),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: _columns(
        when: Text(when, style: AppTextStyles.body.tabular),
        // Who was signed in (from phase 9), with whose authority below:
        // "Ana / Owner" means Ana's session, approved with the owner PIN.
        // Older entries only have the authority.
        who: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.cashierName ?? entry.actor.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body.copyWith(color: AppColors.text2),
            ),
            if (entry.cashierName != null)
              Text(entry.actor.label, style: AppTextStyles.caption),
          ],
        ),
        what: Text(
          entry.action.label,
          style: AppTextStyles.body.copyWith(
            fontWeight: FontWeight.w600,
            color: _isWarning(entry.action) ? AppColors.danger : AppColors.ink,
          ),
        ),
        details: Text(
          entry.details.isEmpty ? '—' : entry.details,
          style: AppTextStyles.body.copyWith(color: AppColors.text2),
        ),
      ),
    );
  }

  /// Entries worth noticing at a glance: money taken back, wrong PINs.
  static bool _isWarning(AuditAction action) {
    return action == AuditAction.saleVoided ||
        action == AuditAction.saleRefunded ||
        action == AuditAction.pinFailed;
  }

  /// One row of cells, so the heading and the entries line up.
  static Widget _columns({
    required Widget when,
    required Widget who,
    required Widget what,
    required Widget details,
  }) {
    const whenWidth = 140.0;
    const whoWidth = 140.0;
    const whatWidth = 200.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
      child: Row(
        children: [
          SizedBox(width: whenWidth, child: when),
          SizedBox(width: whoWidth, child: who),
          SizedBox(width: whatWidth, child: what),
          Expanded(child: details),
        ],
      ),
    );
  }
}
