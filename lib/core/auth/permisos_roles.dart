import 'package:fiscogest_rd/core/sync/supabase/roles_acceso_sync.dart';

/// API global de autorización.
/// Nuevos módulos = nuevo código de permiso + asignarlo a roles.
/// Nuevos perfiles = entrada en [permisosPorRol] + [rutaInicioPorRol].

// ─── Códigos de permiso (estables) ─────────────────────────────────────────
class Permiso {
  static const dashboardVer = 'dashboard.ver';
  static const ventasCotizar = 'ventas.cotizar';
  static const ventasHistorial = 'ventas.historial';
  static const cajaCobrar = 'caja.cobrar';
  static const inventarioVer = 'inventario.ver';
  static const inventarioEditar = 'inventario.editar';
  static const clientesVer = 'clientes.ver';
  static const clientesEditar = 'clientes.editar';

  static const clientesCrear = 'clientes.crear';
  static const clientesEliminar = 'clientes.eliminar';
  static const inventarioCrear = 'inventario.crear';
  static const inventarioEliminar = 'inventario.eliminar';
  static const inventarioCostosVer = 'inventario.costos.ver';
  static const promocionesGestionar = 'promociones.gestionar';
  static const comercialMargenesVer = 'comercial.margenes.ver';
  static const catalogoGestionar = 'catalogo.gestionar';
  static const comprasGestionar = 'compras.gestionar';
  static const creditosGestionar = 'creditos.gestionar';
  static const facturacionGestionar = 'facturacion.gestionar';
  static const reportesVer = 'reportes.ver';
  static const configAdmin = 'config.admin';
  static const usuariosGestionar = 'usuarios.gestionar';
  static const fiaoUsar = 'fiao.usar';
  static const kardexVer = 'kardex.ver';
  static const nominaVer = 'nomina.ver';
  static const nominaGestionar = 'nomina.gestionar';

  /// Todos los códigos conocidos (documentación / UI futura).
  static const todos = <String>{
    dashboardVer,
    ventasCotizar,
    ventasHistorial,
    cajaCobrar,
    inventarioVer,
    inventarioEditar,
    clientesVer,
    clientesEditar,
    catalogoGestionar,
    comprasGestionar,
    creditosGestionar,
    facturacionGestionar,
    reportesVer,
    configAdmin,
    usuariosGestionar,
    fiaoUsar,
    kardexVer,
    nominaVer,
    nominaGestionar,
    Permiso.clientesCrear,
    Permiso.clientesEliminar,
    Permiso.inventarioCrear,
    Permiso.inventarioEliminar,
    Permiso.inventarioCostosVer,
    Permiso.promocionesGestionar,
    Permiso.comercialMargenesVer,
  };
}

/// Roles disponibles al crear usuarios (se puede ampliar sin tocar pantallas).
const rolesDisponibles = <String>[
  'Admin',
  'Vendedor',
  'Cajero',
  'Creditos',
  'Gerente',
  'Compras',
];

/// Matriz rol → permisos. Admin usa comodín '*'.
const Map<String, Set<String>> permisosPorRol = {
  'Admin': {'*'},
  'Vendedor': {
    Permiso.ventasCotizar,
    Permiso.ventasHistorial,
    Permiso.clientesVer,
    Permiso.clientesCrear,
  },
  'Cajero': {Permiso.cajaCobrar, Permiso.clientesVer},
  'Creditos': {
    Permiso.creditosGestionar,
    Permiso.dashboardVer,
    Permiso.clientesVer,
    Permiso.clientesCrear,
    Permiso.clientesEditar,
  },
  'Gerente': {
    Permiso.dashboardVer,
    Permiso.ventasCotizar,
    Permiso.ventasHistorial,
    Permiso.cajaCobrar,
    Permiso.clientesVer,
    Permiso.reportesVer,
    Permiso.facturacionGestionar,
    Permiso.nominaVer,
    Permiso.nominaGestionar,
  },
  'Compras': {
    Permiso.dashboardVer,
    Permiso.comprasGestionar,
    Permiso.catalogoGestionar,
    Permiso.clientesVer,
    Permiso.inventarioVer,
    Permiso.inventarioCostosVer,
    Permiso.inventarioCrear,
    Permiso.inventarioEditar,
    Permiso.inventarioEliminar,
    Permiso.promocionesGestionar,
  },
};

/// Ruta inicial post-login por rol.
const Map<String, String> rutaInicioPorRol = {
  'Admin': '/',
  'Vendedor': '/ventas',
  'Cajero': '/ventas/cobro',
  'Creditos': '/creditos',
  'Gerente': '/',
  'Compras': '/compras',
};

/// Normaliza nombre de rol de BD ("vendedor", "Administrador", etc.).
String normalizarRol(String rol) {
  final r = rol.trim().toLowerCase();
  if (r == 'admin' || r == 'administrador') return 'Admin';
  if (r.contains('vendedor')) return 'Vendedor';
  if (r.contains('cajero') || r == 'caja') return 'Cajero';
  if (r.contains('credito')) return 'Creditos';
  if (r.contains('gerente')) return 'Gerente';
  if (r.contains('compra')) return 'Compras';
  // Si ya viene exacto
  for (final k in permisosPorRol.keys) {
    if (k.toLowerCase() == r) return k;
  }
  return rol.trim().isEmpty ? 'Vendedor' : rol.trim();
}

bool rolTienePermiso(String rol, String permiso) {
  final key = normalizarRol(rol);
  // Preferir catálogo runtime (Supabase / caché). Fallback: matriz del APK.
  final Set<String>? set =
      RolesAccesoSync.permisosRuntime[key] ?? permisosPorRol[key];
  if (set == null) return false;
  if (set.contains('*')) return true;
  return set.contains(permiso);
}

String rutaInicioParaRol(String rol) {
  final key = normalizarRol(rol);
  return RolesAccesoSync.rutasRuntime[key] ?? rutaInicioPorRol[key] ?? '/';
}

/// Ruta de la app → permiso mínimo (null = solo autenticado / público controlado).
String? permisoParaRuta(String path) {
  final p = path.split('?').first;
  if (p == '/login' ||
      p == '/splash' ||
      p == '/setup-cuenta' ||
      p == '/recuperar-clave') {
    return null; // público
  }
  if (p == '/') return Permiso.dashboardVer;
  if (p.startsWith('/ventas/cobrar') || p == '/ventas/cobrar') {
    return Permiso.cajaCobrar;
  }
  if (p.startsWith('/ventas/cobro')) return Permiso.cajaCobrar;
  if (p.startsWith('/ventas/fios')) return Permiso.fiaoUsar;
  if (p.startsWith('/ventas')) return Permiso.ventasCotizar;
  if (p.startsWith('/clientes/nuevo')) return Permiso.clientesCrear;
  if (p.startsWith('/clientes/editar')) return Permiso.clientesEditar;
  if (p.startsWith('/clientes')) return Permiso.clientesVer;
  if (p == '/productos/nuevo') return Permiso.inventarioCrear;
  if (p.startsWith('/inventario/ofertas-promociones')) {
    return Permiso.promocionesGestionar;
  }
  if (p.startsWith('/inventario/entrada') ||
      p.startsWith('/inventario/salida')) {
    return Permiso.inventarioEditar;
  }
  if (p.startsWith('/clientes/gestion')) return Permiso.clientesVer;
  if (p.startsWith('/inventario-fisico')) return Permiso.kardexVer;
  if (p == '/lista-ajustes' || p == '/registrar-ajuste') {
    return Permiso.inventarioEditar;
  }
  if (p.startsWith('/kardex')) return Permiso.kardexVer;
  if (p.startsWith('/inventario')) return Permiso.inventarioVer;
  if (p.startsWith('/proveedores') ||
      p.startsWith('/categorias') ||
      p.startsWith('/marcas') ||
      p.startsWith('/unidades') ||
      p.startsWith('/presentaciones')) {
    return Permiso.catalogoGestionar;
  }
  if (p.startsWith('/compras')) return Permiso.comprasGestionar;
  if (p.startsWith('/creditos')) return Permiso.creditosGestionar;
  if (p.startsWith('/sales') || p.startsWith('/facturacion')) {
    return Permiso.facturacionGestionar;
  }
  if (p.startsWith('/reports') || p.startsWith('/impuestos')) {
    return Permiso.reportesVer;
  }
  if (p.startsWith('/configuracion') || p.startsWith('/import-export')) {
    return Permiso.configAdmin;
  }
  if (p.startsWith('/usuarios')) return null;
  if (p.startsWith('/nomina')) return Permiso.nominaVer;
  // Desconocido: solo admin (*) pasará si se usa rolTienePermiso con check admin
  return Permiso.configAdmin;
}
