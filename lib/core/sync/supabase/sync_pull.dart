// ignore_for_file: avoid_dynamic_calls
import 'package:fiscogest_rd/core/sync/supabase/renovar_token.dart';
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/features/comercial/data/enums/comercial_enums.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/compra.dart';
import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/auth/permiso_catalogo.dart';
import 'package:fiscogest_rd/features/almacenes/data/dao/stock_almacen_dao.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/features/licencias/domain/device_fingerprint.dart';

/// Baja datos de Supabase → Drift para el negocio actual.
class SyncPull {
  SyncPull(this._db);
  final AppDatabase _db;
  final _client = SupabaseRestClient();
  static const _maxNombreUsuarioLength = 80;

  Future<void> pullTodoElNegocio() async {
    await RenovarToken.asegurar();
    if (!SupabaseConfig.isConfigured) {
      debugPrint('SyncPull: Supabase no configurado');
      return;
    }
    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('SyncPull: sin negocio_id');
      return;
    }
    debugPrint('SyncPull: negocio=$negocioId');
    // Licencia del contrato ANTES de datos (equipo recuperado ≠ demo)
    try {
      await LicenciaSync(_db).pullDesdeNegocio();
    } catch (e) {
      debugPrint('SyncPull: licencia $e');
    }
    await _pullUsuarios(negocioId);
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) {
      await _pullPedidos(negocioId);
      await _pullDispositivos(negocioId);
      debugPrint('SyncPull: plan local sin descarga operativa');
      return;
    }
    await _pullProductos(negocioId);
    // Inventario dinámico (catálogo + valores) — multiempresa / multi-dispositivo
    await _pullTiposDinamicos(negocioId);
    await _pullAtributosDinamicos(negocioId);
    await _pullProductoTipoDinamico(negocioId);
    await _pullProductoAtributosDinamicos(negocioId);
    await _pullClientes(negocioId);
    await _pullPedidos(negocioId);
    await _pullDispositivos(negocioId);
    await _pullVentas(negocioId);
    await _pullCompras(negocioId);
    await _pullCaja(negocioId);
    await _pullFios(negocioId);

    debugPrint('SyncPull: OK');
  }

  Future<void> _pullUsuarios(String negocioId) async {
    final rows = await _client.select(
      table: 'usuarios',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in rows) {
      final username = (r['username'] as String?)?.trim() ?? '';
      if (username.isEmpty) continue;

      final existing = await (_db.select(
        _db.usuariosTable,
      )..where((t) => t.username.equals(username))).getSingleOrNull();

      final nombreRecibido = (r['nombre'] as String?)?.trim() ?? '';
      // Do not let malformed remote data replace a valid local name.
      final nombreSeguro =
          nombreRecibido.isNotEmpty &&
              nombreRecibido.length <= _maxNombreUsuarioLength
          ? nombreRecibido
          : null;
      final rol = (r['rol'] as String?) ?? 'Vendedor';
      final activo = r['activo'] == true;
      final hash = (r['password_hash'] as String?)?.trim() ?? '';
      final extras = permisosPersonalizadosDesdeDinamico(
        r['permisos_adicionales'],
      );
      final extrasJson = extras.isEmpty
          ? null
          : permisosPersonalizadosAJson(extras);

      if (existing == null) {
        await _db
            .into(_db.usuariosTable)
            .insert(
              UsuariosTableCompanion.insert(
                nombre: nombreSeguro ?? username,
                username: username,
                passwordHash: hash,
                apellido: const Value(''),
                email: const Value(null),
                rol: Value(rol),
                estado: Value(activo ? 'Activo' : 'Inactivo'),
                requiereSetupInicial: const Value(false),
                permisosAdicionales: Value(extrasJson),
              ),
            );
      } else {
        await (_db.update(
          _db.usuariosTable,
        )..where((t) => t.id.equals(existing.id))).write(
          UsuariosTableCompanion(
            nombre: nombreSeguro == null
                ? const Value.absent()
                : Value(nombreSeguro),
            rol: Value(rol),
            estado: Value(activo ? 'Activo' : 'Inactivo'),
            // Si la nube trae hash, SIEMPRE actualizar local
            passwordHash: hash.isNotEmpty ? Value(hash) : const Value.absent(),
            requiereSetupInicial: const Value(false),
            permisosAdicionales: r['permisos_adicionales'] != null
                ? Value(extrasJson)
                : const Value.absent(),
          ),
        );
      }
    }
    debugPrint('SyncPull: usuarios ${rows.length}');
  }

  Future<void> _pullProductos(String negocioId) async {
    final rows = await _client.select(
      table: 'productos',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in rows) {
      final idLocal = r['id_local'];
      final codigo = (r['codigo'] as String?) ?? '';
      final nombre = (r['nombre'] as String?) ?? '';
      if (codigo.isEmpty && nombre.isEmpty) continue;

      ProductoData? existing;
      if (idLocal is int) {
        existing = await (_db.select(
          _db.productosTable,
        )..where((t) => t.id.equals(idLocal))).getSingleOrNull();
      }
      if (existing == null && codigo.isNotEmpty) {
        existing = await (_db.select(
          _db.productosTable,
        )..where((t) => t.codigo.equals(codigo))).getSingleOrNull();
      }

      final precioVenta = _toDouble(r['precio_venta']);
      final precioCompra = _toDouble(r['precio_compra']);
      final stockRemoto = _toDouble(r['stock']);
      final rawActivo = r['activo'];
      final activo = (rawActivo == false || rawActivo == 0) ? 0 : 1;

      if (existing == null) {
        if (activo == 0) continue;
        await _db
            .into(_db.productosTable)
            .insert(
              ProductosTableCompanion.insert(
                codigo: codigo.isEmpty
                    ? 'P-${DateTime.now().millisecondsSinceEpoch}'
                    : codigo,
                nombre: nombre.isEmpty ? codigo : nombre,
                categoriaId: 0,
                marcaId: 0,
                unidadMedidaId: 0,
                precioVenta: Value(precioVenta),
                precioCompra: Value(precioCompra),
                stock: Value(stockRemoto),
                activo: Value(activo),
              ),
            );
      } else {
        // Cuando el saldo de Kárdex difiere del producto local o remoto, el
        // pull debe reconciliar ambos con el saldo final del movimiento.
        final ultimoMovimientoLocal =
            await (_db.select(_db.kardexTable)
                  ..where((t) => t.productoId.equals(existing!.id))
                  ..orderBy([
                    (t) => OrderingTerm.desc(t.fechaMovimiento),
                    (t) => OrderingTerm.desc(t.id),
                  ])
                  ..limit(1))
                .getSingleOrNull();
        final cambioLocalPendiente =
            ultimoMovimientoLocal != null &&
            ((existing.stock ?? stockRemoto) !=
                    ultimoMovimientoLocal.saldoNuevo ||
                stockRemoto != ultimoMovimientoLocal.saldoNuevo);
        final stockFinal = cambioLocalPendiente
            ? ultimoMovimientoLocal.saldoNuevo
            : stockRemoto;
        // Soft-delete local gana: no reactivar con activo=1 del remoto
        // (si el push aún no propagó activo=false).
        final activoFinal = existing.activo == 0 ? 0 : activo;
        await (_db.update(
          _db.productosTable,
        )..where((t) => t.id.equals(existing!.id))).write(
          ProductosTableCompanion(
            codigo: Value(codigo.isEmpty ? existing.codigo : codigo),
            nombre: Value(nombre.isEmpty ? existing.nombre : nombre),
            precioVenta: Value(precioVenta),
            precioCompra: Value(precioCompra),
            stock: Value(stockFinal),
            activo: Value(activoFinal),
          ),
        );
        if (cambioLocalPendiente) {
          final stockAlmacenDao = StockAlmacenDao(_db);
          final almacenPrincipalId = await stockAlmacenDao.idPrincipal();
          if (almacenPrincipalId != null) {
            await stockAlmacenDao.setCantidad(
              existing.id,
              almacenPrincipalId,
              stockFinal,
            );
          }
        }
      }
    }
    debugPrint('SyncPull: productos ${rows.length}');
  }

  Future<void> _pullClientes(String negocioId) async {
    final rows = await _client.select(
      table: 'clientes',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in rows) {
      final idLocal = r['id_local'];
      final codigo = (r['codigo'] as String?) ?? '';
      final nombre = (r['nombre'] as String?) ?? '';
      if (nombre.isEmpty) continue;

      dynamic existing;
      if (idLocal is int) {
        existing = await (_db.select(
          _db.clientesTable,
        )..where((t) => t.id.equals(idLocal))).getSingleOrNull();
      }
      if (existing == null && codigo.isNotEmpty) {
        existing = await (_db.select(
          _db.clientesTable,
        )..where((t) => t.codigo.equals(codigo))).getSingleOrNull();
      }

      final telefono = (r['telefono'] as String?) ?? '';
      final rnc = (r['rnc_cedula'] as String?) ?? '';
      final activo = r['activo'] != false;

      if (existing == null) {
        final cod = codigo.isEmpty
            ? 'CLI-${DateTime.now().millisecondsSinceEpoch}'
            : codigo;
        await _db
            .into(_db.clientesTable)
            .insert(
              ClientesTableCompanion.insert(
                codigo: cod,
                nombre: nombre,
                rncCedula: rnc,
                telefono: telefono,
                correo: '',
                direccion: '',
                activo: Value(activo),
              ),
            );
      } else {
        await (_db.update(
          _db.clientesTable,
        )..where((t) => t.id.equals(existing.id as int))).write(
          ClientesTableCompanion(
            nombre: Value(nombre),
            telefono: Value(telefono),
            rncCedula: Value(rnc),
            activo: Value(activo),
          ),
        );
      }
    }
    debugPrint('SyncPull: clientes ${rows.length}');
  }

  Future<void> _pullPedidos(String negocioId) async {
    final rows = await _client.select(
      table: 'pedidos_licencia',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in rows) {
      final ref = (r['referencia'] as String?) ?? '';
      if (ref.isEmpty) continue;

      final existing = await (_db.select(
        _db.pedidosLicenciaTable,
      )..where((t) => t.referencia.equals(ref))).getSingleOrNull();

      final plan = (r['plan'] as String?) ?? '';
      final vigencia = (r['vigencia_tipo'] as String?) ?? '';
      final monto = _toDouble(r['monto']);
      final estado = (r['estado'] as String?) ?? 'pendiente_pago';
      final created =
          (r['created_at'] as String?) ?? DateTime.now().toIso8601String();
      final expires = (r['expires_at'] as String?) ?? '';

      if (existing == null) {
        await _db
            .into(_db.pedidosLicenciaTable)
            .insert(
              PedidosLicenciaTableCompanion.insert(
                referencia: ref,
                plan: plan,
                vigenciaTipo: vigencia,
                monto: monto,
                estado: estado,
                fechaCreacion: created,
                fechaExpiracionPedido: expires,
              ),
            );
      } else {
        await (_db.update(
          _db.pedidosLicenciaTable,
        )..where((t) => t.id.equals(existing.id))).write(
          PedidosLicenciaTableCompanion(
            plan: Value(plan),
            vigenciaTipo: Value(vigencia),
            monto: Value(monto),
            estado: Value(estado),
            fechaExpiracionPedido: Value(expires),
          ),
        );
      }
    }
    debugPrint('SyncPull: pedidos ${rows.length}');
  }

  Future<void> _pullDispositivos(String negocioId) async {
    final rows = await _client.select(
      table: 'dispositivos_licencia',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    final identidadActual = await DeviceFingerprint.obtenerResultado();
    final fingerprintsRemotos = <String>{};

    for (final r in rows) {
      final fp = r['fingerprint']?.toString().trim() ?? '';
      if (fp.isEmpty) continue;
      fingerprintsRemotos.add(fp);

      final existing = await (_db.select(
        _db.dispositivosLicenciaTable,
      )..where((t) => t.fingerprint.equals(fp))).getSingleOrNull();

      final remoteIdRaw = r['id']?.toString().trim();
      final remoteId = remoteIdRaw == null || remoteIdRaw.isEmpty
          ? null
          : remoteIdRaw;
      final alias = r['alias']?.toString().trim();
      final plataforma = r['plataforma']?.toString().trim();
      final tipo = r['tipo']?.toString().trim();
      final aliasSeguro = alias != null && alias.isNotEmpty ? alias : 'Equipo';
      final plataformaSegura = plataforma != null && plataforma.isNotEmpty
          ? plataforma
          : 'android';
      final tipoSeguro = tipo != null && tipo.isNotEmpty ? tipo : 'movil';
      final activo = _boolDispositivoRemoto(r['activo']);
      final reg =
          r['registrado_en']?.toString() ?? DateTime.now().toIso8601String();
      final uso = r['ultimo_uso']?.toString() ?? reg;

      if (existing == null) {
        await _db
            .into(_db.dispositivosLicenciaTable)
            .insert(
              DispositivosLicenciaTableCompanion.insert(
                fingerprint: fp,
                plataforma: plataformaSegura,
                registradoEn: reg,
                ultimoUso: uso,
                remoteId: Value(remoteId),
                negocioId: Value(negocioId),
                alias: Value(aliasSeguro),
                tipo: Value(tipoSeguro),
                activo: Value(activo),
                pendienteSync: const Value(false),
              ),
            );
      } else if (existing.pendienteSync) {
        // Los cambios locales pendientes conservan alias/plataforma/tipo y su
        // bandera. El estado de autorización y la identidad remota sí vienen
        // exclusivamente del servidor.
        await (_db.update(
          _db.dispositivosLicenciaTable,
        )..where((t) => t.id.equals(existing.id))).write(
          DispositivosLicenciaTableCompanion(
            remoteId: remoteId == null ? const Value.absent() : Value(remoteId),
            negocioId: Value(negocioId),
            activo: Value(activo),
          ),
        );
      } else {
        await (_db.update(
          _db.dispositivosLicenciaTable,
        )..where((t) => t.id.equals(existing.id))).write(
          DispositivosLicenciaTableCompanion(
            remoteId: remoteId == null ? const Value.absent() : Value(remoteId),
            negocioId: Value(negocioId),
            alias: Value(
              alias != null && alias.isNotEmpty ? alias : existing.alias,
            ),
            plataforma: Value(
              plataforma != null && plataforma.isNotEmpty
                  ? plataforma
                  : existing.plataforma,
            ),
            tipo: Value(tipo != null && tipo.isNotEmpty ? tipo : existing.tipo),
            registradoEn: Value(reg),
            activo: Value(activo),
            ultimoUso: Value(uso),
            pendienteSync: const Value(false),
          ),
        );
      }
    }

    // Si un equipo remoto fue retirado del negocio, no debe seguir apareciendo
    // como activo en esta instalación. Se conserva la identidad remota y la
    // bandera local pendiente para no borrar posibles cambios pendientes.
    final locales =
        await (_db.select(_db.dispositivosLicenciaTable)..where(
              (t) =>
                  t.activo.equals(true) &
                  (t.negocioId.equals(negocioId) | t.remoteId.isNotNull()),
            ))
            .get();
    for (final local in locales) {
      if (local.fingerprint == identidadActual.fingerprint ||
          fingerprintsRemotos.contains(local.fingerprint)) {
        continue;
      }
      await (_db.update(
        _db.dispositivosLicenciaTable,
      )..where((t) => t.id.equals(local.id))).write(
        const DispositivosLicenciaTableCompanion(activo: Value(false)),
      );
    }
    debugPrint('SyncPull: dispositivos ${rows.length}');
  }

  bool _boolDispositivoRemoto(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      return const {
        'true',
        't',
        '1',
        'yes',
      }.contains(value.trim().toLowerCase());
    }
    // Fail closed ante una respuesta incompleta o con tipo inesperado.
    return false;
  }

  Future<void> _pullVentas(String negocioId) async {
    final ventas = await _client.select(
      table: 'ventas',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    // id remoto id_local → id local asignado en este pull (para detalle)
    final idMap = <int, int>{};

    // Lista negra local: filas físicamente excluidas o marcadas como prueba.
    // Aunque el remoto conserve una copia con otro id_local, el pull no debe
    // reinsertarla: se protege por ID, cotización y NCF.
    final excluidosIds = <int>{};
    final excluidosCotiz = <String>{};
    final excluidosNcf = <String>{};
    try {
      final filasExcluidas = await _db
          .customSelect('SELECT venta_id, documento FROM venta_exclusion_raiz')
          .get();
      for (final fila in filasExcluidas) {
        final id = fila.data['venta_id'];
        final documento = ((fila.data['documento'] as String?) ?? '').trim();
        if (id is int) excluidosIds.add(id);
        if (documento.startsWith('C-') ||
            documento.startsWith('V-') ||
            documento.startsWith('CR-')) {
          excluidosCotiz.add(documento);
        }
        if (documento.startsWith('B0') || documento.startsWith('B1')) {
          excluidosNcf.add(documento);
        }
      }
    } catch (_) {
      // La tabla puede no existir en instalaciones antiguas: el pull continúa.
    }

    for (final r in ventas) {
      final idLocalRemote = r['id_local'];
      if (idLocalRemote is int && excluidosIds.contains(idLocalRemote)) {
        debugPrint(
          'SyncPull ventas: omitida venta excluida id_local=$idLocalRemote',
        );
        continue;
      }
      final numFactura = (r['numero_factura'] as String?)?.trim() ?? '';
      final numCotiz = (r['numero_cotizacion'] as String?)?.trim() ?? '';
      final estadoRemotoParaFiltro = ((r['estado_documento'] as String?) ?? '')
          .trim()
          .toLowerCase();

      // Una venta remota anulada no debe reinsertarse en este dispositivo.
      // La limpieza local física no puede revivirse desde Supabase.
      if (estadoRemotoParaFiltro == 'anulado') {
        debugPrint(
          'SyncPull ventas: omitida venta remota anulada '
          'id_local=$idLocalRemote',
        );
        continue;
      }

      if (numCotiz.isNotEmpty && excluidosCotiz.contains(numCotiz)) {
        debugPrint(
          'SyncPull ventas: omitida venta excluida por '
          'cotización=$numCotiz id_local=$idLocalRemote',
        );
        continue;
      }
      if (numFactura.isNotEmpty && excluidosNcf.contains(numFactura)) {
        debugPrint(
          'SyncPull ventas: omitida venta excluida por '
          'NCF=$numFactura id_local=$idLocalRemote',
        );
        continue;
      }

      dynamic existing;
      if (idLocalRemote is int) {
        final byId = await (_db.select(
          _db.ventasTable,
        )..where((t) => t.id.equals(idLocalRemote))).get();
        if (byId.length == 1) {
          existing = byId.first;
        } else if (byId.length > 1) {
          // No debería haber ids duplicados; tomar el primero de forma segura
          existing = byId.first;
        }
      }
      // Equipo nuevo: el autoincrement no coincide → buscar por documento
      // Nunca usar getSingleOrNull: puede haber duplicados locales.
      if (existing == null && numFactura.isNotEmpty) {
        final candidatos = await (_db.select(
          _db.ventasTable,
        )..where((t) => t.numeroFactura.equals(numFactura))).get();
        if (candidatos.length == 1) {
          existing = candidatos.first;
        } else if (candidatos.isNotEmpty) {
          final monto = _toDouble(r['monto_total']);
          final fecha = DateTime.tryParse('${r['fecha'] ?? ''}');
          for (final c in candidatos) {
            final sameMonto = (c.montoTotal - monto).abs() < 0.01;
            final sameFecha =
                fecha == null ||
                (c.fecha.year == fecha.year &&
                    c.fecha.month == fecha.month &&
                    c.fecha.day == fecha.day);
            if (sameMonto && sameFecha) {
              existing = c;
              break;
            }
          }
          existing ??= candidatos.first;
        }
      }
      if (existing == null && numCotiz.isNotEmpty) {
        final candidatos = await (_db.select(
          _db.ventasTable,
        )..where((t) => t.numeroCotizacion.equals(numCotiz))).get();
        if (candidatos.length == 1) {
          existing = candidatos.first;
        } else if (candidatos.isNotEmpty) {
          final monto = _toDouble(r['monto_total']);
          final fecha = DateTime.tryParse('${r['fecha'] ?? ''}');
          for (final c in candidatos) {
            final sameMonto = (c.montoTotal - monto).abs() < 0.01;
            final sameFecha =
                fecha == null ||
                (c.fecha.year == fecha.year &&
                    c.fecha.month == fecha.month &&
                    c.fecha.day == fecha.day);
            if (sameMonto && sameFecha) {
              existing = c;
              break;
            }
          }
          existing ??= candidatos.first;
        }
      }

      final fecha = DateTime.tryParse('${r['fecha'] ?? ''}') ?? DateTime.now();
      final fechaReg =
          DateTime.tryParse('${r['fecha_registro'] ?? ''}') ?? fecha;
      final venc = r['vencimiento'] != null
          ? DateTime.tryParse('${r['vencimiento']}')
          : null;
      final fComp = r['fecha_comprobante_entrega'] != null
          ? DateTime.tryParse('${r['fecha_comprobante_entrega']}')
          : null;

      int localId;
      if (existing == null) {
        localId = await _db
            .into(_db.ventasTable)
            .insert(
              VentasTableCompanion.insert(
                clienteId: (r['cliente_id_local'] as int?) ?? 0,
                fecha: fecha,
                formaPago: (r['forma_pago'] as String?) ?? 'efectivo',
                numeroCotizacion: numCotiz,
                estadoDocumento: (r['estado_documento'] as String?) ?? 'venta',
                usuarioId: (r['usuario_id_local'] as int?) ?? 0,
                fechaRegistro: fechaReg,
                nombreCliente: Value(r['nombre_cliente'] as String?),
                clienteTelefono: Value(r['cliente_telefono'] as String?),
                clienteWhatsapp: Value(r['cliente_whatsapp'] as String?),
                clienteDireccion: Value(r['cliente_direccion'] as String?),
                montoSubtotal: Value(_toDouble(r['monto_subtotal'])),
                descuentoGlobal: Value(_toDouble(r['descuento_global'])),
                itbis: Value(_toDouble(r['itbis'])),
                montoTotal: Value(_toDouble(r['monto_total'])),
                costoEnvio: Value(_toDouble(r['costo_envio'])),
                abonoInicial: Value(_toDouble(r['abono_inicial'])),
                efectivoRecibido: Value(
                  r['efectivo_recibido'] == null
                      ? null
                      : _toDouble(r['efectivo_recibido']),
                ),
                numeroCuotas: Value((r['numero_cuotas'] as int?) ?? 1),
                plazoDias: Value((r['plazo_dias'] as int?) ?? 30),
                tasaInteres: Value(_toDouble(r['tasa_interes'])),
                montoInteres: Value(_toDouble(r['monto_interes'])),
                vencimiento: Value(venc),
                numeroFactura: Value(numFactura.isEmpty ? null : numFactura),
                descuentoId: Value(r['descuento_id'] as int?),
                descuentoNombre: Value(r['descuento_nombre'] as String?),
                montoDescuento: Value(_toDouble(r['monto_descuento'])),
                comprobanteEntregaImpreso: Value(
                  r['comprobante_entrega_impreso'] == true,
                ),
                fechaComprobanteEntrega: Value(fComp),
              ),
            );
      } else {
        localId = existing.id as int;
        final estadoLocal = (existing.estadoDocumento as String?)
            ?.trim()
            .toLowerCase();
        final estadoRemotoRaw = (r['estado_documento'] as String?)?.trim();
        // Una anulación local es irreversible desde un pull: no permitir que
        // una copia remota atrasada vuelva a presentar la venta como facturada.
        final estadoFinal = estadoLocal == 'anulado'
            ? 'anulado'
            : (estadoRemotoRaw?.isNotEmpty == true
                  ? estadoRemotoRaw!
                  : existing.estadoDocumento as String);
        await (_db.update(
          _db.ventasTable,
        )..where((t) => t.id.equals(localId))).write(
          VentasTableCompanion(
            nombreCliente: Value(r['nombre_cliente'] as String?),
            montoTotal: Value(_toDouble(r['monto_total'])),
            formaPago: Value(
              (r['forma_pago'] as String?) ?? existing.formaPago as String,
            ),
            efectivoRecibido: r['efectivo_recibido'] == null
                ? const Value.absent()
                : Value(_toDouble(r['efectivo_recibido'])),
            estadoDocumento: Value(estadoFinal),
            numeroFactura: numFactura.isEmpty
                ? const Value.absent()
                : Value(numFactura),
          ),
        );
      }
      if (idLocalRemote is int) {
        idMap[idLocalRemote] = localId;
      }
    }
    debugPrint('SyncPull: ventas ${ventas.length}');

    final dets = await _client.select(
      table: 'ventas_detalle',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in dets) {
      final idLocal = r['id_local'];
      final ventaIdLocal = r['venta_id_local'];
      if (idLocal is! int || ventaIdLocal is! int) continue;
      final existing = await (_db.select(
        _db.ventasDetalleTable,
      )..where((t) => t.id.equals(idLocal))).getSingleOrNull();
      if (existing != null) continue;
      // Solo insert si la venta local existe
      final venta = await (_db.select(
        _db.ventasTable,
      )..where((t) => t.id.equals(ventaIdLocal))).getSingleOrNull();
      if (venta == null) continue;
      try {
        await _db
            .into(_db.ventasDetalleTable)
            .insert(
              VentasDetalleTableCompanion.insert(
                ventaId: ventaIdLocal,
                productoId: (r['producto_id_local'] as int?) ?? 0,
                cantidad: _toDouble(r['cantidad']),
                precioUnitario: _toDouble(r['precio_unitario']),
                subtotal: _toDouble(r['subtotal']),
                impuesto: _toDouble(r['impuesto']),
                descuentoLinea: Value(_toDouble(r['descuento_linea'])),
              ),
            );
      } catch (e) {
        debugPrint('SyncPull detalle venta skip: $e');
      }
    }
    debugPrint('SyncPull: ventas_detalle ${dets.length}');
  }

  Future<void> _pullCompras(String negocioId) async {
    final compraIdLocalMap = <int, int>{};
    final rows = await _client.select(
      table: 'compras',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in rows) {
      final idLocal = _toIntOrNull(r['id_local']);
      final numero = (r['numero_comprobante'] as String?)?.trim() ?? '';
      try {
        ComprasTableData? existing;
        final compraRapida = esRegistroCompraRapida(
          observaciones: r['observaciones'] as String?,
          nombreProveedor: r['nombre_proveedor'] as String?,
        );
        if (idLocal != null) {
          existing = await (_db.select(
            _db.comprasTable,
          )..where((t) => t.id.equals(idLocal))).getSingleOrNull();
        }
        // Multi-equipo: mismo comprobante + proveedor
        if (existing == null && !compraRapida && numero.isNotEmpty) {
          final provId = (r['proveedor_id'] as num?)?.toInt();
          final candidatos = await (_db.select(
            _db.comprasTable,
          )..where((t) => t.numeroComprobante.equals(numero))).get();
          if (provId != null) {
            for (final c in candidatos) {
              if (c.proveedorId == provId) {
                existing = c;
                break;
              }
            }
          }
          existing ??= candidatos.isNotEmpty ? candidatos.first : null;
        }

        final fechaEmision =
            DateTime.tryParse('${r['fecha_emision'] ?? ''}') ?? DateTime.now();
        DateTime? parseDt(dynamic v) {
          if (v == null || '$v'.isEmpty) return null;
          return DateTime.tryParse('$v');
        }

        final creadoEn = parseDt(r['creado_en']) ?? fechaEmision;
        final proveedorId = _toIntOrNull(r['proveedor_id']) ?? 0;
        final totalRemoto = _toDouble(r['total_compra']);
        final observaciones = r['observaciones'] as String?;

        // Compras importadas antes de preservar id_local pudieron quedar con
        // una clave autogenerada. Reutiliza esa copia exacta si existe.
        if (existing == null &&
            idLocal != null &&
            (compraRapida || numero.isEmpty)) {
          final candidatos =
              await (_db.select(_db.comprasTable)..where(
                    (t) =>
                        t.proveedorId.equals(proveedorId) &
                        t.fechaEmision.equals(fechaEmision) &
                        t.totalCompra.equals(totalRemoto),
                  ))
                  .get();
          for (final candidato in candidatos) {
            final mismoNcf = candidato.ncf == ((r['ncf'] as String?) ?? '');
            final mismaObservacion =
                compraRapida || candidato.observaciones == observaciones;
            final mismoOrigen = compraRapida || candidato.creadoEn == creadoEn;
            if (mismoNcf && mismaObservacion && mismoOrigen) {
              existing = candidato;
              break;
            }
          }
        }

        // No sobrescribir una compra local distinta si dos equipos generaron
        // accidentalmente la misma clave numérica.
        if (existing != null && idLocal != null) {
          final mismaCompra =
              existing.proveedorId == proveedorId &&
              existing.fechaEmision == fechaEmision &&
              existing.creadoEn == creadoEn &&
              (existing.totalCompra - totalRemoto).abs() < 0.005;
          if (!mismaCompra) {
            debugPrint(
              'SyncPull compra omitida: colisión de id_local=$idLocal',
            );
            continue;
          }
        }

        final estadoEnum = _estadoCompraFromRemote(r['estado']);

        if (existing == null) {
          if (idLocal == null) {
            debugPrint(
              'SyncPull compra omitida: id_local inválido (${r['id_local']})',
            );
            continue;
          }
          await _db
              .into(_db.comprasTable)
              .insert(
                ComprasTableCompanion.insert(
                  id: Value(idLocal),
                  numeroComprobante: compraRapida
                      ? ''
                      : (numero.isEmpty ? 'C-$idLocal' : numero),
                  tipoComprobante:
                      (r['tipo_comprobante'] as String?) ?? 'compra',
                  fechaEmision: fechaEmision,
                  fechaConfirmacion: Value(parseDt(r['fecha_confirmacion'])),
                  fechaVencimiento: Value(parseDt(r['fecha_vencimiento'])),
                  fechaRecepcion: Value(parseDt(r['fecha_recepcion'])),
                  fechaPago: Value(parseDt(r['fecha_pago'])),
                  ncf: Value((r['ncf'] as String?) ?? ''),
                  formaPago: Value(
                    compraRapida
                        ? 'contado'
                        : (r['forma_pago'] as String?) ?? 'contado',
                  ),
                  diasCredito: Value(
                    compraRapida
                        ? 0
                        : (r['dias_credito'] as num?)?.toInt() ?? 0,
                  ),
                  condicionPago: compraRapida
                      ? 'contado'
                      : (r['condicion_pago'] as String?) ?? 'contado',
                  subtotalSinImpuestos: _toDouble(r['subtotal_sin_impuestos']),
                  montoDescuentoGlobal: _toDouble(r['monto_descuento_global']),
                  tasaImpuesto: _toDouble(r['tasa_impuesto']),
                  montoImpuesto: _toDouble(r['monto_impuesto']),
                  totalCompra: _toDouble(r['total_compra']),
                  proveedorId: proveedorId,
                  nombreProveedor: (r['nombre_proveedor'] as String?) ?? '',
                  estado: Value(estadoEnum),
                  observaciones: Value(observaciones),
                  creadoEn: creadoEn,
                  actualizadoEn: Value(parseDt(r['actualizado_en'])),
                ),
              );
        } else {
          await (_db.update(
            _db.comprasTable,
          )..where((t) => t.id.equals(existing!.id))).write(
            ComprasTableCompanion(
              numeroComprobante: Value(
                compraRapida
                    ? existing.numeroComprobante
                    : (numero.isEmpty ? existing.numeroComprobante : numero),
              ),
              tipoComprobante: Value(
                (r['tipo_comprobante'] as String?) ?? existing.tipoComprobante,
              ),
              fechaEmision: Value(fechaEmision),
              fechaConfirmacion: Value(parseDt(r['fecha_confirmacion'])),
              fechaVencimiento: Value(parseDt(r['fecha_vencimiento'])),
              fechaRecepcion: Value(parseDt(r['fecha_recepcion'])),
              fechaPago: Value(parseDt(r['fecha_pago'])),
              ncf: Value((r['ncf'] as String?) ?? ''),
              formaPago: Value(
                compraRapida
                    ? 'contado'
                    : (r['forma_pago'] as String?) ?? 'contado',
              ),
              diasCredito: Value(
                compraRapida ? 0 : (r['dias_credito'] as num?)?.toInt() ?? 0,
              ),
              condicionPago: Value(
                compraRapida
                    ? 'contado'
                    : (r['condicion_pago'] as String?) ??
                          existing.condicionPago,
              ),
              subtotalSinImpuestos: Value(
                _toDouble(r['subtotal_sin_impuestos']),
              ),
              montoDescuentoGlobal: Value(
                _toDouble(r['monto_descuento_global']),
              ),
              tasaImpuesto: Value(_toDouble(r['tasa_impuesto'])),
              montoImpuesto: Value(_toDouble(r['monto_impuesto'])),
              totalCompra: Value(_toDouble(r['total_compra'])),
              nombreProveedor: Value(
                (r['nombre_proveedor'] as String?) ?? existing.nombreProveedor,
              ),
              estado: Value(estadoEnum),
              observaciones: Value(r['observaciones'] as String?),
              actualizadoEn: Value(parseDt(r['actualizado_en'])),
            ),
          );
        }
        if (idLocal != null) {
          compraIdLocalMap[idLocal] = existing?.id ?? idLocal;
        }
      } catch (e) {
        debugPrint('SyncPull compra skip: $e');
      }
    }
    debugPrint('SyncPull: compras ${rows.length}');

    final dets = await _client.select(
      table: 'compras_detalle',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in dets) {
      final idLocal = r['id_local'];
      final compraIdRemoto = _toIntOrNull(r['compra_id']);
      final productoId = _toIntOrNull(r['producto_id']);
      if (compraIdRemoto == null || productoId == null) continue;
      final compraId = compraIdLocalMap[compraIdRemoto] ?? compraIdRemoto;
      // PK local de detalle es TEXT (legacy + numérico)
      final idText = idLocal == null ? null : '$idLocal';
      try {
        dynamic existing;
        if (idText != null && idText.isNotEmpty) {
          existing = await (_db.select(
            _db.detalleCompraTable,
          )..where((t) => t.id.equals(idText))).getSingleOrNull();
        }
        final nombre = (r['nombre_producto'] as String?) ?? '';
        final cantidad = _toDouble(r['cantidad']);
        final costo = _toDouble(r['costo_unitario']);
        if (existing == null) {
          if (idText == null || idText.isEmpty) continue;
          await _db
              .into(_db.detalleCompraTable)
              .insert(
                DetalleCompraTableCompanion.insert(
                  id: idText,
                  compraId: compraId,
                  productoId: productoId,
                  nombreProducto: nombre.isEmpty ? 'Producto' : nombre,
                  cantidad: Value(cantidad),
                  costoUnitario: Value(costo),
                  fleteUnitario: Value(_toDouble(r['flete_unitario'])),
                  seguroUnitario: Value(_toDouble(r['seguro_unitario'])),
                  arancelesUnitario: Value(_toDouble(r['aranceles_unitario'])),
                  gastosUnitario: Value(_toDouble(r['gastos_unitario'])),
                  descuentoPorcentaje: Value(
                    _toDouble(r['descuento_porcentaje']),
                  ),
                  montoDescuentoLinea: Value(
                    _toDouble(r['monto_descuento_linea']),
                  ),
                  subtotalLinea: Value(_toDouble(r['subtotal_linea'])),
                  baseImponibleLinea: Value(
                    _toDouble(r['base_imponible_linea']),
                  ),
                  itbisLinea: Value(_toDouble(r['itbis_linea'])),
                  totalLinea: Value(_toDouble(r['total_linea'])),
                  costoAdquisicion: Value(_toDouble(r['costo_adquisicion'])),
                ),
              );
        } else {
          await (_db.update(
            _db.detalleCompraTable,
          )..where((t) => t.id.equals(existing.id as String))).write(
            DetalleCompraTableCompanion(
              productoId: Value(productoId),
              nombreProducto: Value(
                nombre.isEmpty ? existing.nombreProducto as String : nombre,
              ),
              cantidad: Value(cantidad),
              costoUnitario: Value(costo),
              fleteUnitario: Value(_toDouble(r['flete_unitario'])),
              seguroUnitario: Value(_toDouble(r['seguro_unitario'])),
              arancelesUnitario: Value(_toDouble(r['aranceles_unitario'])),
              gastosUnitario: Value(_toDouble(r['gastos_unitario'])),
              descuentoPorcentaje: Value(_toDouble(r['descuento_porcentaje'])),
              montoDescuentoLinea: Value(_toDouble(r['monto_descuento_linea'])),
              subtotalLinea: Value(_toDouble(r['subtotal_linea'])),
              baseImponibleLinea: Value(_toDouble(r['base_imponible_linea'])),
              itbisLinea: Value(_toDouble(r['itbis_linea'])),
              totalLinea: Value(_toDouble(r['total_linea'])),
              costoAdquisicion: Value(_toDouble(r['costo_adquisicion'])),
            ),
          );
        }
      } catch (e) {
        debugPrint('SyncPull compra_detalle skip: $e');
      }
    }
    debugPrint('SyncPull: compras_detalle ${dets.length}');
  }

  Future<void> _pullCaja(String negocioId) async {
    final sesiones = await _client.select(
      table: 'caja_sesiones',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in sesiones) {
      final idLocal = r['id_local'];
      if (idLocal is! int) continue;
      try {
        final existing = await (_db.select(
          _db.cajaSesionesTable,
        )..where((t) => t.id.equals(idLocal))).getSingleOrNull();
        final fechaApertura =
            DateTime.tryParse('${r['fecha_apertura'] ?? ''}') ?? DateTime.now();
        final fechaCierre = r['fecha_cierre'] != null
            ? DateTime.tryParse('${r['fecha_cierre']}')
            : null;
        final fondo = _toDouble(r['fondo_inicial']);
        final estado = (r['estado'] as String?) ?? 'abierta';
        final usuarioId = (r['usuario_id_local'] as int?) ?? 1;
        final saldoTeorico = r['saldo_teorico'] != null
            ? _toDouble(r['saldo_teorico'])
            : null;
        final montoContado = r['monto_contado'] != null
            ? _toDouble(r['monto_contado'])
            : null;
        final diferencia = r['diferencia'] != null
            ? _toDouble(r['diferencia'])
            : null;
        final observacion = r['observacion'] as String?;

        if (existing == null) {
          await _db
              .into(_db.cajaSesionesTable)
              .insert(
                CajaSesionesTableCompanion.insert(
                  fechaApertura: fechaApertura,
                  fondoInicial: fondo,
                  usuarioId: Value(usuarioId),
                  estado: Value(estado),
                  fechaCierre: Value(fechaCierre),
                  saldoTeorico: Value(saldoTeorico),
                  montoContado: Value(montoContado),
                  diferencia: Value(diferencia),
                  observacion: Value(observacion),
                ),
              );
        } else {
          await (_db.update(
            _db.cajaSesionesTable,
          )..where((t) => t.id.equals(idLocal))).write(
            CajaSesionesTableCompanion(
              estado: Value(estado),
              fechaCierre: Value(fechaCierre),
              saldoTeorico: Value(saldoTeorico),
              montoContado: Value(montoContado),
              diferencia: Value(diferencia),
              observacion: Value(observacion),
              fondoInicial: Value(fondo),
            ),
          );
        }
      } catch (e) {
        debugPrint('SyncPull caja_sesion skip id_local=$idLocal: $e');
      }
    }
    debugPrint('SyncPull: caja_sesiones ${sesiones.length}');

    final movs = await _client.select(
      table: 'caja_movimientos',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in movs) {
      final idLocal = r['id_local'];
      if (idLocal is! int) continue;
      try {
        final existing = await (_db.select(
          _db.cajaMovimientosTable,
        )..where((t) => t.id.equals(idLocal))).getSingleOrNull();
        final tipoStr = (r['tipo'] as String?) ?? 'ingreso';
        final refTipoStr = (r['referencia_tipo'] as String?) ?? 'otro';
        final formaStr = (r['forma_pago'] as String?) ?? 'efectivo';
        final monto = _toDouble(r['monto']);
        final saldoAnterior = _toDouble(r['saldo_anterior']);
        final saldoNuevo = _toDouble(r['saldo_nuevo']);
        final fecha =
            DateTime.tryParse('${r['fecha'] ?? ''}') ?? DateTime.now();
        final referenciaId = (r['referencia_id'] as num?)?.toInt() ?? 0;
        final sesionId = r['sesion_id_local'] ?? r['sesion_id'];

        // Enums Drift (textEnum): parse seguro por nombre
        MovimientoCaja tipo;
        try {
          tipo = MovimientoCaja.values.byName(tipoStr);
        } catch (_) {
          tipo = MovimientoCaja.values.first;
        }
        ReferenciaTipo refTipo;
        try {
          refTipo = ReferenciaTipo.values.byName(refTipoStr);
        } catch (_) {
          refTipo = ReferenciaTipo.values.first;
        }
        FormaPago forma;
        try {
          forma = FormaPago.values.byName(formaStr);
        } catch (_) {
          forma = FormaPago.values.first;
        }

        if (existing == null) {
          await _db
              .into(_db.cajaMovimientosTable)
              .insert(
                CajaMovimientosTableCompanion.insert(
                  tipo: tipo,
                  referenciaTipo: refTipo,
                  referenciaId: referenciaId,
                  monto: monto,
                  formaPago: forma,
                  saldoAnterior: saldoAnterior,
                  saldoNuevo: saldoNuevo,
                  fecha: Value(fecha),
                  sesionId: sesionId is int
                      ? Value(sesionId)
                      : const Value.absent(),
                ),
              );
        } else {
          await (_db.update(
            _db.cajaMovimientosTable,
          )..where((t) => t.id.equals(idLocal))).write(
            CajaMovimientosTableCompanion(
              tipo: Value(tipo),
              referenciaTipo: Value(refTipo),
              referenciaId: Value(referenciaId),
              monto: Value(monto),
              formaPago: Value(forma),
              saldoAnterior: Value(saldoAnterior),
              saldoNuevo: Value(saldoNuevo),
              fecha: Value(fecha),
              sesionId: sesionId is int
                  ? Value(sesionId)
                  : const Value.absent(),
            ),
          );
        }
      } catch (e) {
        debugPrint('SyncPull caja_mov skip id_local=$idLocal: $e');
      }
    }
    debugPrint('SyncPull: caja_movimientos ${movs.length}');
  }

  Future<void> _pullFios(String negocioId) async {
    final rows = await _client.select(
      table: 'fios',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    for (final r in rows) {
      final idLocal = r['id_local'];
      final nombre = (r['nombre_cliente'] as String?) ?? '';
      if (nombre.isEmpty) continue;
      dynamic existing;
      if (idLocal is int) {
        existing = await (_db.select(
          _db.fiosTable,
        )..where((t) => t.id.equals(idLocal))).getSingleOrNull();
      }
      final fecha = DateTime.tryParse('${r['fecha'] ?? ''}') ?? DateTime.now();
      if (existing == null) {
        await _db
            .into(_db.fiosTable)
            .insert(
              FiosTableCompanion.insert(
                nombreCliente: nombre,
                montoOriginal: _toDouble(r['monto_original']),
                saldoPendiente: _toDouble(r['saldo_pendiente']),
                montoAbonado: Value(_toDouble(r['monto_abonado'])),
                fecha: Value(fecha),
                nota: Value(r['nota'] as String?),
                estado: Value((r['estado'] as String?) ?? 'pendiente'),
                ventaId: Value(r['venta_id_local'] as int?),
              ),
            );
      } else {
        await (_db.update(
          _db.fiosTable,
        )..where((t) => t.id.equals(existing.id as int))).write(
          FiosTableCompanion(
            montoAbonado: Value(_toDouble(r['monto_abonado'])),
            saldoPendiente: Value(_toDouble(r['saldo_pendiente'])),
            estado: Value((r['estado'] as String?) ?? 'pendiente'),
          ),
        );
      }
    }
    debugPrint('SyncPull: fios ${rows.length}');
  }

  // ---------------------------------------------------------------------------
  // Inventario dinámico · PULL (multiempresa + merge multi-dispositivo por clave)
  // ---------------------------------------------------------------------------
  /// id_local remoto → id local (tipos)
  final Map<int, int> _mapTipoLocal = {};

  /// id_local remoto → id local (atributos)
  final Map<int, int> _mapAtributoLocal = {};

  Future<void> _pullTiposDinamicos(String negocioId) async {
    final rows = await _client.select(
      table: 'tipos_producto_dinamicos',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    _mapTipoLocal.clear();

    for (final r in rows) {
      final idLocalRemoto = r['id_local'];
      final clave = (r['clave'] as String?)?.trim() ?? '';
      final nombre = (r['nombre'] as String?)?.trim() ?? '';
      if (clave.isEmpty && nombre.isEmpty) continue;

      final activo = r['activo'] != false;
      final descripcion = r['descripcion'] as String?;
      final esSistema = r['es_sistema'] == true;
      final createdAt = r['created_at']?.toString();

      dynamic existing;
      if (idLocalRemoto is int) {
        existing = await (_db.select(
          _db.tiposProductoDinamicos,
        )..where((t) => t.id.equals(idLocalRemoto))).getSingleOrNull();
      }
      // Multi-dispositivo: misma clave = mismo tipo
      if (existing == null && clave.isNotEmpty) {
        existing = await (_db.select(
          _db.tiposProductoDinamicos,
        )..where((t) => t.clave.equals(clave))).getSingleOrNull();
      }

      late int localId;
      if (existing == null) {
        if (!activo) continue;
        localId = await _db
            .into(_db.tiposProductoDinamicos)
            .insert(
              TiposProductoDinamicosCompanion.insert(
                nombre: nombre.isEmpty ? clave : nombre,
                clave: clave.isEmpty
                    ? 't-${DateTime.now().millisecondsSinceEpoch}'
                    : clave,
                descripcion: Value(descripcion),
                esSistema: Value(esSistema),
                activo: Value(activo),
                createdAt: Value(createdAt),
              ),
            );
      } else {
        localId = existing.id as int;
        await (_db.update(
          _db.tiposProductoDinamicos,
        )..where((t) => t.id.equals(localId))).write(
          TiposProductoDinamicosCompanion(
            nombre: Value(nombre.isEmpty ? existing.nombre as String : nombre),
            clave: Value(clave.isEmpty ? existing.clave as String : clave),
            descripcion: Value(descripcion ?? existing.descripcion as String?),
            esSistema: Value(esSistema),
            activo: Value(activo),
            createdAt: Value(createdAt ?? existing.createdAt as String?),
          ),
        );
      }
      if (idLocalRemoto is int) {
        _mapTipoLocal[idLocalRemoto] = localId;
      }
    }
    debugPrint(
      'SyncPull: tipos_dinamicos ${rows.length} (map=${_mapTipoLocal.length})',
    );
  }

  Future<void> _pullAtributosDinamicos(String negocioId) async {
    final rows = await _client.select(
      table: 'atributos_producto_dinamicos',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    _mapAtributoLocal.clear();

    for (final r in rows) {
      final idLocalRemoto = r['id_local'];
      final tipoIdRemoto = r['tipo_id_local'];
      final clave = (r['clave'] as String?)?.trim() ?? '';
      final nombre = (r['nombre'] as String?)?.trim() ?? '';
      if (clave.isEmpty && nombre.isEmpty) continue;

      final tipoIdLocal = tipoIdRemoto is int
          ? (_mapTipoLocal[tipoIdRemoto] ?? tipoIdRemoto)
          : null;
      if (tipoIdLocal == null) continue;

      final tipoExiste = await (_db.select(
        _db.tiposProductoDinamicos,
      )..where((t) => t.id.equals(tipoIdLocal))).getSingleOrNull();
      if (tipoExiste == null) continue;

      final activo = r['activo'] != false;
      final tipoDato = (r['tipo_dato'] as String?) ?? 'texto';
      final requerido = r['requerido'] == true;
      final opcionesJson = r['opciones_json'] as String?;
      final orden = (r['orden'] as num?)?.toInt() ?? 0;

      dynamic existing;
      if (idLocalRemoto is int) {
        existing = await (_db.select(
          _db.atributosProductoDinamicos,
        )..where((t) => t.id.equals(idLocalRemoto))).getSingleOrNull();
      }
      if (existing == null && clave.isNotEmpty) {
        existing =
            await (_db.select(_db.atributosProductoDinamicos)..where(
                  (t) => t.tipoId.equals(tipoIdLocal) & t.clave.equals(clave),
                ))
                .getSingleOrNull();
      }

      late int localId;
      if (existing == null) {
        if (!activo) continue;
        localId = await _db
            .into(_db.atributosProductoDinamicos)
            .insert(
              AtributosProductoDinamicosCompanion.insert(
                tipoId: tipoIdLocal,
                nombre: nombre.isEmpty ? clave : nombre,
                clave: clave.isEmpty
                    ? 'a-${DateTime.now().millisecondsSinceEpoch}'
                    : clave,
                tipoDato: Value(tipoDato),
                requerido: Value(requerido),
                opcionesJson: Value(opcionesJson),
                orden: Value(orden),
                activo: Value(activo),
              ),
            );
      } else {
        localId = existing.id as int;
        await (_db.update(
          _db.atributosProductoDinamicos,
        )..where((t) => t.id.equals(localId))).write(
          AtributosProductoDinamicosCompanion(
            tipoId: Value(tipoIdLocal),
            nombre: Value(nombre.isEmpty ? existing.nombre as String : nombre),
            clave: Value(clave.isEmpty ? existing.clave as String : clave),
            tipoDato: Value(tipoDato),
            requerido: Value(requerido),
            opcionesJson: Value(
              opcionesJson ?? existing.opcionesJson as String?,
            ),
            orden: Value(orden),
            activo: Value(activo),
          ),
        );
      }
      if (idLocalRemoto is int) {
        _mapAtributoLocal[idLocalRemoto] = localId;
      }
    }
    debugPrint(
      'SyncPull: atributos_dinamicos ${rows.length} (map=${_mapAtributoLocal.length})',
    );
  }

  Future<void> _pullProductoTipoDinamico(String negocioId) async {
    final rows = await _client.select(
      table: 'producto_tipo_dinamico',
      filters: {'negocio_id': 'eq.$negocioId'},
    );

    for (final r in rows) {
      final productoId = r['producto_id_local'];
      final tipoIdRemoto = r['tipo_id_local'];
      if (productoId is! int || tipoIdRemoto is! int) continue;

      final tipoIdLocal = _mapTipoLocal[tipoIdRemoto] ?? tipoIdRemoto;
      final producto = await (_db.select(
        _db.productosTable,
      )..where((t) => t.id.equals(productoId))).getSingleOrNull();
      final tipo = await (_db.select(
        _db.tiposProductoDinamicos,
      )..where((t) => t.id.equals(tipoIdLocal))).getSingleOrNull();
      if (producto == null || tipo == null) continue;

      final updatedAt = r['updated_at']?.toString();
      final existing = await (_db.select(
        _db.productoTipoDinamico,
      )..where((t) => t.productoId.equals(productoId))).getSingleOrNull();

      if (existing == null) {
        await _db
            .into(_db.productoTipoDinamico)
            .insert(
              ProductoTipoDinamicoCompanion.insert(
                productoId: Value(productoId),
                tipoId: tipoIdLocal,
                updatedAt: Value(updatedAt),
              ),
            );
      } else {
        await (_db.update(
          _db.productoTipoDinamico,
        )..where((t) => t.productoId.equals(productoId))).write(
          ProductoTipoDinamicoCompanion(
            tipoId: Value(tipoIdLocal),
            updatedAt: Value(updatedAt ?? existing.updatedAt),
          ),
        );
      }
    }
    debugPrint('SyncPull: producto_tipo_dinamico ${rows.length}');
  }

  Future<void> _pullProductoAtributosDinamicos(String negocioId) async {
    final rows = await _client.select(
      table: 'producto_atributos_dinamicos',
      filters: {'negocio_id': 'eq.$negocioId'},
    );

    for (final r in rows) {
      final productoId = r['producto_id_local'];
      final atributoIdRemoto = r['atributo_id_local'];
      if (productoId is! int || atributoIdRemoto is! int) continue;

      final atributoIdLocal =
          _mapAtributoLocal[atributoIdRemoto] ?? atributoIdRemoto;
      final producto = await (_db.select(
        _db.productosTable,
      )..where((t) => t.id.equals(productoId))).getSingleOrNull();
      final atributo = await (_db.select(
        _db.atributosProductoDinamicos,
      )..where((t) => t.id.equals(atributoIdLocal))).getSingleOrNull();
      if (producto == null || atributo == null) continue;

      final valor = r['valor'] as String?;
      final existing =
          await (_db.select(_db.productoAtributosDinamicos)..where(
                (t) =>
                    t.productoId.equals(productoId) &
                    t.atributoId.equals(atributoIdLocal),
              ))
              .getSingleOrNull();

      if (existing == null) {
        await _db
            .into(_db.productoAtributosDinamicos)
            .insert(
              ProductoAtributosDinamicosCompanion.insert(
                productoId: productoId,
                atributoId: atributoIdLocal,
                valor: Value(valor),
              ),
            );
      } else {
        await (_db.update(_db.productoAtributosDinamicos)..where(
              (t) =>
                  t.productoId.equals(productoId) &
                  t.atributoId.equals(atributoIdLocal),
            ))
            .write(ProductoAtributosDinamicosCompanion(valor: Value(valor)));
      }
    }
    debugPrint('SyncPull: producto_atributos_dinamicos ${rows.length}');
  }

  EstadoCompra _estadoCompraFromRemote(dynamic raw) {
    final s = (raw?.toString() ?? 'borrador').toLowerCase().trim();
    for (final e in EstadoCompra.values) {
      if (e.name.toLowerCase() == s) return e;
    }
    return EstadoCompra.borrador;
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  static int? _toIntOrNull(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString().trim() ?? '');
  }
}
