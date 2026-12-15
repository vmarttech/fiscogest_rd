import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/cliente_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/features/clientes/domain/interfaces/i_cliente_repository.dart';
import 'package:fiscogest_rd/features/clientes/data/dao/cliente_dao.dart';
import 'package:fiscogest_rd/features/clientes/domain/entities/cliente_entity.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_limites_guard.dart';

class ClienteRepositoryImpl implements IClienteRepository {
  ClienteRepositoryImpl(this._clienteDao);
  final ClienteDao _clienteDao;

  ColaMovimientosSync get _colaSync => ColaMovimientosSync(_clienteDao.db);

  /// Nunca bloquea la operación local si la cola/nube falla.
  Future<void> _encolarCliente(int clienteId, String accion) async {
    try {
      final negocioId = await NegocioLocal.getId();
      if (negocioId == null || negocioId.trim().isEmpty) return;

      final registro = await _clienteDao.obtenerPorId(clienteId);
      await _colaSync.encolar(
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
      debugPrint('Cola movimientos cliente #$clienteId: $e');
      debugPrint('$st');
    }
  }

  Future<void> _pushClienteAhora() async {
    try {
      await ClienteSync(_clienteDao.db).pushPendientes();
    } catch (e, st) {
      debugPrint('Push inmediato cliente: $e');
      debugPrint('$st');
    }
  }

  ClienteEntity _mapearEntidad(ClientesTableData tabla) {
    return ClienteEntity(
      id: tabla.id,
      codigo: tabla.codigo,
      nombre: tabla.nombre,
      rncCedula: tabla.rncCedula,
      telefono: tabla.telefono,
      correo: tabla.correo,
      direccion: tabla.direccion,
      activo: tabla.activo,
      saldoPendiente: tabla.saldoPendiente,
      ingresoMensual: tabla.ingresoMensual,
      limiteCuotaMensual: tabla.limiteCuotaMensual,
    );
  }

  ClientesTableCompanion _mapearTabla(ClienteEntity entidad) {
    return ClientesTableCompanion(
      id: entidad.id != null
          ? Value<int>(entidad.id!)
          : const Value<int>.absent(),
      codigo: Value<String>(entidad.codigo),
      nombre: Value<String>(entidad.nombre),
      rncCedula: Value<String>(entidad.rncCedula),
      telefono: Value<String>(entidad.telefono),
      correo: Value<String>(entidad.correo),
      direccion: Value<String>(entidad.direccion),
      activo: Value<bool>(entidad.activo),
      saldoPendiente: Value<double>(entidad.saldoPendiente),
      ingresoMensual: Value<double>(entidad.ingresoMensual),
      limiteCuotaMensual: Value<double>(entidad.limiteCuotaMensual),
    );
  }

  @override
  Future<List<ClienteEntity>> obtenerClientes() async {
    final registros = await _clienteDao.obtenerTodos();
    return registros.map((r) => _mapearEntidad(r)).toList();
  }

  @override
  Future<ClienteEntity?> obtenerClientePorId(int id) async {
    final registro = await _clienteDao.obtenerPorId(id);
    if (registro == null) return null;
    return _mapearEntidad(registro);
  }

  @override
  Future<int> guardarCliente(ClienteEntity cliente) async {
    final id = await _clienteDao.db.transaction(() async {
      var esNuevo = cliente.id == null;
      if (!esNuevo) {
        esNuevo = await _clienteDao.obtenerPorId(cliente.id!) == null;
      }
      if (esNuevo) {
        final porCodigo = await (_clienteDao.select(
          _clienteDao.clientesTable,
        )..where((t) => t.codigo.equals(cliente.codigo))).getSingleOrNull();
        esNuevo = porCodigo == null;
      }
      if (esNuevo) {
        await LicenciaLimitesGuard(_clienteDao.db).registrarClienteNuevo();
      }
      return _clienteDao.insertarOActualizar(_mapearTabla(cliente));
    });

    // upsert en cola solo tras persistir localmente
    if (id > 0) {
      await _encolarCliente(id, 'upsert');
      await _pushClienteAhora();
    }
    return id;
  }

  @override
  Future<bool> eliminarCliente(int id) async {
    final ok = await _clienteDao.eliminar(id);
    if (ok) {
      await _encolarCliente(id, 'delete');
      await _pushClienteAhora();
    }
    return ok;
  }

  @override
  Future<void> actualizarSaldo(
    int clienteId,
    double monto,
    bool esCargo,
  ) async {
    await _clienteDao.actualizarSaldo(clienteId, monto, esCargo);
    // El saldo también es estado del cliente: encolar upsert.
    await _encolarCliente(clienteId, 'upsert');
    await _pushClienteAhora();
  }

  @override
  Future<double?> obtenerSaldo(int clienteId) async {
    return _clienteDao.obtenerSaldo(clienteId);
  }
}
