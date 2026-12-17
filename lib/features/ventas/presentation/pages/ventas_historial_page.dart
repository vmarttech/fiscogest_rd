import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/core/ui/app_breakpoints.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:fiscogest_rd/features/ventas/presentation/pages/widgets/historial_ventas.dart';

/// Historial solo de ventas. Ruta: /ventas/historial
class VentasHistorialPage extends ConsumerWidget {
  const VentasHistorialPage({super.key});

  static const String routeName = 'historial-ventas';
  static const String path = '/ventas/historial';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final desktop = AppBreakpoints.isDesktop(context);
    return AppScaffold(
      title: 'HISTORIAL DE VENTAS',
      showAppBar: !desktop,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => safeBack(context, fallback: '/ventas'),
      ),
      body: desktop
          ? Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => safeBack(context, fallback: '/ventas'),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Volver'),
                    ),
                  ),
                ),
                const Expanded(child: HistorialVentas(standalone: true)),
              ],
            )
          : const HistorialVentas(standalone: true),
    );
  }
}
