import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/models/caja_contable.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/repositories/i_caja_contable_repository.dart';

class CajaContableRepositoryImpl implements ICajaContableRepository {

  CajaContableRepositoryImpl(this._db);
  final AppDatabase _db;

  @override
  Future<List<CajaContable>> listar() async {
    final filas = await _db.select(_db.cajasContablesTable).get();
    return filas.map(_aEntidad).toList();
  }

  @override
  Future<int> agregar({
    required String nombreKey,
    required String tipo,
    String? nombreUsuario,
    String? cuentaCodigo,
    int? cuentaId,
    int saldoCents = 0,
  }) {
    final ahora = DateTime.now().toIso8601String();
    return _db.into(_db.cajasContablesTable).insert(
          CajasContablesTableCompanion.insert(
            nombreKey: nombreKey,
            tipo: tipo,
            nombreUsuario: Value(nombreUsuario),
            cuentaCodigo: Value(cuentaCodigo),
            cuentaId: Value(cuentaId),
            saldoCents: Value(saldoCents),
            creadoEn: ahora,
          ),
        );
  }

  @override
  Future<bool> actualizarSaldo(int id, int saldoCents) async {
    final filas = await (_db.update(_db.cajasContablesTable)
          ..where((t) => t.id.equals(id)))
        .write(
      CajasContablesTableCompanion(
        saldoCents: Value(saldoCents),
        actualizadoEn: Value(DateTime.now().toIso8601String()),
      ),
    );
    return filas == 1;
  }

  @override
  Future<bool> alternarActiva(int id) async {
    final actual = await (_db.select(_db.cajasContablesTable)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (actual == null) return false;
    await (_db.update(_db.cajasContablesTable)
          ..where((t) => t.id.equals(id)))
        .write(
      CajasContablesTableCompanion(
        activa: Value(!actual.activa),
        actualizadoEn: Value(DateTime.now().toIso8601String()),
      ),
    );
    return true;
  }

  CajaContable _aEntidad(CajasContablesTableData f) {
    return CajaContable(
      id: f.id,
      nombreKey: f.nombreKey,
      tipo: f.tipo,
      nombreUsuario: f.nombreUsuario,
      cuentaCodigo: f.cuentaCodigo,
      cuentaId: f.cuentaId,
      saldoCents: f.saldoCents,
      activa: f.activa,
    );
  }
}
