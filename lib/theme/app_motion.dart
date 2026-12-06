/// Animation timing tokens. Keep motion short: cashiers work fast.
class AppMotion {
  AppMotion._();

  /// Small state changes: switch thumb, selected segment.
  static const Duration fast = Duration(milliseconds: 150);
}
