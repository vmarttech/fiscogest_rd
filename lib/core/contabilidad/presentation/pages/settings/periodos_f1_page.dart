import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fiscogest_rd/core/contabilidad/domain/models/periodo_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/reglas_periodo_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/l10n/acct_f1_strings.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/providers/contabilidad_f1_providers.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/providers/periodos_f1_provider.dart';

/// settings/periods_screen (plano §11): apertura, cierre y bloqueo de meses.
class PeriodosF1Page extends ConsumerStatefulWidget {
  const PeriodosF1Page({super.key});

  static const routeName = 'contabilidad-periods-f1';

  @override
  ConsumerState<PeriodosF1Page> createState() => _PeriodosF1PageState();
}

class _PeriodosF1PageState extends ConsumerState<PeriodosF1Page> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(periodosF1Provider).cargar();
    });
  }

  String _t(String clave) => AcctF1Strings.of(context, clave);

  Color _color(EstadoPeriodoF1 e) => switch (e) {
        EstadoPeriodoF1.abierto => Colors.green,
        EstadoPeriodoF1.cerrado => Colors.orange,
        EstadoPeriodoF1.bloqueado => Colors.red,
      };

  String _etiqueta(EstadoPeriodoF1 e) => switch (e) {
        EstadoPeriodoF1.abierto => _t('acct_f1_period_open'),
        EstadoPeriodoF1.cerrado => _t('acct_f1_period_closed'),
        EstadoPeriodoF1.bloqueado => _t('acct_f1_period_locked'),
      };

  Future<void> _pedirCierre(PeriodoF1 p) async {
    final motivo = TextEditingController();
    final firma = TextEditingController();
    final resultado = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('acct_f1_period_close')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: motivo,
              decoration: InputDecoration(labelText: _t('acct_f1_period_motivo')),
            ),
            TextField(
              controller: firma,
              decoration: InputDecoration(labelText: _t('acct_f1_period_firma')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_t('acct_f1_common_cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop({
              'motivo': motivo.text,
              'firma': firma.text,
            }),
            child: Text(_t('acct_f1_common_confirm')),
          ),
        ],
      ),
    );
    if (resultado == null || !mounted) return;
    await ref.read(periodosF1Provider).cerrar(
          p.yyyymm,
          motivo: resultado['motivo'] ?? '',
          firma: resultado['firma'] ?? '',
        );
  }

  Widget _fila(PeriodosF1Provider provider, PeriodoF1 p) {
    final mes = int.tryParse(p.yyyymm.substring(4, 6)) ?? 1;
    final titulo = '${p.yyyymm} · $mes/${p.ejercicio}';
    return Card(
      child: ListTile(
        leading: Icon(
          p.estado == EstadoPeriodoF1.bloqueado
              ? Icons.lock_outline
              : p.estado == EstadoPeriodoF1.cerrado
                  ? Icons.lock_clock_outlined
                  : Icons.event_available,
          color: _color(p.estado),
        ),
        title: Text(titulo),
        subtitle: Text(_etiqueta(p.estado)),
        trailing: Wrap(
          spacing: 8,
          children: [
            if (p.estado == EstadoPeriodoF1.abierto)
              TextButton.icon(
                icon: const Icon(Icons.close),
                label: Text(_t('acct_f1_period_close')),
                onPressed: () => _pedirCierre(p),
              ),
            if (p.estado == EstadoPeriodoF1.cerrado) ...[
              TextButton(
                onPressed: () => provider.reabrir(p.yyyymm),
                child: Text(_t('acct_f1_period_reopen')),
              ),
              TextButton(
                onPressed: () => provider.bloquear(p.yyyymm),
                child: Text(_t('acct_f1_period_lock')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(periodosF1Provider);
    final meses = provider.mesesDe(DateTime.now().year);
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, leading: safeBackButton(context, fallback: '/contabilidad'), title: Text(_t('acct_f1_periods_title'))),
      body: RefreshIndicator(
        onRefresh: () => provider.cargar(),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.numbers),
                title: Text(_t('acct_f1_period_next')),
                trailing: Text('${provider.siguienteNumero()}'),
              ),
            ),
            const SizedBox(height: 8),
            ...meses.map((p) => _fila(provider, p)),
          ],
        ),
      ),
    );
  }
}
