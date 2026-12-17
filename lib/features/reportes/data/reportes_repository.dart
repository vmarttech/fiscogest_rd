import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/features/reportes/domain/kpi_models.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_service.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_gates.dart';
import 'package:intl/intl.dart';

/// Reportes económicos confiables.
///
/// Venta realizada (cierre por caja): solo `facturado`.
/// No cuentan borrador, cotizado, enCredito, aprobado ni anulado.
///
/// Ajustes sobre esa base:
///  * Notas de crédito B04 (notas_credito_table) sobre facturas facturadas:
///    reducen cobrado, base, ITBIS y (si cubren la factura) el COGS.
///  * Devoluciones válidas (devoluciones_table, estado registrada/procesada,
///    afecta_caja = 1): reducen cobrado, base e ITBIS; el costo revertido se
///    toma de devoluciones_detalle_table con afecta_inventario = 1.
///  * Cobros de CXC (cobros_table) NO son venta: se exponen en un reporte
///    informativo de caja; el documento original no se reconoce hasta facturarse.
///
/// COGS = costo_promedio, respaldo precio_compra. Márgenes sobre la base sin ITBIS.
/// Planes sin módulo fiscal: 606/607 en cero con aviso.
class ReportesRepository {
  ReportesRepository(this._db);
  final AppDatabase _db;

  static const _estadosVentaRealizada = "('facturado')";
  static const _estadosCompraValida =
      "('registrada','confirmada','recibida','pagada','vencida')";
  static const _estadosDevValidos = "('registrada','procesada')";

  LicenciaGates? _gatesCache;

  Future<LicenciaGates> _gates() async {
    if (_gatesCache != null) return _gatesCache!;
    try {
      final lic = await LicenciaService(_db).obtenerActual();
      return _gatesCache = LicenciaGates(lic);
    } catch (_) {
      return _gatesCache = const LicenciaGates(null);
    }
  }

  Future<bool> get _fiscalHabilitado async => (await _gates()).permiteFiscal;

  Future<DateTime> _aplicarVentanaLicencia(DateTime desde) async {
    final dias = (await _gates()).diasHistoricoReportes;
    if (dias == null) return desde;
    final min = DateTime.now().subtract(Duration(days: dias));
    return desde.isBefore(min) ? min : desde;
  }

  double _noNeg(double v) => v < 0 ? 0.0 : v;

  String _fmtFechaRepo(dynamic raw) {
    if (raw == null) return '';
    if (raw is DateTime) {
      return '${raw.day.toString().padLeft(2, '0')}/${raw.month.toString().padLeft(2, '0')}/${raw.year}';
    }
    if (raw is num) {
      var n = raw.toInt();
      if (n > 1000000000 && n < 100000000000) n *= 1000;
      if (n > 100000000000) {
        final d = DateTime.fromMillisecondsSinceEpoch(n);
        return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      }
    }
    final s = raw.toString();
    try {
      final d = DateTime.parse(s);
      return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    } catch (_) {
      return s;
    }
  }

  /// Ajuste por notas de crédito B04 válidas (sobre facturas facturadas).
  Future<({double cobrado, double base, double itbis, double cogs})>
  _netoNotasCredito(
    DateTime desde,
    DateTime hasta, {
    bool buscarPorNcf = false,
  }) async {
    final joinMadre = buscarPorNcf
        ? '''
      JOIN (
        SELECT n.id AS nc_id, MIN(v.id) AS parent_id
        FROM notas_credito_table n
        JOIN ventas_table v
          ON v.id = n.venta_id_origen
          OR v.numero_factura = n.ncf_factura_origen
        WHERE lower(v.estado_documento) = 'facturado'
        GROUP BY n.id
      ) m ON m.nc_id = n.id
      JOIN ventas_table v ON v.id = m.parent_id
      '''
        : '''
      JOIN ventas_table v ON v.id = n.venta_id_origen
      ''';

    final rows = await _db
        .customSelect(
          '''
      SELECT
        COALESCE(SUM(n.monto), 0.0) AS cobrado,
        COALESCE(SUM(
          n.monto * (COALESCE(v.monto_subtotal, 0.0) - COALESCE(v.descuento_global, 0.0))
          / NULLIF(v.monto_total, 0.0)
        ), 0.0) AS base
      FROM notas_credito_table n
      $joinMadre
      WHERE n.creado_en >= ? AND n.creado_en < ?
        AND lower(v.estado_documento) = 'facturado'
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {_db.notasCreditoTable, _db.ventasTable},
        )
        .get();

    double cobrado = 0, base = 0;
    if (rows.isNotEmpty) {
      cobrado = (rows.first.data['cobrado'] as num?)?.toDouble() ?? 0;
      base = (rows.first.data['base'] as num?)?.toDouble() ?? 0;
    }

    /// Solo NC que cubren la factura completa revierten todo el COGS origen.
    final cogsRows = await _db
        .customSelect(
          '''
      SELECT COALESCE(SUM(
        d.cantidad * COALESCE(NULLIF(p.costo_promedio, 0.0), p.precio_compra, 0.0)
        * (n.monto / NULLIF(v.monto_total, 0.0))
      ), 0.0) AS cogs
      FROM notas_credito_table n
      JOIN ventas_table v ON v.id = n.venta_id_origen
      JOIN ventas_detalle_table d ON d.venta_id = v.id
      LEFT JOIN productos_table p ON p.id = d.producto_id
      WHERE n.creado_en >= ? AND n.creado_en < ?
        AND lower(v.estado_documento) = 'facturado'
        AND v.monto_total > 0
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {
            _db.notasCreditoTable,
            _db.ventasTable,
            _db.ventasDetalleTable,
            _db.productosTable,
          },
        )
        .get();
    final cogs = (cogsRows.isEmpty
        ? 0.0
        : (cogsRows.first.data['cogs'] as num?)?.toDouble() ?? 0.0);

    return (
      cobrado: _noNeg(cobrado),
      base: _noNeg(base),
      itbis: _noNeg(cobrado - base),
      cogs: _noNeg(cogs),
    );
  }

  /// Ajuste por devoluciones registradas/procesadas que afectan caja.
  Future<({double cobrado, double base, double itbis, double cogs})>
  _netoDevoluciones(DateTime desde, DateTime hasta) async {
    final rows = await _db
        .customSelect(
          '''
      SELECT
        COALESCE(SUM(d.monto_devuelto), 0.0) AS cobrado,
        COALESCE(SUM(
          d.monto_devuelto * (COALESCE(v.monto_subtotal, 0.0) - COALESCE(v.descuento_global, 0.0))
          / NULLIF(v.monto_total, 0.0)
        ), 0.0) AS base
      FROM devoluciones_table d
      JOIN ventas_table v ON v.id = d.venta_id
      WHERE d.fecha >= ? AND d.fecha < ?
        AND lower(v.estado_documento) = 'facturado'
        AND lower(d.estado) IN $_estadosDevValidos
        AND d.afecta_caja = 1
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {_db.devolucionesTable, _db.ventasTable},
        )
        .get();

    double cobrado = 0, base = 0;
    if (rows.isNotEmpty) {
      cobrado = (rows.first.data['cobrado'] as num?)?.toDouble() ?? 0;
      base = (rows.first.data['base'] as num?)?.toDouble() ?? 0;
    }

    final cogsRows = await _db
        .customSelect(
          '''
      SELECT COALESCE(SUM(
        dd.cantidad * COALESCE(NULLIF(p.costo_promedio, 0.0), p.precio_compra, 0.0)
      ), 0.0) AS cogs
      FROM devoluciones_detalle_table dd
      JOIN devoluciones_table d ON d.id = dd.devolucion_id
      LEFT JOIN productos_table p ON p.id = dd.producto_id
      WHERE d.fecha >= ? AND d.fecha < ?
        AND lower(d.estado) IN $_estadosDevValidos
        AND d.afecta_inventario = 1
        AND d.afecta_caja = 1
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {
            _db.devolucionesDetalleTable,
            _db.devolucionesTable,
            _db.productosTable,
          },
        )
        .get();
    final cogs = (cogsRows.isEmpty
        ? 0.0
        : (cogsRows.first.data['cogs'] as num?)?.toDouble() ?? 0.0);

    return (
      cobrado: _noNeg(cobrado),
      base: _noNeg(base),
      itbis: _noNeg(cobrado - base),
      cogs: _noNeg(cogs),
    );
  }

  Future<DashboardSnapshot> cargarDashboard() async {
    final now = DateTime.now();
    final inicioHoy = DateTime(now.year, now.month, now.day);
    final finHoy = inicioHoy.add(const Duration(days: 1));
    var inicioSem = inicioHoy.subtract(Duration(days: now.weekday - 1));
    var inicioMes = DateTime(now.year, now.month, 1);
    var inicioAnio = DateTime(now.year, 1, 1);

    inicioSem = await _aplicarVentanaLicencia(inicioSem);
    inicioMes = await _aplicarVentanaLicencia(inicioMes);
    inicioAnio = await _aplicarVentanaLicencia(inicioAnio);

    final hoy = await _kpiRango(
      inicioHoy,
      finHoy,
      inicioHoy.subtract(const Duration(days: 1)),
      inicioHoy,
    );
    final semana = await _kpiRango(
      inicioSem,
      finHoy,
      inicioSem.subtract(const Duration(days: 7)),
      inicioSem,
    );
    final mes = await _kpiRango(
      inicioMes,
      finHoy,
      DateTime(now.year, now.month - 1, 1),
      inicioMes,
    );
    final anio = await _kpiRango(
      inicioAnio,
      finHoy,
      DateTime(now.year - 1, 1, 1),
      inicioAnio,
    );

    final serie = await _serieDiaria(
      inicioHoy.subtract(const Duration(days: 29)),
      finHoy,
    );
    final pagos = await _porFormaPago(inicioMes, finHoy);
    final top = await _topProductos(inicioMes, finHoy, 5);

    return DashboardSnapshot(
      hoy: hoy,
      semana: semana,
      mes: mes,
      anio: anio,
      serie30Dias: serie,
      porFormaPago: pagos,
      topProductos: top,
    );
  }

  Future<KpiPeriodo> _kpiRango(
    DateTime desde,
    DateTime hasta,
    DateTime desdeAnt,
    DateTime hastaAnt,
  ) async {
    final actual = await _agregado(desde, hasta);
    final ant = await _agregado(desdeAnt, hastaAnt);
    final gastos = await _sumGastos(desde, hasta);
    final gastosAnt = await _sumGastos(desdeAnt, hastaAnt);
    final gananciaBrutaActual = actual.$2 - actual.$4;
    final gananciaBrutaAnt = ant.$2 - ant.$4;
    return KpiPeriodo(
      ventas: actual.$1,
      baseVenta: actual.$2,
      numFacturas: actual.$3,
      ganancia: gananciaBrutaActual,
      ventasAnterior: ant.$1,
      baseVentaAnterior: ant.$2,
      gananciaAnterior: gananciaBrutaAnt,
      gastos: gastos,
      gastosAnterior: gastosAnt,
    );
  }

  Future<double> _sumGastos(DateTime desde, DateTime hasta) async {
    try {
      final rows = await _db
          .customSelect(
            '''
        SELECT COALESCE(SUM(monto), 0.0) AS total
        FROM gastos_table
        WHERE fecha >= ? AND fecha < ?
        ''',
            variables: [
              Variable.withDateTime(desde),
              Variable.withDateTime(hasta),
            ],
            readsFrom: {_db.gastosTable},
          )
          .get();
      if (rows.isEmpty) return 0.0;
      return (rows.first.data['total'] as num?)?.toDouble() ?? 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  /// Tupla neta: (cobrado, baseSinITBIS, numFacturas, costoCOGS, itbis,
  /// montoAjustesVentas, cogsAjustado).
  Future<(double, double, int, double, double, double, double)> _agregado(
    DateTime desde,
    DateTime hasta,
  ) async {
    final rows = await _db
        .customSelect(
          '''
      WITH ventas_unicas AS (
        SELECT v.*,
               ROW_NUMBER() OVER (
                 PARTITION BY
                   COALESCE(NULLIF(v.numero_factura, ''),
                            NULLIF(v.numero_cotizacion, ''), CAST(v.id AS TEXT)),
                   v.monto_total, v.fecha_registro
                 ORDER BY v.id
               ) AS fila_repetida
        FROM ventas_table v
        WHERE v.fecha_registro >= ? AND v.fecha_registro < ?
          AND lower(v.estado_documento) IN $_estadosVentaRealizada
      ),
      kardex_salidas AS (
        SELECT documento_referencia,
               COALESCE(SUM(total_movimiento), 0.0) AS costo
        FROM kardex_table
        WHERE tipo_movimiento = 'salida'
        GROUP BY documento_referencia
      )
      SELECT
        COALESCE(SUM(v.monto_total), 0.0) AS cobrado,
        COALESCE(SUM(COALESCE(v.monto_subtotal, 0.0)
                     - COALESCE(v.descuento_global, 0.0)), 0.0) AS base_venta,
        COUNT(*) AS n,
        COALESCE(SUM(v.itbis), 0.0) AS itbis,
        COALESCE(SUM(
           CASE
             WHEN EXISTS (
               SELECT 1 FROM ventas_detalle_table d WHERE d.venta_id = v.id
             )
             THEN (
               SELECT COALESCE(
          SUM(
            d.cantidad * COALESCE(
              NULLIF(p.costo_promedio, 0.0),
              p.precio_compra,
              0.0
            )
          ),
          0.0
        )
        FROM ventas_detalle_table d
               LEFT JOIN productos_table p ON p.id = d.producto_id
               WHERE d.venta_id = v.id
             )
             ELSE COALESCE(k.costo, 0.0)
           END
         ), 0.0) AS costo
      FROM ventas_unicas v
      LEFT JOIN kardex_salidas k
        ON (
             (v.numero_factura IS NOT NULL
                AND v.numero_factura <> ''
                AND k.documento_referencia LIKE '%' || v.numero_factura || '%')
             OR
             (v.numero_cotizacion IS NOT NULL
                AND v.numero_cotizacion <> ''
                AND k.documento_referencia LIKE '%' || v.numero_cotizacion || '%')
           )
      WHERE v.fila_repetida = 1
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {
            _db.ventasTable,
            _db.ventasDetalleTable,
            _db.productosTable,
            _db.kardexTable,
          },
        )
        .get();

    double cobrado = 0, base = 0, itbis = 0, costo = 0;
    int n = 0;
    if (rows.isNotEmpty) {
      final r = rows.first;
      cobrado = (r.data['cobrado'] as num?)?.toDouble() ?? 0.0;
      base = (r.data['base_venta'] as num?)?.toDouble() ?? 0.0;
      n = (r.data['n'] as num?)?.toInt() ?? 0;
      itbis = (r.data['itbis'] as num?)?.toDouble() ?? 0.0;
      costo = (r.data['costo'] as num?)?.toDouble() ?? 0.0;
    }

    final nc = await _netoNotasCredito(desde, hasta, buscarPorNcf: true);
    final dev = await _netoDevoluciones(desde, hasta);

    final ajusteVentas = nc.cobrado + dev.cobrado;
    final ajusteCogs = nc.cogs + dev.cogs;

    return (
      _noNeg(cobrado - ajusteVentas),
      _noNeg(base - nc.base - dev.base),
      n,
      _noNeg(costo - ajusteCogs),
      _noNeg(itbis - nc.itbis - dev.itbis),
      _noNeg(ajusteVentas),
      _noNeg(ajusteCogs),
    );
  }

  Future<Map<String, dynamic>> _coberturaCosto(
    DateTime desde,
    DateTime hasta,
  ) async {
    Map<String, dynamic> zeros() => const {
      'sinCosto': 0,
      'montoSinCosto': 0.0,
      'sinInformacion': 0,
      'montoSinInformacion': 0.0,
      'costoRealCero': 0,
      'montoCostoRealCero': 0.0,
    };

    try {
      final rows = await _db
          .customSelect(
            '''
        WITH ranked AS (
          SELECT v.*, ROW_NUMBER() OVER (
            PARTITION BY
              COALESCE(NULLIF(v.numero_factura, ''),
                       NULLIF(v.numero_cotizacion, ''), CAST(v.id AS TEXT)),
              v.monto_total, v.fecha_registro
            ORDER BY v.id
          ) AS rn
          FROM ventas_table v
          WHERE v.fecha_registro >= ? AND v.fecha_registro < ?
            AND lower(v.estado_documento) IN $_estadosVentaRealizada
        ), det AS (
          SELECT d.venta_id,
                 COALESCE(SUM(
                   d.cantidad * COALESCE(
                     NULLIF(p.costo_promedio, 0.0), p.precio_compra, 0.0)
                 ), 0.0) AS costo
          FROM ventas_detalle_table d
          LEFT JOIN productos_table p ON p.id = d.producto_id
          GROUP BY d.venta_id
        ), kar AS (
          SELECT documento_referencia,
                 COALESCE(SUM(total_movimiento), 0.0) AS costo
          FROM kardex_table
          WHERE tipo_movimiento = 'salida'
          GROUP BY documento_referencia
        )
        SELECT COUNT(*) AS n,
               COALESCE(SUM(
                 CASE
                   WHEN d.venta_id IS NULL
                    AND kar.documento_referencia IS NULL
                   THEN 1 ELSE 0
                 END
               ), 0) AS sin_informacion,
               COALESCE(SUM(
                 CASE
                   WHEN d.venta_id IS NULL
                    AND kar.documento_referencia IS NULL
                   THEN v.monto_total ELSE 0.0
                 END
               ), 0.0) AS monto_sin_informacion,
               COALESCE(SUM(
                 CASE
                   WHEN (d.venta_id IS NOT NULL
                         OR kar.documento_referencia IS NOT NULL)
                    AND COALESCE(d.costo, 0.0) <= 0.0
                    AND COALESCE(kar.costo, 0.0) <= 0.0
                   THEN 1 ELSE 0
                 END
               ), 0) AS costo_real_cero,
               COALESCE(SUM(
                 CASE
                   WHEN (d.venta_id IS NOT NULL
                         OR kar.documento_referencia IS NOT NULL)
                    AND COALESCE(d.costo, 0.0) <= 0.0
                    AND COALESCE(kar.costo, 0.0) <= 0.0
                   THEN v.monto_total ELSE 0.0
                 END
               ), 0.0) AS monto_costo_real_cero
        FROM ranked v
        LEFT JOIN det d ON d.venta_id = v.id
        LEFT JOIN kar ON (
          (v.numero_factura IS NOT NULL AND v.numero_factura <> ''
            AND kar.documento_referencia LIKE '%' || v.numero_factura || '%')
          OR (v.numero_cotizacion IS NOT NULL AND v.numero_cotizacion <> ''
            AND kar.documento_referencia LIKE '%' || v.numero_cotizacion || '%')
        )
        WHERE v.rn = 1
        ''',
            variables: [
              Variable.withDateTime(desde),
              Variable.withDateTime(hasta),
            ],
            readsFrom: {
              _db.ventasTable,
              _db.ventasDetalleTable,
              _db.productosTable,
              _db.kardexTable,
            },
          )
          .get();

      if (rows.isEmpty) return zeros();

      final r = rows.first.data;
      final sinInformacion = (r['sin_informacion'] as num?)?.toInt() ?? 0;
      final montoSinInformacion =
          (r['monto_sin_informacion'] as num?)?.toDouble() ?? 0.0;
      final costoRealCero = (r['costo_real_cero'] as num?)?.toInt() ?? 0;
      final montoCostoRealCero =
          (r['monto_costo_real_cero'] as num?)?.toDouble() ?? 0.0;

      return {
        'sinCosto': sinInformacion + costoRealCero,
        'montoSinCosto': montoSinInformacion + montoCostoRealCero,
        'sinInformacion': sinInformacion,
        'montoSinInformacion': montoSinInformacion,
        'costoRealCero': costoRealCero,
        'montoCostoRealCero': montoCostoRealCero,
      };
    } catch (_) {
      return zeros();
    }
  }

  Future<Map<String, dynamic>> _ncSinMadreValida(
    DateTime desde,
    DateTime hasta,
  ) async {
    try {
      final rows = await _db
          .customSelect(
            '''
        SELECT COUNT(*) AS n,
               COALESCE(SUM(COALESCE(n.monto, 0.0)), 0.0) AS monto
        FROM notas_credito_table n
        WHERE n.creado_en >= ? AND n.creado_en < ?
          AND NOT EXISTS (
            SELECT 1 FROM ventas_table v
            WHERE lower(v.estado_documento) = 'facturado'
              AND (v.id = n.venta_id_origen
                   OR v.numero_factura = n.ncf_factura_origen)
          )
        ''',
            variables: [
              Variable.withDateTime(desde),
              Variable.withDateTime(hasta),
            ],
            readsFrom: {_db.notasCreditoTable, _db.ventasTable},
          )
          .get();
      if (rows.isEmpty) return {'cantidad': 0, 'monto': 0.0};
      final r = rows.first.data;
      return {
        'cantidad': (r['n'] as num?)?.toInt() ?? 0,
        'monto': (r['monto'] as num?)?.toDouble() ?? 0.0,
      };
    } catch (_) {
      return {'cantidad': 0, 'monto': 0.0};
    }
  }

  Future<List<SeriePunto>> _serieDiaria(DateTime desde, DateTime hasta) async {
    final rows = await _db
        .customSelect(
          '''
      WITH ventas_unicas AS (
        SELECT v.*,
               ROW_NUMBER() OVER (
                 PARTITION BY
                   COALESCE(NULLIF(v.numero_factura, ''),
                            NULLIF(v.numero_cotizacion, ''), CAST(v.id AS TEXT)),
                   v.monto_total, v.fecha_registro
                 ORDER BY v.id
               ) AS fila_repetida
        FROM ventas_table v
        WHERE v.fecha_registro >= ? AND v.fecha_registro < ?
          AND lower(v.estado_documento) IN $_estadosVentaRealizada
      ), costos_detalle AS (
        SELECT d.venta_id,
               COALESCE(SUM(
                 d.cantidad * COALESCE(
                   NULLIF(p.costo_promedio, 0.0), p.precio_compra, 0.0
                 )
               ), 0.0) AS costo
        FROM ventas_detalle_table d
        LEFT JOIN productos_table p ON p.id = d.producto_id
        GROUP BY d.venta_id
      )
      SELECT date(v.fecha_registro, 'unixepoch', 'localtime') AS dia,
             COALESCE(SUM(v.monto_total), 0.0) AS total,
             COALESCE(SUM(
               COALESCE(v.monto_subtotal, 0.0)
               - COALESCE(v.descuento_global, 0.0)
             ), 0.0) AS base,
             COALESCE(SUM(
               CASE WHEN d.venta_id IS NOT NULL THEN d.costo
                    ELSE COALESCE((
                      SELECT SUM(k.total_movimiento)
                      FROM kardex_table k
                      WHERE k.tipo_movimiento = 'salida'
                        AND (
                          (v.numero_factura IS NOT NULL
                            AND v.numero_factura <> ''
                            AND k.documento_referencia LIKE '%' || v.numero_factura || '%')
                          OR
                          (v.numero_cotizacion IS NOT NULL
                            AND v.numero_cotizacion <> ''
                            AND k.documento_referencia LIKE '%' || v.numero_cotizacion || '%')
                        )
                    ), 0.0)
               END
             ), 0.0) AS costo
      FROM ventas_unicas v
      LEFT JOIN costos_detalle d ON d.venta_id = v.id
      WHERE v.fila_repetida = 1
      GROUP BY dia
      ORDER BY dia
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {
            _db.ventasTable,
            _db.ventasDetalleTable,
            _db.productosTable,
            _db.kardexTable,
          },
        )
        .get();

    final map = <String, ({double total, double? margenPct})>{};
    for (final r in rows) {
      final dia = r.data['dia']?.toString() ?? '';
      final base = (r.data['base'] as num?)?.toDouble() ?? 0.0;
      final costo = (r.data['costo'] as num?)?.toDouble() ?? 0.0;
      map[dia] = (
        total: (r.data['total'] as num?)?.toDouble() ?? 0.0,
        margenPct: base > 0 ? ((base - costo) / base) * 100 : null,
      );
    }

    final out = <SeriePunto>[];
    final fmt = DateFormat('d/M');
    for (var i = 0; i < 30; i++) {
      final d = DateTime(
        desde.year,
        desde.month,
        desde.day,
      ).add(Duration(days: i));
      if (d.isAfter(hasta) || d.isAtSameMomentAs(hasta)) break;
      final key =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      final dato = map[key];
      out.add(
        SeriePunto(
          fmt.format(d),
          dato?.total ?? 0.0,
          fecha: d,
          margenPct: dato?.margenPct,
        ),
      );
    }
    return out;
  }

  Future<Map<String, double>> _porFormaPago(
    DateTime desde,
    DateTime hasta,
  ) async {
    final rows = await _db
        .customSelect(
          '''
      SELECT COALESCE(v.forma_pago, 'Otro') AS fp,
             COALESCE(SUM(v.monto_total), 0.0) AS total
      FROM ventas_table v
      WHERE v.fecha_registro >= ? AND v.fecha_registro < ?
        AND lower(v.estado_documento) IN $_estadosVentaRealizada
      GROUP BY fp
      ORDER BY total DESC
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {_db.ventasTable},
        )
        .get();

    final m = <String, double>{};
    for (final r in rows) {
      m[r.data['fp']?.toString() ?? 'Otro'] =
          (r.data['total'] as num?)?.toDouble() ?? 0.0;
    }
    return m;
  }

  Future<List<TopProducto>> _topProductos(
    DateTime desde,
    DateTime hasta,
    int limit,
  ) async {
    final rows = await _db
        .customSelect(
          '''
      SELECT COALESCE(
               NULLIF(TRIM(p.nombre), ''),
               'Producto #' || CAST(d.producto_id AS TEXT)
             ) AS nombre,
             COALESCE(SUM(d.cantidad), 0.0) AS cant,
             COALESCE(SUM(
               CASE
                 WHEN d.subtotal IS NOT NULL AND d.subtotal > 0 THEN d.subtotal
                 ELSE d.cantidad * d.precio_unitario
               END
             ), 0.0) AS monto,
             COALESCE(SUM(
               d.cantidad * COALESCE(
                 NULLIF(p.costo_promedio, 0.0),
                 p.precio_compra, 0.0)
             ), 0.0) AS costo
      FROM ventas_detalle_table d
      INNER JOIN ventas_table v ON v.id = d.venta_id
      LEFT JOIN productos_table p ON p.id = d.producto_id
      WHERE v.fecha_registro >= ? AND v.fecha_registro < ?
        AND lower(v.estado_documento) IN $_estadosVentaRealizada
        AND d.producto_id IS NOT NULL
        AND d.producto_id > 0
      GROUP BY d.producto_id
      HAVING monto > 0
      ORDER BY monto DESC
      LIMIT ?
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
            Variable.withInt(limit),
          ],
          readsFrom: {
            _db.ventasTable,
            _db.ventasDetalleTable,
            _db.productosTable,
          },
        )
        .get();

    return rows
        .map(
          (r) => TopProducto(
            nombre: r.data['nombre']?.toString() ?? 'Producto',
            cantidad: (r.data['cant'] as num?)?.toDouble() ?? 0.0,
            monto: (r.data['monto'] as num?)?.toDouble() ?? 0.0,
            costo: (r.data['costo'] as num?)?.toDouble() ?? 0.0,
          ),
        )
        .toList();
  }

  Future<Map<String, dynamic>> reporteVentas(
    DateTime desde,
    DateTime hasta,
  ) async {
    desde = await _aplicarVentanaLicencia(desde);
    final rows = await _db
        .customSelect(
          '''
      SELECT v.id, v.fecha_registro AS fecha, v.nombre_cliente, v.numero_factura,
             v.numero_cotizacion, v.monto_total, v.itbis, v.monto_subtotal,
             v.descuento_global, v.forma_pago, v.estado_documento
      FROM ventas_table v
      WHERE v.fecha_registro >= ? AND v.fecha_registro < ?
        AND lower(v.estado_documento) IN $_estadosVentaRealizada
      ORDER BY v.fecha_registro DESC
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {_db.ventasTable},
        )
        .get();

    double bruto = 0, descuento = 0;
    final registros = <Map<String, dynamic>>[];
    final seenIds = <int>{};
    final seenDoc = <String>{};
    for (final r in rows) {
      final id = (r.data['id'] as num?)?.toInt();
      if (id != null && !seenIds.add(id)) continue;
      final m = (r.data['monto_total'] as num?)?.toDouble() ?? 0.0;
      final d = (r.data['descuento_global'] as num?)?.toDouble() ?? 0.0;
      final ncf = (r.data['numero_factura']?.toString() ?? '').trim();
      final cot = (r.data['numero_cotizacion']?.toString() ?? '').trim();
      final doc = ncf.isNotEmpty ? ncf : cot;
      final key = '$doc|$m|${r.data['fecha']}';
      if (doc.isNotEmpty && !seenDoc.add(key)) continue;
      bruto += m;
      descuento += d;
      registros.add({
        'id': r.data['id'],
        'fecha': _fmtFechaRepo(r.data['fecha']),
        'cliente': r.data['nombre_cliente']?.toString() ?? 'Consumidor Final',
        'documento': doc,
        'total': m,
        'itbis': (r.data['itbis'] as num?)?.toDouble() ?? 0.0,
        'descuento': d,
        'formaPago': r.data['forma_pago']?.toString() ?? '',
        'estado': r.data['estado_documento']?.toString() ?? '',
      });
    }

    final agregado = await _agregado(desde, hasta);
    final nc = await _netoNotasCredito(desde, hasta, buscarPorNcf: true);
    final dev = await _netoDevoluciones(desde, hasta);
    final gastos = await _sumGastos(desde, hasta);
    final cobertura = await _coberturaCosto(desde, hasta);
    final ncHuerfanas = await _ncSinMadreValida(desde, hasta);
    final base = agregado.$2;
    final costo = agregado.$4;
    final gananciaBruta = base - costo;

    return {
      'titulo': 'Ventas',
      'bruto': bruto,
      'total': agregado.$1,
      'base': base,
      'descuento': descuento,
      'notasCredito': nc.cobrado,
      'devoluciones': dev.cobrado,
      'costo': costo,
      'ganancia': gananciaBruta,
      'gastos': gastos,
      'gananciaNeta': gananciaBruta - gastos,
      'itbis': agregado.$5,
      'ventasSinCosto': cobertura['sinCosto'],
      'montoSinCosto': cobertura['montoSinCosto'],
      'ventasSinInformacion': cobertura['sinInformacion'],
      'montoSinInformacion': cobertura['montoSinInformacion'],
      'ventasCostoRealCero': cobertura['costoRealCero'],
      'montoCostoRealCero': cobertura['montoCostoRealCero'],
      'notasCreditoSinValidar': ncHuerfanas['monto'],
      'notasCreditoSinValidarCantidad': ncHuerfanas['cantidad'],
      'cantidad': registros.length,
      'registros': registros,
      'columnas': ['Fecha', 'Cliente', 'Documento', 'Total', 'Forma pago'],
    };
  }

  Future<Map<String, dynamic>> reporteCompras(
    DateTime desde,
    DateTime hasta,
  ) async {
    desde = await _aplicarVentanaLicencia(desde);
    final rows = await _db
        .customSelect(
          '''
      WITH compras_unicas AS (
        SELECT c.*,
               ROW_NUMBER() OVER (
                 PARTITION BY c.proveedor_id, c.fecha_emision, c.creado_en,
                              CASE
                                WHEN lower(COALESCE(c.observaciones, ''))
                                     LIKE 'compra rápida%' THEN ''
                                ELSE c.numero_comprobante
                              END,
                              c.ncf, c.total_compra,
                              COALESCE(c.observaciones, '')
                 ORDER BY COALESCE(c.actualizado_en, c.creado_en) DESC, c.id DESC
               ) AS fila_repetida
        FROM compras_table c
        WHERE c.fecha_emision >= ? AND c.fecha_emision < ?
          AND lower(COALESCE(c.estado, '')) IN $_estadosCompraValida
      )
      SELECT c.id, c.fecha_emision, c.nombre_proveedor, c.numero_comprobante,
             c.ncf, c.subtotal_sin_impuestos, c.monto_descuento_global,
             c.monto_impuesto, c.total_compra, c.forma_pago, c.estado
      FROM compras_unicas c
      WHERE c.fila_repetida = 1
      ORDER BY c.fecha_emision DESC
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {_db.comprasTable},
        )
        .get();

    double total = 0, itbis = 0, base = 0;
    final registros = <Map<String, dynamic>>[];
    final seenIds = <int>{};
    for (final r in rows) {
      final id = (r.data['id'] as num?)?.toInt();
      if (id != null && !seenIds.add(id)) continue;
      final m = (r.data['total_compra'] as num?)?.toDouble() ?? 0.0;
      final i = (r.data['monto_impuesto'] as num?)?.toDouble() ?? 0.0;
      final b =
          ((r.data['subtotal_sin_impuestos'] as num?)?.toDouble() ?? 0.0) -
          ((r.data['monto_descuento_global'] as num?)?.toDouble() ?? 0.0);
      total += m;
      itbis += i;
      base += b;
      registros.add({
        'id': r.data['id'],
        'fecha': _fmtFechaRepo(r.data['fecha_emision']),
        'proveedor': r.data['nombre_proveedor']?.toString() ?? '',
        'documento': r.data['numero_comprobante']?.toString() ?? '',
        'ncf': r.data['ncf']?.toString() ?? '',
        'base': b,
        'total': m,
        'itbis': i,
        'formaPago': r.data['forma_pago']?.toString() ?? '',
        'estado': r.data['estado']?.toString() ?? '',
      });
    }
    return {
      'titulo': 'Compras',
      'total': total,
      'base': base,
      'itbis': itbis,
      'cantidad': registros.length,
      'registros': registros,
      'columnas': ['Fecha', 'Proveedor', 'Comprobante', 'NCF', 'Total'],
    };
  }

  Future<Map<String, dynamic>> reporteUtilidades(
    DateTime desde,
    DateTime hasta,
  ) async {
    desde = await _aplicarVentanaLicencia(desde);
    final actual = await _agregado(desde, hasta);
    final nc = await _netoNotasCredito(desde, hasta, buscarPorNcf: true);
    final dev = await _netoDevoluciones(desde, hasta);
    final cobrosCredito = await _cobrosCredito(desde, hasta);
    final gastos = await _sumGastos(desde, hasta);
    final cobertura = await _coberturaCosto(desde, hasta);
    final ncHuerfanas = await _ncSinMadreValida(desde, hasta);
    final top = await _topProductos(desde, hasta, 100);
    final cobrado = actual.$1;
    final base = actual.$2;
    final costo = actual.$4;
    final gananciaBruta = base - costo;
    final gananciaNeta = gananciaBruta - gastos;
    final listaGastos = await _listarGastosResumen(desde, hasta);

    final margenPct = base <= 0 ? 0.0 : (gananciaBruta / base) * 100.0;
    final margenNetoPct = base <= 0 ? 0.0 : (gananciaNeta / base) * 100.0;

    final regs = <Map<String, dynamic>>[
      ...top.map(
        (p) => {
          'nombre': p.nombre,
          'cantidad': p.cantidad,
          'monto': p.monto,
          'costo': p.costo,
          'ganancia': p.ganancia,
          'tipo': 'producto',
        },
      ),
      ...listaGastos,
      {
        'nombre': 'Cobros de crédito CXC (informativo; no es venta nueva)',
        'cantidad': cobrosCredito['cantidad'],
        'monto': cobrosCredito['total'],
        'tipo': 'cobro_credito',
      },
    ];

    return {
      'titulo': 'Utilidades',
      'total': cobrado,
      'base': base,
      'ganancia': gananciaBruta,
      'gastos': gastos,
      'gananciaNeta': gananciaNeta,
      'costo': costo,
      'numFacturas': actual.$3,
      'itbis': actual.$5,
      'notasCredito': nc.cobrado,
      'devoluciones': dev.cobrado,
      'cobrosCredito': cobrosCredito['total'],
      'ventasSinCosto': cobertura['sinCosto'],
      'montoSinCosto': cobertura['montoSinCosto'],
      'ventasSinInformacion': cobertura['sinInformacion'],
      'montoSinInformacion': cobertura['montoSinInformacion'],
      'ventasCostoRealCero': cobertura['costoRealCero'],
      'montoCostoRealCero': cobertura['montoCostoRealCero'],
      'notasCreditoSinValidar': ncHuerfanas['monto'],
      'notasCreditoSinValidarCantidad': ncHuerfanas['cantidad'],
      'margenPct': margenPct,
      'margenNetoPct': margenNetoPct,
      'registros': regs,
      'cantidad': regs.length,
      'columnas': ['Concepto', 'Cant./Cat.', 'Monto'],
    };
  }

  Future<List<Map<String, dynamic>>> _listarGastosResumen(
    DateTime desde,
    DateTime hasta,
  ) async {
    try {
      final rows = await _db
          .customSelect(
            '''
        SELECT categoria,
               COUNT(*) AS cant,
               COALESCE(SUM(monto), 0.0) AS monto
        FROM gastos_table
        WHERE fecha >= ? AND fecha < ?
        GROUP BY categoria
        ORDER BY monto DESC
        ''',
            variables: [
              Variable.withDateTime(desde),
              Variable.withDateTime(hasta),
            ],
            readsFrom: {_db.gastosTable},
          )
          .get();
      return rows
          .map(
            (r) => {
              'nombre': 'Gasto · ${r.data['categoria'] ?? 'General'}',
              'cantidad': (r.data['cant'] as num?)?.toDouble() ?? 0,
              'monto': (r.data['monto'] as num?)?.toDouble() ?? 0,
              'tipo': 'gasto',
            },
          )
          .toList();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  Future<Map<String, dynamic>> _cobrosCredito(
    DateTime desde,
    DateTime hasta,
  ) async {
    try {
      final rows = await _db
          .customSelect(
            '''
      SELECT c.id, c.fecha, c.monto_abonado, c.forma_pago, c.saldo_actual,
             cu.id AS cuenta_id, cu.venta_id, cu.cliente_id,
             cl.nombre AS cliente_nombre,
             v.nombre_cliente, v.numero_cotizacion, v.numero_factura
      FROM cobros_table c
      JOIN cuentas_cobrar_table cu ON cu.id = c.cuenta_cobrar_id
      LEFT JOIN clientes_table cl ON cl.id = cu.cliente_id
      LEFT JOIN ventas_table v ON v.id = cu.venta_id
      WHERE c.fecha >= ? AND c.fecha < ?
      ORDER BY c.fecha DESC
      ''',
            variables: [
              Variable.withDateTime(desde),
              Variable.withDateTime(hasta),
            ],
            readsFrom: {
              _db.cobrosTable,
              _db.cuentasCobrarTable,
              _db.clientesTable,
              _db.ventasTable,
            },
          )
          .get();

      double total = 0;
      final registros = <Map<String, dynamic>>[];
      for (final r in rows) {
        final m = (r.data['monto_abonado'] as num?)?.toDouble() ?? 0.0;
        total += m;
        registros.add({
          'id': r.data['id'],
          'fecha': _fmtFechaRepo(r.data['fecha']),
          'cuenta': 'CXC-${(r.data['cuenta_id'] as num?)?.toString() ?? ''}',
          'cliente':
              (r.data['cliente_nombre'] ??
                      r.data['nombre_cliente'] ??
                      'Cliente')
                  .toString(),
          'documento':
              (r.data['numero_factura']?.toString() ??
              r.data['numero_cotizacion']?.toString() ??
              ''),
          'total': m,
          'formaPago': r.data['forma_pago']?.toString() ?? '',
          'saldoActual': (r.data['saldo_actual'] as num?)?.toDouble() ?? 0.0,
        });
      }
      return {
        'total': total,
        'cantidad': registros.length,
        'registros': registros,
      };
    } catch (_) {
      return {
        'total': 0.0,
        'cantidad': 0,
        'registros': <Map<String, dynamic>>[],
      };
    }
  }

  Future<Map<String, dynamic>> reporteCobrosCredito(
    DateTime desde,
    DateTime hasta,
  ) async {
    desde = await _aplicarVentanaLicencia(desde);
    final data = await _cobrosCredito(desde, hasta);
    final registros = (data['registros'] as List).cast<Map<String, dynamic>>();
    return {
      'titulo': 'Cobros de crédito (CXC)',
      'total': data['total'],
      'cantidad': data['cantidad'],
      'registros': registros,
      'nota':
          'Los abonos de CXC son movimiento de caja; no suman como venta '
          'hasta que el documento se facture por caja.',
      'columnas': ['Fecha', 'Cuenta', 'Cliente', 'Documento', 'Total'],
    };
  }

  Future<Map<String, dynamic>> reporteProductos(
    DateTime desde,
    DateTime hasta,
  ) async {
    desde = await _aplicarVentanaLicencia(desde);
    final top = await _topProductos(desde, hasta, 200);
    final nc = await _netoNotasCredito(desde, hasta, buscarPorNcf: true);
    final dev = await _netoDevoluciones(desde, hasta);
    final cobertura = await _coberturaCosto(desde, hasta);

    double total = 0, costo = 0;
    for (final p in top) {
      total += p.monto;
      costo += p.costo;
    }

    final ajustes = <Map<String, dynamic>>[];
    if (nc.cobrado > 0) {
      ajustes.add({
        'nombre': 'Nota de crédito válida sin línea de producto asignable',
        'cantidad': 1,
        'monto': -nc.cobrado,
        'costo': -nc.cogs,
        'ganancia': -(nc.cobrado - nc.cogs),
        'tipo': 'nota_credito',
      });
    }
    if (dev.cobrado > 0) {
      ajustes.add({
        'nombre': 'Devolución válida sin línea de producto asignable',
        'cantidad': 1,
        'monto': -dev.cobrado,
        'costo': -dev.cogs,
        'ganancia': -(dev.cobrado - dev.cogs),
        'tipo': 'devolucion',
      });
    }

    final registros = <Map<String, dynamic>>[
      ...top.map(
        (p) => {
          'nombre': p.nombre,
          'cantidad': p.cantidad,
          'monto': p.monto,
          'costo': p.costo,
          'ganancia': p.ganancia,
          'tipo': 'producto',
        },
      ),
      ...ajustes,
    ];

    return {
      'titulo': 'Productos',
      'total': total,
      'costo': costo,
      'ganancia': total - costo,
      'notasCredito': nc.cobrado,
      'devoluciones': dev.cobrado,
      'productosSoloDetalle': true,
      'ventasSinCosto': cobertura['sinCosto'],
      'montoSinCosto': cobertura['montoSinCosto'],
      'ventasSinInformacion': cobertura['sinInformacion'],
      'montoSinInformacion': cobertura['montoSinInformacion'],
      'ventasCostoRealCero': cobertura['costoRealCero'],
      'montoCostoRealCero': cobertura['montoCostoRealCero'],
      'cantidad': top.length,
      'registros': registros,
      'columnas': ['Producto', 'Cant. vendida', 'Monto'],
    };
  }

  Future<Map<String, dynamic>> reporteClientes(
    DateTime desde,
    DateTime hasta,
  ) async {
    desde = await _aplicarVentanaLicencia(desde);
    final rows = await _db
        .customSelect(
          '''
      SELECT COALESCE(v.nombre_cliente, 'Consumidor Final') AS cliente,
             COUNT(*) AS facturas,
             COALESCE(SUM(v.monto_total), 0.0) AS total
      FROM ventas_table v
      WHERE v.fecha_registro >= ? AND v.fecha_registro < ?
        AND lower(v.estado_documento) IN $_estadosVentaRealizada
      GROUP BY COALESCE(v.nombre_cliente, 'Consumidor Final')
      ORDER BY total DESC
      LIMIT 100
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {_db.ventasTable},
        )
        .get();

    double total = 0;
    final registros = <Map<String, dynamic>>[];
    for (final r in rows) {
      final m = (r.data['total'] as num?)?.toDouble() ?? 0.0;
      total += m;
      registros.add({
        'cliente': r.data['cliente']?.toString() ?? '',
        'facturas': (r.data['facturas'] as num?)?.toInt() ?? 0,
        'total': m,
      });
    }
    return {
      'titulo': 'Clientes',
      'total': total,
      'cantidad': registros.length,
      'registros': registros,
      'columnas': ['Cliente', 'Facturas', 'Total'],
    };
  }

  Future<Map<String, dynamic>> reporteProveedores(
    DateTime desde,
    DateTime hasta,
  ) async {
    desde = await _aplicarVentanaLicencia(desde);
    final rows = await _db
        .customSelect(
          '''
      SELECT COALESCE(c.nombre_proveedor, 'Proveedor') AS proveedor,
             COUNT(*) AS compras,
             COALESCE(SUM(c.total_compra), 0.0) AS total
      FROM compras_table c
      WHERE c.fecha_emision >= ? AND c.fecha_emision < ?
        AND lower(COALESCE(c.estado, '')) IN $_estadosCompraValida
      GROUP BY COALESCE(c.nombre_proveedor, 'Proveedor')
      ORDER BY total DESC
      LIMIT 100
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {_db.comprasTable},
        )
        .get();

    double total = 0;
    final registros = <Map<String, dynamic>>[];
    for (final r in rows) {
      final m = (r.data['total'] as num?)?.toDouble() ?? 0.0;
      total += m;
      registros.add({
        'proveedor': r.data['proveedor']?.toString() ?? '',
        'compras': (r.data['compras'] as num?)?.toInt() ?? 0,
        'total': m,
      });
    }
    return {
      'titulo': 'Proveedores',
      'total': total,
      'cantidad': registros.length,
      'registros': registros,
      'columnas': ['Proveedor', 'Compras', 'Total'],
    };
  }

  Future<Map<String, dynamic>> reporte607(
    DateTime desde,
    DateTime hasta,
  ) async {
    if (!await _fiscalHabilitado) {
      return {
        'titulo': '607 · Ventas DGII',
        'codigoDgii': '607',
        'total': 0.0,
        'base': 0.0,
        'itbis': 0.0,
        'cantidad': 0,
        'registros': <Map<String, dynamic>>[],
        'columnas': ['Fecha', 'Cliente', 'NCF', 'Total', 'ITBIS'],
        'aviso':
            'Tu plan no incluye el módulo fiscal DGII. '
            'Actualiza a un plan con NCF e ITBIS para generar el 607.',
      };
    }
    desde = await _aplicarVentanaLicencia(desde);
    final baseReporte = await reporteVentas(desde, hasta);
    final regs =
        (baseReporte['registros'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final filtrados = regs.where((r) {
      final doc = (r['documento']?.toString() ?? '').trim();
      return doc.isNotEmpty;
    }).toList();

    final nc = await _netoNotasCredito(desde, hasta);
    final dev = await _netoDevoluciones(desde, hasta);

    double total = 0, itbis = 0;
    for (final r in filtrados) {
      total += (r['total'] as num?)?.toDouble() ?? 0;
      itbis += (r['itbis'] as num?)?.toDouble() ?? 0;
    }

    /// Líneas negativas de NC B04 para que el 607 quede neto.
    final ncRows = await _db
        .customSelect(
          '''
      SELECT n.ncf, n.creado_en, n.nombre_cliente, n.monto,
        n.monto * (COALESCE(v.monto_subtotal,0.0)-COALESCE(v.descuento_global,0.0))
          / NULLIF(v.monto_total,0.0) AS base
      FROM notas_credito_table n
      JOIN ventas_table v ON v.id = n.venta_id_origen
      WHERE n.creado_en >= ? AND n.creado_en < ?
        AND lower(v.estado_documento) = 'facturado'
      ORDER BY n.creado_en DESC
      ''',
          variables: [
            Variable.withDateTime(desde),
            Variable.withDateTime(hasta),
          ],
          readsFrom: {_db.notasCreditoTable, _db.ventasTable},
        )
        .get();

    final ajustes = <Map<String, dynamic>>[];
    for (final r in ncRows) {
      final monto = (r.data['monto'] as num?)?.toDouble() ?? 0.0;
      final baseNc = (r.data['base'] as num?)?.toDouble() ?? 0.0;
      ajustes.add({
        'fecha': _fmtFechaRepo(r.data['creado_en']),
        'cliente': r.data['nombre_cliente']?.toString() ?? 'Nota de crédito',
        'documento': r.data['ncf']?.toString() ?? '',
        'total': -monto,
        'itbis': -(monto - baseNc),
        'tipo': 'nc',
      });
    }

    total = _noNeg(total - nc.cobrado - dev.cobrado);
    itbis = _noNeg(itbis - nc.itbis - dev.itbis);
    final baseVentaReporte = (baseReporte['base'] as num?)?.toDouble() ?? 0.0;
    final baseNeta = _noNeg(baseVentaReporte - nc.base - dev.base);

    return {
      'titulo': '607 · Ventas DGII',
      'codigoDgii': '607',
      'total': total,
      'base': baseNeta,
      'itbis': itbis,
      'cantidad': filtrados.length + ajustes.length,
      'registros': [...filtrados, ...ajustes],
      'columnas': ['Fecha', 'Cliente', 'NCF', 'Total', 'ITBIS'],
    };
  }

  Future<Map<String, dynamic>> reporte606(
    DateTime desde,
    DateTime hasta,
  ) async {
    if (!await _fiscalHabilitado) {
      return {
        'titulo': '606 · Compras DGII',
        'codigoDgii': '606',
        'total': 0.0,
        'base': 0.0,
        'itbis': 0.0,
        'cantidad': 0,
        'registros': <Map<String, dynamic>>[],
        'columnas': ['Fecha', 'Proveedor', 'NCF', 'Total', 'ITBIS'],
        'aviso':
            'Tu plan no incluye el módulo fiscal DGII. '
            'Actualiza a un plan con NCF e ITBIS para generar el 606.',
      };
    }
    final baseReporte = await reporteCompras(desde, hasta);
    final regs =
        (baseReporte['registros'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final filtrados = <Map<String, dynamic>>[];
    double total = 0, itbis = 0, base = 0;
    for (final r in regs) {
      final ncf = (r['ncf']?.toString() ?? '').trim();
      final doc = (r['documento']?.toString() ?? '').trim();
      final idDoc = ncf.isNotEmpty ? ncf : doc;
      if (idDoc.isEmpty) continue;
      total += (r['total'] as num?)?.toDouble() ?? 0;
      itbis += (r['itbis'] as num?)?.toDouble() ?? 0;
      base += (r['base'] as num?)?.toDouble() ?? 0;
      filtrados.add({...r, 'documento': idDoc, 'ncf': idDoc});
    }
    return {
      'titulo': '606 · Compras DGII',
      'codigoDgii': '606',
      'total': total,
      'base': base,
      'itbis': itbis,
      'cantidad': filtrados.length,
      'registros': filtrados,
      'columnas': ['Fecha', 'Proveedor', 'NCF', 'Total', 'ITBIS'],
    };
  }

  Future<Map<String, dynamic>> generarPorTipo(
    String tipo,
    DateTime desde,
    DateTime hasta,
  ) async {
    return switch (tipo) {
      'ventas' => reporteVentas(desde, hasta),
      'compras' => reporteCompras(desde, hasta),
      'utilidades' => reporteUtilidades(desde, hasta),
      'productos' => reporteProductos(desde, hasta),
      'clientes' => reporteClientes(desde, hasta),
      'proveedores' => reporteProveedores(desde, hasta),
      'cobrosCredito' => reporteCobrosCredito(desde, hasta),
      '606' => reporte606(desde, hasta),
      '607' => reporte607(desde, hasta),
      _ => {
        'titulo': tipo,
        'total': 0.0,
        'cantidad': 0,
        'registros': <Map<String, dynamic>>[],
        'columnas': <String>[],
        'error': 'Tipo de reporte no soportado',
      },
    };
  }
}
