import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/cliente_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/features/clientes/data/dao/cliente_dao.dart';
import 'package:fiscogest_rd/features/clientes/domain/entities/cliente_completo.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_limites_guard.dart';

class ClienteCompletoRepository {
  ClienteCompletoRepository(AppDatabase db) : _db = db, _dao = ClienteDao(db);

  final AppDatabase _db;
  final ClienteDao _dao;

  ColaMovimientosSync get _cola => ColaMovimientosSync(_db);

  Future<void> _encolarCliente(int clienteId, String accion) async {
    try {
      final negocioId = await NegocioLocal.getId();
      if (negocioId == null || negocioId.trim().isEmpty) return;

      final registro = await _dao.obtenerPorId(clienteId);
      await _cola.encolar(
        negocioId: negocioId.trim(),
        entidad: 'cliente',
        entidadId: clienteId,
        accion: accion,
        payload: {
          'codigo': registro?.codigo,
          'nombre': registro?.nombre,
          'activo': registro?.activo,
          'rncCedula': registro?.rncCedula,
          'telefono': registro?.telefono,
          'correo': registro?.correo,
          'direccion': registro?.direccion,
          'whatsapp': registro?.whatsapp,
          'saldoPendiente': registro?.saldoPendiente,
          'ingresoMensual': registro?.ingresoMensual,
          'limiteCuotaMensual': registro?.limiteCuotaMensual,
        },
      );
    } catch (e, st) {
      debugPrint('Cola movimientos cliente completo #$clienteId: $e');
      debugPrint('$st');
    }
  }

  Future<void> _pushClienteAhora() async {
    try {
      await ClienteSync(_db).pushPendientes();
    } catch (e, st) {
      debugPrint('Push inmediato cliente completo: $e');
      debugPrint('$st');
    }
  }

  ClienteCompleto _map(ClientesTableData r) => ClienteCompleto(
        id: r.id,
        nombre: r.nombre,
        direccion: r.direccion,
        telefono: r.telefono,
        correo: r.correo,
        rncCedula: r.rncCedula,
        activo: r.activo,
        ingresoMensual: r.ingresoMensual,
        limiteCuotaMensual: r.limiteCuotaMensual,
        saldoPendiente: r.saldoPendiente,
      );

  Future<List<ClienteCompleto>> obtenerClientes() async {
    final registros = await _dao.obtenerTodos();
    return registros.map(_map).toList();
  }

  Future<ClienteCompleto?> obtenerPorId(int id) async {
    final r = await _dao.obtenerPorId(id);
    return r == null ? null : _map(r);
  }

  Future<void> agregarCliente(ClienteCompleto cliente) async {
    final id = await _db.transaction(() async {
      await LicenciaLimitesGuard(_db).registrarClienteNuevo();
      final codigoUnico = 'CLI-${DateTime.now().millisecondsSinceEpoch}';
      return _dao.insertarOActualizar(
        ClientesTableCompanion.insert(
          codigo: codigoUnico,
          nombre: cliente.nombre,
          direccion: cliente.direccion,
          telefono: cliente.telefono,
          correo: cliente.correo,
          rncCedula: cliente.rncCedula,
          activo: Value(cliente.activo),
          ingresoMensual: Value(cliente.ingresoMensual),
          limiteCuotaMensual: Value(cliente.limiteCuotaMensual),
          saldoPendiente: Value(cliente.saldoPendiente),
        ),
      );
    });
    if (id > 0) {
      await _encolarCliente(id, 'upsert');
      await _pushClienteAhora();
    }
  }

  Future<void> actualizarCliente(ClienteCompleto cliente) async {
    final identificador = cliente.id;
    if (identificador == null) {
      throw Exception('No se puede actualizar el cliente: ID nulo');
    }
    final filas = await _dao.actualizarPorId(
      identificador,
      ClientesTableCompanion(
        nombre: Value(cliente.nombre),
        direccion: Value(cliente.direccion),
        telefono: Value(cliente.telefono),
        correo: Value(cliente.correo),
        rncCedula: Value(cliente.rncCedula),
        activo: Value(cliente.activo),
        ingresoMensual: Value(cliente.ingresoMensual),
        limiteCuotaMensual: Value(cliente.limiteCuotaMensual),
      ),
    );
    if (filas == 0) {
      throw Exception(
        'No se encontró el cliente a actualizar (id=$identificador)',
      );
    }
    await _encolarCliente(identificador, 'upsert');
    await _pushClienteAhora();
  }

  Future<void> eliminarCliente(int identificador) async {
    final ok = await _dao.eliminar(identificador);
    if (ok) {
      await _encolarCliente(identificador, 'delete');
      await _pushClienteAhora();
    }
  }
}
