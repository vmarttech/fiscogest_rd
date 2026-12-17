import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fiscogest_rd/core/contabilidad/domain/services/saldo_apertura_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/formatos/importe_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/l10n/acct_f1_strings.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/providers/contabilidad_f1_providers.dart';

/// Carga guiada de saldos de apertura (plano §7 ajuste_apertura, prueba P11).
/// No deja avanzar a contabilidad corriente hasta que debe = haber.
class AperturaF1Page extends ConsumerStatefulWidget {
  const AperturaF1Page({super.key});

  static const routeName = 'contabilidad-apertura-f1';

  @override
  ConsumerState<AperturaF1Page> createState() => _AperturaF1PageState();
}

class _AperturaF1PageState extends ConsumerState<AperturaF1Page> {
  final _fecha = TextEditingController();
  final _concepto = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = ref.read(aperturaF1Provider);
      await provider.cargar();
      _fecha.text = provider.fechaIso;
      _concepto.text = provider.concepto;
    });
  }

  String _t(String clave) => AcctF1Strings.of(context, clave);

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(aperturaF1Provider);
    final resultado = provider.resultado;
    final borrador = provider.borradorValido();

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, leading: safeBackButton(context, fallback: '/contabilidad'), title: Text(_t('acct_f1_ap_title'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          TextField(
            controller: _fecha,
            decoration: InputDecoration(labelText: _t('acct_f1_ap_date')),
            onChanged: provider.establecerFecha,
          ),
          TextField(
            controller: _concepto,
            decoration: InputDecoration(labelText: _t('acct_f1_ap_concept')),
            onChanged: provider.establecerConcepto,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_t('acct_f1_ap_total_debit')),
                        Text(ImporteF1.aPesos(provider.totalDebe)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_t('acct_f1_ap_total_credit')),
                        Text(ImporteF1.aPesos(provider.totalHaber)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!resultado.esValido)
            Card(
              color: Colors.red.shade50,
              child: ListTile(
                leading: const Icon(Icons.warning_amber_outlined, color: Colors.red),
                title: Text(
                  resultado.codigosError.map(_t).join(' · '),
                ),
              ),
            )
          else
            Card(
              color: Colors.green.shade50,
              child: ListTile(
                leading: const Icon(Icons.check_circle_outline, color: Colors.green),
                title: Text(_t('acct_f1_ap_ok')),
              ),
            ),
          const SizedBox(height: 8),
          ...provider.lineas.asMap().entries.map((entrada) {
            final i = entrada.key;
            final linea = entrada.value;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        key: ValueKey('ap-cuenta-$i'),
                        decoration:
                            InputDecoration(labelText: _t('acct_f1_ap_account')),
                        onChanged: (v) => provider.actualizarLinea(
                          i,
                          codigoCuenta: v,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<LadoSaldoF1>(
                        initialValue: linea.lado,
                        items: [
                          DropdownMenuItem(
                            value: LadoSaldoF1.debe,
                            child: Text(_t('acct_f1_ap_debit')),
                          ),
                          DropdownMenuItem(
                            value: LadoSaldoF1.haber,
                            child: Text(_t('acct_f1_ap_credit')),
                          ),
                        ],
                        onChanged: (v) => provider.actualizarLinea(
                          i,
                          lado: v,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        key: ValueKey('ap-monto-$i'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration:
                            InputDecoration(labelText: _t('acct_f1_ap_amount')),
                        onChanged: (v) => provider.actualizarLinea(
                          i,
                          centavos: ImporteF1.desdePesos(v),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => provider.quitarLinea(i),
                    ),
                  ],
                ),
              ),
            );
          }),
          OutlinedButton.icon(
            onPressed: provider.agregarLinea,
            icon: const Icon(Icons.add),
            label: Text(_t('acct_f1_ap_add')),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: borrador == null
                ? null
                : () async {
                    final ok = await provider.guardarBorrador();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok ? _t('acct_f1_ap_saved') : _t('acct_error_unbalanced'),
                        ),
                      ),
                    );
                  },
            icon: const Icon(Icons.save_outlined),
            label: Text(_t('acct_f1_ap_generate')),
          ),
        ],
      ),
    );
  }
}
