import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/store_info.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/section_card.dart';
import 'package:pos_flutter/widgets/settings_page.dart';

/// Settings → Store info: name, address, contact number and TIN, printed
/// at the top of every receipt.
///
/// Changes are kept here (a "draft") until Save changes is tapped. Then
/// they're saved to the database and written to the activity log.
class StoreInfoSection extends StatefulWidget {
  final SettingsService settingsService;

  /// Called with true when the form gets unsaved changes, and false when
  /// they are saved or discarded. The Settings screen uses it to ask
  /// "Discard changes?" before switching sections.
  final ValueChanged<bool> onUnsavedChanged;

  const StoreInfoSection({
    super.key,
    required this.settingsService,
    required this.onUnsavedChanged,
  });

  @override
  State<StoreInfoSection> createState() => _StoreInfoSectionState();
}

class _StoreInfoSectionState extends State<StoreInfoSection> {
  // Dart note: `late` means "set before first use, not right here". It lets
  // these fields use `_saved`, which needs `widget`, available only once
  // the State is attached.
  late final TextEditingController _name = TextEditingController(
    text: _saved.name,
  );
  late final TextEditingController _address = TextEditingController(
    text: _saved.address,
  );
  late final TextEditingController _contact = TextEditingController(
    text: _saved.contact,
  );
  late final TextEditingController _tin = TextEditingController(
    text: _saved.tin,
  );

  String? _nameError;
  String? _tinError;
  bool _isSaving = false;

  StoreInfo get _saved => widget.settingsService.current.store;

  /// What the form holds now. Spaces at the ends are dropped, so typing a
  /// stray space doesn't count as a change.
  StoreInfo get _draft => StoreInfo(
    name: _name.text.trim(),
    address: _address.text.trim(),
    contact: _contact.text.trim(),
    tin: _tin.text.trim(),
  );

  bool get _hasChanges => _draft != _saved;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _contact.dispose();
    _tin.dispose();
    super.dispose();
  }

  void _onEdited(String _) {
    setState(() {
      // Clear an error as soon as the value is fixed.
      if (_nameError != null) _nameError = StoreInfo.nameError(_name.text);
      if (_tinError != null) _tinError = StoreInfo.tinError(_tin.text);
    });
    widget.onUnsavedChanged(_hasChanges);
  }

  Future<void> _save() async {
    final draft = _draft;
    setState(() {
      _nameError = StoreInfo.nameError(draft.name);
      _tinError = StoreInfo.tinError(draft.tin);
    });
    if (_nameError != null || _tinError != null) return;

    setState(() => _isSaving = true);
    try {
      final service = widget.settingsService;
      await service.save(service.current.copyWith(store: draft));
      if (!mounted) return;
      widget.onUnsavedChanged(false);
      _showMessage('Store info saved.');
    } catch (error, stackTrace) {
      debugPrint('Could not save store info: $error\n$stackTrace');
      if (mounted) _showMessage('Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _discard() {
    final saved = _saved;
    setState(() {
      _name.text = saved.name;
      _address.text = saved.address;
      _contact.text = saved.contact;
      _tin.text = saved.tin;
      _nameError = null;
      _tinError = null;
    });
    widget.onUnsavedChanged(false);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Store info',
      subtitle: 'Printed at the top of every receipt.',
      hasChanges: _hasChanges,
      isSaving: _isSaving,
      onSave: _save,
      onDiscard: _discard,
      children: [
        SectionCard(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: 'Store name',
                controller: _name,
                errorText: _nameError,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(StoreInfo.maxNameLength),
                ],
                onChanged: _onEdited,
              ),
              const SizedBox(height: AppSpacing.s16),
              AppTextField(
                label: 'Address',
                controller: _address,
                hintText: 'Street, barangay, city',
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(StoreInfo.maxAddressLength),
                ],
                onChanged: _onEdited,
              ),
              const SizedBox(height: AppSpacing.s16),
              AppTextField(
                label: 'Contact number',
                controller: _contact,
                hintText: 'Phone, email or Facebook page',
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(StoreInfo.maxContactLength),
                ],
                onChanged: _onEdited,
              ),
              const SizedBox(height: AppSpacing.s16),
              AppTextField(
                label: 'TIN (optional)',
                controller: _tin,
                hintText: 'e.g. 123-456-789-000',
                errorText: _tinError,
                // The phone keyboard has digits and a dash.
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(StoreInfo.maxTinLength),
                ],
                onChanged: _onEdited,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
