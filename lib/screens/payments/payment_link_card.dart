import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';
import 'payment_labels.dart';

/// The open link: the same gateway page as a QR code and as a browser link.
class PaymentLinkCard extends StatelessWidget {
  final Map<String, dynamic> link;
  final String amount;

  /// Null if this user may not act on links.
  final VoidCallback? onCheck;
  final VoidCallback? onCancel;
  const PaymentLinkCard({
    super.key,
    required this.link,
    required this.amount,
    this.onCheck,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final url = link['url'] as String?;
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              l.waitingPayment(
                keepLtr(amount),
                providerText(link['provider'] as String),
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (url != null) ...[
              const SizedBox(height: 4),
              Text(l.scanToPay, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              // Always black on white, so phones can read it.
              Container(
                color: Colors.white,
                padding: const EdgeInsets.all(8),
                width: 236,
                height: 236,
                child: QrImageView(key: ValueKey(url), data: url, size: 220),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.open_in_new),
                    label: Text(l.openInBrowser),
                    onPressed: () =>
                        launchUrl(Uri.parse(url), webOnlyWindowName: '_blank'),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy),
                    label: Text(l.copyLink),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: url));
                      if (context.mounted) showMessage(context, l.linkCopied);
                    },
                  ),
                ],
              ),
            ],
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (onCheck != null)
                  TextButton(onPressed: onCheck, child: Text(l.checkNow)),
                if (onCancel != null)
                  TextButton(onPressed: onCancel, child: Text(l.cancelLink)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
