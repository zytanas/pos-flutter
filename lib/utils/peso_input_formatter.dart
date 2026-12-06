import 'package:flutter/services.dart';

import 'package:pos_flutter/utils/currency.dart';

/// Lets a price text field hold only amounts like "140" or "140.50" (see
/// [pesoInputPattern]). Anything else typed or pasted is ignored, so the
/// field never holds text that isn't a price.
///
/// ```dart
/// AppTextField(inputFormatters: [pesoInputFormatter], ...)
/// ```
///
/// Flutter note: a TextInputFormatter sees every change before it reaches
/// the field and may change or refuse it. Here it keeps the old text when
/// the new text doesn't match.
final TextInputFormatter pesoInputFormatter = TextInputFormatter.withFunction(
  (oldValue, newValue) =>
      pesoInputPattern.hasMatch(newValue.text) ? newValue : oldValue,
);
