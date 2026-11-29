import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/entities/periodo_fiscal.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/estado_periodo.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/repositories/i_periodo_fiscal_repository.dart';

class PeriodoFiscalRepositoryImpl implements IPeriodoFiscalRepository {
  PeriodoFiscalRepositoryImpl(this._db);

  final AppDatabase _db;

  PeriodoFiscal _map(PeriodosFiscalesTableData r) => PeriodoFiscal(
    id: r.id,
    codigo: r.codigo,
    nombre: r.nombre,
    fechaInicio: r.fechaInicio,
    fechaFin: r.fechaFin,
    estado: r.estado,
    paisCodigo: r.paisCodigo,
    creadoEn: r.creadoEn,
    actualizadoEn: r.actualizadoEn,
  );

  @override
  Future<PeriodoFiscal?> periodoAbiertoQueContiene(
    DateTime fecha, {
    String? paisCodigo,
  }) async {
    final dia = DateTime(fecha.year, fecha.month, fecha.day);
    final q = _db.select(_db.periodosFiscalesTable)
      ..where((t) => t.estado.equalsValue(EstadoPeriodo.abierto));
    if (paisCodigo != null && paisCodigo.isNotEmpty) {
      q.where((t) => t.paisCodigo.equals(paisCodigo.toUpperCase()));
    }
    final filas = await q.get();
    for (final f in filas) {
      final p = _map(f);
      if (p.contiene(dia)) return p;
    }
    return null;
  }

  @override
  Future<List<PeriodoFiscal>> listar({String? paisCodigo}) async {
    final q = _db.select(_db.periodosFiscalesTable)
      ..orderBy([(t) => OrderingTerm.desc(t.fechaInicio)]);
    if (paisCodigo != null && paisCodigo.isNotEmpty) {
      q.where((t) => t.paisCodigo.equals(paisCodigo.toUpperCase()));
    }
    final filas = await q.get();
    return filas.map(_map).toList();
  }

  @override
  Future<int> insertar(PeriodoFiscal periodo) async {
    final inicio = DateTime(
      periodo.fechaInicio.year,
      periodo.fechaInicio.month,
      periodo.fechaInicio.day,
    );
    final fin = DateTime(
      periodo.fechaFin.year,
      periodo.fechaFin.month,
      periodo.fechaFin.day,
    );
    final codigo = periodo.codigo.trim();
    final pais = periodo.paisCodigo.trim().toUpperCase();
    if (codigo.isEmpty ||
        pais.isEmpty ||
        inicio.isAfter(fin) ||
        periodo.nombre.trim().isEmpty) {
      return -1;
    }
    try {
      return await _db.transaction(() async {
        final filas = await (_db.select(
          _db.periodosFiscalesTable,
        )..where((t) => t.paisCodigo.equals(pais))).get();
        final existentes = filas.map(_map);
        if (existentes.any((actual) {
          final mismoCodigo =
              actual.codigo.toUpperCase() == codigo.toUpperCase();
          final seCruza =
              !fin.isBefore(actual.fechaInicio) &&
              !inicio.isAfter(actual.fechaFin);
          return mismoCodigo || seCruza;
        })) {
          return -1;
        }
        final row = await _db
            .into(_db.periodosFiscalesTable)
            .insertReturning(
              PeriodosFiscalesTableCompanion.insert(
                codigo: codigo,
                nombre: periodo.nombre.trim(),
                fechaInicio: inicio,
                fechaFin: fin,
                estado: Value(periodo.estado),
                paisCodigo: Value(pais),
                creadoEn: Value(periodo.creadoEn),
              ),
            );
        return row.id;
      });
    } catch (_) {
      return -1;
    }
  }

  @override
  Future<bool> cerrar(int periodoId) async {
    if (periodoId <= 0) return false;
    final n =
        await (_db.update(
          _db.periodosFiscalesTable,
        )..where((t) => t.id.equals(periodoId))).write(
          PeriodosFiscalesTableCompanion(
            estado: const Value(EstadoPeriodo.cerrado),
            actualizadoEn: Value(DateTime.now()),
          ),
        );
    return n > 0;
  }

  @override
  Future<void> asegurarPeriodoAnualActual(String paisCodigo) async {
    final pais = paisCodigo.trim().toUpperCase();
    if (pais.isEmpty) return;
    final existing = await listar(paisCodigo: pais);
    final y = DateTime.now().year;
    final codigo = '$pais-$y';
    if (existing.any((periodo) => periodo.codigo.toUpperCase() == codigo)) {
      return;
    }
    await insertar(
      PeriodoFiscal(
        codigo: codigo,
        nombre: 'Ejercicio $y',
        fechaInicio: DateTime(y, 1, 1),
        fechaFin: DateTime(y, 12, 31),
        estado: EstadoPeriodo.abierto,
        paisCodigo: pais,
        creadoEn: DateTime.now(),
      ),
    );
  }
}
