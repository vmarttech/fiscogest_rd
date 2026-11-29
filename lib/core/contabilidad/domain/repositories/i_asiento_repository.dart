import 'package:fiscogest_rd/core/contabilidad/domain/entities/asiento_contable.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/entities/linea_asiento.dart';

abstract class IAsientoRepository {
  Future<AsientoContable> registrar(
    AsientoContable asiento,
    List<LineaAsiento> lineas,
  );
  Future<AsientoContable?> obtenerPorId(int asientoId);
  Future<List<LineaAsiento>> obtenerLineas(int asientoId);
  Future<List<AsientoContable>> listar({
    DateTime? desde,
    DateTime? hasta,
    int? cuentaId,
    int limite = 50,
    int offset = 0,
  });

  /// Registra la reversa y marca el original como anulado en una sola
  /// transacción local; no deja una reversa huérfana si algo falla.
  Future<AsientoContable> registrarReversa({
    required int asientoOriginalId,
    required String motivo,
    required AsientoContable reversa,
    required List<LineaAsiento> lineas,
  });
  Future<String> obtenerSiguienteNumero();
}
