import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:fiscogest_rd/core/auth/sesion_provider.dart';
import 'package:fiscogest_rd/core/auth/sesion_persistente.dart';
import 'package:fiscogest_rd/core/auth/permisos_roles.dart';
import 'package:fiscogest_rd/core/auth/permiso_catalogo.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/database/database_provider.dart';
import 'package:fiscogest_rd/core/sync/supabase/usuario_sync.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/core/ui/app_breakpoints.dart';
import 'package:fiscogest_rd/features/seguridad/data/auth_service.dart';
import 'package:fiscogest_rd/features/seguridad/data/dao/usuarios_dao.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_gates.dart';
import 'package:fiscogest_rd/features/licencias/presentation/providers/licencia_providers.dart';

final _usuariosListaProvider = FutureProvider.autoDispose<List<UsuarioData>>((
  ref,
) async {
  final db = ref.watch(databaseProvider);
  return UsuariosDao(db).obtenerTodos();
});

class UsuariosPage extends ConsumerWidget {
  const UsuariosPage({super.key});

  static const routeName = 'usuarios';
  static const path = '/usuarios';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesion = ref.watch(sesionProvider);
    final mobile = AppBreakpoints.isMobile(context);
    final async = ref.watch(_usuariosListaProvider);
    final esAdmin = sesion?.esAdmin ?? false;

    if (sesion == null) {
      return const AppScaffold(
        title: 'USUARIOS',
        body: Center(
          child: Text('Solo el administrador puede gestionar usuarios.'),
        ),
      );
    }

    return AppScaffold(
      title: 'USUARIOS',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              mobile ? 16 : 24,
              12,
              mobile ? 16 : 24,
              8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    esAdmin
                        ? 'Cuentas del negocio. La creación depende de tu plan.'
                        : 'Actualiza tu nombre o cambia tu contraseña.',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                if (esAdmin)
                  FilledButton.icon(
                    onPressed: () => _abrirFormulario(context, ref, null),
                    icon: const Icon(Icons.person_add_outlined, size: 20),
                    label: Text(mobile ? 'Nuevo' : 'Nuevo usuario'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (lista) {
                final visibles = esAdmin
                    ? lista
                    : lista.where((u) => u.id == sesion.id).toList();
                if (visibles.isEmpty) {
                  return Center(
                    child: Text(
                      esAdmin ? 'No hay usuarios' : 'No se encontró tu cuenta',
                    ),
                  );
                }
                Widget tarjetaUsuario(UsuarioData u) {
                  final activo = u.estado.toLowerCase() == 'activo';
                  return Material(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _abrirFormulario(context, ref, u),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.primary.withValues(alpha: 0.12),
                                  child: Icon(
                                    Icons.person_outline,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        u.username,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodyLarge.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        '${u.nombre}${u.apellido != null && u.apellido!.isNotEmpty ? ' ${u.apellido}' : ''} · ${u.rol}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodySmall.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 90,
                                  ),
                                  child: Text(
                                    u.estado,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: activo
                                          ? AppColors.success
                                          : AppColors.error,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.end,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                TextButton.icon(
                                  onPressed: () =>
                                      _abrirFormulario(context, ref, u),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    ServicioIdioma.t(context, 'Editar'),
                                  ),
                                ),
                                if (esAdmin)
                                  IconButton(
                                    tooltip: activo ? 'Desactivar' : 'Activar',
                                    onPressed: () async {
                                      final dao = UsuariosDao(
                                        ref.read(databaseProvider),
                                      );
                                      await dao.cambiarEstado(
                                        u.id,
                                        activo ? 'Inactivo' : 'Activo',
                                      );
                                      // AUTHZ comercial: Supabase es la fuente de verdad
                                      try {
                                        final actualizado = await dao
                                            .obtenerPorId(u.id);
                                        if (actualizado != null) {
                                          await UsuarioSync(
                                            ref.read(databaseProvider),
                                          ).pushUsuario(actualizado);
                                        }
                                      } catch (_) {}
                                      // Si desactivamos al usuario de ESTA sesión → expulsar
                                      final ses = ref.read(sesionProvider);
                                      if (activo &&
                                          ses != null &&
                                          ses.id == u.id) {
                                        unawaited(SesionPersistente.limpiar());
                                        ref
                                                .read(sesionProvider.notifier)
                                                .state =
                                            null;
                                        if (context.mounted) {
                                          context.go('/login');
                                        }
                                        return;
                                      }
                                      ref.invalidate(_usuariosListaProvider);
                                    },
                                    icon: Icon(
                                      activo
                                          ? Icons.block_outlined
                                          : Icons.check_circle_outline,
                                      color: activo
                                          ? AppColors.error
                                          : AppColors.success,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                final margen = mobile ? 16.0 : 24.0;
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final ancho = constraints.maxWidth - margen * 2;
                    final columnas = (ancho / 400).floor().clamp(1, 3);
                    final filas = (visibles.length / columnas).ceil();
                    return ListView.separated(
                      padding: EdgeInsets.fromLTRB(margen, 4, margen, 24),
                      itemCount: filas,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, fila) => Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (
                            var columna = 0;
                            columna < columnas;
                            columna++
                          ) ...[
                            if (columna > 0) const SizedBox(width: 12),
                            Expanded(
                              child: fila * columnas + columna < visibles.length
                                  ? tarjetaUsuario(
                                      visibles[fila * columnas + columna],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _abrirFormulario(
    BuildContext context,
    WidgetRef ref,
    UsuarioData? existente,
  ) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _FormUsuarioSheet(existente: existente),
    );
    if (ok == true) {
      ref.invalidate(_usuariosListaProvider);
    }
  }
}

class _FormUsuarioSheet extends ConsumerStatefulWidget {
  const _FormUsuarioSheet({this.existente});
  final UsuarioData? existente;

  @override
  ConsumerState<_FormUsuarioSheet> createState() => _FormUsuarioSheetState();
}

class _FormUsuarioSheetState extends ConsumerState<_FormUsuarioSheet> {
  final _userCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String _rol = 'Vendedor';
  String _estado = 'Activo';
  final Set<String> _permisosExtras = {};
  bool _guardando = false;
  String? _error;
  bool _ocultar = true;

  // Admin de negocio: acceso total al menú del negocio, NO es desarrollador de plataforma.
  // Confirmación obligatoria al guardar si se elige Admin (ver _guardar).
  List<String> get rolesPermitidos => List<String>.from(rolesDisponibles);

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    if (e != null) {
      _userCtrl.text = e.username;
      _nombreCtrl.text = e.nombre;
      _rol = e.rol;
      _estado = e.estado;
      _permisosExtras
        ..clear()
        ..addAll(permisosPersonalizadosDesdeDinamico(e.permisosAdicionales));
    }
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _nombreCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final sesionActual = ref.read(sesionProvider);
    final esAdminActual = sesionActual?.esAdmin ?? false;
    final existente = widget.existente;
    if (sesionActual == null ||
        (existente == null && !esAdminActual) ||
        (existente != null &&
            !esAdminActual &&
            existente.id != sesionActual.id)) {
      setState(() {
        _error = 'No tienes permiso para crear o modificar esta cuenta.';
      });
      return;
    }

    final user = !esAdminActual && existente != null
        ? existente.username
        : _userCtrl.text.trim();
    final nombre = _nombreCtrl.text.trim();
    final pass = _passCtrl.text;
    final esNuevo = widget.existente == null;
    final extrasGuardados = Set<String>.from(_permisosExtras);

    if (user.length < 3) {
      setState(() {
        _error = 'Usuario: mínimo 3 caracteres';
      });
      return;
    }
    if (nombre.isEmpty) {
      setState(() {
        _error = 'Indique el nombre';
      });
      return;
    }
    if (nombre.length > 80) {
      setState(() {
        _error = 'El nombre no puede superar 80 caracteres';
      });
      return;
    }
    if (esNuevo && pass.length < 6) {
      setState(() {
        _error = 'Contraseña: mínimo 6 caracteres';
      });
      return;
    }
    if (!esNuevo && pass.isNotEmpty && pass.length < 6) {
      setState(() {
        _error = 'Contraseña: mínimo 6 caracteres';
      });
      return;
    }

    setState(() {
      _guardando = true;
      _error = null;
    });

    try {
      final db = ref.read(databaseProvider);
      if (esNuevo) {
        final licencia = await ref.read(licenciaActualProvider.future);
        if (!mounted) return;
        if (!LicenciaGates(licencia).permiteUsuariosExtra) {
          setState(() {
            _error =
                'Tu plan actual no permite crear usuarios adicionales. '
                'Actualiza el plan para habilitar esta función.';
          });
          return;
        }
      }
      if (!mounted) return;
      // Freno comercial: Admin = acceso total al negocio. Confirmar siempre.
      if (esAdminActual && normalizarRol(_rol) == 'Admin') {
        final ok =
            await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(ServicioIdioma.t(ctx, '¿Asignar rol Admin?')),
                content: const Text(
                  'Un usuario Admin puede ver casi todo el menú, gestionar '
                  'configuración y crear otros usuarios.\n\n'
                  'No tendrá licencia de desarrollador de plataforma; solo '
                  'permisos de administrador del negocio.\n\n'
                  'Para un empleado de mostrador use Vendedor, Cajero u otro rol.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(ServicioIdioma.t(ctx, 'Cancelar')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(ServicioIdioma.t(ctx, 'Sí, crear Admin')),
                  ),
                ],
              ),
            ) ??
            false;
        if (!ok) return;
      }

      final dao = UsuariosDao(db);

      if (esNuevo) {
        final existe = await dao.obtenerPorUsuario(user);
        if (existe != null) {
          setState(() {
            _error = 'Ese usuario ya existe';
          });
          return;
        }
        final nuevoId = await dao.insertar(
          UsuariosTableCompanion.insert(
            nombre: nombre,
            username: user,
            passwordHash: AuthService.hashPassword(pass),
            rol: Value(_rol),
            estado: Value(_estado),
            requiereSetupInicial: const Value(false),
            permisosAdicionales: Value(
              permisosPersonalizadosAJson(extrasGuardados),
            ),
          ),
        );
        try {
          await UsuarioSync(db).pushUsuarioPorId(nuevoId);
        } catch (_) {}
      } else {
        final e = widget.existente!;
        // No permitir dejar el sistema sin ningún Admin activo
        if (e.rol.toLowerCase().contains('admin') &&
            _rol.toLowerCase() != 'admin') {
          final todos = await dao.obtenerTodos();
          final otrosAdmin = todos.where(
            (u) =>
                u.id != e.id &&
                u.rol.toLowerCase().contains('admin') &&
                u.estado.toLowerCase() == 'activo',
          );
          if (otrosAdmin.isEmpty) {
            setState(() {
              _error = 'Debe quedar al menos un Admin activo';
            });
            return;
          }
        }
        await (db.update(
          db.usuariosTable,
        )..where((t) => t.id.equals(e.id))).write(
          UsuariosTableCompanion(
            username: Value(user),
            nombre: Value(nombre),
            rol: esAdminActual ? Value(_rol) : const Value.absent(),
            estado: esAdminActual ? Value(_estado) : const Value.absent(),
            permisosAdicionales: Value(
              permisosPersonalizadosAJson(extrasGuardados),
            ),
            passwordHash: pass.isEmpty
                ? const Value.absent()
                : Value(AuthService.hashPassword(pass)),
          ),
        );
        try {
          final actualizado = await dao.obtenerPorId(e.id);
          if (actualizado != null) {
            await UsuarioSync(db).pushUsuario(actualizado);
          }
        } catch (_) {}
        if (sesionActual.id == e.id) {
          final actualizada = UsuarioSesion(
            id: e.id,
            username: user,
            nombre: nombre,
            rol: esAdminActual ? _rol : sesionActual.rol,
            requiereSetupInicial: sesionActual.requiereSetupInicial,
            permisosExtras: extrasGuardados,
          );
          ref.read(sesionProvider.notifier).state = actualizada;
          await SesionPersistente.guardar(actualizada);
        }
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _guardando = false;
        });
      }
    }
  }

  Set<String> get _permisosHeredados => permisosBaseDeRol(_rol);

  Set<String> get _permisosConcedidosExtras =>
      _permisosExtras.where((e) => !e.startsWith('!')).toSet();

  Set<String> get _permisosDenegadosExtras => _permisosExtras
      .where((e) => e.startsWith('!'))
      .map((e) => e.substring(1))
      .toSet();

  Widget _buildEditorPermisos() {
    final esRolAdmin = normalizarRol(_rol) == 'Admin';
    final heredados = _permisosHeredados;
    final grupos = permisosCatalogo.map((e) => e.grupo).toSet().toList();

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Vistas y módulos de esta cuenta',
            style: AppTypography.labelLarge.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            esRolAdmin
                ? 'Admin conserva acceso total; estas marcas quedan guardadas, pero no restringen ese rol.'
                : 'Una casilla activa concede acceso. Si ya venía del rol, vuelva a tocarla para bloquearla en esta cuenta.',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          for (final grupo in grupos) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 2),
              child: Text(
                grupo.toUpperCase(),
                style: AppTypography.labelSmall.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final item in permisosCatalogo.where((e) => e.grupo == grupo))
              _permisoTile(item, heredados, esRolAdmin),
          ],
        ],
      ),
    );
  }

  Widget _permisoTile(
    PermisoCatalogoItem item,
    Set<String> heredados,
    bool esRolAdmin,
  ) {
    final heredado = heredados.contains(item.codigo);
    final concedido = _permisosConcedidosExtras.contains(item.codigo);
    final denegado = _permisosDenegadosExtras.contains(item.codigo);
    final activo = concedido || (heredado && !denegado);

    return Material(
      type: MaterialType.transparency,
      child: CheckboxListTile(
        tileColor: AppColors.white,
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: activo,
        onChanged: esRolAdmin
            ? null
            : (v) {
                setState(() {
                  if (v == true) {
                    _permisosExtras.remove('!${item.codigo}');
                    _permisosExtras.add(item.codigo);
                  } else {
                    _permisosExtras.remove(item.codigo);
                    if (heredado) {
                      _permisosExtras.add('!${item.codigo}');
                    }
                  }
                });
              },
        title: Text(item.titulo),
        subtitle: Text(
          denegado
              ? 'Bloqueado para esta cuenta'
              : concedido
              ? 'Concedido para esta cuenta'
              : heredado
              ? 'Heredado por el rol; toque para bloquearlo'
              : item.descripcion,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final size = MediaQuery.sizeOf(context);
    final maxHeight =
        (size.height - bottom - MediaQuery.paddingOf(context).top - 12)
            .clamp(0.0, size.height)
            .toDouble();
    final esNuevo = widget.existente == null;
    final esAdminActual = ref.watch(sesionProvider)?.esAdmin ?? false;
    final primary = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 560, maxHeight: maxHeight),
            child: Material(
              color: AppColors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 8, 8),
                      child: Row(
                        children: [
                          Icon(
                            esNuevo
                                ? Icons.person_add_outlined
                                : Icons.edit_outlined,
                            color: primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              ServicioIdioma.t(
                                context,
                                esNuevo ? 'Nuevo usuario' : 'Editar usuario',
                              ),
                              style: AppTypography.h4.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: ServicioIdioma.t(context, 'Cerrar'),
                            onPressed: _guardando
                                ? null
                                : () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Flexible(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              controller: _userCtrl,
                              readOnly: !esAdminActual && !esNuevo,
                              decoration: InputDecoration(
                                labelText: ServicioIdioma.t(
                                  context,
                                  'Usuario *',
                                ),
                                border: const OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _nombreCtrl,
                              maxLength: 80,
                              decoration: InputDecoration(
                                labelText: ServicioIdioma.t(
                                  context,
                                  'Nombre *',
                                ),
                                border: const OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _passCtrl,
                              obscureText: _ocultar,
                              decoration: InputDecoration(
                                labelText: esNuevo
                                    ? 'Contraseña *'
                                    : 'Nueva contraseña (opcional)',
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _ocultar
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(() {
                                    _ocultar = !_ocultar;
                                  }),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (esAdminActual) ...[
                              DropdownButtonFormField<String>(
                                initialValue: rolesPermitidos.contains(_rol)
                                    ? _rol
                                    : 'Vendedor',
                                decoration: InputDecoration(
                                  labelText: ServicioIdioma.t(context, 'Rol *'),
                                  border: const OutlineInputBorder(),
                                ),
                                items: rolesPermitidos
                                    .map(
                                      (r) => DropdownMenuItem(
                                        value: r,
                                        child: Text(r),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      _rol = v;
                                    });
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                initialValue: _estado,
                                decoration: InputDecoration(
                                  labelText: ServicioIdioma.t(
                                    context,
                                    'Estado',
                                  ),
                                  border: const OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'Activo',
                                    child: Text('Activo'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Inactivo',
                                    child: Text('Inactivo'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      _estado = v;
                                    });
                                  }
                                },
                              ),
                              const SizedBox(height: 12),
                              _buildEditorPermisos(),
                            ],
                            if (_error != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                _error!,
                                style: const TextStyle(color: AppColors.error),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _guardando
                                  ? null
                                  : () => Navigator.pop(context),
                              child: Text(
                                ServicioIdioma.t(context, 'Cancelar'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: _guardando ? null : _guardar,
                              style: FilledButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                              ),
                              child: _guardando
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      ServicioIdioma.t(
                                        context,
                                        esNuevo ? 'Crear usuario' : 'Guardar',
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
