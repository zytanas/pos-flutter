import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/new_pin_pad.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';
import 'package:pos_flutter/widgets/owner_pin_pad.dart';
import 'package:pos_flutter/widgets/owner_recovery_dialog.dart';
import 'package:pos_flutter/widgets/pin_dots.dart';
import 'package:pos_flutter/widgets/recovery_code_view.dart';
import 'package:pos_flutter/widgets/staff_avatar.dart';

/// The full-screen lock: shown when the app opens and after Lock.
///
/// ```
/// ┌─────────────────────┬──────────────────────────┐
/// │ Who's working?      │        Hi, Ana           │
/// │  (O) Owner          │   Enter your PIN         │
/// │  (A) Ana        ✓   │      ● ● ● ○ ○ ○         │
/// │  (B) Ben            │      [number keypad]     │
/// │                     │      [   Sign in   ]     │
/// └─────────────────────┴──────────────────────────┘
/// ```
///
/// The first time the app runs there is no owner yet, so it shows the
/// setup steps instead: the owner's name, their PIN, then the recovery
/// code. Signing in sets StaffService.signedIn, and the app shell hides
/// this screen.
class LockScreen extends StatefulWidget {
  final StaffService staffService;

  const LockScreen({super.key, required this.staffService});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  /// Null while loading.
  List<StaffMember>? _staff;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final staff = await widget.staffService.activeStaff();
      if (mounted) setState(() => _staff = staff);
    } catch (error, stackTrace) {
      debugPrint('Lock screen: $error\n$stackTrace');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final staff = _staff;
    final Widget body;
    if (_loadFailed) {
      body = Center(
        child: Text(
          'Could not load the staff list. Restart the app.',
          style: AppTextStyles.item,
        ),
      );
    } else if (staff == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (staff.isEmpty) {
      // No owner yet: first run (the owner can't be turned off).
      body = _OwnerSetup(staffService: widget.staffService);
    } else {
      body = _SignIn(staffService: widget.staffService, staff: staff);
    }
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.surface,
      body: SafeArea(child: body),
    );
  }
}

// ---------- Signing in ----------

class _SignIn extends StatefulWidget {
  final StaffService staffService;
  final List<StaffMember> staff;

  const _SignIn({required this.staffService, required this.staff});

  @override
  State<_SignIn> createState() => _SignInState();
}

class _SignInState extends State<_SignIn> {
  StaffMember? _selected;
  String _pin = '';
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // With only one person there's nothing to choose.
    if (widget.staff.length == 1) _selected = widget.staff.single;
  }

  void _select(StaffMember member) {
    if (_busy) return;
    setState(() {
      _selected = member;
      _pin = '';
      _error = null;
    });
  }

  void _onDigits(String digits) {
    if (_busy || _selected == null || _pin.length >= PinDots.maxLength) {
      return;
    }
    setState(() {
      _pin += digits;
      _error = null;
    });
  }

  void _onBackspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _onClear() {
    if (!_busy) setState(() => _pin = '');
  }

  Future<void> _signIn() async {
    final member = _selected;
    if (member == null) return;
    setState(() => _busy = true);
    final service = widget.staffService;
    try {
      final result = await service.signIn(member, _pin);
      // On success the shell removes this screen; nothing more to do.
      if (result == PinCheckResult.correct || !mounted) return;
      setState(() {
        _pin = '';
        _error = wrongPinMessage(service.lockoutRemaining);
      });
    } catch (error, stackTrace) {
      debugPrint('Sign in: $error\n$stackTrace');
      if (mounted) setState(() => _error = 'Could not sign in. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPin(StaffMember owner) async {
    final newPin = await showOwnerRecoveryDialog(
      context: context,
      staffService: widget.staffService,
    );
    if (newPin == null || !mounted) return;
    await widget.staffService.signIn(owner, newPin);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: AppSizes.lockStaffListWidth,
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
            padding: const EdgeInsets.all(AppSpacing.s24),
            children: [
              Text("Who's working?", style: AppTextStyles.title),
              const SizedBox(height: AppSpacing.s4),
              Text(
                'Tap your name, then enter your PIN.',
                style: AppTextStyles.body.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: AppSpacing.s16),
              for (final member in widget.staff) ...[
                _StaffRow(
                  member: member,
                  isSelected: member.id == selected?.id,
                  onTap: () => _select(member),
                ),
                const SizedBox(height: AppSpacing.s8),
              ],
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.s24),
              child: PinPadLayout(
                heading: selected == null
                    ? 'Choose your name'
                    : 'Hi, ${selected.name}',
                explanation: selected == null
                    ? 'Tap your name on the left to sign in.'
                    : 'Enter your PIN.',
                length: _pin.length,
                error: _error,
                keypad: NumberKeypad(
                  onDigits: _onDigits,
                  onBackspace: _onBackspace,
                  onClear: _onClear,
                  showDoubleZero: false,
                ),
                button: AppButton(
                  label: _busy ? 'Checking…' : 'Sign in',
                  size: AppButtonSize.large,
                  onPressed:
                      !_busy &&
                          selected != null &&
                          _pin.length >= PinDots.minLength
                      ? _signIn
                      : null,
                ),
                footer: selected != null && selected.isOwner
                    ? Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.s8),
                        child: AppButton(
                          label: 'Forgot PIN?',
                          variant: AppButtonVariant.secondary,
                          onPressed: _busy ? null : () => _forgotPin(selected),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One name in the "Who's working?" list.
class _StaffRow extends StatelessWidget {
  final StaffMember member;
  final bool isSelected;
  final VoidCallback onTap;

  const _StaffRow({
    required this.member,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.onInk : AppColors.ink;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? AppColors.ink : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(
            color: isSelected ? AppColors.ink : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: AppSizes.lockStaffRowHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              child: Row(
                children: [
                  StaffAvatar(name: member.name, isOwner: member.isOwner),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Text(
                      member.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.item.copyWith(color: color),
                    ),
                  ),
                  if (member.isOwner)
                    Text(
                      'Owner',
                      style: AppTextStyles.caption.copyWith(
                        color: isSelected ? AppColors.onInk : AppColors.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- First run: setting up the owner ----------

enum _SetupStep { name, pin, code }

class _OwnerSetup extends StatefulWidget {
  final StaffService staffService;

  const _OwnerSetup({required this.staffService});

  @override
  State<_OwnerSetup> createState() => _OwnerSetupState();
}

class _OwnerSetupState extends State<_OwnerSetup> {
  final _nameController = TextEditingController();
  _SetupStep _step = _SetupStep.name;
  String? _nameError;

  /// Kept until the code is seen, to sign in with afterwards.
  String? _pin;
  String? _code;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _nameNext() async {
    final error = await widget.staffService.nameError(_nameController.text);
    if (!mounted) return;
    setState(() {
      _nameError = error;
      if (error == null) _step = _SetupStep.pin;
    });
  }

  Future<void> _savePin(String pin) async {
    final code = await widget.staffService.setUpOwner(
      name: _nameController.text,
      pin: pin,
    );
    if (!mounted) return;
    setState(() {
      _pin = pin;
      _code = code;
      _step = _SetupStep.code;
    });
  }

  Future<void> _finish() async {
    final service = widget.staffService;
    final owner = await service.owner();
    if (owner == null) return;
    await service.signIn(owner, _pin!);
  }

  @override
  Widget build(BuildContext context) {
    final Widget content = switch (_step) {
      _SetupStep.name => _buildNameStep(),
      _SetupStep.pin => NewPinPad(
        heading: 'Choose your owner PIN',
        explanation:
            '4 to 6 digits. It unlocks Menu, Reports and Settings, and '
            'approves voids and refunds.',
        onChosen: _savePin,
      ),
      _SetupStep.code => RecoveryCodeView(code: _code!, onDone: _finish),
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s24),
        child: content,
      ),
    );
  }

  Widget _buildNameStep() {
    return SizedBox(
      width: AppSizes.setupCardWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: const BoxDecoration(
                color: AppColors.accentSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.storefront_outlined,
                size: AppSizes.iconXLarge,
                color: AppColors.accentInk,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'Welcome! Set up the owner',
            textAlign: TextAlign.center,
            style: AppTextStyles.heading,
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            'The owner manages the menu, staff and settings. You can add '
            'cashiers later in Settings → Staff & PINs.',
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.s24),
          AppTextField(
            label: 'Your name',
            controller: _nameController,
            hintText: 'e.g. Maria',
            errorText: _nameError,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() => _nameError = null),
            onSubmitted: (_) => _nameNext(),
          ),
          const SizedBox(height: AppSpacing.s24),
          AppButton(
            label: 'Next',
            size: AppButtonSize.large,
            onPressed: _nameController.text.trim().isEmpty ? null : _nameNext,
          ),
        ],
      ),
    );
  }
}
