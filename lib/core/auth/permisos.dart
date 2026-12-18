import 'package:fiscogest_rd/core/auth/sesion_provider.dart';
import 'package:fiscogest_rd/core/auth/permisos_roles.dart';

bool rutaPermitida(String path, UsuarioSesion? sesion) {
  if (sesion == null) return false;
  final p = path.split('?').first;

  if (p == '/login' ||
      p == '/splash' ||
      p == '/setup-cuenta' ||
      p == '/recuperar-clave') {
    return true;
  }

  // Cualquier usuario autenticado puede consultar y actualizar su perfil.
  // La gestión de otras cuentas y la creación se validan dentro de UsuariosPage.
  if (p == '/usuarios') return true;

  final rol = normalizarRol(sesion.rol);

  // Cajero: estación de caja + cobro. Un permiso extra de Caja también pasa.
  if (rol == 'Cajero') {
    if (p == '/ventas/cobro' ||
        p.startsWith('/ventas/cobro/') ||
        p == '/ventas/cobrar' ||
        p.startsWith('/ventas/cobrar/')) {
      return true;
    }
    return sesion.puede(Permiso.cajaCobrar);
  }

  final required = permisoParaRuta(p);
  if (required == null) return true;
  if (p == '/productos/nuevo' &&
      (sesion.puede(Permiso.inventarioCrear) ||
          sesion.puede(Permiso.inventarioEditar))) {
    return true;
  }
  return sesion.puede(required);
}

String rutaFallback(UsuarioSesion sesion) => sesion.rutaInicio;
