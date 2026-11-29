import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/core/config/pais_operacion.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/entities/asiento_contable.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/acct_strings.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/pages/balance_comprobacion_page.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/pages/detalle_asiento_page.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/pages/libro_diario_page.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/pages/libro_mayor_page.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/pages/nuevo_asiento_page.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/pages/plan_cuentas_page.dart';
import 'package:fiscogest_rd/core/dependency_injection/repository_injection.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/pages/settings/f1_atajos_card.dart';

class ContabilidadHomePage extends StatefulWidget {
  const ContabilidadHomePage({super.key});

  static const routeName = 'contabilidad-home';
  static const routePath = '/contabilidad';

  @override
  State<ContabilidadHomePage> createState() => _ContabilidadHomePageState();
}

class _ContabilidadHomePageState extends State<ContabilidadHomePage> {
  late Future<List<AsientoContable>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _cargar();
  }

  Future<List<AsientoContable>> _cargar() {
    return RepositoryInjection.instance.asientoRepository.listar(limite: 40);
  }

  void _refrescar() {
    final f = _cargar();
    setState(() {
      _futuro = f;
    });
  }


  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(
        title: const Text(AcctStrings.title),
        actions: [
          IconButton(
            tooltip: AcctStrings.refresh,
            onPressed: _refrescar,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final ok = await context.push<bool>(NuevoAsientoPage.routePath);
          if (ok == true) _refrescar();
        },
        icon: const Icon(Icons.add),
        label: const Text(AcctStrings.entryNew),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
        const F1AtajosCard(),
          Text(
            AcctStrings.homeSubtitle,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.public),
              title: Text(PaisOperacionConfig.perfil.nombre),
              subtitle: Text(
                '${PaisOperacionConfig.etiquetaImpuesto} · '
                '${PaisOperacionConfig.simboloMoneda} · '
                'Cambiar en Configuración',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push(PlanCuentasPage.routePath),
                  icon: const Icon(Icons.account_tree_outlined),
                  label: const Text(AcctStrings.accountsTitle),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok =
                        await context.push<bool>(NuevoAsientoPage.routePath);
                    if (ok == true) _refrescar();
                  },
                  icon: const Icon(Icons.post_add),
                  label: const Text(AcctStrings.entryNew),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            AcctStrings.booksTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => context.push(LibroDiarioPage.routePath),
                child: const Text(AcctStrings.journalTitle),
              ),
              OutlinedButton(
                onPressed: () => context.push(LibroMayorPage.routePath),
                child: const Text(AcctStrings.ledgerTitle),
              ),
              OutlinedButton(
                onPressed: () =>
                    context.push(BalanceComprobacionPage.routePath),
                child: const Text(AcctStrings.trialBalanceTitle),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            AcctStrings.entriesTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<AsientoContable>>(
            future: _futuro,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError) {
                return Text('${AcctStrings.errorGeneric}: ${snap.error}');
              }
              final items = snap.data ?? const <AsientoContable>[];
              if (items.isEmpty) {
                return const ListTile(
                  leading: Icon(Icons.inbox_outlined),
                  title: Text(AcctStrings.emptyEntries),
                );
              }
              return Column(
                children: items
                    .map(
                      (a) => Card(
                        child: ListTile(
                          title: Text(
                            a.numeroAsiento.isEmpty
                                ? '#${a.id}'
                                : a.numeroAsiento,
                          ),
                          subtitle: Text(a.concepto),
                          trailing: Text(a.estado.name),
                          onTap: () async {
                            final ok = await context.push<bool>(
                              '${DetalleAsientoPage.routePath}?id=${a.id}',
                            );
                            if (ok == true) _refrescar();
                          },
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
