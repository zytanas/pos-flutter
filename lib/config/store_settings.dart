import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/models/store_info.dart';

// The starting values of a new install, used until the owner fills in
// Settings → Store info and Settings → Receipt. After that, the saved
// values in the database are used instead (see AppSettings).
//
// These are the same placeholders the app printed before Settings existed,
// so tablets that upgrade print exactly what they did until the owner
// changes something.

const StoreInfo defaultStoreInfo = StoreInfo(
  name: 'Your Store Name',
  address: '123 Sample St., Brgy. Sample, City',
  contact: '0900 000 0000',
);

const ReceiptSettings defaultReceiptSettings = ReceiptSettings(
  footer: 'Thank you!',
);
