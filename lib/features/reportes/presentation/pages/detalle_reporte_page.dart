import 'package:fiscogest_rd/core/auth/sesion_provider.dart';
import 'package:fiscogest_rd/core/auth/permisos_roles.dart';
import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/ui/fisco_gest_notifications.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:fiscogest_rd/core/ui/app_breakpoints.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/core/fiscal/fiscal_ui_labels.dart';
import 'package:fiscogest_rd/features/reportes/presentation/providers/dashboard_providers.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_gates.dart';
import 'package:fiscogest_rd/features/licencias/presentation/providers/licencia_providers.dart';

/// Detalle de un reporte operativo o DGII por rango de fechas.
class DetalleReportePage extends ConsumerStatefulWidget {
  const DetalleReportePage({super.key, required this.tipo});

  /// ventas | compras | utilidades | productos | clientes | proveedores | 606 | 607
  final String tipo;

  static const String routeName = 'detalle-reporte';

  @override
  ConsumerState<DetalleReportePage> createState() => _DetalleReportePageState();
}

class _DetalleReportePageState extends ConsumerState<DetalleReportePage> {
  late DateTime _desde;
  late DateTime _hasta;
  bool _cargando = false;
  int? _diasMaximos;
  String? _error;
  Map<String, dynamic>? _data;
  String _busqueda = '';
  final _busquedaCtrl = TextEditingController();

  final _fmtFecha = DateFormat('dd/MM/yyyy');
  final _fmtFechaHora = DateFormat('dd/MM/yyyy HH:mm');

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _desde = DateTime(now.year, now.month, 1);
    _hasta = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    WidgetsBinding.instance.addPostFrameCallback((_) => _generar());
  }

  String get _titulo {
    return switch (widget.tipo) {
      'ventas' => 'Reporte de ventas',
      'compras' => 'Reporte de compras',
      'utilidades' => 'Utilidades y margen',
      'productos' => 'Productos más vendidos',
      'clientes' => 'Ventas por cliente',
      'proveedores' => 'Compras por proveedor',
      'cobrosCredito' => 'Cobros de crédito (CXC)',
      '606' => '606 · Compras DGII',
      '607' => '607 · Ventas DGII',
      _ => 'Reporte',
    };
  }

  Future<void> _pickDesde() async {
    final hoy = DateTime.now();
    final primerDia = _diasMaximos == null
        ? DateTime(2020)
        : DateTime(
            hoy.year,
            hoy.month,
            hoy.day,
          ).subtract(Duration(days: _diasMaximos! - 1));
    final ultimoDia = DateTime(hoy.year, hoy.month, hoy.day);
    final fechaInicial = _desde.isBefore(primerDia)
        ? primerDia
        : (_desde.isAfter(ultimoDia) ? ultimoDia : _desde);
    final d = await showDatePicker(
      context: context,
      initialDate: fechaInicial,
      firstDate: primerDia,
      lastDate: DateTime(hoy.year, hoy.month, hoy.day),
      builder: (ctx, child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 520),
          child: Material(
            elevation: 12,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
      ),
    );
    if (d != null) {
      setState(() {
        _desde = DateTime(d.year, d.month, d.day);
      });
    }
  }

  Future<void> _pickHasta() async {
    final base = _hasta.subtract(const Duration(days: 1));
    final hoy = DateTime.now();
    final maxHasta = _diasMaximos == null
        ? DateTime(hoy.year, hoy.month, hoy.day)
        : _desde.add(Duration(days: _diasMaximos! - 1));
    final d = await showDatePicker(
      context: context,
      initialDate: base.isBefore(_desde) ? _desde : base,
      firstDate: _desde,
      lastDate: maxHasta.isBefore(DateTime(hoy.year, hoy.month, hoy.day))
          ? maxHasta
          : DateTime(hoy.year, hoy.month, hoy.day),
      builder: (ctx, child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 520),
          child: Material(
            elevation: 12,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
      ),
    );
    if (d != null) {
      setState(
        () => _hasta = DateTime(
          d.year,
          d.month,
          d.day,
        ).add(const Duration(days: 1)),
      );
    }
  }

  Future<void> _generar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final licencia = await ref.read(licenciaActualProvider.future);
      final diasMaximos = LicenciaGates(licencia).diasHistoricoReportes;
      final hoy = DateTime.now();
      final hoyInicio = DateTime(hoy.year, hoy.month, hoy.day);
      var desde = _desde;
      var hasta = _hasta;
      if (diasMaximos != null) {
        final minimo = hoyInicio.subtract(Duration(days: diasMaximos - 1));
        if (desde.isBefore(minimo)) desde = minimo;
        if (hasta.isAfter(hoyInicio.add(const Duration(days: 1)))) {
          hasta = hoyInicio.add(const Duration(days: 1));
        }
        if (hasta.difference(desde).inDays > diasMaximos) {
          desde = hasta.subtract(Duration(days: diasMaximos));
        }
        if (!hasta.isAfter(desde)) {
          desde = minimo;
          hasta = hoyInicio.add(const Duration(days: 1));
        }
      }
      if (!mounted) return;
      setState(() {
        _diasMaximos = diasMaximos;
        _desde = desde;
        _hasta = hasta;
      });
      final repo = ref.read(reportesRepositoryProvider);
      final data = await repo.generarPorTipo(widget.tipo, desde, hasta);
      if (!mounted) return;
      setState(() {
        _data = data;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _cargando = false;
        _data = null;
      });
    }
  }

  List<Map<String, dynamic>> get _regsFiltrados {
    final regs =
        (_data?['registros'] as List?)?.cast<Map<String, dynamic>>() ??
        <Map<String, dynamic>>[];
    final q = _busqueda.trim().toLowerCase();
    if (q.isEmpty) return regs;
    return regs.where((row) {
      final vals = _valoresFila(row);
      return vals.any((c) => c.toLowerCase().contains(q));
    }).toList();
  }

  String _fmtCell(dynamic v) {
    if (v == null) return '—';
    if (v is num && (v >= 100 || v.toString().contains('.'))) {
      // montos típicos
      if (v is double || (v is int && v > 50)) {
        // heurística: si es total-like
      }
    }
    if (v is double) return formatRd(v);
    if (v is int) return v.toString();
    final s = v.toString();
    // fechas ISO
    if (s.length >= 10 && s.contains('T')) {
      try {
        return _fmtFechaHora.format(DateTime.parse(s));
      } catch (_) {}
    }
    if (s.length >= 10 && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(s)) {
      try {
        return _fmtFecha.format(DateTime.parse(s.substring(0, 10)));
      } catch (_) {}
    }
    return s;
  }

  List<String> _valoresFila(Map<String, dynamic> row) {
    return switch (widget.tipo) {
      'ventas' || '607' => [
        _fmtCell(row['fecha']),
        row['cliente']?.toString() ?? '',
        row['documento']?.toString() ?? '',
        formatRd((row['total'] as num?)?.toDouble() ?? 0),
        widget.tipo == '607'
            ? formatRd((row['itbis'] as num?)?.toDouble() ?? 0)
            : (row['formaPago']?.toString() ?? ''),
      ],
      'compras' || '606' => [
        _fmtCell(row['fecha']),
        row['proveedor']?.toString() ?? '',
        widget.tipo == '606'
            ? (row['ncf']?.toString() ?? '')
            : (row['documento']?.toString() ?? ''),
        widget.tipo == '606'
            ? formatRd((row['total'] as num?)?.toDouble() ?? 0)
            : (row['ncf']?.toString() ?? ''),
        widget.tipo == '606'
            ? formatRd((row['itbis'] as num?)?.toDouble() ?? 0)
            : formatRd((row['total'] as num?)?.toDouble() ?? 0),
      ],
      'utilidades' || 'productos' => [
        row['nombre']?.toString() ?? '',
        ((row['cantidad'] as num?)?.toDouble() ?? 0).toStringAsFixed(2),
        formatRd((row['monto'] as num?)?.toDouble() ?? 0),
      ],
      'clientes' => [
        row['cliente']?.toString() ?? '',
        '${row['facturas'] ?? 0}',
        formatRd((row['total'] as num?)?.toDouble() ?? 0),
      ],
      'proveedores' => [
        row['proveedor']?.toString() ?? '',
        '${row['compras'] ?? 0}',
        formatRd((row['total'] as num?)?.toDouble() ?? 0),
      ],
      'cobrosCredito' => [
        _fmtCell(row['fecha']),
        row['cuenta']?.toString() ?? '',
        row['cliente']?.toString() ?? '',
        row['documento']?.toString() ?? '',
        formatRd((row['total'] as num?)?.toDouble() ?? 0),
      ],
      _ => row.values.map(_fmtCell).toList(),
    };
  }

  List<List<String>> _filasExport() {
    final cols = (_data?['columnas'] as List?)?.cast<String>() ?? <String>[];
    final regs = _regsFiltrados;
    final out = <List<String>>[cols];
    for (final r in regs) {
      out.add(_valoresFila(r));
    }
    return out;
  }

  Future<void> _guardarArchivo(
    String name,
    List<int> bytes,
    String mime,
  ) async {
    final dir = await getDownloadsDirectory() ?? await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    if (!mounted) return;
    FiscoGestNotifications.show(
      SnackBar(content: Text('Guardado: ${file.path}')),
    );
    if (Platform.isLinux) {
      try {
        await Process.run('xdg-open', [file.path]);
      } catch (_) {}
    } else if (Platform.isWindows) {
      try {
        await Process.run('cmd', ['/c', 'start', '', file.path]);
      } catch (_) {}
    } else if (Platform.isMacOS) {
      try {
        await Process.run('open', [file.path]);
      } catch (_) {}
    } else {
      try {
        await Share.shareXFiles([XFile(file.path, mimeType: mime, name: name)]);
      } catch (_) {}
    }
  }

  Future<void> _exportarCsv() async {
    if (_data == null) return;
    try {
      final filas = _filasExport();
      final buf = StringBuffer();
      for (final f in filas) {
        buf.writeln(
          f
              .map((c) {
                final s = c.replaceAll('"', '""');
                return '"$s"';
              })
              .join(','),
        );
      }
      final name =
          'reporte_${widget.tipo}_${DateTime.now().millisecondsSinceEpoch}.csv';
      await _guardarArchivo(name, buf.toString().codeUnits, 'text/csv');
    } catch (e) {
      if (!mounted) return;
      FiscoGestNotifications.show(SnackBar(content: Text('Error CSV: $e')));
    }
  }

  Future<void> _exportarPdf() async {
    if (_data == null) return;
    try {
      final filas = _filasExport();
      final total = (_data!['total'] as num?)?.toDouble() ?? 0;
      final cant = (_data!['cantidad'] as num?)?.toInt() ?? 0;
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (ctx) => [
            pw.Text(
              _titulo,
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Periodo: ${_fmtFecha.format(_desde)} — ${_fmtFecha.format(_hasta.subtract(const Duration(days: 1)))}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Registros: $cant   ·   Total: ${formatRd(total)}',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 12),
            if (filas.isNotEmpty)
              pw.TableHelper.fromTextArray(
                headers: filas.first,
                data: filas.length > 1 ? filas.sublist(1) : <List<String>>[],
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9,
                ),
                cellStyle: const pw.TextStyle(fontSize: 8),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.grey300,
                ),
                cellAlignment: pw.Alignment.centerLeft,
                border: pw.TableBorder.all(
                  color: PdfColors.grey400,
                  width: 0.4,
                ),
              ),
          ],
        ),
      );
      final bytes = await doc.save();
      final name =
          'reporte_${widget.tipo}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      await _guardarArchivo(name, bytes, 'application/pdf');
    } catch (e) {
      if (!mounted) return;
      FiscoGestNotifications.show(
        SnackBar(
          content: Text('Error PDF: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    final cols = (_data?['columnas'] as List?)?.cast<String>() ?? <String>[];
    final regs = _regsFiltrados;
    final rango =
        '${_fmtFecha.format(_desde)} — ${_fmtFecha.format(_hasta.subtract(const Duration(days: 1)))}';

    return AppScaffold(
      title: _titulo,
      showAppBar: mobile,
      showBackButton: true,
      actions: [
        IconButton(
          tooltip: 'CSV',
          onPressed: _data == null || _cargando ? null : _exportarCsv,
          icon: const Icon(Icons.table_view_outlined),
        ),
        IconButton(
          tooltip: 'PDF',
          onPressed: _data == null || _cargando ? null : _exportarPdf,
          icon: const Icon(Icons.picture_as_pdf_outlined),
        ),
      ],
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: mobile ? 560 : 1000),
            // Un solo scroll (como dashboard económico) — evita pantalla fija
            child: RefreshIndicator(
              onRefresh: _generar,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  mobile ? 16 : 24,
                  mobile ? 8 : 12,
                  mobile ? 16 : 24,
                  32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Escritorio: ← + título (móvil usa AppBar)
                    if (!mobile) ...[
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Atrás',
                            onPressed: () =>
                                safeBack(context, fallback: '/reports/hub'),
                            icon: const Icon(
                              Icons.arrow_back,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _titulo.toUpperCase(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  rango,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ] else ...[
                      Text(
                        rango,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_diasMaximos != null) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Tu plan permite consultar los últimos $_diasMaximos días.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Barra de control (mockup): 1 fila desktop / apilada móvil
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: LayoutBuilder(
                        builder: (context, bc) {
                          final narrow = bc.maxWidth < 640;
                          final dates = <Widget>[
                            OutlinedButton.icon(
                              onPressed: _cargando ? null : _pickDesde,
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text(
                                'Desde ${_fmtFecha.format(_desde)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _cargando ? null : _pickHasta,
                              icon: const Icon(Icons.event, size: 16),
                              label: Text(
                                'Hasta ${_fmtFecha.format(_hasta.subtract(const Duration(days: 1)))}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: _cargando ? null : _generar,
                              style: FilledButton.styleFrom(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primary,
                                foregroundColor: Colors.white,
                              ),
                              icon: _cargando
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.play_arrow_rounded),
                              label: Text(
                                _cargando ? 'Generando…' : 'Generar',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ];
                          final search = _data == null
                              ? null
                              : TextField(
                                  controller: _busquedaCtrl,
                                  onChanged: (v) => setState(() {
                                    _busqueda = v;
                                  }),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Buscar en resultados…',
                                    prefixIcon: const Icon(Icons.search),
                                    suffixIcon: _busqueda.isEmpty
                                        ? null
                                        : IconButton(
                                            icon: const Icon(Icons.clear),
                                            onPressed: () {
                                              _busquedaCtrl.clear();
                                              setState(() {
                                                _busqueda = '';
                                              });
                                            },
                                          ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    isDense: true,
                                    filled: true,
                                    fillColor: const Color(0xFFF8FAFC),
                                  ),
                                );

                          if (narrow) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: dates,
                                ),
                                if (search != null) ...[
                                  const SizedBox(height: 10),
                                  search,
                                ],
                              ],
                            );
                          }
                          return Row(
                            children: [
                              ...[
                                for (var i = 0; i < dates.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 8),
                                  dates[i],
                                ],
                              ],
                              if (search != null) ...[
                                const SizedBox(width: 12),
                                Expanded(child: search),
                              ],
                            ],
                          );
                        },
                      ),
                    ),

                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ],

                    if (_data != null) ...[
                      const SizedBox(height: 16),
                      _ResumenCards(data: _data!, tipo: widget.tipo),
                      const SizedBox(height: 12),
                    ],

                    if (_cargando && _data == null)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_data != null && regs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            'Sin movimientos en el período',
                            style: AppTypography.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      )
                    else if (_data != null && mobile) ...[
                      for (var i = 0; i < regs.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        Builder(
                          builder: (_) {
                            final row = Map<String, dynamic>.from(regs[i]);
                            final vals = _valoresFila(row);
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (
                                    var c = 0;
                                    c < cols.length && c < vals.length;
                                    c++
                                  )
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 100,
                                            child: Text(
                                              cols[c],
                                              style: AppTypography.labelSmall
                                                  .copyWith(
                                                    color:
                                                        AppColors.textSecondary,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              vals[c],
                                              style: AppTypography.bodySmall
                                                  .copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ] else if (_data != null)
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: LayoutBuilder(
                          builder: (context, tc) {
                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minWidth: tc.maxWidth,
                                ),
                                child: DataTable(
                                  columnSpacing: 28,
                                  horizontalMargin: 16,
                                  headingRowColor: WidgetStatePropertyAll(
                                    Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                        .withValues(alpha: 0.35),
                                  ),
                                  columns: [
                                    for (final c in cols)
                                      DataColumn(
                                        label: Text(
                                          c,
                                          style: AppTypography.labelSmall
                                              .copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ),
                                  ],
                                  rows: [
                                    for (final r in regs)
                                      DataRow(
                                        cells: [
                                          for (final v in _valoresFila(
                                            Map<String, dynamic>.from(r),
                                          ))
                                            DataCell(
                                              Text(
                                                v,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdvertenciaCalidad extends StatelessWidget {
  const _AdvertenciaCalidad({
    required this.ventasSinInformacion,
    required this.montoSinInformacion,
    required this.ventasCostoRealCero,
    required this.montoCostoRealCero,
    required this.ncSinMadreCantidad,
    required this.ncSinMadreMonto,
    required this.productosSoloDetalle,
  });

  final int ventasSinInformacion;
  final double montoSinInformacion;
  final int ventasCostoRealCero;
  final double montoCostoRealCero;
  final int ncSinMadreCantidad;
  final double ncSinMadreMonto;
  final bool productosSoloDetalle;

  @override
  Widget build(BuildContext context) {
    final lineas = <String>[
      if (productosSoloDetalle)
        '• Listado parcial: solo incluye productos con línea de detalle; '
            'las facturas sin detalle y las notas de crédito sin línea de '
            'producto no se reparten por producto.',
      if (ventasSinInformacion > 0)
        '• $ventasSinInformacion venta(s) sin información de costo: '
            '${formatRd(montoSinInformacion)}. No tiene línea de producto '
            'ni salida en kardex; no se estimó un costo.',
      if (ventasCostoRealCero > 0)
        '• $ventasCostoRealCero venta(s) con costo registrado en cero: '
            '${formatRd(montoCostoRealCero)}. Revisar compra, precio de '
            'producto o movimiento de inventario.',
      if (ncSinMadreCantidad > 0)
        '• $ncSinMadreCantidad nota(s) de crédito sin factura madre '
            'válida: ${formatRd(ncSinMadreMonto)}. No se deduce de las '
            'ventas ni de la ganancia operativa.',
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.warning,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Advertencia de consistencia',
                style: AppTypography.labelLarge.copyWith(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final linea in lineas)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                linea,
                style: AppTypography.bodySmall.copyWith(
                  color: const Color(0xFF92400E),
                  height: 1.35,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ResumenCards extends ConsumerWidget {
  const _ResumenCards({required this.data, required this.tipo});
  final Map<String, dynamic> data;
  final String tipo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = (data['total'] as num?)?.toDouble() ?? 0;
    final cant = (data['cantidad'] as num?)?.toInt() ?? 0;
    final costo = (data['costo'] as num?)?.toDouble();
    final ganancia = (data['ganancia'] as num?)?.toDouble();
    final gastos = (data['gastos'] as num?)?.toDouble();
    final gananciaNeta = (data['gananciaNeta'] as num?)?.toDouble();
    final itbis = (data['itbis'] as num?)?.toDouble();
    final sinInformacion = (data['ventasSinInformacion'] as num?)?.toInt() ?? 0;
    final montoSinInformacion =
        (data['montoSinInformacion'] as num?)?.toDouble() ?? 0.0;
    final costoRealCero = (data['ventasCostoRealCero'] as num?)?.toInt() ?? 0;
    final montoCostoRealCero =
        (data['montoCostoRealCero'] as num?)?.toDouble() ?? 0.0;
    final ncCantidad =
        (data['notasCreditoSinValidarCantidad'] as num?)?.toInt() ?? 0;
    final ncMonto = (data['notasCreditoSinValidar'] as num?)?.toDouble() ?? 0.0;
    final soloDetalle = data['productosSoloDetalle'] == true;
    final mostrarAdvertencia =
        (tipo == 'ventas' || tipo == 'utilidades' || tipo == 'productos') &&
        (sinInformacion > 0 ||
            costoRealCero > 0 ||
            ncCantidad > 0 ||
            soloDetalle);
    final verMargenes =
        ref.watch(sesionProvider)?.puede(Permiso.comercialMargenesVer) ?? false;
    final items = <(String, String, Color)>[
      ('Registros', '$cant', Theme.of(context).colorScheme.primary),
      ('Total', formatRd(total), AppColors.success),
      if (verMargenes && costo != null)
        ('Costo productos', formatRd(costo), AppColors.textSecondary),
      if (verMargenes && ganancia != null)
        ('G. bruta', formatRd(ganancia), AppColors.warning),
      if (gastos != null) ('Gastos', formatRd(gastos), AppColors.error),
      if (verMargenes && gananciaNeta != null)
        ('G. neta', formatRd(gananciaNeta), const Color(0xFF0EA5E9)),
      if (itbis != null)
        (FiscalUiLabels.impuesto, formatRd(itbis), AppColors.info),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mostrarAdvertencia) ...[
          _AdvertenciaCalidad(
            ventasSinInformacion: sinInformacion,
            montoSinInformacion: montoSinInformacion,
            ventasCostoRealCero: costoRealCero,
            montoCostoRealCero: montoCostoRealCero,
            ncSinMadreCantidad: ncCantidad,
            ncSinMadreMonto: ncMonto,
            productosSoloDetalle: soloDetalle,
          ),
          const SizedBox(height: 10),
        ],
        LayoutBuilder(
          builder: (context, c) {
            const gap = 10.0;
            final narrow = c.maxWidth < 600;
            final cols = narrow ? 2 : (items.length <= 4 ? items.length : 3);
            final w = (c.maxWidth - gap * (cols - 1)) / cols;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final it in items)
                  SizedBox(
                    width: w,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: it.$3.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: it.$3.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            it.$1,
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            it.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyLarge.copyWith(
                              fontWeight: FontWeight.w800,
                              color: it.$3,
                              fontSize: narrow ? 16 : 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
