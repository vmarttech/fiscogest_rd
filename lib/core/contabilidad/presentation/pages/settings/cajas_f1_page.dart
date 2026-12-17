import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fiscogest_rd/core/contabilidad/domain/models/caja_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/formatos/importe_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/l10n/acct_f1_strings.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/providers/contabilidad_f1_providers.dart';

/// settings/cajas_screen (plano §11): cajas y bancos vinculados al plan,
/// con saldo inicial en centavos (nunca double).
class CajasF1Page extends ConsumerStatefulWidget {
  const CajasF1Page({super.key});

  static const routeName = 'contabilidad-cajas-f1';

  @override
  ConsumerState<CajasF1Page> createState() => _CajasF1PageState();
}

class _CajasF1PageState extends ConsumerState<CajasF1Page> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(cajasF1Provider).cargar();
    });
  }

  String _t(String clave) => AcctF1Strings.of(context, clave);

  Future<void> _agregar() async {
    final nombre = TextEditingController();
    final cuenta = TextEditingController();
    final saldo = TextEditingController();
    String tipo = 'efectivo';
    final resultado = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(_t('acct_f1_caja_add')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombre,
                decoration: InputDecoration(labelText: _t('acct_f1_caja_name')),
              ),
              DropdownButtonFormField<String>(
                initialValue: tipo,
                items: [
                  DropdownMenuItem(
                    value: 'efectivo',
                    child: Text(_t('acct_f1_caja_efectivo')),
                  ),
                  DropdownMenuItem(
                    value: 'banco',
                    child: Text(_t('acct_f1_caja_banco')),
                  ),
                ],
                onChanged: (v) => setLocal(() => tipo = v ?? 'efectivo'),
              ),
              TextField(
                controller: cuenta,
                decoration: InputDecoration(labelText: _t('acct_f1_caja_account')),
              ),
              TextField(
                controller: saldo,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: _t('acct_f1_caja_opening')),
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
                'nombre': nombre.text,
                'tipo': tipo,
                'cuenta': cuenta.text,
                'saldo': saldo.text,
              }),
              child: Text(_t('acct_f1_common_save')),
            ),
          ],
        ),
      ),
    );
    if (resultado == null || !mounted) return;
    final error = await ref.read(cajasF1Provider).agregar(
          nombre: resultado['nombre'] ?? '',
          tipo: resultado['tipo'] ?? 'efectivo',
          cuentaCodigo: resultado['cuenta'] ?? '',
          saldoCents: ImporteF1.desdePesos(resultado['saldo'] ?? '0'),
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error == null ? _t('acct_f1_common_save') : _t(error)),
      ),
    );
  }

  Future<void> _editarSaldo(CajaF1 caja) async {
    final control = TextEditingController(
      text: ImporteF1.aPesos(caja.saldoCents),
    );
    final resultado = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('acct_f1_caja_opening')),
        content: TextField(
          controller: control,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_t('acct_f1_common_cancel')),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(ctx).pop(ImporteF1.desdePesos(control.text)),
            child: Text(_t('acct_f1_common_save')),
          ),
        ],
      ),
    );
    if (resultado == null || !mounted) return;
    await ref.read(cajasF1Provider).actualizarSaldoInicial(caja.id, resultado);
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(cajasF1Provider);
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, leading: safeBackButton(context, fallback: '/contabilidad'), title: Text(_t('acct_f1_cajas_title'))),
      floatingActionButton: FloatingActionButton(
        onPressed: _agregar,
        child: const Icon(Icons.add),
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.cargar(),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Row(
              children: [
                Expanded(
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.payments_outlined),
                      title: Text(_t('acct_f1_caja_cash_total')),
                      subtitle: Text(
                        ImporteF1.aPesos(provider.saldoEfectivoCents),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.account_balance_outlined),
                      title: Text(_t('acct_f1_caja_bank_total')),
                      subtitle: Text(ImporteF1.aPesos(provider.saldoBancosCents)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...provider.cajas.map((caja) => Card(
                  child: ListTile(
                    leading: Icon(
                      caja.tipo == 'banco'
                          ? Icons.account_balance
                          : Icons.payments_outlined,
                    ),
                    title: Text(caja.nombre),
                    subtitle: Text(
                      '${caja.cuentaCodigo} · '
                      '${ImporteF1.aPesos(caja.saldoCents)}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_note),
                          onPressed: () => _editarSaldo(caja),
                        ),
                        Switch(
                          value: caja.activa,
                          onChanged: (_) => provider.alternarActiva(caja.id),
                        ),
                      ],
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}
