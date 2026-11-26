import 'dart:math';

import '../../l10n/app_localizations.dart';

const paymentMethods = ['CASH', 'CARD', 'BANK_TRANSFER', 'OTHER'];

String methodText(AppLocalizations l, String method) => switch (method) {
  'CASH' => l.methodCash,
  'CARD' => l.methodCard,
  'BANK_TRANSFER' => l.methodBank,
  _ => l.methodOther,
};

String paymentTypeText(AppLocalizations l, String type) => switch (type) {
  'PAYMENT' => l.typePayment,
  'REVERSAL' => l.typeReversal,
  _ => l.typeRefund,
};

String providerText(String provider) => switch (provider) {
  'STRIPE' => 'Stripe',
  'MYFATOORAH' => 'MyFatoorah',
  _ => provider,
};

/// One per form: if the same form is sent twice, the server records the money once.
String newRequestKey() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}
