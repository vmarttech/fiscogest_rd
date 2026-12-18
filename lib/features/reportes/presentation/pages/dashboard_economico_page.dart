import 'dart:math' show cos, sin, log, ln10, pow;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/presentation/widgets/shell_drawer_scope.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/ui/app_breakpoints.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/features/reportes/domain/kpi_models.dart';
import 'package:fiscogest_rd/features/reportes/presentation/providers/dashboard_providers.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';
import 'package:fiscogest_rd/core/auth/sesion_provider.dart';
import 'package:fiscogest_rd/core/auth/permisos_roles.dart';

class DashboardEconomicoPage extends ConsumerWidget {
  const DashboardEconomicoPage({super.key});

  KpiPeriodo _kpiDe(DashboardSnapshot s, PeriodoDash p) {
    switch (p) {
      case PeriodoDash.hoy:
        return s.hoy;
      case PeriodoDash.semana:
        return s.semana;
      case PeriodoDash.mes:
        return s.mes;
      case PeriodoDash.anio:
        return s.anio;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mobile = AppBreakpoints.isMobile(context);
    final desktop = AppBreakpoints.isDesktop(context);
    final async = ref.watch(dashboardSnapshotProvider);
    final periodo = ref.watch(periodoDashProvider);
    final verMargenes =
        ref.watch(sesionProvider)?.puede(Permiso.comercialMargenesVer) ?? false;

    return AppScaffold(
      title: 'REPORTES',
      // Móvil: AppBar como el resto de módulos. Escritorio: cabecera teal propia.
      showAppBar: mobile,
      showBackButton: false,
      leading: mobile
          ? IconButton(
              icon: const Icon(Icons.menu),
              tooltip: 'Menú',
              onPressed: () => ShellDrawerScope.open(context),
            )
          : null,
      actions: mobile
          ? [
              IconButton(
                tooltip: 'Reportes operativos',
                icon: const Icon(Icons.folder_open_outlined),
                onPressed: () => context.push('/reports/hub'),
              ),
            ]
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardSnapshotProvider);
          await ref.read(dashboardSnapshotProvider.future);
        },
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ServicioIdioma.t(
                        context,
                        'No se pudo cargar el dashboard',
                      ),
                      style: AppTypography.h4,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$e',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () =>
                          ref.invalidate(dashboardSnapshotProvider),
                      child: Text(ServicioIdioma.t(context, 'Reintentar')),
                    ),
                  ],
                ),
              ),
            ),
          ),
          data: (snap) {
            final kpi = _kpiDe(snap, periodo);
            return Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  mobile ? 16 : 24,
                  mobile ? 12 : 20,
                  mobile ? 16 : 24,
                  40,
                ),
                // fondo página reportes design: #f4f6f9 vía Material parent
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: desktop ? 1100 : (mobile ? 560 : 800),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Móvil: AppBar del scaffold. PC: sin franja teal;
                      // acceso a hub en la esquina de la barra de período.
                      if (mobile)
                        _PeriodoChips(
                          selected: periodo,
                          onChanged: (p) =>
                              ref.read(periodoDashProvider.notifier).state = p,
                        )
                      else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: _PeriodoChips(
                                selected: periodo,
                                onChanged: (p) =>
                                    ref
                                            .read(periodoDashProvider.notifier)
                                            .state =
                                        p,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              elevation: 0,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => context.push('/reports/hub'),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Icon(
                                    Icons.folder_open_outlined,
                                    size: 22,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 16),
                      _KpiGrid(kpi: kpi, mobile: mobile),
                      const SizedBox(height: 20),
                      _ChartCard(
                        serie: snap.serie30Dias,
                        mostrarMargenes: verMargenes,
                      ),
                      const SizedBox(height: 16),
                      if (mobile) ...[
                        _MixPagoCard(data: snap.porFormaPago),
                        const SizedBox(height: 12),
                        _TopProductosCard(items: snap.topProductos),
                        if (verMargenes) ...[
                          const SizedBox(height: 12),
                          _SaludCard(kpi: kpi),
                        ],
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _MixPagoCard(data: snap.porFormaPago),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _TopProductosCard(
                                items: snap.topProductos,
                              ),
                            ),
                            if (verMargenes) ...[
                              const SizedBox(width: 12),
                              Expanded(child: _SaludCard(kpi: kpi)),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ─── Design tokens (réplica mock reportes) ─────────────
const _kInk = Color(0xFF0F172A);
const _kMuted = Color(0xFF334155);
const _kMuted2 = Color(0xFF64748B);
const _kBorder = Color(0xFFCBD5E1);
const _kCardBg = Color(0xFFFFFFFF);
const _kBlueBar = Color(0xFF2563EB);
const _kNavy = Color(0xFF0D1E34);
const _kChartNight = Color(0xFF0B1728);
const _kChartNightLight = Color(0xFF142941);

double _intervaloEjeBonito(double valorDeseado) {
  if (!valorDeseado.isFinite || valorDeseado <= 0) return 1;
  final magnitud = pow(10.0, (log(valorDeseado) / ln10).floor()).toDouble();
  final fraccion = valorDeseado / magnitud;
  final paso = [
    1.0,
    2.0,
    2.5,
    5.0,
    10.0,
  ].firstWhere((candidato) => candidato >= fraccion, orElse: () => 10.0);
  return paso * magnitud;
}

String _etiquetaMontoEje(double valor) {
  if (valor.abs() >= 1000) {
    final miles = valor / 1000;
    final decimales = (miles - miles.roundToDouble()).abs() < 0.05 ? 0 : 1;
    return '${miles.toStringAsFixed(decimales)}k';
  }
  return valor.toStringAsFixed(0);
}

// ─── Barra de control: tabs + fechas + comparar (una sola franja) ───

class _PeriodoChips extends ConsumerWidget {
  const _PeriodoChips({required this.selected, required this.onChanged});
  final PeriodoDash selected;
  final ValueChanged<PeriodoDash> onChanged;

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _pickRango(BuildContext context, WidgetRef ref) async {
    final actual = ref.read(rangoDashProvider);
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 5);
    final lastDate = DateTime(now.year + 1, 12, 31);
    DateTime limitar(DateTime date, DateTime min, DateTime max) {
      if (date.isBefore(min)) return min;
      if (date.isAfter(max)) return max;
      return date;
    }

    final inicio = await showDatePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDate: limitar(actual.$1, firstDate, lastDate),
      initialEntryMode: DatePickerEntryMode.input,
      helpText: 'Fecha de inicio',
      fieldLabelText: 'Fecha de inicio',
      fieldHintText: 'dd/mm/aaaa',
      cancelText: 'Cancelar',
      confirmText: 'Continuar',
    );
    if (inicio == null || !context.mounted) return;

    final inicioDia = DateTime(inicio.year, inicio.month, inicio.day);
    final finInicial = limitar(actual.$2, inicioDia, lastDate);
    final fin = await showDatePicker(
      context: context,
      firstDate: inicioDia,
      lastDate: lastDate,
      initialDate: finInicial,
      initialEntryMode: DatePickerEntryMode.input,
      helpText: 'Fecha final',
      fieldLabelText: 'Fecha final',
      fieldHintText: 'dd/mm/aaaa',
      cancelText: 'Cancelar',
      confirmText: 'Aplicar rango',
    );
    if (fin == null || !context.mounted) return;

    final a = inicioDia;
    final b = DateTime(fin.year, fin.month, fin.day);
    ref.read(rangoDashProvider.notifier).state = (a, b);
    final days = b.difference(a).inDays + 1;
    if (days == 1) {
      onChanged(PeriodoDash.hoy);
    } else if (days <= 7) {
      onChanged(PeriodoDash.semana);
    } else if (days <= 31) {
      onChanged(PeriodoDash.mes);
    } else {
      onChanged(PeriodoDash.anio);
    }
  }

  void _syncRangoDesdeChip(WidgetRef ref, PeriodoDash p) {
    final n = DateTime.now();
    final hoy = DateTime(n.year, n.month, n.day);
    late final DateTime a;
    late final DateTime b;
    switch (p) {
      case PeriodoDash.hoy:
        a = hoy;
        b = hoy;
      case PeriodoDash.semana:
        a = hoy.subtract(Duration(days: hoy.weekday - 1));
        b = hoy;
      case PeriodoDash.mes:
        a = DateTime(hoy.year, hoy.month, 1);
        b = hoy;
      case PeriodoDash.anio:
        a = DateTime(hoy.year, 1, 1);
        b = hoy;
    }
    ref.read(rangoDashProvider.notifier).state = (a, b);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rango = ref.watch(rangoDashProvider);
    final comparar = ref.watch(compararDashProvider);

    Widget chip(PeriodoDash p, String label) {
      final on = selected == p;
      return Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Material(
          color: on ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          elevation: on ? 1 : 0,
          shadowColor: Colors.black26,
          child: InkWell(
            onTap: () {
              onChanged(p);
              _syncRangoDesdeChip(ref, p);
            },
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (on) ...[
                    const Icon(Icons.check, size: 14, color: _kInk),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: on ? _kInk : _kMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    String labelComparar(CompararCon c) {
      switch (c) {
        case CompararCon.periodoPrevio:
          return 'Periodo Previo';
        case CompararCon.mesAnterior:
          return 'Mes Anterior';
        case CompararCon.anioAnterior:
          return 'Año Anterior (Periodo Previo)';
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                chip(PeriodoDash.hoy, 'Hoy'),
                chip(PeriodoDash.semana, 'Semana'),
                chip(PeriodoDash.mes, 'Mes'),
                chip(PeriodoDash.anio, 'Año'),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = MediaQuery.sizeOf(context).width < 600;
              final fechaLabel = '${_fmt(rango.$1)} — ${_fmt(rango.$2)}';
              return Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: () => _pickRango(context, ref),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    width: narrow ? double.infinity : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: narrow
                          ? MainAxisSize.max
                          : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 14,
                          color: Color(0xFF0F172A),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            fechaLabel,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          Text(
            ServicioIdioma.t(context, 'Comparar con'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          PopupMenuButton<CompararCon>(
            tooltip: 'Base de comparación',
            initialValue: comparar,
            onSelected: (v) =>
                ref.read(compararDashProvider.notifier).state = v,
            itemBuilder: (ctx) => [
              for (final c in CompararCon.values)
                PopupMenuItem(
                  value: c,
                  child: Text(
                    labelComparar(c),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFCBD5E1)),
                borderRadius: BorderRadius.circular(6),
                color: Colors.white,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    labelComparar(comparar),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.expand_more,
                    size: 18,
                    color: Color(0xFF0F172A),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiGrid extends ConsumerWidget {
  const _KpiGrid({required this.kpi, required this.mobile});
  final KpiPeriodo kpi;
  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verMargenes =
        ref.watch(sesionProvider)?.puede(Permiso.comercialMargenesVer) ?? false;
    final cards = <Widget>[
      _KpiCard(
        label: 'Ventas',
        value: formatRd(kpi.ventas),
        delta: kpi.deltaVentasPct,
        featured: true,
        subtitle: 'vs. Periodo Anterior',
        spark: true,
      ),
      if (verMargenes)
        _KpiCard(
          label: 'Ganancia bruta',
          value: formatRd(kpi.ganancia),
          delta: kpi.deltaGananciaPct,
        ),
      _KpiCard(
        label: 'Gastos',
        value: formatRd(kpi.gastos),
        delta: kpi.deltaGastosPct,
        valueColor: const Color(0xFFB91C1C),
      ),
      if (verMargenes)
        _KpiCard(
          label: 'Ganancia neta',
          value: formatRd(kpi.gananciaNeta),
          delta: kpi.deltaGananciaNetaPct,
          subtitle: 'Margen: ${kpi.margenNetoPct.toStringAsFixed(1)}%',
          valueColor: const Color(0xFF1D4ED8),
        ),
    ];
    if (mobile) {
      return Column(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            cards[i],
          ],
        ],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    this.delta,
    this.subtitle,
    this.featured = false,
    this.spark = false,
    this.valueColor,
  });
  final String label;
  final String value;
  final double? delta;
  final String? subtitle;
  final bool featured;
  final bool spark;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final up = (delta ?? 0) >= 0;

    if (featured) {
      return Container(
        constraints: const BoxConstraints(minHeight: 120),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF0A1628),
              const Color(0xFF0D1E34),
              const Color(0xFF0F4C4A),
              Theme.of(context).colorScheme.primary,
            ],
            stops: const [0.0, 0.35, 0.7, 1.0],
          ),
          boxShadow: [
            BoxShadow(
              color: _kNavy.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            if (spark)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 40,
                child: CustomPaint(
                  painter: _SparklinePainter(
                    Theme.of(context).colorScheme.tertiary,
                  ),
                ),
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                    const Spacer(),
                    if (delta != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: up
                              ? const Color(0xFFDCFCE7).withValues(alpha: 0.25)
                              : const Color(0xFFFEE2E2).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${up ? '+' : ''}${delta!.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: up
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFFFCA5A5),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ],
                const SizedBox(height: 28),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 120),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _kMuted,
                ),
              ),
              const Spacer(),
              if (delta != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: up
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${up ? '+' : ''}${delta!.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: up
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB91C1C),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: valueColor ?? _kInk,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: const TextStyle(fontSize: 11, color: _kMuted2),
            ),
          ],
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.color);

  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;
    final pts = [0.2, 0.45, 0.3, 0.7, 0.4, 0.85, 0.55, 0.65, 0.9];
    for (var i = 0; i < pts.length; i++) {
      final x = w * i / (pts.length - 1);
      final y = h * (1 - pts[i] * 0.85);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final paint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, paint);
    final fill = Path.from(path)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.25), color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─── Chart + Previsión ──────────────────────────────────
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.serie, required this.mostrarMargenes});
  final List<SeriePunto> serie;
  final bool mostrarMargenes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final salesColor = colors.primary;
    final marginColor = colors.tertiary;
    final axisColor = colors.onSurfaceVariant;
    final salesGradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        salesColor.withValues(alpha: 0.68),
        salesColor,
        salesColor.withValues(alpha: 0.95),
      ],
    );
    final marginGradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        marginColor.withValues(alpha: 0.62),
        marginColor,
        marginColor.withValues(alpha: 0.92),
      ],
    );
    final maxY = serie.isEmpty
        ? 1.0
        : serie.map((e) => e.valor).fold<double>(0, (a, b) => a > b ? a : b);
    final spotsV = <FlSpot>[
      for (var i = 0; i < serie.length; i++)
        FlSpot(i.toDouble(), serie[i].valor),
    ];
    final maxGrafico = maxY * 1.15 + 1;
    final intervaloEje = _intervaloEjeBonito(maxGrafico / 5);
    final margenMax = serie
        .map((e) => e.margenPct)
        .whereType<double>()
        .fold<double>(100, (a, b) => a > b ? a : b);
    final spotsM = mostrarMargenes
        ? <FlSpot>[
            for (var i = 0; i < serie.length; i++)
              if (serie[i].margenPct != null)
                FlSpot(i.toDouble(), serie[i].margenPct!),
          ]
        : <FlSpot>[];

    final mobile = MediaQuery.sizeOf(context).width < 700;
    final compactMobile = MediaQuery.sizeOf(context).width < 390;
    final chartHeight = mobile ? (compactMobile ? 228.0 : 252.0) : 288.0;

    final chart = SizedBox(
      height: chartHeight,
      child: serie.isEmpty || serie.every((e) => e.valor == 0)
          ? Center(
              child: Text(
                'Sin ventas en el período',
                style: TextStyle(color: axisColor),
              ),
            )
          : LineChart(
              LineChartData(
                minY: 0,
                maxY: maxGrafico,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: intervaloEje,
                  getDrawingHorizontalLine: (v) => FlLine(
                    color: colors.onSurface.withValues(
                      alpha: dark ? 0.1 : 0.09,
                    ),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: mostrarMargenes,
                      interval: intervaloEje,
                      maxIncluded: false,
                      reservedSize: mobile ? 38 : 46,
                      getTitlesWidget: (v, _) {
                        final pct = maxGrafico <= 0
                            ? 0.0
                            : (v / maxGrafico) * margenMax;
                        if (v <= 0) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(
                            '${pct.toStringAsFixed(0)}%',
                            style: TextStyle(
                              color: axisColor,
                              fontSize: mobile ? 9 : 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: intervaloEje,
                      maxIncluded: false,
                      reservedSize: mobile ? 42 : 52,
                      getTitlesWidget: (v, _) => Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            _etiquetaMontoEje(v),
                            maxLines: 1,
                            style: TextStyle(
                              color: axisColor,
                              fontSize: mobile ? 9 : 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: (serie.length / (mobile ? 4 : 5))
                          .clamp(1, 10)
                          .toDouble(),
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= serie.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            serie[i].label,
                            style: TextStyle(
                              color: axisColor,
                              fontSize: mobile ? 9 : 11,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => colors.inverseSurface,
                    getTooltipItems: (touched) => touched.map((s) {
                      if (s.barIndex == 1) {
                        final margenReal = (s.y / maxGrafico) * margenMax;
                        return LineTooltipItem(
                          'Margen: ${margenReal.toStringAsFixed(1)}%',
                          TextStyle(
                            color: colors.onInverseSurface,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }
                      return LineTooltipItem(
                        'Ventas: ${formatRd(s.y)}',
                        TextStyle(
                          color: colors.onInverseSurface,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    }).toList(),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spotsV,
                    isCurved: true,
                    preventCurveOverShooting: true,
                    gradient: salesGradient,
                    barWidth: mobile ? 3.1 : 3.8,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          salesColor.withValues(alpha: dark ? 0.2 : 0.17),
                          salesColor.withValues(alpha: 0.01),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                  // Margen bruto diario, convertido al eje visual secundario.
                  if (mostrarMargenes) ...[
                    LineChartBarData(
                      spots: [
                        for (final s in spotsM)
                          FlSpot(s.x, (s.y / margenMax) * maxGrafico),
                      ],
                      isCurved: true,
                      preventCurveOverShooting: true,
                      gradient: marginGradient,
                      barWidth: mobile ? 2.1 : 2.5,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            marginColor.withValues(alpha: dark ? 0.15 : 0.13),
                            marginColor.withValues(alpha: 0.04),
                            marginColor.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );

    final prevision = _PrevisionPanel(serie: serie);
    final chartPanel = Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [_kChartNightLight, _kChartNight, Color(0xFF091321)]
              : [
                  colors.surface,
                  colors.surfaceContainerHighest.withValues(alpha: 0.72),
                  colors.surface,
                ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: dark ? 0.26 : 0.09),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: salesColor.withValues(alpha: dark ? 0.12 : 0.07),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: chart,
    );

    return Container(
      padding: EdgeInsets.all(mobile ? 16 : 22),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: dark ? 0.20 : 0.065),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: salesColor.withValues(alpha: dark ? 0.10 : 0.055),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (mobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _ChartTitle(),
                const SizedBox(height: 12),
                if (mostrarMargenes)
                  _ChartLegend(
                    ventasColor: salesColor,
                    margenColor: marginColor,
                  ),
              ],
            )
          else
            Row(
              children: [
                const Expanded(child: _ChartTitle()),
                if (mostrarMargenes)
                  _ChartLegend(
                    ventasColor: salesColor,
                    margenColor: marginColor,
                  ),
              ],
            ),
          const SizedBox(height: 20),
          if (mobile) ...[
            chartPanel,
            const SizedBox(height: 16),
            prevision,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: chartPanel),
                const SizedBox(width: 16),
                SizedBox(width: 200, child: prevision),
              ],
            ),
        ],
      ),
    );
  }
}

class _ChartTitle extends StatelessWidget {
  const _ChartTitle();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Icon(
            Icons.query_stats_rounded,
            color: colors.onPrimaryContainer,
            size: 22,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ServicioIdioma.t(context, 'TENDENCIA FINANCIERA'),
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.15,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                ServicioIdioma.t(
                  context,
                  'Ventas vs. Margen - Tendencia de 30 Días',
                ),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                ServicioIdioma.t(context, 'Análisis dinámico comparativo'),
                style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrevisionPanel extends StatelessWidget {
  const _PrevisionPanel({required this.serie});
  final List<SeriePunto> serie;

  static const _meses = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  String _mesSiguiente(DateTime ahora) {
    final siguiente = DateTime(ahora.year, ahora.month + 1, 1);
    return '${_meses[siguiente.month - 1]} ${siguiente.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hoy = DateTime.now();
    final mesInicio = DateTime(hoy.year, hoy.month + 1, 1);
    final diasMes = DateTime(mesInicio.year, mesInicio.month + 1, 0).day;
    final mitad = serie.length ~/ 2;
    final ventasValidas = serie
        .map(
          (punto) => punto.valor.isFinite
              ? punto.valor.clamp(0, double.infinity).toDouble()
              : 0.0,
        )
        .toList(growable: false);
    final periodoAnterior = ventasValidas.take(mitad).toList();
    final periodoReciente = ventasValidas.skip(mitad).toList();
    double promedio(List<double> valores) => valores.isEmpty
        ? 0.0
        : valores.reduce((a, b) => a + b) / valores.length;

    // Proyección ponderada: 40% del promedio de la primera mitad y 60% de
    // la mitad reciente. La serie incluye los días sin ventas como ceros.
    final promedioDiario = serie.length < 4
        ? promedio(ventasValidas)
        : promedio(periodoAnterior) * 0.4 + promedio(periodoReciente) * 0.6;
    final semanas = List<double>.generate(5, (indice) {
      final diasSemana = (diasMes - indice * 7).clamp(0, 7).toDouble();
      return promedioDiario * diasSemana;
    });
    final totalProyectado = semanas.fold<double>(
      0,
      (suma, valor) => suma + valor,
    );
    final maxSemana = semanas.fold<double>(0, (a, b) => a > b ? a : b);
    final tieneBase =
        serie.isNotEmpty && ventasValidas.any((valor) => valor > 0);
    final rangosSemana = List<String>.generate(5, (indice) {
      final inicio = indice * 7 + 1;
      final fin = (inicio + 6).clamp(1, diasMes);
      return inicio > diasMes ? '' : '$inicio–$fin';
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Previsión para ${_mesSiguiente(hoy)}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          ServicioIdioma.t(
            context,
            'Proyección según ventas de los últimos 30 días',
          ),
          style: TextStyle(fontSize: 10, color: colors.onSurfaceVariant),
        ),
        if (tieneBase) ...[
          const SizedBox(height: 12),
          Text(
            formatRd(totalProyectado),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: colors.onSurface,
            ),
          ),
          Text(
            ServicioIdioma.t(context, 'Total proyectado'),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (!tieneBase)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Text(
              ServicioIdioma.t(
                context,
                'Aún no hay ventas recientes para calcular una previsión.',
              ),
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          SizedBox(
            height: 132,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < semanas.length; i++) ...[
                  if (i > 0) const SizedBox(width: 5),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: maxSemana <= 0
                                  ? 0
                                  : (semanas[i] / maxSemana).clamp(0, 1),
                              widthFactor: 1,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: colors.tertiary.withValues(
                                    alpha: i == semanas.length - 1 ? 1 : 0.56,
                                  ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(5),
                                  ),
                                  boxShadow: i == semanas.length - 1
                                      ? [
                                          BoxShadow(
                                            color: colors.tertiary.withValues(
                                              alpha: 0.22,
                                            ),
                                            blurRadius: 8,
                                            offset: const Offset(0, 3),
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          rangosSemana[i],
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.ventasColor, required this.margenColor});

  final Color ventasColor;
  final Color margenColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LegendItem(color: ventasColor, label: 'Ventas'),
          const SizedBox(width: 14),
          _LegendItem(color: margenColor, label: 'Margen bruto'),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

// ─── Formas de pago ─────────────────────────────────────
class _MixPagoCard extends StatelessWidget {
  const _MixPagoCard({required this.data});
  final Map<String, double> data;

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.toList();
    final total = entries.fold<double>(0, (a, e) => a + e.value);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ServicioIdioma.t(context, 'Formas de pago'),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _kInk,
            ),
          ),
          Text(
            ServicioIdioma.t(context, 'Mes en curso'),
            style: const TextStyle(fontSize: 11, color: _kMuted2),
          ),
          const SizedBox(height: 16),
          if (entries.isEmpty)
            Text(
              ServicioIdioma.t(context, 'Sin datos'),
              style: const TextStyle(color: _kMuted),
            )
          else
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          e.key,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                        Text(
                          '${total <= 0 ? 0 : ((e.value / total) * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: total <= 0
                            ? 0
                            : (e.value / total).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: _kBorder,
                        color: _kBlueBar,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

// ─── Top productos ──────────────────────────────────────
class _TopProductosCard extends StatelessWidget {
  const _TopProductosCard({required this.items});
  final List<TopProducto> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ServicioIdioma.t(context, 'Top productos'),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _kInk,
            ),
          ),
          Text(
            ServicioIdioma.t(context, 'Mes en curso'),
            style: const TextStyle(fontSize: 11, color: _kMuted2),
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            Text(
              ServicioIdioma.t(context, 'Sin datos'),
              style: const TextStyle(color: _kMuted),
            )
          else
            for (var i = 0; i < items.length && i < 5; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF7DD3FC),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Color(0xFF0369A1),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items[i].nombre,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E293B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Cantidad Vendida: ${items[i].cantidad.toStringAsFixed(0)} uds',
                            style: const TextStyle(
                              fontSize: 11,
                              color: _kMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatRd(items[i].monto),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _kInk,
                          ),
                        ),
                        const Text(
                          'VENTAS',
                          style: TextStyle(fontSize: 10, color: _kMuted2),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

// ─── Salud + gauges ─────────────────────────────────────
class _SaludCard extends StatelessWidget {
  const _SaludCard({required this.kpi});
  final KpiPeriodo kpi;

  @override
  Widget build(BuildContext context) {
    final margen = kpi.margenNetoPct;
    final crec = kpi.deltaVentasPct;
    final ok = margen >= 15 && crec >= 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ServicioIdioma.t(context, 'Salud del negocio'),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _kInk,
            ),
          ),
          Text(
            ServicioIdioma.t(context, 'Periodo seleccionado'),
            style: const TextStyle(fontSize: 11, color: _kMuted2),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _GaugeBox(
                  valueLabel: '${margen.toStringAsFixed(1)}%',
                  desc: 'Margen bruto',
                  progress: (margen / 40).clamp(0.0, 1.0),
                  color: const Color(0xFFF59E0B),
                ),
              ),
              Expanded(
                child: _GaugeBox(
                  valueLabel:
                      '${crec >= 0 ? '+' : ''}${crec.toStringAsFixed(1)}%',
                  desc: 'Crecimiento de Ventas',
                  progress: ((crec + 20) / 40).clamp(0.0, 1.0),
                  color: const Color(0xFF10B981),
                ),
              ),
              Expanded(
                child: _GaugeBox(
                  valueLabel: ok ? 'Saludable' : 'Atención',
                  desc: 'Cash Flow Index',
                  progress: ok ? 0.85 : 0.4,
                  color: ok ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GaugeBox extends StatelessWidget {
  const _GaugeBox({
    required this.valueLabel,
    required this.desc,
    required this.progress,
    required this.color,
  });
  final String valueLabel;
  final String desc;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 70,
          height: 40,
          child: CustomPaint(
            painter: _ArcGaugePainter(progress: progress, color: color),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          valueLabel,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: _kInk,
          ),
          textAlign: TextAlign.center,
        ),
        Text(
          desc,
          style: const TextStyle(fontSize: 10, color: _kMuted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _ArcGaugePainter extends CustomPainter {
  _ArcGaugePainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height - 2);
    final r = size.width * 0.42;
    const start = 3.141592653589793;
    const sweep = 3.141592653589793;
    final p = progress.clamp(0.0, 1.0);

    final bg = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start,
      sweep,
      false,
      bg,
    );

    final fg = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start,
      sweep * p,
      false,
      fg,
    );

    final angle = start + sweep * p;
    final needleLen = r - 2;
    final nx = c.dx + needleLen * cos(angle);
    final ny = c.dy + needleLen * sin(angle);
    canvas.drawLine(
      c,
      Offset(nx, ny),
      Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 4.5, Paint()..color = const Color(0xFF0F172A));
    canvas.drawCircle(c, 2.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ArcGaugePainter old) =>
      old.progress != progress || old.color != color;
}
