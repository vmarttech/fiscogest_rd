import 'dart:convert';

import 'package:fiscogest_rd/core/auth/permisos_roles.dart';
import 'package:fiscogest_rd/core/sync/supabase/roles_acceso_sync.dart';

class PermisoCatalogoItem {
  const PermisoCatalogoItem({
    required this.codigo,
    required this.grupo,
    required this.titulo,
    this.descripcion = '',
  });

  final String codigo;
  final String grupo;
  final String titulo;
  final String descripcion;
}

const permisosCatalogo = <PermisoCatalogoItem>[
  PermisoCatalogoItem(
    codigo: Permiso.dashboardVer,
    grupo: 'Principal',
    titulo: 'Dashboard / Inicio',
    descripcion: 'Resumen principal del negocio.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.ventasCotizar,
    grupo: 'Ventas y Caja',
    titulo: 'Ventas / Cotizaciones',
    descripcion: 'Crear y abrir ventas del módulo comercial.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.ventasHistorial,
    grupo: 'Ventas y Caja',
    titulo: 'Historial de ventas',
    descripcion: 'Consultar documentos y ventas registradas.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.cajaCobrar,
    grupo: 'Ventas y Caja',
    titulo: 'Caja / Cobro',
    descripcion: 'Usar la estación de cobro.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.fiaoUsar,
    grupo: 'Ventas y Caja',
    titulo: 'Fiao / Cuenta corriente',
    descripcion: 'Operar ventas a crédito interno del mostrador.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.inventarioVer,
    grupo: 'Inventario',
    titulo: 'Ver inventario',
    descripcion: 'Ver productos y existencias.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.inventarioEditar,
    grupo: 'Inventario',
    titulo: 'Editar inventario',
    descripcion: 'Modificar fichas y disponibilidad de productos.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.kardexVer,
    grupo: 'Inventario',
    titulo: 'Kárdex e inventario físico',
    descripcion: 'Movimientos, conteos físicos y ajustes.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.clientesVer,
    grupo: 'Clientes y Crédito',
    titulo: 'Ver clientes',
    descripcion: 'Consultar la cartera de clientes.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.clientesEditar,
    grupo: 'Clientes y Crédito',
    titulo: 'Editar clientes',
    descripcion: 'Crear y actualizar datos de clientes.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.creditosGestionar,
    grupo: 'Clientes y Crédito',
    titulo: 'Créditos formales',
    descripcion: 'Solicitudes, parámetros y cuentas de crédito.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.comprasGestionar,
    grupo: 'Compras y Catálogos',
    titulo: 'Compras',
    descripcion: 'Registrar órdenes y recepción de compra.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.catalogoGestionar,
    grupo: 'Compras y Catálogos',
    titulo: 'Catálogos y proveedores',
    descripcion: 'Proveedores, categorías, marcas, unidades y presentaciones.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.facturacionGestionar,
    grupo: 'Negocio',
    titulo: 'Facturación y NC',
    descripcion: 'Facturación electrónica y notas de crédito.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.reportesVer,
    grupo: 'Negocio',
    titulo: 'Reportes',
    descripcion: 'Indicadores, ventas, márgenes y gastos.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.nominaVer,
    grupo: 'Negocio',
    titulo: 'Ver nómina',
    descripcion: 'Consultar planillas y empleados.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.nominaGestionar,
    grupo: 'Negocio',
    titulo: 'Gestionar nómina',
    descripcion: 'Crear y modificar planillas de pago.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.configAdmin,
    grupo: 'Avanzado',
    titulo: 'Configuración avanzada',
    descripcion: 'Datos de empresa, parámetros e importación.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.clientesCrear,
    grupo: 'Clientes y Crédito',
    titulo: 'Crear clientes',
    descripcion: 'Registrar nuevos clientes (Admin, Vendedor, Créditos).',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.inventarioCostosVer,
    grupo: 'Inventario y Compras',
    titulo: 'Ver costos y márgenes',
    descripcion: 'Precio de compra, costo y utilidad por producto.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.inventarioCrear,
    grupo: 'Inventario y Compras',
    titulo: 'Crear productos',
    descripcion: 'Crear nuevas fichas de inventario.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.inventarioEliminar,
    grupo: 'Inventario y Compras',
    titulo: 'Eliminar productos',
    descripcion: 'Retirar productos del catálogo.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.promocionesGestionar,
    grupo: 'Inventario y Compras',
    titulo: 'Gestionar promociones',
    descripcion: 'Crear, editar, activar y eliminar promociones.',
  ),
  PermisoCatalogoItem(
    codigo: Permiso.comercialMargenesVer,
    grupo: 'Reportes y Comercial',
    titulo: 'Ver márgenes comerciales',
    descripcion: 'Ganancia, utilidad y rentabilidad gerencial.',
  ),
];

Set<String> permisosDesdeDinamico(dynamic raw) {
  final salida = <String>{};
  if (raw is Iterable) {
    for (final e in raw) {
      final valor = e.toString().trim();
      if (valor.isNotEmpty) salida.add(valor);
    }
  } else if (raw is String && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Iterable) {
        for (final e in decoded) {
          final valor = e.toString().trim();
          if (valor.isNotEmpty) salida.add(valor);
        }
      }
    } catch (_) {}
  }
  return salida;
}

List<String> permisosLimpiosLista(Set<String> valores) {
  final limpios = valores.where(Permiso.todos.contains).toList()..sort();
  return limpios;
}

String permisosLimpiosAJson(Set<String> valores) =>
    jsonEncode(permisosLimpiosLista(valores));

Set<String> permisosLimpiosDesdeDinamico(dynamic raw) =>
    permisosDesdeDinamico(raw).where(Permiso.todos.contains).toSet();

Set<String> permisosBaseDeRol(String rol) {
  final key = normalizarRol(rol);
  final set =
      RolesAccesoSync.permisosRuntime[key] ??
      permisosPorRol[key] ??
      const <String>{};
  if (set.contains('*')) return Set<String>.from(Permiso.todos);
  return Set<String>.from(set);
}

const String permisoDenegarPrefijo = '!';

Set<String> permisosPersonalizadosDesdeDinamico(dynamic raw) {
  final salida = <String>{};
  Iterable<dynamic>? fuente;
  if (raw is Iterable) {
    fuente = raw;
  } else if (raw is String && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Iterable) fuente = decoded;
    } catch (_) {}
  }
  if (fuente == null) return salida;
  for (final item in fuente) {
    final valor = item?.toString().trim() ?? '';
    if (valor.isEmpty) continue;
    if (valor.startsWith(permisoDenegarPrefijo)) {
      final codigo = valor.substring(1);
      if (Permiso.todos.contains(codigo)) salida.add(valor);
    } else if (Permiso.todos.contains(valor)) {
      salida.add(valor);
    }
  }
  return salida;
}

Set<String> permisosPersonalizadosConcedidos(Set<String> valores) =>
    valores.where((e) => !e.startsWith(permisoDenegarPrefijo)).toSet();

Set<String> permisosPersonalizadosDenegados(Set<String> valores) => valores
    .where((e) => e.startsWith(permisoDenegarPrefijo))
    .map((e) => e.substring(1))
    .toSet();

String permisosPersonalizadosAJson(Set<String> valores) {
  final limpios = valores.map((e) => e.trim()).where((e) {
    if (e.startsWith(permisoDenegarPrefijo)) {
      return Permiso.todos.contains(e.substring(1));
    }
    return Permiso.todos.contains(e);
  }).toList()..sort();
  return jsonEncode(limpios);
}
