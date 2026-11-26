import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../state/auth_state.dart';
import '../../utils/error_text.dart';
import '../../widgets/common.dart';
import '../payments/payment_labels.dart';

/// Switches gateways on and off. Their keys live only in the server's .env file.
class GatewaysTab extends StatefulWidget {
  const GatewaysTab({super.key});

  @override
  State<GatewaysTab> createState() => _GatewaysTabState();
}

class _GatewaysTabState extends State<GatewaysTab> {
  final _loader = GlobalKey<LoaderState<List<Map<String, dynamic>>>>();

  Future<void> _switch(String provider, bool enabled) async {
    final l = AppLocalizations.of(context);
    try {
      await context.read<AuthState>().api.put(
        '/api/payment-gateways/$provider',
        {'enabled': enabled},
      );
    } catch (e) {
      if (mounted) showMessage(context, errorText(l, e));
    }
    if (mounted) _loader.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Loader<List<Map<String, dynamic>>>(
      key: _loader,
      load: () =>
          context.read<AuthState>().api.getList('/api/payment-gateways'),
      builder: (context, gateways) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            gateways.any((g) => g['liveMode'] == true)
                ? l.liveMode
                : l.testMode,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          for (final g in gateways)
            Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Card.outlined(
                  child: SwitchListTile(
                    title: Text(providerText(g['provider'] as String)),
                    subtitle: Text(
                      g['configured'] != true
                          ? l.gatewayNotConfigured
                          : g['supported'] != true
                          ? l.gatewayCurrency
                          : g['enabled'] == true
                          ? l.gatewayReady
                          : l.gatewayOff,
                    ),
                    value: g['enabled'] == true,
                    onChanged: (v) => _switch(g['provider'] as String, v),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
