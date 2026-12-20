import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/core/ui/ui.dart';
import 'package:fiscogest_rd/features/configuracion/presentation/providers/configuracion_providers.dart';
import 'package:fiscogest_rd/features/facturacion/presentation/providers/facturacion_providers.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

/// Hub Facturación y NC — SaaS premium (ruta real /sales).
class FacturacionInicioPage extends ConsumerWidget {
  const FacturacionInicioPage({super.key});

  static const String routeName = 'sales';
  static const String path = '/sales';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simple =
        ref
            .watch(configuracionControllerProvider)
            .valueOrNull
            ?.modoSimplificadoActivo ==
        true;
    final mobile = AppBreakpoints.isMobile(context);
    final desktop = AppBreakpoints.isDesktop(context);

    final kpisAsync = ref.watch(facturacionKpisProvider);
    final kpis = kpisAsync.valueOrNull;
    final facturasHoyStr = kpisAsync.isLoading && kpis == null
        ? '…'
        : '${kpis?.facturasHoy ?? 0}';
    final ncHoyStr = kpisAsync.isLoading && kpis == null
        ? '…'
        : '${kpis?.ncHoy ?? 0}';
    final ncfDisponiblesStr = kpisAsync.isLoading && kpis == null
        ? '…'
        : '${kpis?.ncfDisponibles ?? 0}';
    final alertasStr = kpisAsync.isLoading && kpis == null
        ? '…'
        : '${kpis?.alertasNcf ?? 0}';

    return AppScaffold(
      title: simple ? 'VENTAS / COMPROBANTES' : 'FACTURACIÓN Y NC',
      showAppBar: !desktop, // Desktop: solo barra shell (como Dashboard)
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              mobile ? 16 : 24,
              mobile ? 12 : 20,
              mobile ? 16 : 24,
              32,
            ),
            child: AppLayout.centerConstrained(
              maxWidth: desktop ? 1100 : 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (desktop) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                simple
                                    ? 'Ventas / Comprobantes'
                                    : 'Facturación y NC',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF0F172A),
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                simple
                                    ? 'Comprobantes y operaciones del día.'
                                    : 'Emisión fiscal, notas de crédito y secuencias NCF.',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ] else ...[
                    // Sin hero: CTAs bajo la barra de título
                    if (!simple) ...[
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () =>
                              context.push('/sales/emitir-factura'),
                          icon: const Icon(
                            Icons.receipt_long_rounded,
                            size: 20,
                          ),
                          label: Text(
                            ServicioIdioma.t(context, 'Emitir factura'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => context.push('/sales/emitir-nc'),
                          icon: const Icon(Icons.note_alt_outlined, size: 20),
                          label: Text(
                            ServicioIdioma.t(context, 'Emitir nota de crédito'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF4F46E5),
                            side: const BorderSide(color: Color(0xFFC7D2FE)),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => context.push('/sales/historial'),
                          icon: const Icon(Icons.history_rounded, size: 20),
                          label: Text(
                            ServicioIdioma.t(context, 'Ver historial'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                  ],

                  // KPIs (en modo simple se ocultan los fiscales de NC/NCF alert)
                  if (desktop)
                    Row(
                      children: [
                        Expanded(
                          child: _KpiPill(
                            icon: Icons.receipt_long_outlined,
                            value: facturasHoyStr,
                            label: 'FACTURAS HOY',
                            bg: const Color(0xFFECFDF5),
                            fg: AppColors.success,
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (!simple) ...[
                          Expanded(
                            child: _KpiPill(
                              icon: Icons.note_alt_outlined,
                              value: ncHoyStr,
                              label: 'NC HOY',
                              bg: const Color(0xFFEFF6FF),
                              fg: AppColors.info,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _KpiPill(
                              icon: Icons.qr_code_2_outlined,
                              value: ncfDisponiblesStr,
                              label: 'NCF DISPONIBLES',
                              bg: const Color(0xFFF5F3FF),
                              fg: const Color(0xFF7C3AED),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _KpiPill(
                              icon: Icons.warning_amber_rounded,
                              value: alertasStr,
                              label: 'ALERTAS NCF',
                              bg: const Color(0xFFFFF7ED),
                              fg: AppColors.warning,
                            ),
                          ),
                        ] else ...[
                          const Expanded(
                            child: _KpiPill(
                              icon: Icons.history_outlined,
                              value: '—',
                              label: 'HISTORIAL',
                              bg: Color(0xFFEFF6FF),
                              fg: AppColors.info,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: _KpiPill(
                              icon: Icons.point_of_sale_outlined,
                              value: '—',
                              label: 'COMPROBANTES',
                              bg: Color(0xFFF5F3FF),
                              fg: Color(0xFF7C3AED),
                            ),
                          ),
                        ],
                      ],
                    )
                  else
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.45,
                      children: [
                        _KpiPill(
                          icon: Icons.receipt_long_outlined,
                          value: facturasHoyStr,
                          label: 'FACTURAS',
                          bg: const Color(0xFFECFDF5),
                          fg: AppColors.success,
                        ),
                        if (!simple) ...[
                          _KpiPill(
                            icon: Icons.note_alt_outlined,
                            value: ncHoyStr,
                            label: 'NC',
                            bg: const Color(0xFFEFF6FF),
                            fg: AppColors.info,
                          ),
                          _KpiPill(
                            icon: Icons.qr_code_2_outlined,
                            value: ncfDisponiblesStr,
                            label: 'NCF',
                            bg: const Color(0xFFF5F3FF),
                            fg: const Color(0xFF7C3AED),
                          ),
                          _KpiPill(
                            icon: Icons.warning_amber_rounded,
                            value: alertasStr,
                            label: 'ALERTAS',
                            bg: const Color(0xFFFFF7ED),
                            fg: AppColors.warning,
                          ),
                        ] else ...[
                          const _KpiPill(
                            icon: Icons.history_outlined,
                            value: '—',
                            label: 'HISTORIAL',
                            bg: Color(0xFFEFF6FF),
                            fg: AppColors.info,
                          ),
                        ],
                      ],
                    ),

                  const SizedBox(height: 22),

                  Text(
                    'Operaciones',
                    style: AppTypography.h4.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    simple ? 'Comprobantes de venta' : 'Comprobantes fiscales',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (desktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!simple) ...[
                          Expanded(
                            child: _OpCard(
                              icon: Icons.receipt_long_outlined,
                              title: 'Emitir factura',
                              subtitle:
                                  'Crea una factura con NCF de consumo o crédito fiscal',
                              color: Theme.of(context).colorScheme.primary,
                              onTap: () =>
                                  context.push('/sales/emitir-factura'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _OpCard(
                              icon: Icons.note_alt_outlined,
                              title: 'Emitir NC',
                              subtitle:
                                  'Emite una nota de crédito sobre una factura',
                              color: const Color(0xFF6366F1),
                              onTap: () => context.push('/sales/emitir-nc'),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextButton(
                                  onPressed: () =>
                                      context.push('/sales/historial'),
                                  child: Text(
                                    'Historial →',
                                    style: AppTypography.labelMedium.copyWith(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      context.push('/sales/secuencias-ncf'),
                                  child: Text(
                                    'Secuencias NCF →',
                                    style: AppTypography.labelMedium.copyWith(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Expanded(
                            child: _OpCard(
                              icon: Icons.history_outlined,
                              title: 'Historial',
                              subtitle: 'Consulta facturas y NC emitidas',
                              color: Theme.of(context).colorScheme.primary,
                              onTap: () => context.push('/sales/historial'),
                            ),
                          ),
                        ],
                      ],
                    )
                  else ...[
                    // Accesos secundarios (CTAs principales ya están arriba)
                    Row(
                      children: [
                        Expanded(
                          child: _quickLink(
                            context: context,
                            icon: Icons.history_rounded,
                            label: 'Historial',
                            onTap: () => context.push('/sales/historial'),
                          ),
                        ),
                        if (!simple) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: _quickLink(
                              context: context,
                              icon: Icons.qr_code_2_rounded,
                              label: 'Secuencias',
                              onTap: () =>
                                  context.push('/sales/secuencias-ncf'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],

                  if (desktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _ListaPanel(
                            title: 'Últimos comprobantes',
                            footerLabel: 'Ver historial completo →',
                            onFooter: () => context.push('/sales/historial'),
                            children: [
                              _ListaItem(
                                nombre: 'Factura B01',
                                detalle:
                                    'Consulta el historial para el detalle',
                                valor: '—',
                                chip: 'Factura',
                                chipColor: Theme.of(
                                  context,
                                ).colorScheme.primary,
                              ),
                              const _ListaItem(
                                nombre: 'Nota de crédito',
                                detalle: 'Vinculada a factura',
                                valor: '—',
                                chip: 'NC',
                                chipColor: Color(0xFF6366F1),
                              ),
                              const _ListaItem(
                                nombre: 'Comprobante fiscal',
                                detalle: 'NCF e impacto en inventario',
                                valor: '—',
                                chip: 'NCF',
                                chipColor: AppColors.info,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _ListaPanel(
                            title: 'Estado de secuencias',
                            footerLabel: 'Gestionar secuencias NCF →',
                            onFooter: () =>
                                context.push('/sales/secuencias-ncf'),
                            children: const [
                              _ListaItem(
                                nombre: 'B01 · Crédito fiscal',
                                detalle: 'Rango autorizado vs usado',
                                valor: '—',
                                chip: 'B01',
                                chipColor: AppColors.success,
                              ),
                              _ListaItem(
                                nombre: 'B02 · Consumidor final',
                                detalle: 'Rango autorizado vs usado',
                                valor: '—',
                                chip: 'B02',
                                chipColor: AppColors.info,
                              ),
                              _ListaItem(
                                nombre: 'B04 · Nota de crédito',
                                detalle: 'Rango autorizado vs usado',
                                valor: '—',
                                chip: 'B04',
                                chipColor: Color(0xFF7C3AED),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _ListaPanel(
                      title: 'Últimos comprobantes',
                      footerLabel: 'Ver historial completo →',
                      onFooter: () => context.push('/sales/historial'),
                      children: [
                        _ListaItem(
                          nombre: 'Historial de facturas y NC',
                          detalle: 'Consulta comprobantes emitidos',
                          valor: '—',
                          chip: 'Ver',
                          chipColor: Theme.of(context).colorScheme.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _ListaPanel(
                      title: 'Estado de secuencias',
                      footerLabel: 'Gestionar secuencias NCF →',
                      onFooter: () => context.push('/sales/secuencias-ncf'),
                      children: const [
                        _ListaItem(
                          nombre: 'Secuencias NCF',
                          detalle: 'B01 · B02 · B04',
                          valor: '—',
                          chip: 'NCF',
                          chipColor: Color(0xFF7C3AED),
                        ),
                      ],
                    ),
                  ],
                  if (!simple) ...[const SizedBox(height: 24)],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _quickLink({
  required BuildContext context,
  required IconData icon,
  required String label,
  required VoidCallback onTap,
}) {
  return Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _KpiPill extends StatelessWidget {
  const _KpiPill({
    required this.icon,
    required this.value,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color bg; // compatibilidad con llamadas existentes
  final Color fg;
  @override
  Widget build(BuildContext context) {
    final color = fg;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final iconBox = narrow ? 36.0 : 46.0;
    final iconSz = narrow ? 18.0 : 23.0;
    final padH = narrow ? 10.0 : 14.0;
    final padV = narrow ? 12.0 : 14.0;
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: color.withValues(alpha: 0.08),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            Container(
              width: iconBox,
              height: iconBox,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: Colors.white, size: iconSz),
            ),
            SizedBox(width: narrow ? 8 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: narrow ? 11 : 13,
                      color: color,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: narrow ? 16 : 18,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF0F172A),
                        letterSpacing: -0.3,
                        height: 1.1,
                      ),
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Hoy',
                    style: TextStyle(
                      fontSize: narrow ? 11 : 12.5,
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OpCard extends StatelessWidget {
  const _OpCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: color.withValues(alpha: 0.08),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: Colors.white, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        color: color,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: color, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListaPanel extends StatelessWidget {
  const _ListaPanel({
    required this.title,
    required this.footerLabel,
    required this.onFooter,
    required this.children,
  });

  final String title;
  final String footerLabel;
  final VoidCallback onFooter;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: AppTypography.labelLarge.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onFooter,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                footerLabel,
                style: AppTypography.labelMedium.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ListaItem extends StatelessWidget {
  const _ListaItem({
    required this.nombre,
    required this.detalle,
    required this.valor,
    this.chip,
    this.chipColor,
  });

  final String nombre;
  final String detalle;
  final String valor;
  final String? chip;
  final Color? chipColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppColors.grey100,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_outlined,
              size: 18,
              color: AppColors.grey600,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  detalle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (chip != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (chipColor ?? Theme.of(context).colorScheme.primary)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                chip!,
                style: AppTypography.labelSmall.copyWith(
                  color: chipColor ?? Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            valor,
            style: AppTypography.labelLarge.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
