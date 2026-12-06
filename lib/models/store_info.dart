/// The store details printed at the top and bottom of every receipt.
///
/// The values themselves live in lib/config/store_settings.dart. In a later
/// phase the owner will edit them in the app, and they'll be saved in the
/// database instead.
class StoreInfo {
  final String name;
  final String address;

  /// Phone number, email or Facebook page: whatever the store wants shown.
  final String contact;

  /// The last line of the receipt, e.g. "Thank you!" or "Salamat po!".
  final String thankYouMessage;

  const StoreInfo({
    required this.name,
    required this.address,
    required this.contact,
    required this.thankYouMessage,
  });
}
