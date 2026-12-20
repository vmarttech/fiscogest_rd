import 'package:fiscogest_rd/features/inventario/presentation/providers/inventario_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/kardex.dart';
import 'package:fiscogest_rd/features/inventario/domain/usecases/registrar_movimiento_kardex.dart';
import 'package:fiscogest_rd/features/inventario/domain/usecases/registrar_transferencia.dart';
import 'package:fiscogest_rd/core/database/database_provider.dart';

final registrarMovimientoKardexProvider = Provider<RegistrarMovimientoKardex>((
  ref,
) {
  return RegistrarMovimientoKardex(ref.watch(kardexRepositoryProvider));
});

final registrarTransferenciaProvider = Provider<RegistrarTransferencia>((ref) {
  return RegistrarTransferencia(ref.watch(kardexRepositoryProvider));
});

final kardexPorProductoProvider = StreamProvider.family<List<Kardex>, int>((
  ref,
  productoId,
) {
  final repo = ref.watch(kardexRepositoryProvider);
  final db = ref.watch(databaseProvider);
  final query = db.select(db.kardexTable)
    ..where((t) => t.productoId.equals(productoId));
  return query.watch().asyncMap(
    (_) => repo.obtenerHistorialPorProducto(productoId),
  );
});

final kardexHistorialCompletoProvider =
    StreamProvider.autoDispose<List<Kardex>>((ref) {
      final repo = ref.watch(kardexRepositoryProvider);
      final db = ref.watch(databaseProvider);
      return db
          .select(db.kardexTable)
          .watch()
          .asyncMap((_) => repo.obtenerTodoElHistorial());
    });
