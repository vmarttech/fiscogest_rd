import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fiscogest_rd/core/contabilidad/presentation/formatos/importe_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/l10n/acct_f1_strings.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/providers/contabilidad_f1_providers.dart';

/// Accesos directos F1 (plano 11 home): periodos, cajas y apertura de saldos.
class F1AtajosCard extends ConsumerWidget {
  const F1AtajosCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cajas = ref.watch(cajasF1Provider);
    String t(String clave) => AcctF1Strings.of(context, clave);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.event_note_outlined),
            title: Text(t('acct_f1_periods_title')),
            subtitle: Text(t('acct_f1_period_close')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.pushNamed('contabilidad-periods-f1'),
          ),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: Text(t('acct_f1_cajas_title')),
            subtitle: Text(t('acct_f1_caja_add')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.pushNamed('contabilidad-cajas-f1'),
          ),
          ListTile(
            leading: const Icon(Icons.savings_outlined),
            title: Text(t('acct_f1_ap_title')),
            subtitle: Text(t('acct_f1_ap_generate')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.pushNamed('contabilidad-apertura-f1'),
          ),
          const Divider(height: 1),
          ListTile(
            dense: true,
            leading: const Icon(Icons.payments_outlined, size: 20),
            title: Text(t('acct_f1_caja_cash_total')),
            trailing: Text(ImporteF1.aPesos(cajas.saldoEfectivoCents)),
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.account_balance_outlined, size: 20),
            title: Text(t('acct_f1_caja_bank_total')),
            trailing: Text(ImporteF1.aPesos(cajas.saldoBancosCents)),
          ),
        ],
      ),
    );
  }
}
