import 'package:fiscogest_rd/core/contabilidad/domain/models/caja_contable.dart';

abstract class ICajaContableRepository {
  Future<List<CajaContable>> listar();

  Future<int> agregar({
    required String nombreKey,
    required String tipo,
    String? nombreUsuario,
    String? cuentaCodigo,
    int? cuentaId,
    int saldoCents = 0,
  });

  Future<bool> actualizarSaldo(int id, int saldoCents);

  Future<bool> alternarActiva(int id);
}
