import 'package:fiscogest_rd/features/comercial/data/enums/comercial_enums.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/tipo_cuenta.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/estado_asiento.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/estado_periodo.dart';
import 'package:fiscogest_rd/core/database/encrypted_connection.dart';
// ignore_for_file: experimental_member_use
import 'package:drift/drift.dart';
import 'package:riverpod/riverpod.dart';
import 'package:fiscogest_rd/core/database/migrations/migracion_002_agregar_campos_productos.dart';
import 'package:fiscogest_rd/features/clientes/data/dao/clientes_table.dart';
import 'package:fiscogest_rd/features/almacenes/data/dao/almacenes_table.dart';
import 'package:fiscogest_rd/features/presentaciones/data/dao/presentaciones_table.dart';
import 'package:fiscogest_rd/features/impuestos/data/dao/impuestos_table.dart';
import 'package:fiscogest_rd/features/transferencias/data/dao/transferencias_table.dart';
import 'package:fiscogest_rd/features/almacenes/data/dao/stock_almacen_table.dart';
import 'package:fiscogest_rd/features/configuracion/data/dao/configuracion_table.dart';
import 'package:fiscogest_rd/features/licencias/data/dao/licencias_table.dart';
import 'package:fiscogest_rd/features/licencias/data/dao/pedidos_licencia_table.dart';
import 'package:fiscogest_rd/features/licencias/data/dao/dispositivos_licencia_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/productos_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/entradas_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/salidas_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/existencias_table.dart';
import 'package:fiscogest_rd/features/inventario/data/database/tables/categoria_table.dart';
import 'package:fiscogest_rd/features/inventario/data/database/tables/marca_table.dart';
import 'package:fiscogest_rd/features/inventario/data/database/tables/unidad_medida_table.dart';
import 'package:fiscogest_rd/features/inventario/data/database/tables/kardex_table.dart';
import 'package:fiscogest_rd/features/ajustes_inventario/data/datasources/ajuste_inventario_database.dart';
import 'package:fiscogest_rd/features/inventario_fisico/data/database/tables/conteo_fisico_table.dart';
import 'package:fiscogest_rd/features/inventario_fisico/data/database/tables/diferencia_conteo_table.dart';
import 'package:fiscogest_rd/features/proveedores/data/dao/proveedores_table.dart';
import 'package:fiscogest_rd/features/seguridad/data/dao/usuarios_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/ventas_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/ventas_detalle_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/cotizaciones_table.dart';
import 'package:fiscogest_rd/features/ventas/data/dao/fios_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/cotizaciones_detalle_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/apartados_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/apartados_detalle_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/devoluciones_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/devoluciones_detalle_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/cuentas_cobrar_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/cuotas_cuenta_table.dart';
import 'package:fiscogest_rd/features/creditos/data/dao/parametros_credito_table.dart';
import 'package:fiscogest_rd/features/creditos/data/dao/referencias_credito_table.dart';
import 'package:fiscogest_rd/features/creditos/data/dao/solicitudes_credito_table.dart';
import 'package:fiscogest_rd/features/creditos/data/dao/pronto_pago_acuerdos_table.dart';

import 'package:fiscogest_rd/features/comercial/data/dao/cobros_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/cuentas_pagar_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/pagos_proveedor_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/descuentos_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/ofertas_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/kardex_comercial_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/caja_movimientos_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/caja_sesiones_table.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/cuentas_cobrar_dao.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/compras_table.dart';
import 'package:fiscogest_rd/features/gastos/data/dao/gastos_table.dart';
import 'package:fiscogest_rd/features/nomina/data/dao/empleados_table.dart';
import 'package:fiscogest_rd/features/nomina/data/dao/liquidaciones_table.dart';
import 'package:fiscogest_rd/features/nomina/data/dao/planillas_table.dart';
import 'package:fiscogest_rd/features/nomina/data/dao/planilla_lineas_table.dart';
import 'package:fiscogest_rd/features/e_cf/data/dao/ecfe_tables.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/detalle_compra_table.dart';
import 'package:fiscogest_rd/features/facturacion/data/dao/secuencias_ncf_table.dart';
import 'package:fiscogest_rd/features/facturacion/data/dao/notas_credito_table.dart';
import 'package:fiscogest_rd/features/ventas/data/dao/abonos_fiao_table.dart';
import 'package:fiscogest_rd/core/contabilidad/data/dao/plan_cuentas_table.dart';
import 'package:fiscogest_rd/core/contabilidad/data/dao/asientos_table.dart';
import 'package:fiscogest_rd/core/contabilidad/data/dao/lineas_asiento_table.dart';
import 'package:fiscogest_rd/core/contabilidad/data/dao/periodos_fiscales_table.dart';
import 'package:fiscogest_rd/core/contabilidad/data/dao/cajas_contables_table.dart';
import 'package:fiscogest_rd/core/contabilidad/data/dao/comprobantes_fiscales_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/tipos_producto_dinamicos_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/atributos_producto_dinamicos_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/producto_tipo_dinamico_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/producto_atributos_dinamicos_table.dart';
part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    ProductoAtributosDinamicos,
    ProductoTipoDinamico,
    AtributosProductoDinamicos,
    TiposProductoDinamicos,
    AbonosFiaoTable,
    LicenciasTable,
    PedidosLicenciaTable,
    DispositivosLicenciaTable,
    NotasCreditoTable,
    SecuenciasNcfTable,
    ClientesTable,
    ConfiguracionTable,
    ProductosTable,
    EntradasTable,
    SalidasTable,
    Categorias,
    Marcas,
    UnidadesMedida,
    KardexTable,
    AjusteInventarioTable,
    ConteosFisicos,
    DiferenciasConteo,
    ExistenciasTable,
    ProveedoresTable,
    UsuariosTable,
    VentasTable,
    VentasDetalleTable,
    CotizacionesTable,
    CotizacionesDetalleTable,
    ApartadosTable,
    ApartadosDetalleTable,
    DevolucionesTable,
    DevolucionesDetalleTable,
    CuentasCobrarTable,
    ParametrosCreditoTable,
    SolicitudesCreditoTable,
    ReferenciasCreditoTable,
    ProntoPagoAcuerdosTable,
    CobrosTable,
    CuotasCuentaTable,
    CuentasPagarTable,
    PagosProveedorTable,
    DescuentosTable,
    OfertasTable,
    KardexComercialTable,
    CajaMovimientosTable,
    CajaSesionesTable,
    ComprasTable,
    GastosTable,
    EcfeConfigTable,
    EcfeDocumentosTable,
    EcfeEventosTable,
    EcfeSecuenciasTable,
    EcfeSpecVersionTable,
    DetalleCompraTable,
    FiosTable,
    AlmacenesTable,
    StockAlmacenTable,
    TransferenciasTable,
    PresentacionesTable,
    ImpuestosTable,
    EmpleadosTable,
    PlanillasTable,
    PlanillaLineasTable,
    LiquidacionesTable,
    PlanCuentasTable,
    AsientosTable,
    LineasAsientoTable,
    PeriodosFiscalesTable,
    CajasContablesTable,
    ComprobantesFiscalesTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  factory AppDatabase() => _instance;

  AppDatabase._internal() : super(_openConnection());

  /// Constructor para pruebas con una conexión SQLite aislada.
  /// No modifica el singleton utilizado por la aplicación.
  AppDatabase.forTesting(super.executor);

  static final AppDatabase _instance = AppDatabase._internal();
  CuentasCobrarDao get cuentasCobrarDao => CuentasCobrarDao(this);
  @override
  int get schemaVersion => 104;
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS manifiesto_config_global (
          id INTEGER NOT NULL PRIMARY KEY CHECK (id = 1),
          imprimir INTEGER NOT NULL DEFAULT 1,
          titulo TEXT NOT NULL DEFAULT 'MANIFIESTO DE ENTREGA, TRANSPORTE Y RECEPCION DE MERCANCIAS',
          subtitulo TEXT NOT NULL DEFAULT 'PACKING LIST / BATCH LIST (LISTA DE LOTES)',
          prefijo_numero TEXT NOT NULL DEFAULT 'MNF',
          longitud_secuencia INTEGER NOT NULL DEFAULT 6,
          tipo_operacion TEXT NOT NULL DEFAULT 'TRASLADO_INTERNO',
          tipo_transporte TEXT NOT NULL DEFAULT 'FLOTA_PROPIA',
          transportista TEXT NOT NULL DEFAULT '',
          rnc_transportista TEXT NOT NULL DEFAULT '',
          conductor TEXT NOT NULL DEFAULT '',
          conductor_documento TEXT NOT NULL DEFAULT '',
          conductor_licencia TEXT NOT NULL DEFAULT '',
          conductor_telefono TEXT NOT NULL DEFAULT '',
          vehiculo TEXT NOT NULL DEFAULT '',
          placa TEXT NOT NULL DEFAULT '',
          precinto TEXT NOT NULL DEFAULT '',
          mostrar_transporte INTEGER NOT NULL DEFAULT 1,
          mostrar_vehiculo INTEGER NOT NULL DEFAULT 1,
          mostrar_conductor INTEGER NOT NULL DEFAULT 1,
          mostrar_precinto INTEGER NOT NULL DEFAULT 1,
          mostrar_recepcion INTEGER NOT NULL DEFAULT 1,
          mostrar_bultos_peso INTEGER NOT NULL DEFAULT 1,
          mostrar_firmas INTEGER NOT NULL DEFAULT 1,
          mostrar_retorno INTEGER NOT NULL DEFAULT 0,
          observaciones TEXT NOT NULL DEFAULT '',
          texto_precaucion TEXT NOT NULL DEFAULT '',
          actualizado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        )
      ''');
      await m.database.customStatement('''
        INSERT OR IGNORE INTO manifiesto_config_global (
          id, imprimir, titulo, subtitulo, prefijo_numero, longitud_secuencia,
          tipo_operacion, tipo_transporte, mostrar_transporte, mostrar_vehiculo,
          mostrar_conductor, mostrar_precinto, mostrar_recepcion,
          mostrar_bultos_peso, mostrar_firmas, mostrar_retorno
        ) VALUES (1,1,'MANIFIESTO DE ENTREGA, TRANSPORTE Y RECEPCION DE MERCANCIAS',
        'PACKING LIST / BATCH LIST (LISTA DE LOTES)','MNF',6,'TRASLADO_INTERNO',
        'FLOTA_PROPIA',1,1,1,1,1,1,1,0)
      ''');
      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS manifiesto_cabeceras (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          transferencia_id INTEGER NOT NULL UNIQUE,
          numero_manifiesto TEXT NOT NULL DEFAULT '',
          tipo_operacion TEXT NOT NULL DEFAULT 'TRASLADO_INTERNO',
          estado TEXT NOT NULL DEFAULT 'completado',
          tipo_transporte TEXT NOT NULL DEFAULT 'FLOTA_PROPIA',
          empresa_transporte TEXT NOT NULL DEFAULT '',
          rnc_transporte TEXT NOT NULL DEFAULT '',
          conductor TEXT NOT NULL DEFAULT '',
          documento_conductor TEXT NOT NULL DEFAULT '',
          licencia_conductor TEXT NOT NULL DEFAULT '',
          telefono_conductor TEXT NOT NULL DEFAULT '',
          vehiculo TEXT NOT NULL DEFAULT '',
          placa TEXT NOT NULL DEFAULT '',
          precinto TEXT NOT NULL DEFAULT '',
          fecha_programada_texto TEXT NOT NULL DEFAULT '',
          fecha_salida_texto TEXT NOT NULL DEFAULT '',
          fecha_cierre_texto TEXT NOT NULL DEFAULT '',
          direccion_destino TEXT NOT NULL DEFAULT '',
          documento_referencia TEXT NOT NULL DEFAULT '',
          estado_parada TEXT NOT NULL DEFAULT 'entregado_total',
          hora_llegada_texto TEXT NOT NULL DEFAULT '',
          hora_salida_texto TEXT NOT NULL DEFAULT '',
          cantidad_recibida REAL NOT NULL DEFAULT 0,
          cantidad_rechazada REAL NOT NULL DEFAULT 0,
          motivo_novedad TEXT NOT NULL DEFAULT '',
          observacion_recepcion TEXT NOT NULL DEFAULT '',
          recibido_por TEXT NOT NULL DEFAULT '',
          recibido_documento TEXT NOT NULL DEFAULT '',
          creado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
          actualizado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        )
      ''');
      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS manifiesto_detalles (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          transferencia_id INTEGER NOT NULL,
          linea_orden INTEGER NOT NULL DEFAULT 1,
          producto_id INTEGER NOT NULL DEFAULT 0,
          codigo TEXT NOT NULL DEFAULT '',
          descripcion TEXT NOT NULL DEFAULT '',
          lote_serie TEXT NOT NULL DEFAULT '',
          unidad_medida TEXT NOT NULL DEFAULT 'UND',
          cantidad_despachada REAL NOT NULL DEFAULT 0,
          cantidad_recibida REAL NOT NULL DEFAULT 0,
          cantidad_rechazada REAL NOT NULL DEFAULT 0,
          bultos INTEGER NOT NULL DEFAULT 0,
          peso_bruto_kg REAL NOT NULL DEFAULT 0,
          volumen_m3 REAL NOT NULL DEFAULT 0,
          motivo_novedad TEXT NOT NULL DEFAULT '',
          observacion TEXT NOT NULL DEFAULT ''
        )
      ''');
      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS manifiesto_actas_custodia (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          transferencia_id INTEGER NOT NULL,
          etapa TEXT NOT NULL DEFAULT '',
          nombre TEXT NOT NULL DEFAULT '',
          documento_identidad TEXT NOT NULL DEFAULT '',
          cargo TEXT NOT NULL DEFAULT '',
          firma_url TEXT NOT NULL DEFAULT '',
          evidencias_json TEXT NOT NULL DEFAULT '[]',
          geolocalizacion TEXT NOT NULL DEFAULT '',
          fecha_hora TEXT NOT NULL DEFAULT '',
          observacion TEXT NOT NULL DEFAULT ''
        )
      ''');

      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS tipos_producto_dinamicos (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          nombre TEXT NOT NULL,
          clave TEXT NOT NULL UNIQUE,
          descripcion TEXT NULL,
          es_sistema INTEGER NOT NULL DEFAULT 0,
          activo INTEGER NOT NULL DEFAULT 1,
          created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );
      ''');

      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS atributos_producto_dinamicos (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          tipo_id INTEGER NOT NULL REFERENCES tipos_producto_dinamicos(id) ON DELETE CASCADE,
          nombre TEXT NOT NULL,
          clave TEXT NOT NULL,
          tipo_dato TEXT NOT NULL DEFAULT 'texto',
          requerido INTEGER NOT NULL DEFAULT 0,
          opciones_json TEXT NULL,
          orden INTEGER NOT NULL DEFAULT 0,
          activo INTEGER NOT NULL DEFAULT 1,
          UNIQUE(tipo_id, clave)
        );
      ''');

      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS producto_tipo_dinamico (
          producto_id INTEGER NOT NULL PRIMARY KEY REFERENCES productos_table(id) ON DELETE CASCADE,
          tipo_id INTEGER NOT NULL REFERENCES tipos_producto_dinamicos(id),
          updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );
      ''');

      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS producto_atributos_dinamicos (
          producto_id INTEGER NOT NULL REFERENCES productos_table(id) ON DELETE CASCADE,
          atributo_id INTEGER NOT NULL REFERENCES atributos_producto_dinamicos(id),
          valor TEXT NULL,
          PRIMARY KEY (producto_id, atributo_id)
        );
      ''');

      await m.database.customStatement('''
        CREATE INDEX IF NOT EXISTS idx_atributos_dinamicos_tipo
        ON atributos_producto_dinamicos(tipo_id, activo, orden);
      ''');

      await m.database.customStatement('''
        CREATE INDEX IF NOT EXISTS idx_producto_atributos_producto
        ON producto_atributos_dinamicos(producto_id);
      ''');

      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS licencia_consumos_mensuales (
          recurso TEXT NOT NULL,
          periodo TEXT NOT NULL,
          cantidad INTEGER NOT NULL DEFAULT 0,
          PRIMARY KEY (recurso, periodo)
        );
      ''');
      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS moras_cuotas (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          cuenta_cobrar_id INTEGER NOT NULL REFERENCES cuentas_cobrar_table(id) ON DELETE CASCADE,
          cuota_id INTEGER NOT NULL REFERENCES cuotas_cuenta_table(id) ON DELETE CASCADE,
          monto_generado REAL NOT NULL DEFAULT 0,
          monto_pagado REAL NOT NULL DEFAULT 0,
          fecha_calculo_ms INTEGER NOT NULL,
          UNIQUE(cuota_id)
        );
      ''');
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_moras_cuotas_cuenta '
        'ON moras_cuotas(cuenta_cobrar_id, cuota_id)',
      );

      await m.database.customStatement('''
        CREATE UNIQUE INDEX IF NOT EXISTS
        idx_ecfe_secuencias_tipo_activo
        ON ecfe_secuencias_table (tipo_ecf)
        WHERE activo = 1;
      ''');
      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS promociones_comerciales (          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          nombre TEXT NOT NULL,
          descripcion TEXT NOT NULL,
          tipo TEXT NOT NULL,
          valor REAL NOT NULL,
          fecha_inicio TEXT NULL,
          fecha_fin TEXT NULL,
          activa INTEGER NOT NULL DEFAULT 1,
          minimo_cantidad INTEGER NULL,
          minimo_monto REAL NULL,
          negocio_id TEXT NULL

        );
      ''');
      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS promocion_productos (          promocion_id INTEGER NOT NULL,
          producto_id INTEGER NOT NULL,
          negocio_id TEXT NULL,
          PRIMARY KEY (promocion_id, producto_id)

        );
      ''');
      await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS promocion_categorias (          promocion_id INTEGER NOT NULL,
          categoria_id INTEGER NOT NULL,
          negocio_id TEXT NULL,
          PRIMARY KEY (promocion_id, categoria_id)

        );
      ''');
      await m.database.customStatement(_crearTablaManifiestoAlmacen);
      await m.database.customStatement(_crearTablaBitacora);
      await m.database.customStatement(_crearColaSincronizacion);
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // v104: negocio_id en tablas de promoción (filtrado multi-tenant local).
      if (from < 104) {
        for (final tabla in const [
          'promociones_comerciales',
          'promocion_productos',
          'promocion_categorias',
        ]) {
          final columnas = await m.database
              .customSelect('PRAGMA table_info($tabla)')
              .get();
          final existe = columnas.any((c) => c.data['name'] == 'negocio_id');
          if (!existe) {
            await m.database.customStatement(
              'ALTER TABLE $tabla ADD COLUMN negocio_id TEXT NULL',
            );
          }
        }
      }
      if (from < 103) {
        try {
          await m.addColumn(usuariosTable, usuariosTable.permisosAdicionales);
        } catch (_) {}
      }
      if (from < 101) {
        await m.database.customStatement('''
          CREATE TABLE IF NOT EXISTS manifiesto_config_global (
            id INTEGER NOT NULL PRIMARY KEY CHECK (id = 1),
            imprimir INTEGER NOT NULL DEFAULT 1,
            titulo TEXT NOT NULL DEFAULT 'MANIFIESTO DE ENTREGA, TRANSPORTE Y RECEPCION DE MERCANCIAS',
            subtitulo TEXT NOT NULL DEFAULT 'PACKING LIST / BATCH LIST (LISTA DE LOTES)',
            prefijo_numero TEXT NOT NULL DEFAULT 'MNF',
            longitud_secuencia INTEGER NOT NULL DEFAULT 6,
            tipo_operacion TEXT NOT NULL DEFAULT 'TRASLADO_INTERNO',
            tipo_transporte TEXT NOT NULL DEFAULT 'FLOTA_PROPIA',
            transportista TEXT NOT NULL DEFAULT '',
            rnc_transportista TEXT NOT NULL DEFAULT '',
            conductor TEXT NOT NULL DEFAULT '',
            conductor_documento TEXT NOT NULL DEFAULT '',
            conductor_licencia TEXT NOT NULL DEFAULT '',
            conductor_telefono TEXT NOT NULL DEFAULT '',
            vehiculo TEXT NOT NULL DEFAULT '',
            placa TEXT NOT NULL DEFAULT '',
            precinto TEXT NOT NULL DEFAULT '',
            mostrar_transporte INTEGER NOT NULL DEFAULT 1,
            mostrar_vehiculo INTEGER NOT NULL DEFAULT 1,
            mostrar_conductor INTEGER NOT NULL DEFAULT 1,
            mostrar_precinto INTEGER NOT NULL DEFAULT 1,
            mostrar_recepcion INTEGER NOT NULL DEFAULT 1,
            mostrar_bultos_peso INTEGER NOT NULL DEFAULT 1,
            mostrar_firmas INTEGER NOT NULL DEFAULT 1,
            mostrar_retorno INTEGER NOT NULL DEFAULT 0,
            observaciones TEXT NOT NULL DEFAULT '',
            texto_precaucion TEXT NOT NULL DEFAULT '',
            actualizado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
          )
        ''');
        await m.database.customStatement('''
          INSERT OR IGNORE INTO manifiesto_config_global (
            id, imprimir, titulo, subtitulo, prefijo_numero, longitud_secuencia,
            tipo_operacion, tipo_transporte, mostrar_transporte, mostrar_vehiculo,
            mostrar_conductor, mostrar_precinto, mostrar_recepcion,
            mostrar_bultos_peso, mostrar_firmas, mostrar_retorno
          ) VALUES (1,1,'MANIFIESTO DE ENTREGA, TRANSPORTE Y RECEPCION DE MERCANCIAS',
          'PACKING LIST / BATCH LIST (LISTA DE LOTES)','MNF',6,'TRASLADO_INTERNO',
          'FLOTA_PROPIA',1,1,1,1,1,1,1,0)
        ''');
        await m.database.customStatement('''
          CREATE TABLE IF NOT EXISTS manifiesto_cabeceras (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            transferencia_id INTEGER NOT NULL UNIQUE,
            numero_manifiesto TEXT NOT NULL DEFAULT '',
            tipo_operacion TEXT NOT NULL DEFAULT 'TRASLADO_INTERNO',
            estado TEXT NOT NULL DEFAULT 'completado',
            tipo_transporte TEXT NOT NULL DEFAULT 'FLOTA_PROPIA',
            empresa_transporte TEXT NOT NULL DEFAULT '',
            rnc_transporte TEXT NOT NULL DEFAULT '',
            conductor TEXT NOT NULL DEFAULT '',
            documento_conductor TEXT NOT NULL DEFAULT '',
            licencia_conductor TEXT NOT NULL DEFAULT '',
            telefono_conductor TEXT NOT NULL DEFAULT '',
            vehiculo TEXT NOT NULL DEFAULT '',
            placa TEXT NOT NULL DEFAULT '',
            precinto TEXT NOT NULL DEFAULT '',
            fecha_programada_texto TEXT NOT NULL DEFAULT '',
            fecha_salida_texto TEXT NOT NULL DEFAULT '',
            fecha_cierre_texto TEXT NOT NULL DEFAULT '',
            direccion_destino TEXT NOT NULL DEFAULT '',
            documento_referencia TEXT NOT NULL DEFAULT '',
            estado_parada TEXT NOT NULL DEFAULT 'entregado_total',
            hora_llegada_texto TEXT NOT NULL DEFAULT '',
            hora_salida_texto TEXT NOT NULL DEFAULT '',
            cantidad_recibida REAL NOT NULL DEFAULT 0,
            cantidad_rechazada REAL NOT NULL DEFAULT 0,
            motivo_novedad TEXT NOT NULL DEFAULT '',
            observacion_recepcion TEXT NOT NULL DEFAULT '',
            recibido_por TEXT NOT NULL DEFAULT '',
            recibido_documento TEXT NOT NULL DEFAULT '',
            creado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            actualizado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
          )
        ''');
        await m.database.customStatement('''
          CREATE TABLE IF NOT EXISTS manifiesto_detalles (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            transferencia_id INTEGER NOT NULL,
            linea_orden INTEGER NOT NULL DEFAULT 1,
            producto_id INTEGER NOT NULL DEFAULT 0,
            codigo TEXT NOT NULL DEFAULT '',
            descripcion TEXT NOT NULL DEFAULT '',
            lote_serie TEXT NOT NULL DEFAULT '',
            unidad_medida TEXT NOT NULL DEFAULT 'UND',
            cantidad_despachada REAL NOT NULL DEFAULT 0,
            cantidad_recibida REAL NOT NULL DEFAULT 0,
            cantidad_rechazada REAL NOT NULL DEFAULT 0,
            bultos INTEGER NOT NULL DEFAULT 0,
            peso_bruto_kg REAL NOT NULL DEFAULT 0,
            volumen_m3 REAL NOT NULL DEFAULT 0,
            motivo_novedad TEXT NOT NULL DEFAULT '',
            observacion TEXT NOT NULL DEFAULT ''
          )
        ''');
        await m.database.customStatement('''
          CREATE TABLE IF NOT EXISTS manifiesto_actas_custodia (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            transferencia_id INTEGER NOT NULL,
            etapa TEXT NOT NULL DEFAULT '',
            nombre TEXT NOT NULL DEFAULT '',
            documento_identidad TEXT NOT NULL DEFAULT '',
            cargo TEXT NOT NULL DEFAULT '',
            firma_url TEXT NOT NULL DEFAULT '',
            evidencias_json TEXT NOT NULL DEFAULT '[]',
            geolocalizacion TEXT NOT NULL DEFAULT '',
            fecha_hora TEXT NOT NULL DEFAULT '',
            observacion TEXT NOT NULL DEFAULT ''
          )
        ''');
      }
      if (from < 96) {
        await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS tipos_producto_dinamicos (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          nombre TEXT NOT NULL,
          clave TEXT NOT NULL UNIQUE,
          descripcion TEXT NULL,
          es_sistema INTEGER NOT NULL DEFAULT 0,
          activo INTEGER NOT NULL DEFAULT 1,
          created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );
      ''');

        await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS atributos_producto_dinamicos (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          tipo_id INTEGER NOT NULL REFERENCES tipos_producto_dinamicos(id) ON DELETE CASCADE,
          nombre TEXT NOT NULL,
          clave TEXT NOT NULL,
          tipo_dato TEXT NOT NULL DEFAULT 'texto',
          requerido INTEGER NOT NULL DEFAULT 0,
          opciones_json TEXT NULL,
          orden INTEGER NOT NULL DEFAULT 0,
          activo INTEGER NOT NULL DEFAULT 1,
          UNIQUE(tipo_id, clave)
        );
      ''');

        await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS producto_tipo_dinamico (
          producto_id INTEGER NOT NULL PRIMARY KEY REFERENCES productos_table(id) ON DELETE CASCADE,
          tipo_id INTEGER NOT NULL REFERENCES tipos_producto_dinamicos(id),
          updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );
      ''');

        await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS producto_atributos_dinamicos (
          producto_id INTEGER NOT NULL REFERENCES productos_table(id) ON DELETE CASCADE,
          atributo_id INTEGER NOT NULL REFERENCES atributos_producto_dinamicos(id),
          valor TEXT NULL,
          PRIMARY KEY (producto_id, atributo_id)
        );
      ''');

        await m.database.customStatement('''
        CREATE INDEX IF NOT EXISTS idx_atributos_dinamicos_tipo
        ON atributos_producto_dinamicos(tipo_id, activo, orden);
      ''');

        await m.database.customStatement('''
        CREATE INDEX IF NOT EXISTS idx_producto_atributos_producto
        ON producto_atributos_dinamicos(producto_id);
      ''');
      }

      // v95 F2: cajas contables y comprobantes fiscales (plano §5).
      if (from < 95) {
        try {
          await m.createTable(cajasContablesTable);
        } catch (_) {}
        try {
          await m.createTable(comprobantesFiscalesTable);
        } catch (_) {}
      }
      if (from < 94) {
        try {
          await m.createTable(periodosFiscalesTable);
        } catch (_) {}
      }
      // v93: lineas de asiento en centavos enteros (debe_cents / haber_cents).
      if (from < 93) {
        try {
          await m.database.customStatement(
            'CREATE TABLE IF NOT EXISTS lineas_asiento_table_v93 ('
            'id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
            'asiento_id INTEGER NOT NULL REFERENCES asientos_table (id), '
            'cuenta_id INTEGER NOT NULL REFERENCES plan_cuentas_table (id), '
            'debe_cents INTEGER NOT NULL DEFAULT 0, '
            'haber_cents INTEGER NOT NULL DEFAULT 0, '
            'concepto_linea TEXT NULL'
            ');',
          );
          final info = await m.database
              .customSelect('PRAGMA table_info("lineas_asiento_table")')
              .get();
          final names = info.map((r) => r.data['name'] as String).toSet();
          if (names.contains('debe') && names.contains('haber')) {
            await m.database.customStatement(
              'INSERT INTO lineas_asiento_table_v93 '
              '(id, asiento_id, cuenta_id, debe_cents, haber_cents, concepto_linea) '
              'SELECT id, asiento_id, cuenta_id, '
              'CAST(ROUND(debe * 100.0) AS INTEGER), '
              'CAST(ROUND(haber * 100.0) AS INTEGER), '
              'concepto_linea FROM lineas_asiento_table;',
            );
            await m.database.customStatement(
              'DROP TABLE lineas_asiento_table;',
            );
            await m.database.customStatement(
              'ALTER TABLE lineas_asiento_table_v93 RENAME TO lineas_asiento_table;',
            );
          } else {
            await m.database.customStatement(
              'DROP TABLE IF EXISTS lineas_asiento_table_v93;',
            );
            try {
              await m.createTable(lineasAsientoTable);
            } catch (_) {}
          }
        } catch (_) {}
        try {
          await m.createTable(planCuentasTable);
        } catch (_) {}
        try {
          await m.createTable(asientosTable);
        } catch (_) {}
        try {
          await m.createTable(lineasAsientoTable);
        } catch (_) {}
      }
      if (from < 92) {
        try {
          await m.createTable(planCuentasTable);
        } catch (_) {}
        try {
          await m.createTable(asientosTable);
        } catch (_) {}
        try {
          await m.createTable(lineasAsientoTable);
        } catch (_) {}
      }
      if (from < 91) {
        try {
          await m.createTable(liquidacionesTable);
        } catch (_) {}
      }
      if (from < 90) {
        try {
          await m.addColumn(empleadosTable, empleadosTable.banco);
        } catch (_) {}
        try {
          await m.addColumn(empleadosTable, empleadosTable.tipoCuenta);
        } catch (_) {}
        try {
          await m.addColumn(empleadosTable, empleadosTable.numeroCuenta);
        } catch (_) {}
        try {
          await m.addColumn(empleadosTable, empleadosTable.formaPago);
        } catch (_) {}
      }
      if (from < 89) {
        try {
          await m.addColumn(planillasTable, planillasTable.tipoPeriodo);
        } catch (_) {}
        try {
          await m.addColumn(planillasTable, planillasTable.totalNeto);
        } catch (_) {}
        try {
          await m.addColumn(planillasTable, planillasTable.totalTssTrab);
        } catch (_) {}
        try {
          await m.addColumn(planillasTable, planillasTable.totalIsr);
        } catch (_) {}
        try {
          await m.addColumn(planillasTable, planillasTable.totalCostoEmpleador);
        } catch (_) {}
        try {
          await m.addColumn(planillasTable, planillasTable.fechaPago);
        } catch (_) {}
        try {
          await m.addColumn(
            planillaLineasTable,
            planillaLineasTable.afpPatronal,
          );
        } catch (_) {}
        try {
          await m.addColumn(
            planillaLineasTable,
            planillaLineasTable.sfsPatronal,
          );
        } catch (_) {}
        try {
          await m.addColumn(
            planillaLineasTable,
            planillaLineasTable.srlPatronal,
          );
        } catch (_) {}
        try {
          await m.addColumn(
            planillaLineasTable,
            planillaLineasTable.fondoSolidaridad,
          );
        } catch (_) {}
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.infotep);
        } catch (_) {}
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.tssAfp);
        } catch (_) {}
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.tssSfs);
        } catch (_) {}
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.isr);
        } catch (_) {}
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.montoNeto);
        } catch (_) {}
      }

      if (from < 88) {
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.tssAfp);
        } catch (_) {}
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.tssSfs);
        } catch (_) {}
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.isr);
        } catch (_) {}
        try {
          await m.addColumn(planillaLineasTable, planillaLineasTable.montoNeto);
        } catch (_) {}
      }
      if (from < 87) {
        try {
          await m.createTable(planillasTable);
        } catch (_) {}
        try {
          await m.createTable(planillaLineasTable);
        } catch (_) {}
      }
      if (from < 86) {
        try {
          await m.createTable(empleadosTable);
        } catch (_) {}
      }
      if (from < 85) {
        try {
          await m.addColumn(licenciasTable, licenciasTable.pruebaInicio);
        } catch (_) {}
        try {
          await m.addColumn(licenciasTable, licenciasTable.pruebaFin);
        } catch (_) {}
        try {
          await m.addColumn(licenciasTable, licenciasTable.graciaFin);
        } catch (_) {}
      }
      if (from < 84) {
        await m.database.customStatement('''
          CREATE TABLE IF NOT EXISTS licencia_consumos_mensuales (
            recurso TEXT NOT NULL,
            periodo TEXT NOT NULL,
            cantidad INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (recurso, periodo)
          );
        ''');
      }
      if (from < 83) {
        await m.database.customStatement('''
          CREATE TABLE IF NOT EXISTS moras_cuotas (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            cuenta_cobrar_id INTEGER NOT NULL REFERENCES cuentas_cobrar_table(id) ON DELETE CASCADE,
            cuota_id INTEGER NOT NULL REFERENCES cuotas_cuenta_table(id) ON DELETE CASCADE,
            monto_generado REAL NOT NULL DEFAULT 0,
            monto_pagado REAL NOT NULL DEFAULT 0,
            fecha_calculo_ms INTEGER NOT NULL,
            UNIQUE(cuota_id)
          );
        ''');
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_moras_cuotas_cuenta '
          'ON moras_cuotas(cuenta_cobrar_id, cuota_id)',
        );
      }
      if (from < 80) {
        await m.addColumn(productosTable, productosTable.costoPromedio);
      }
      // Fase A fiao: tabla abonos + columna fecha compromiso (idempotente)
      try {
        await m.createTable(abonosFiaoTable);
      } catch (_) {}

      // V74: teléfono y clienteId en fios (avisos WhatsApp robustos)
      if (from < 74) {
        try {
          await m.addColumn(fiosTable, fiosTable.clienteId);
        } catch (_) {}
        try {
          await m.addColumn(fiosTable, fiosTable.telefono);
        } catch (_) {}
      }

      try {
        await m.addColumn(fiosTable, fiosTable.fechaCompromiso);
      } catch (_) {}
      try {} catch (_) {}

      if (from < 70) {
        await m.database.customStatement('''
        CREATE TABLE IF NOT EXISTS promociones_comerciales (          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          nombre TEXT NOT NULL,
          descripcion TEXT NOT NULL,
          tipo TEXT NOT NULL,
          valor REAL NOT NULL,
          fecha_inicio TEXT NULL,
          fecha_fin TEXT NULL,
          activa INTEGER NOT NULL DEFAULT 1,
          minimo_cantidad INTEGER NULL,
          minimo_monto REAL NULL,
          negocio_id TEXT NULL

        );
      ''');
      }

      if (from < 71) {
        await m.database.customStatement('''
          CREATE TABLE IF NOT EXISTS promocion_productos (            promocion_id INTEGER NOT NULL,
            producto_id INTEGER NOT NULL,
            negocio_id TEXT NULL,
            PRIMARY KEY (promocion_id, producto_id)

          );
        ''');
        await m.database.customStatement('''
          CREATE TABLE IF NOT EXISTS promocion_categorias (            promocion_id INTEGER NOT NULL,
            categoria_id INTEGER NOT NULL,
            negocio_id TEXT NULL,
            PRIMARY KEY (promocion_id, categoria_id)

          );
        ''');
      }

      // H-20: Una sola secuencia ACTIVA por tipo e-CF (índice único parcial).
      // Escalable: la BD impide el duplicado aunque falle la lógica de aplicación.
      // H-23: puede ejecutarse antes de createTable(ecfe*) en BD muy antiguas.
      if (from < 72) {
        try {
          // 1) Limpiar posibles duplicados activos (conserva el de menor id).
          await m.database.customStatement('''
            UPDATE ecfe_secuencias_table
            SET activo = 0
            WHERE id NOT IN (
              SELECT MIN(id)
              FROM ecfe_secuencias_table
              WHERE activo = 1
              GROUP BY tipo_ecf
            )
            AND activo = 1;
          ''');
          // 2) Índice único parcial: solo una fila con activo=1 por tipo_ecf.
          await m.database.customStatement('''
            CREATE UNIQUE INDEX IF NOT EXISTS idx_ecfe_secuencias_tipo_activo
            ON ecfe_secuencias_table (tipo_ecf)
            WHERE activo = 1;
          ''');
        } catch (_) {
          // Tabla aún no creada en este salto de versión; se creará en bloques < 50/48.
        }
      }

      if (from < 69) {
        try {
          await m.database.customStatement(
            "ALTER TABLE configuracion_table ADD COLUMN transf_titulo_manifiesto TEXT NOT NULL DEFAULT 'MANIFIESTO DE TRANSFERENCIA INTER-ALMACÉN'",
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            "ALTER TABLE configuracion_table ADD COLUMN transf_subtitulo_manifiesto TEXT NOT NULL DEFAULT 'PACKING LIST / BATCH LIST (LISTA DE LOTES)'",
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            "ALTER TABLE configuracion_table ADD COLUMN transf_transportista_default TEXT NOT NULL DEFAULT ''",
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            "ALTER TABLE configuracion_table ADD COLUMN transf_observaciones_default TEXT NOT NULL DEFAULT 'Verificar cantidades y estado del producto al momento de la recepción en el Almacén Destino. Reportar cualquier discrepancia de inmediato.'",
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE configuracion_table ADD COLUMN transf_mostrar_firmas INTEGER NOT NULL DEFAULT 1',
          );
        } catch (_) {}
      }

      if (from < 68) {
        try {
          await m.database.customStatement(
            'ALTER TABLE configuracion_table ADD COLUMN transf_imprimir_manifiesto INTEGER NOT NULL DEFAULT 1',
          );
        } catch (_) {}
      }

      if (from < 67) {
        try {
          await m.addColumn(cuentasCobrarTable, cuentasCobrarTable.tasaInteres);
        } catch (_) {}
        try {
          await m.addColumn(
            cuentasCobrarTable,
            cuentasCobrarTable.numeroCuotas,
          );
        } catch (_) {}
        try {
          await m.addColumn(
            cuentasCobrarTable,
            cuentasCobrarTable.montoInteresTotal,
          );
        } catch (_) {}
        try {
          await m.addColumn(cuotasCuentaTable, cuotasCuentaTable.montoCapital);
        } catch (_) {}
        try {
          await m.addColumn(cuotasCuentaTable, cuotasCuentaTable.montoInteres);
        } catch (_) {}
      }

      if (from < 66) {
        try {
          await m.createTable(prontoPagoAcuerdosTable);
        } catch (_) {
          try {
            await m.database.customStatement("""
CREATE TABLE IF NOT EXISTS pronto_pago_acuerdos (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  cuenta_id INTEGER NOT NULL REFERENCES cuentas_cobrar_table (id),
  estado TEXT NOT NULL DEFAULT 'activo',
  capital_pendiente REAL NOT NULL,
  interes_pendiente REAL NOT NULL,
  descuento_interes_pct REAL NOT NULL DEFAULT 0.0,
  descuento_monto REAL NOT NULL DEFAULT 0.0,
  interes_tras_descuento REAL NOT NULL,
  monto_liquidacion REAL NOT NULL,
  cuotas_pendientes INTEGER NOT NULL DEFAULT 0,
  notas TEXT NOT NULL DEFAULT '',
  usuario_id INTEGER NULL,
  creado_en INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  aplicado_en INTEGER NULL
);
""");
          } catch (_) {}
        }
      }

      if (from < 65) {
        try {
          await m.addColumn(clientesTable, clientesTable.ingresoMensual);
        } catch (_) {
          try {
            await m.database.customStatement(
              'ALTER TABLE clientes ADD COLUMN ingreso_mensual REAL NOT NULL DEFAULT 0.0',
            );
          } catch (_) {}
        }
        try {
          await m.addColumn(clientesTable, clientesTable.limiteCuotaMensual);
        } catch (_) {
          try {
            await m.database.customStatement(
              'ALTER TABLE clientes ADD COLUMN limite_cuota_mensual REAL NOT NULL DEFAULT 0.0',
            );
          } catch (_) {}
        }
        try {
          await m.addColumn(
            parametrosCreditoTable,
            parametrosCreditoTable.capacidadPagoPorcentaje,
          );
        } catch (_) {
          try {
            await m.database.customStatement(
              'ALTER TABLE parametros_credito_table ADD COLUMN capacidad_pago_porcentaje REAL NOT NULL DEFAULT 0.30',
            );
          } catch (_) {}
        }
      }
      if (from < 64) {
        try {
          await m.addColumn(
            cajaMovimientosTable,
            cajaMovimientosTable.sesionId,
          );
        } catch (_) {
          try {
            await m.database.customStatement(
              'ALTER TABLE caja_movimientos_table ADD COLUMN sesion_id INTEGER NULL',
            );
          } catch (_) {}
        }
      }

      // H-23: ALTER solo si la tabla ya existe (instalaciones previas a e-CF).
      if (from < 60) {
        await m.createTable(impuestosTable);
      }
      if (from < 61) {
        await m.addColumn(productosTable, productosTable.impuestoId);
      }
      if (from < 59) {
        await m.database.customStatement(
          "ALTER TABLE categorias ADD COLUMN codigo TEXT NOT NULL DEFAULT '';",
        );
        await m.database.customStatement(
          'ALTER TABLE categorias ADD COLUMN padre_id INTEGER NULL;',
        );
        await m.database.customStatement(
          'ALTER TABLE categorias ADD COLUMN itbis_por_ciento REAL NULL;',
        );
        await m.database.customStatement(
          'ALTER TABLE categorias ADD COLUMN activo INTEGER NOT NULL DEFAULT 1;',
        );
        await m.database.customStatement(
          "ALTER TABLE marcas ADD COLUMN codigo TEXT NOT NULL DEFAULT '';",
        );
        await m.database.customStatement(
          'ALTER TABLE marcas ADD COLUMN fabricante TEXT NULL;',
        );
        await m.database.customStatement(
          'ALTER TABLE marcas ADD COLUMN activo INTEGER NOT NULL DEFAULT 1;',
        );
        await m.database.customStatement(
          "ALTER TABLE unidades_medida ADD COLUMN codigo TEXT NOT NULL DEFAULT '';",
        );
        await m.database.customStatement(
          'ALTER TABLE unidades_medida ADD COLUMN factor_a_base REAL NOT NULL DEFAULT 1.0;',
        );
        await m.database.customStatement(
          'ALTER TABLE unidades_medida ADD COLUMN es_base INTEGER NOT NULL DEFAULT 0;',
        );
        await m.database.customStatement(
          'ALTER TABLE unidades_medida ADD COLUMN activo INTEGER NOT NULL DEFAULT 1;',
        );
        await m.createTable(presentacionesTable);
      }
      if (from < 58) {
        await m.createTable(stockAlmacenTable);
        await m.createTable(transferenciasTable);
      }
      if (from < 57) {
        await m.createTable(almacenesTable);
      }
      if (from < 97) {
        await m.database.customStatement(_crearTablaManifiestoAlmacen);
        // Migra los valores globales antiguos a cada almacén existente, para
        // conservar el formato actual y permitir luego personalizar cada origen.
        await m.database.customStatement('''
          INSERT OR IGNORE INTO manifiesto_almacen_config (
            almacen_id, imprimir, titulo, subtitulo, transportista, observaciones, mostrar_firmas
          )
          SELECT a.id, c.transf_imprimir_manifiesto, c.transf_titulo_manifiesto,
            c.transf_subtitulo_manifiesto, c.transf_transportista_default,
            c.transf_observaciones_default, c.transf_mostrar_firmas
          FROM almacenes a CROSS JOIN configuracion_table c
        ''');
      }
      if (from < 100) {
        try {
          await m.database.customStatement(
            "ALTER TABLE cola_sincronizacion ADD COLUMN negocio_id TEXT NOT NULL DEFAULT ''",
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_cola_sync_negocio_entidad '
            'ON cola_sincronizacion(negocio_id, entidad, estado, entidad_id)',
          );
        } catch (_) {}
      }
      if (from < 98) {
        await m.database.customStatement(
          "ALTER TABLE configuracion_table ADD COLUMN doc_alineacion_pie TEXT NOT NULL DEFAULT 'center'",
        );
      }
      if (from < 99) {
        // Normaliza compras rápidas antiguas, incluso las de versiones que
        // guardaron únicamente el nombre del proveedor genérico.
        await m.database.customStatement('''
          UPDATE compras_table
          SET forma_pago = 'contado', condicion_pago = 'contado', dias_credito = 0
          WHERE lower(trim(coalesce(observaciones, ''))) LIKE 'compra rápida (modo simplificado)%'
             OR lower(trim(coalesce(observaciones, ''))) LIKE 'compra rapida (modo simplificado)%'
             OR lower(trim(coalesce(nombre_proveedor, ''))) IN ('compra rápida', 'compra rapida')
        ''');
        // Retira obligaciones falsas no abonadas que coincidan exactamente
        // con una Compra rápida; conserva las que ya tienen movimientos.
        await m.database.customStatement('''
          DELETE FROM cuentas_pagar_table
          WHERE lower(trim(concepto)) IN ('compra compra rápida', 'compra compra rapida')
            AND NOT EXISTS (
              SELECT 1 FROM pagos_proveedor_table p
              WHERE p.cuenta_pagar_id = cuentas_pagar_table.id
            )
            AND EXISTS (
              SELECT 1 FROM compras_table c
              WHERE c.proveedor_id = cuentas_pagar_table.proveedor_id
                AND c.total_compra = cuentas_pagar_table.monto
                AND c.fecha_emision = cuentas_pagar_table.fecha_emision
                AND (
                  lower(trim(coalesce(c.observaciones, ''))) LIKE 'compra rápida (modo simplificado)%'
                  OR lower(trim(coalesce(c.observaciones, ''))) LIKE 'compra rapida (modo simplificado)%'
                  OR lower(trim(coalesce(c.nombre_proveedor, ''))) IN ('compra rápida', 'compra rapida')
                )
            )
        ''');
      }
      if (from < 56) {
        await m.createTable(dispositivosLicenciaTable);
      }
      if (from < 55) {
        await m.createTable(licenciasTable);
        await m.createTable(pedidosLicenciaTable);
      }

      if (from < 52) {
        await m.database.customStatement(
          'CREATE TABLE IF NOT EXISTS ecfe_spec_version_table ('
          'id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
          'codigo TEXT NOT NULL, '
          'nombre TEXT NOT NULL, '
          'circular_dgii TEXT NULL, '
          "xsd_version TEXT NOT NULL DEFAULT '', "
          'notas TEXT NULL, '
          'activa_precert INTEGER NOT NULL DEFAULT 0, '
          'activa_cert INTEGER NOT NULL DEFAULT 0, '
          'activa_produccion INTEGER NOT NULL DEFAULT 0, '
          "checklist_json TEXT NOT NULL DEFAULT '[]', "
          'creado_en INTEGER NOT NULL, '
          'activado_en INTEGER NULL'
          ');',
        );
      }

      if (from < 50) {
        await m.database.customStatement(
          'CREATE TABLE IF NOT EXISTS ecfe_config_table ('
          'id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
          'habilitado INTEGER NOT NULL DEFAULT 0, '
          "ambiente TEXT NOT NULL DEFAULT 'deshabilitado', "
          "rnc_emisor TEXT NOT NULL DEFAULT '', "
          "razon_social_emisor TEXT NOT NULL DEFAULT '', "
          "ruta_certificado TEXT NOT NULL DEFAULT '', "
          "alias_certificado TEXT NOT NULL DEFAULT '', "
          "clave_certificado TEXT NOT NULL DEFAULT '', "
          "xsd_version TEXT NOT NULL DEFAULT '', "
          'actualizado_en INTEGER NOT NULL'
          ');',
        );
        await m.database.customStatement(
          'CREATE TABLE IF NOT EXISTS ecfe_documentos_table ('
          'id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
          'venta_id INTEGER NULL, '
          'tipo_ecf INTEGER NOT NULL, '
          'encf TEXT NULL, '
          "estado TEXT NOT NULL DEFAULT 'borrador', "
          'track_id TEXT NULL, '
          'codigo_respuesta TEXT NULL, '
          'mensaje_dgii TEXT NULL, '
          'ultimo_error TEXT NULL, '
          'xml_sin_firma TEXT NULL, '
          'xml_firmado TEXT NULL, '
          'creado_en INTEGER NOT NULL, '
          'actualizado_en INTEGER NULL'
          ');',
        );
        await m.database.customStatement(
          'CREATE TABLE IF NOT EXISTS ecfe_eventos_table ('
          'id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
          'documento_id INTEGER NOT NULL, '
          'paso TEXT NOT NULL, '
          'detalle TEXT NULL, '
          'ok INTEGER NOT NULL DEFAULT 1, '
          'creado_en INTEGER NOT NULL'
          ');',
        );
        await m.database.customStatement(
          'CREATE TABLE IF NOT EXISTS ecfe_secuencias_table ('
          'id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
          'tipo_ecf INTEGER NOT NULL, '
          'secuencia_actual INTEGER NOT NULL DEFAULT 0, '
          'secuencia_desde INTEGER NOT NULL DEFAULT 1, '
          'secuencia_hasta INTEGER NOT NULL DEFAULT 9999999999, '
          'fecha_vencimiento INTEGER NULL, '
          'activo INTEGER NOT NULL DEFAULT 1'
          ');',
        );
      }

      // V73: garantizar unicidad de secuencias e-CF.
      if (from < 73) {
        await m.database.customStatement('''
          UPDATE ecfe_secuencias_table
          SET activo = 0
          WHERE activo = 1
          AND id NOT IN (
            SELECT MIN(id)
            FROM ecfe_secuencias_table
            WHERE activo = 1
            GROUP BY tipo_ecf
          );
        ''');

        await m.database.customStatement('''
          CREATE UNIQUE INDEX IF NOT EXISTS
          idx_ecfe_secuencias_tipo_activo
          ON ecfe_secuencias_table (tipo_ecf)
          WHERE activo = 1;
        ''');
      }

      if (from < 46) {
        await m.createTable(gastosTable);
      }

      // H-23: asegurar columnas e-CF después de crear las tablas.
      final columnasEcfe = await customSelect(
        'PRAGMA table_info(ecfe_documentos_table)',
      ).get();

      if (columnasEcfe.isEmpty) {
        throw StateError(
          'H-23: ecfe_documentos_table no existe después de su creación.',
        );
      }

      final nombresColumnasEcfe = columnasEcfe
          .map((fila) => fila.read<String>('name'))
          .toSet();

      Future<void> asegurarColumnaEcfe(String nombre, String tipo) async {
        if (!nombresColumnasEcfe.contains(nombre)) {
          await m.database.customStatement(
            'ALTER TABLE ecfe_documentos_table ADD COLUMN $nombre $tipo;',
          );
          nombresColumnasEcfe.add(nombre);
        }
      }

      if (from < 62) {
        await asegurarColumnaEcfe('rnc_receptor', 'TEXT NULL');
      }

      if (from < 63) {
        await asegurarColumnaEcfe('nota_fiscal_json', 'TEXT NULL');
      }

      if (from < 54) {
        await asegurarColumnaEcfe('encf_referencia', 'TEXT NULL');
        await asegurarColumnaEcfe('motivo_anulacion', 'TEXT NULL');
      }

      if (from < 53) {
        await asegurarColumnaEcfe('codigo_seguridad', 'TEXT NULL');
      }

      if (from < 45) {
        await m.database.customStatement(_crearTablaBitacora);
        await m.database.customStatement(_crearColaSincronizacion);
      }
      if (from < 43) {
        await m.createTable(fiosTable);
      }
      if (from < 44) {
        for (final sql in [
          'ALTER TABLE usuarios_table ADD COLUMN requiere_setup_inicial INTEGER NOT NULL DEFAULT 1',
          'ALTER TABLE usuarios_table ADD COLUMN pregunta_recuperacion TEXT',
          'ALTER TABLE usuarios_table ADD COLUMN respuesta_hash TEXT',
        ]) {
          try {
            await m.database.customStatement(sql);
          } catch (_) {}
        }
      }
      if (from < 42) {
        await m.addColumn(ventasTable, ventasTable.comprobanteEntregaImpreso);
        await m.addColumn(ventasTable, ventasTable.fechaComprobanteEntrega);
      }

      if (from < 41) {
        await m.addColumn(clientesTable, clientesTable.whatsapp);
        await m.addColumn(ventasTable, ventasTable.clienteTelefono);
        await m.addColumn(ventasTable, ventasTable.clienteWhatsapp);
        await m.addColumn(ventasTable, ventasTable.clienteDireccion);
      }

      if (from < 40) {
        for (final sql in [
          'ALTER TABLE ventas_table ADD COLUMN numero_cuotas INTEGER NOT NULL DEFAULT 1',
          'ALTER TABLE ventas_table ADD COLUMN plazo_dias INTEGER NOT NULL DEFAULT 30',
          'ALTER TABLE ventas_table ADD COLUMN tasa_interes REAL NOT NULL DEFAULT 0.0',
          'ALTER TABLE ventas_table ADD COLUMN monto_interes REAL NOT NULL DEFAULT 0.0',
        ]) {
          try {
            await m.database.customStatement(sql);
          } catch (_) {
            // columna ya existe o nombre legacy
          }
        }
      }

      if (from < 33) {
        await m.createTable(notasCreditoTable);
      }
      if (from < 32) {
        await m.createTable(secuenciasNcfTable);
      }
      if (from < 31) {
        try {
          await m.database.customStatement(
            'ALTER TABLE productos_table ADD COLUMN stock_reservado REAL NOT NULL DEFAULT 0.0',
          );
        } catch (_) {}
      }
      if (from < 30) {
        await m.createTable(solicitudesCreditoTable);
        await m.createTable(referenciasCreditoTable);
      }

      if (from < 29) {
        await m.createTable(parametrosCreditoTable);
      }

      if (from < 28) {
        await m.createTable(cajaSesionesTable);
      }

      if (from < 2) {
        await m.createTable(entradasTable);
        await m.createTable(salidasTable);
      }
      if (from < 4) {
        await m.createTable(categorias);
        await m.createTable(marcas);
        await m.createTable(unidadesMedida);
      }
      if (from < 5) {
        await m.createTable(kardexTable);
      }
      if (from < 6) {
        await m.createTable(ajusteInventarioTable);
      }
      if (from < 7) {
        await m.createTable(conteosFisicos);
        await m.createTable(diferenciasConteo);
      }
      if (from < 8) {
        await m.createTable(existenciasTable);
      }
      if (from >= 8 && from < 9) {
        await m.alterTable(
          TableMigration(
            productosTable,
            newColumns: [productosTable.stockMaximo],
          ),
        );
        await m.alterTable(
          TableMigration(
            entradasTable,
            newColumns: [
              entradasTable.costoUnitario,
              entradasTable.observacion,
            ],
          ),
        );
        await m.alterTable(
          TableMigration(salidasTable, newColumns: [salidasTable.observacion]),
        );
        await m.alterTable(
          TableMigration(
            existenciasTable,
            newColumns: [
              existenciasTable.ubicacion,
              existenciasTable.fechaActualizacion,
            ],
          ),
        );
        await m.alterTable(TableMigration(ajusteInventarioTable));
        await m.alterTable(TableMigration(diferenciasConteo));
      }
      if (from < 10) {
        await m.createTable(proveedoresTable);
        await m.createTable(usuariosTable);
        await m.createTable(ventasTable);
        await m.createTable(ventasDetalleTable);
        await m.createTable(cotizacionesTable);
        await m.createTable(cotizacionesDetalleTable);
        await m.createTable(apartadosTable);
        await m.createTable(apartadosDetalleTable);
        await m.createTable(devolucionesTable);
        await m.createTable(devolucionesDetalleTable);
        await m.createTable(cuentasCobrarTable);
        await m.createTable(cobrosTable);
        await m.createTable(cuentasPagarTable);
        await m.createTable(descuentosTable);
        await m.createTable(ofertasTable);
        await m.createTable(kardexComercialTable);
        await m.createTable(cajaMovimientosTable);
      }
      if (from < 11) {
        await m.createTable(comprasTable);
        await m.createTable(detalleCompraTable);
      }
      if (from < 12) {
        await m.alterTable(
          TableMigration(
            clientesTable,
            newColumns: [clientesTable.saldoPendiente],
          ),
        );
      }
      if (from < 13) {
        await m.alterTable(
          TableMigration(
            productosTable,
            newColumns: [
              productosTable.gastosAsociados,
              productosTable.margenGanancia,
              productosTable.precioMinimo,
              productosTable.precioMayorista,
              productosTable.precioEspecial,
            ],
          ),
        );
      }
      if (from < 15) {
        await m.alterTable(
          TableMigration(
            productosTable,
            newColumns: [productosTable.stockReservado],
          ),
        );
      }
      if (from < 17) {
        try {
          await m.database.customStatement(
            'ALTER TABLE ventas_table ADD COLUMN costo_envio REAL DEFAULT 0.0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE ventas_table ADD COLUMN abono_inicial REAL DEFAULT 0.0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE ventas_table ADD COLUMN vencimiento TEXT',
          );
        } catch (_) {}
      }
      if (from < 18) {
        try {
          await m.database.customStatement(
            'ALTER TABLE ventas_table ADD COLUMN estado TEXT DEFAULT "pendiente"',
          );
        } catch (_) {}
      }
      if (from < 19) {
        try {
          await m.database.customStatement(
            'ALTER TABLE ventas_table ADD COLUMN numero_cotizacion TEXT',
          );
        } catch (_) {}
      }
      if (from < 20) {
        try {
          await m.database.customStatement(
            'ALTER TABLE compras_table ADD COLUMN fecha_vencimiento TEXT',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE compras_table ADD COLUMN fecha_recepcion TEXT',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE compras_table ADD COLUMN ncf TEXT NOT NULL DEFAULT ""',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE compras_table ADD COLUMN forma_pago TEXT NOT NULL DEFAULT "contado"',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE compras_table ADD COLUMN dias_credito INTEGER NOT NULL DEFAULT 0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN subtotal_linea REAL',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN base_imponible_linea REAL',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN itbis_linea REAL',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN total_linea REAL',
          );
        } catch (_) {}
      }
      if (from < 21) {
        await m.createTable(pagosProveedorTable);
      }
      if (from < 22) {
        await migrar002AgregarCamposProductos(m);
      }
      if (from < 23) {
        try {
          await m.database.customStatement(
            'ALTER TABLE proveedores_table ADD COLUMN whatsapp TEXT',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE proveedores_table ADD COLUMN limite_credito REAL NOT NULL DEFAULT 0.0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE proveedores_table ADD COLUMN condiciones_nota TEXT',
          );
        } catch (_) {}
      }
      if (from < 24) {
        try {
          await m.database.customStatement(
            "ALTER TABLE compras_table ADD COLUMN tipo_comprobante TEXT NOT NULL DEFAULT '01'",
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            "ALTER TABLE compras_table ADD COLUMN condicion_pago TEXT NOT NULL DEFAULT 'contado'",
          );
        } catch (_) {}
        await m.database.customStatement('''
          UPDATE compras_table
          SET estado = CASE CAST(estado AS INTEGER)
            WHEN 0 THEN 'borrador'
            WHEN 1 THEN 'confirmada'
            WHEN 2 THEN 'registrada'
            WHEN 3 THEN 'recibida'
            WHEN 4 THEN 'pagada'
            WHEN 5 THEN 'vencida'
            WHEN 6 THEN 'anulada'
            ELSE COALESCE(estado, 'borrador')
          END
          WHERE typeof(estado) = 'integer'
             OR (typeof(estado) = 'text' AND estado GLOB '[0-9]*');
        ''');
      }
      if (from < 25) {
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN flete_unitario REAL DEFAULT 0.0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN seguro_unitario REAL DEFAULT 0.0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN aranceles_unitario REAL DEFAULT 0.0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN gastos_unitario REAL DEFAULT 0.0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE detalle_compra_table ADD COLUMN costo_adquisicion REAL',
          );
        } catch (_) {}
      }
      if (from < 26) {
        try {
          await m.database.customStatement(
            "ALTER TABLE compras_table ADD COLUMN estado TEXT NOT NULL DEFAULT 'borrador'",
          );
        } catch (_) {}
      }
      if (from < 27) {
        try {
          await m.database.customStatement(
            'ALTER TABLE compras_table ADD COLUMN fecha_pago TEXT',
          );
        } catch (_) {}
      }
      if (from < 34) {
        final cols = <String, String>{
          'razon_social': "TEXT NOT NULL DEFAULT ''",
          'direccion': "TEXT NOT NULL DEFAULT ''",
          'telefono': "TEXT NOT NULL DEFAULT ''",
          'correo': "TEXT NOT NULL DEFAULT ''",
          'logo_url': "TEXT NOT NULL DEFAULT ''",
          'zona_horaria': "TEXT NOT NULL DEFAULT 'America/Santo_Domingo'",
          'formato_impresion': "TEXT NOT NULL DEFAULT 'Ticket 80mm'",
        };
        for (final e in cols.entries) {
          try {
            await m.database.customStatement(
              'ALTER TABLE configuracion_table ADD COLUMN ${e.key} ${e.value}',
            );
          } catch (_) {}
        }
      }

      if (from < 35) {
        final cols = <String, String>{
          'doc_mostrar_logo': 'INTEGER NOT NULL DEFAULT 1',
          'doc_mostrar_rnc': 'INTEGER NOT NULL DEFAULT 1',
          'doc_mostrar_direccion': 'INTEGER NOT NULL DEFAULT 1',
          'doc_mostrar_telefono': 'INTEGER NOT NULL DEFAULT 1',
          'doc_mostrar_correo': 'INTEGER NOT NULL DEFAULT 1',
          'doc_mostrar_ncf': 'INTEGER NOT NULL DEFAULT 1',
          'doc_mostrar_cliente': 'INTEGER NOT NULL DEFAULT 1',
          'doc_mostrar_itbis_desglose': 'INTEGER NOT NULL DEFAULT 1',
          'doc_pie_pagina':
              "TEXT NOT NULL DEFAULT 'Gracias por su preferencia'",
        };
        for (final e in cols.entries) {
          try {
            await m.database.customStatement(
              'ALTER TABLE configuracion_table ADD COLUMN ${e.key} ${e.value}',
            );
          } catch (_) {}
        }
      }

      if (from < 36) {
        try {
          await m.database.customStatement(
            "ALTER TABLE configuracion_table ADD COLUMN prefijo_contado TEXT NOT NULL DEFAULT 'C'",
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            "ALTER TABLE configuracion_table ADD COLUMN prefijo_credito TEXT NOT NULL DEFAULT 'CR'",
          );
        } catch (_) {}
      }

      if (from < 37) {
        try {
          await m.database.customStatement(
            "ALTER TABLE configuracion_table ADD COLUMN caja_forma_pago_default TEXT NOT NULL DEFAULT 'efectivo'",
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE configuracion_table ADD COLUMN caja_permitir_tarjeta INTEGER NOT NULL DEFAULT 1',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE configuracion_table ADD COLUMN caja_permitir_transferencia INTEGER NOT NULL DEFAULT 1',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE configuracion_table ADD COLUMN caja_permitir_cheque INTEGER NOT NULL DEFAULT 0',
          );
        } catch (_) {}
        try {
          await m.database.customStatement(
            'ALTER TABLE configuracion_table ADD COLUMN caja_exigir_sesion INTEGER NOT NULL DEFAULT 0',
          );
        } catch (_) {}
      }

      if (from < 38) {
        try {
          await m.database.customStatement(
            'ALTER TABLE configuracion_table ADD COLUMN modo_simplificado INTEGER NOT NULL DEFAULT 0',
          );
        } catch (_) {}
      }

      if (from < 39) {
        await m.createTable(cuotasCuentaTable);
      }

      if (from < 81) {
        final colsVentas = await m.database
            .customSelect('PRAGMA table_info(ventas_table)')
            .get();
        if (!colsVentas.any((r) => r.read<String>('name') == 'almacen_id')) {
          await m.database.customStatement(
            'ALTER TABLE ventas_table ADD COLUMN almacen_id INTEGER NULL',
          );
        }
        final colsCaja = await m.database
            .customSelect('PRAGMA table_info(caja_sesiones_table)')
            .get();
        if (!colsCaja.any((r) => r.read<String>('name') == 'almacen_id')) {
          await m.database.customStatement(
            'ALTER TABLE caja_sesiones_table ADD COLUMN almacen_id INTEGER NULL',
          );
        }
      }

      if (from < 82) {
        final colsCompras = await m.database
            .customSelect('PRAGMA table_info(compras_table)')
            .get();
        if (!colsCompras.any((r) => r.read<String>('name') == 'almacen_id')) {
          await m.database.customStatement(
            'ALTER TABLE compras_table ADD COLUMN almacen_id INTEGER NULL',
          );
        }
      }
      if (from < 102) {
        final columnas = await m.database
            .customSelect('PRAGMA table_info(ventas_table)')
            .get();
        if (!columnas.any(
          (r) => r.read<String>('name') == 'efectivo_recibido',
        )) {
          await m.addColumn(ventasTable, ventasTable.efectivoRecibido);
        }
      }
    },
  );
}

const _crearTablaBitacora = '''
  CREATE TABLE IF NOT EXISTS bitacora_operaciones (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    fecha TEXT NOT NULL,
    usuario_id INTEGER NOT NULL DEFAULT 0,
    accion TEXT NOT NULL,
    entidad TEXT NOT NULL,
    entidad_id INTEGER,
    resumen TEXT NOT NULL,
    datos TEXT
  )
  ''';

const _crearColaSincronizacion = '''
  CREATE TABLE IF NOT EXISTS cola_sincronizacion (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    fecha_creacion TEXT NOT NULL,
    entidad TEXT NOT NULL,
    negocio_id TEXT NOT NULL DEFAULT '',
    entidad_id INTEGER NOT NULL DEFAULT 0,
    accion TEXT NOT NULL,
    payload TEXT NOT NULL,
    estado TEXT NOT NULL DEFAULT 'pendiente',
    intentos INTEGER NOT NULL DEFAULT 0,
    ultimo_error TEXT
  )
  ''';

LazyDatabase _openConnection() {
  return openEncryptedConnection(
    plainName: 'fiscogest_rd.sqlite',
    encryptedName: 'fiscogest_rd.enc.sqlite',
  );
}

final appDatabaseProvider = Provider((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

const _crearTablaManifiestoAlmacen = '''
  CREATE TABLE IF NOT EXISTS manifiesto_almacen_config (
    almacen_id INTEGER NOT NULL PRIMARY KEY,
    imprimir INTEGER NOT NULL DEFAULT 1,
    titulo TEXT NOT NULL DEFAULT 'MANIFIESTO DE TRANSFERENCIA INTER-ALMACÉN',
    subtitulo TEXT NOT NULL DEFAULT 'PACKING LIST / BATCH LIST (LISTA DE LOTES)',
    transportista TEXT NOT NULL DEFAULT '',
    observaciones TEXT NOT NULL DEFAULT 'Verificar cantidades y estado del producto al momento de la recepción en el Almacén Destino. Reportar cualquier discrepancia de inmediato.',
    mostrar_firmas INTEGER NOT NULL DEFAULT 1,
    actualizado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
  );
''';
