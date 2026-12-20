import 'package:fiscogest_rd/core/services/update_checker.dart';
import 'dart:io';
import 'dart:async';
import 'package:fiscogest_rd/core/auth/sesion_persistente.dart';
import 'package:fiscogest_rd/core/navigation/rutas_principales.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:fiscogest_rd/core/navigation/teclado_retroceso.dart';
import 'package:fiscogest_rd/features/configuracion/presentation/providers/configuracion_providers.dart';
import 'package:fiscogest_rd/core/auth/sesion_provider.dart';
import 'package:fiscogest_rd/core/auth/permisos_roles.dart';
import 'package:flutter/material.dart';
import 'package:fiscogest_rd/features/notificaciones/presentation/campana_notificaciones.dart';
import 'package:intl/intl.dart';
import 'package:fiscogest_rd/core/presentation/widgets/shell_drawer_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/core/ui/app_radius.dart';
import 'package:fiscogest_rd/core/ui/app_breakpoints.dart';
import 'package:fiscogest_rd/features/licencias/presentation/providers/licencia_providers.dart';
import 'package:fiscogest_rd/features/licencias/presentation/providers/pedidos_pendientes_provider.dart';
import 'package:fiscogest_rd/features/campanas/presentation/providers/campanas_providers.dart';
import 'package:fiscogest_rd/features/campanas/domain/campana_promocional.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_gates.dart';
import 'package:fiscogest_rd/core/sync/supabase/sesion_nube.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;
  static double _sidebarScrollOffset = 0;

  // Ancho del menú fijo en escritorio (Opción 1)
  static const double _sidebarWidth = 200.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modoSimplificado = ref.watch(modoSimplificadoProvider);
    final sesion = ref.watch(sesionProvider);
    if (sesion != null && !UpdateChecker.promptsEnabled) {
      UpdateChecker.promptsEnabled = true;
    }
    if (sesion != null && !_UpdatePromptGate.done) {
      _UpdatePromptGate.done = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          if (context.mounted && UpdateChecker.promptsEnabled) {
            UpdateChecker.checkAndPrompt(context);
          }
        });
      });
    }

    final esAdmin = sesion?.esAdmin ?? false;
    final pendientesAsync = ref.watch(pedidosPendientesCountProvider);

    final pedidosPendientes = pendientesAsync.maybeWhen(
      data: (n) => n,
      orElse: () => 0,
    );
    final rolNorm = (sesion?.rol ?? '').toLowerCase().trim();
    final esVendedor = rolNorm.contains('vendedor');
    final esCajero = rolNorm.contains('cajero');
    // Label limpio y corto para el menú
    final operadorLabel = sesion == null
        ? 'Sin sesión'
        : (sesion.nombre.isNotEmpty
              ? sesion.nombre.split(' ').first
              : sesion.username);
    final cfg = ref.watch(configuracionControllerProvider).valueOrNull;
    final nombreEmpresa = (cfg?.nombreComercial.trim().isNotEmpty == true)
        ? cfg!.nombreComercial.trim()
        : 'Mi negocio';
    final rncEmpresa = (cfg?.rnc.trim().isNotEmpty == true)
        ? cfg!.rnc.trim()
        : '';
    final direccionEmpresa = (cfg?.direccion.trim().isNotEmpty == true)
        ? cfg!.direccion.trim()
        : '';

    final gatesLic = ref
        .watch(licenciaActualProvider)
        .maybeWhen(
          data: (lic) => LicenciaGates(lic),
          orElse: () => const LicenciaGates(null),
        );
    final permiteFiaoLicencia = gatesLic.permiteFiao;
    final permiteCreditoFormalLicencia = gatesLic.permiteCreditoFormal;
    final permiteAlmacenesLicencia = gatesLic.permiteAlmacenes;
    final permiteCajaSeparadaLicencia = gatesLic.permiteCajaSeparada;
    final permiteReportesLicencia = gatesLic.permiteReportes;

    final currentPath = GoRouterState.of(context).uri.path;
    // Tablet horizontal y ≥900: mismo chrome que escritorio (evita desbordes del layout móvil).
    final isDesktop = AppBreakpoints.useWideChrome(context);
    final ocultarMenuFijo =
        isDesktop && _esRutaTrabajoAmplia(currentPath);

    // Caja / Ventas en escritorio: sin sidebar fija, máximo espacio útil.
    if (ocultarMenuFijo) {
      return Scaffold(
        backgroundColor: AppColors.pageBackground,
        drawer: Builder(
          builder: (drawerCtx) {
            return SizedBox(
              width: 280,
              child: _buildMenu(
              width: 280,
              currentPath: currentPath,
              context: drawerCtx,
              nombreEmpresa: nombreEmpresa,
              logoUrl: (cfg?.logoUrl.trim().isNotEmpty == true)
                  ? cfg!.logoUrl.trim()
                  : '',
              modoSimplificado: modoSimplificado,
              esAdmin: esAdmin,
              esVendedor: esVendedor,
              esCajero: esCajero,
              operadorLabel: operadorLabel,
              rolUsuario: sesion?.rol ?? '',
              sesionActual: sesion,
              usernameSesion: sesion?.username ?? '',
              onLogout: () {
                UpdateChecker.promptsEnabled = false;
                unawaited(SesionPersistente.limpiar());
                ref.read(sesionProvider.notifier).state = null;
                SesionNube.clear();
                context.go('/login');
              },
              permiteFiscalLicencia: false,
              permiteFiaoLicencia: permiteFiaoLicencia,
              permiteCreditoFormalLicencia: permiteCreditoFormalLicencia,
              permiteAlmacenesLicencia: permiteAlmacenesLicencia,
              permiteCajaSeparadaLicencia: permiteCajaSeparadaLicencia,
              permiteReportesLicencia: permiteReportesLicencia,
              permiteUsuariosExtraLicencia: false,
              pedidosPendientes: pedidosPendientes,
              isPermanent: false,
              hideBrandHeader: false,
            ),
            );
          },
        ),
        body: Builder(
          builder: (scaffoldContext) {
            void abrirMenu() =>
                Scaffold.maybeOf(scaffoldContext)?.openDrawer();

            return ShellDrawerScope(
              openDrawer: abrirMenu,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDesktopHeader(
                    context: context,
                    ref: ref,
                    nombreEmpresa: nombreEmpresa,
                    rncEmpresa: rncEmpresa,
                    direccionEmpresa: direccionEmpresa,
                    operadorLabel: operadorLabel,
                    onOpenMenu: abrirMenu,
                    onLogout: () {
                      UpdateChecker.promptsEnabled = false;
                      unawaited(SesionPersistente.limpiar());
                      ref.read(sesionProvider.notifier).state = null;
                      SesionNube.clear();
                      context.go('/login');
                    },
                  ),
                  Expanded(child: child),
                ],
              ),
            );
          },
        ),
      );
    }

    // ─────────────────────────────────────────────
    // ESCRITORIO → Menú fijo + Header
    // ─────────────────────────────────────────────
    if (isDesktop) {
      // Mock: sidebar altura completa + header claro solo sobre el contenido
      return Scaffold(
        backgroundColor: AppColors.pageBackground,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildMenu(
              width: _sidebarWidth,
              currentPath: currentPath,
              context: context,
              nombreEmpresa: nombreEmpresa,
              logoUrl: (cfg?.logoUrl.trim().isNotEmpty == true)
                  ? cfg!.logoUrl.trim()
                  : '',
              modoSimplificado: modoSimplificado,
              esAdmin: esAdmin,
              esVendedor: esVendedor,
              esCajero: esCajero,
              operadorLabel: operadorLabel,
              rolUsuario: sesion?.rol ?? '',
              sesionActual: sesion,
              usernameSesion: sesion?.username ?? '',
              onLogout: () {
                UpdateChecker.promptsEnabled = false;
                unawaited(SesionPersistente.limpiar());
                ref.read(sesionProvider.notifier).state = null;
                SesionNube.clear();
                context.go('/login');
              },
              permiteFiscalLicencia: false,
              permiteFiaoLicencia: permiteFiaoLicencia,
              permiteCreditoFormalLicencia: permiteCreditoFormalLicencia,
              permiteAlmacenesLicencia: permiteAlmacenesLicencia,
              permiteCajaSeparadaLicencia: permiteCajaSeparadaLicencia,
              permiteReportesLicencia: permiteReportesLicencia,
              permiteUsuariosExtraLicencia: false,
              pedidosPendientes: pedidosPendientes,
              isPermanent: true,
              hideBrandHeader: false,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDesktopHeader(
                    context: context,
                    ref: ref,
                    nombreEmpresa: nombreEmpresa,
                    rncEmpresa: rncEmpresa,
                    direccionEmpresa: direccionEmpresa,
                    operadorLabel: operadorLabel,
                    onLogout: () {
                      UpdateChecker.promptsEnabled = false;
                      unawaited(SesionPersistente.limpiar());
                      ref.read(sesionProvider.notifier).state = null;
                      SesionNube.clear();
                      context.go('/login');
                    },
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // ─────────────────────────────────────────────
    // MÓVIL / TABLET → Drawer (comportamiento actual)
    // ─────────────────────────────────────────────
    return PopScope<void>(
      // Las rutas principales no tienen flecha Atrás en la app; el sistema
      // Android debe respetar lo mismo y no mostrar la pantalla anterior.
      canPop:
          MediaQuery.viewInsetsOf(context).bottom <= 0 &&
          currentPath != '/compras/rapida' &&
          (!esRutaPrincipalApp(currentPath) || GoRouter.of(context).canPop()),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && ocultarTecladoSiVisible(context)) return;
        // Si una pantalla secundaria se abrió con router.go desde el menú,
        // puede no existir una ruta apilada que Android pueda sacar. En ese
        // caso usamos el mismo retorno seguro del botón de la barra.
        if (!didPop &&
            (currentPath == '/compras/rapida' ||
                !esRutaPrincipalApp(currentPath) ||
                GoRouter.of(context).canPop())) {
          safeBack(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.pageBackground,
        drawer: Builder(
          builder: (drawerCtx) {
            final screenW = MediaQuery.sizeOf(drawerCtx).width;
            final drawerW = (screenW * 0.85).clamp(220.0, 280.0);
            return SizedBox(
              width: drawerW,
              child: _buildMenu(
                width: drawerW,
                currentPath: currentPath,
                context: drawerCtx,
                nombreEmpresa: nombreEmpresa,
                logoUrl: (cfg?.logoUrl.trim().isNotEmpty == true)
                    ? cfg!.logoUrl.trim()
                    : '',
                modoSimplificado: modoSimplificado,
                esAdmin: esAdmin,
                esVendedor: esVendedor,
                esCajero: esCajero,
                operadorLabel: operadorLabel,
                rolUsuario: sesion?.rol ?? '',
                sesionActual: sesion,
                usernameSesion: sesion?.username ?? '',
                onLogout: () {
                  UpdateChecker.promptsEnabled = false;
                  unawaited(SesionPersistente.limpiar());
                  ref.read(sesionProvider.notifier).state = null;
                  SesionNube.clear();
                  context.go('/login');
                },
                permiteFiscalLicencia: false,
                permiteFiaoLicencia: permiteFiaoLicencia,
                permiteCreditoFormalLicencia: permiteCreditoFormalLicencia,
                permiteAlmacenesLicencia: permiteAlmacenesLicencia,
                permiteCajaSeparadaLicencia: permiteCajaSeparadaLicencia,
                permiteReportesLicencia: permiteReportesLicencia,
                permiteUsuariosExtraLicencia: false,
                pedidosPendientes: pedidosPendientes,
                isPermanent: false,
              ),
            );
          },
        ),
        body: Builder(
          builder: (scaffoldContext) {
            return ShellDrawerScope(
              openDrawer: () {
                final s = Scaffold.maybeOf(scaffoldContext);
                if (s != null && s.hasDrawer) s.openDrawer();
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [Expanded(child: child)],
              ),
            );
          },
        ),
      ),
    );
  }

  static bool _esRutaTrabajoAmplia(String path) {
    return path == '/ventas' ||
        path.startsWith('/ventas/cotizaciones') ||
        path.startsWith('/ventas/cobro') ||
        path.startsWith('/ventas/fios') ||
        path.startsWith('/ventas/historial');
  }

  // ─────────────────────────────────────────────
  // HEADER SUPERIOR (solo escritorio)
  // ─────────────────────────────────────────────
  Widget _buildDesktopHeader({
    required BuildContext context,
    required WidgetRef ref,
    required String nombreEmpresa,
    required String rncEmpresa,
    required String direccionEmpresa,
    required String operadorLabel,
    required VoidCallback onLogout,
    VoidCallback? onOpenMenu,
  }) {
    final rnc = rncEmpresa;
    final ingles = ServicioIdioma.actual(context) == IdiomaApp.en;
    final fecha = ingles
        ? DateFormat('EEEE, MMMM d, yyyy', 'en_US').format(DateTime.now())
        : DateFormat("EEEE, d 'de' MMMM yyyy", 'es').format(DateTime.now());
    final fechaCap = fecha.isEmpty
        ? fecha
        : '${fecha[0].toUpperCase()}${fecha.substring(1)}';

    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A), // mismo que sidebar navy-900
        border: Border(bottom: BorderSide(color: Color(0xFF1E293B))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          if (onOpenMenu != null) ...[
            IconButton(
              tooltip: 'Menú',
              onPressed: onOpenMenu,
              icon: const Icon(
                Icons.menu_rounded,
                size: 22,
                color: Colors.white,
              ),
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.10),
                side: BorderSide(
                  color: Colors.white.withValues(alpha: 0.18),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          // Company chip (HTML enterprise)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF334155)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.business_outlined,
                  size: 15,
                  color: Color(0xFF60A5FA),
                ),
                const SizedBox(width: 8),
                Text(
                  nombreEmpresa,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                if (rnc.isNotEmpty) ...[
                  const Text(
                    '  •  ',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                  ),
                  Text(
                    'RNC: $rnc',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'monospace',
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          // Search
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: SizedBox(
                height: 40,
                child: TextField(
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Buscar clientes, facturas, e-CF, créditos...',
                    hintStyle: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF94A3B8),
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 18,
                      color: Color(0xFF94A3B8),
                    ),
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 0,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF334155)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF334155)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFF3B82F6),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          ServicioIdioma.boton(context),
          const SizedBox(width: 8),
          // Date
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 15,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(width: 6),
              Text(
                fechaCap,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFCBD5E1),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          // Sistema Operativo badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  ServicioIdioma.t(context, 'Sistema Operativo'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF047857),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Campana de alertas operativas
          const CampanaNotificaciones(),
          const SizedBox(width: 4),
          // Exportar Resumen
          FilledButton.icon(
            onPressed: () {
              if (!ProviderScope.containerOf(
                context,
              ).read(modoSimplificadoProvider)) {
                context.push('/reports');
              }
            },
            icon: const Icon(Icons.download_outlined, size: 16),
            label: Text(
              ServicioIdioma.t(context, 'Exportar Resumen'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenu({
    required double width,
    required String currentPath,
    required BuildContext context,
    required String nombreEmpresa,
    required String logoUrl,
    required bool modoSimplificado,
    required bool esAdmin,
    required bool esVendedor,
    required bool esCajero,
    required String operadorLabel,
    required String rolUsuario,
    required UsuarioSesion? sesionActual,
    required String usernameSesion,
    required VoidCallback onLogout,
    bool hideBrandHeader = false,
    required bool permiteFiscalLicencia,
    required bool permiteFiaoLicencia,
    required bool permiteCreditoFormalLicencia,
    required bool permiteAlmacenesLicencia,
    required bool permiteCajaSeparadaLicencia,
    required bool permiteReportesLicencia,
    required bool permiteUsuariosExtraLicencia,
    required int pedidosPendientes,
    required bool isPermanent,
  }) {
    final bool modoColmadoFlag =
        modoSimplificado &&
        (sesionActual?.puede(Permiso.fiaoUsar) ??
            rolTienePermiso(rolUsuario, Permiso.fiaoUsar));

    bool puede(String permiso) =>
        sesionActual?.puede(permiso) ?? rolTienePermiso(rolUsuario, permiso);

    final primary = Theme.of(context).colorScheme.primary;
    const sidebarBase = Color(0xFF111827);
    final menuBg = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(
            sidebarBase,
            Color.lerp(primary, Colors.white, 0.12),
            0.78,
          )!,
          Color.lerp(sidebarBase, primary, 0.62)!,
          Color.lerp(sidebarBase, primary, 0.46)!,
          Color.lerp(sidebarBase, primary, 0.30)!,
          Color.lerp(sidebarBase, primary, 0.16)!,
        ],
        stops: const [0.0, 0.24, 0.5, 0.76, 1.0],
      ),
    );
    return Material(
      color: Colors.transparent,
      child: Container(
        width: width,
        decoration: menuBg,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── HEADER DEL MENÚ (oculto en desktop: va en barra superior) ───
              if (!hideBrandHeader)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
                  child: Row(
                    children: [
                      _buildBusinessLogo(context, logoUrl, nombreEmpresa),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nombreEmpresa,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ServicioIdioma.t(
                                context,
                                'Gestiona. Vende. Crece.',
                              ),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                height: 1.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ),
                      if (!isPermanent) ...[
                        const SizedBox(width: 4),
                        ServicioIdioma.boton(context),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'Cerrar menú',
                          onPressed: () =>
                              Scaffold.of(context).closeDrawer(),
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                          style: IconButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.08,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              Divider(color: Colors.white.withValues(alpha: 0.18), height: 1),

              // ─── ÍTEMS DEL MENÚ ───
              Expanded(
                child: _SidebarMenuList(
                  key: const PageStorageKey<String>('app-shell-sidebar'),
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 20),
                  children: [
                    _buildSectionTitle(context, 'OPERACIONES'),
                    if (usernameSesion.isEmpty ||
                        usernameSesion.toLowerCase() == 'invitado') ...[
                      _buildNavItem(
                        context,
                        '/setup-cuenta',
                        'Registro',
                        Icons.person_add_outlined,
                        currentPath,
                        isPermanent,
                      ),
                      _buildNavItem(
                        context,
                        '/login',
                        'Iniciar sesión',
                        Icons.login_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    ],
                    if (puede(Permiso.dashboardVer))
                      _buildNavItem(
                        context,
                        '/',
                        modoColmadoFlag ? 'Inicio' : 'Dashboard',
                        Icons.home_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (!modoColmadoFlag && puede(Permiso.facturacionGestionar))
                      _buildNavItem(
                        context,
                        '/sales',
                        'Facturación y NC',
                        Icons.point_of_sale_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (puede(Permiso.ventasCotizar))
                      _buildNavItem(
                        context,
                        AppBreakpoints.isMobile(context)
                            ? '/ventas'
                            : '/ventas/cotizaciones/nueva',
                        'Ventas',
                        Icons.point_of_sale,
                        currentPath,
                        isPermanent,
                      ),
                    if (permiteCajaSeparadaLicencia &&
                        puede(Permiso.cajaCobrar) &&
                        !AppBreakpoints.isMobile(context))
                      if (!modoSimplificado)
                        _buildNavItem(
                          context,
                          '/ventas/cobro',
                          'Caja',
                          Icons.payments_outlined,
                          currentPath,
                          isPermanent,
                        ),
                    if (modoSimplificado &&
                        permiteFiaoLicencia &&
                        puede(Permiso.fiaoUsar))
                      _buildNavItem(
                        context,
                        '/ventas/fios',
                        'Fiao',
                        Icons.edit_note_rounded,
                        currentPath,
                        isPermanent,
                      ),
                    if (!modoSimplificado &&
                        permiteCreditoFormalLicencia &&
                        puede(Permiso.creditosGestionar))
                      _buildNavItem(
                        context,
                        '/creditos',
                        'Crédito',
                        Icons.credit_score_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (puede(Permiso.comprasGestionar))
                      _buildNavItem(
                        context,
                        modoSimplificado ? '/compras/rapida' : '/compras',
                        'Compras',
                        Icons.shopping_cart_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (!modoSimplificado &&
                        permiteReportesLicencia &&
                        (puede(Permiso.reportesVer) || esAdmin))
                      _buildNavItem(
                        context,
                        '/gastos',
                        'Gastos',
                        Icons.money_off_csred_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (permiteReportesLicencia &&
                        (puede(Permiso.reportesVer) || esAdmin)) ...[
                      const SizedBox(height: 16),
                      _buildSectionTitle(context, 'ANÁLISIS DEL NEGOCIO'),
                      _buildNavItem(
                        context,
                        '/reports',
                        'Reportes',
                        Icons.assessment_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    ],

                    if (AppBreakpoints.isDesktop(context))
                      const SizedBox(height: 16),
                    if (AppBreakpoints.isDesktop(context))
                      _buildSectionTitle(context, 'ADMINISTRACIÓN'),
                    if (AppBreakpoints.isDesktop(context) &&
                        (puede(Permiso.nominaVer) || esAdmin))
                      _buildNavItem(
                        context,
                        '/nomina',
                        'Nómina',
                        Icons.groups_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (AppBreakpoints.isDesktop(context) &&
                        (esAdmin || puede(Permiso.configAdmin)))
                      _buildNavItem(
                        context,
                        '/contabilidad',
                        'Contabilidad',
                        Icons.account_balance_outlined,
                        currentPath,
                        isPermanent,
                      ),

                    const SizedBox(height: 16),
                    _buildSectionTitle(context, 'INVENTARIO'),
                    if (puede(Permiso.inventarioVer))
                      _buildNavItem(
                        context,
                        '/inventario',
                        'Productos',
                        Icons.inventory_2_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (puede(Permiso.inventarioVer))
                      _buildNavItem(
                        context,
                        '/inventario/ofertas-promociones',
                        'Ofertas y promociones',
                        Icons.local_offer_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (!modoColmadoFlag && puede(Permiso.kardexVer)) ...[
                      _buildNavItem(
                        context,
                        '/kardex',
                        'Kárdex',
                        Icons.receipt_long_outlined,
                        currentPath,
                        isPermanent,
                      ),
                      _buildNavItem(
                        context,
                        '/inventario-fisico',
                        'Inventario Físico',
                        Icons.fact_check_outlined,
                        currentPath,
                        isPermanent,
                      ),
                      _buildNavItem(
                        context,
                        '/lista-ajustes',
                        'Ajustes',
                        Icons.tune_outlined,
                        currentPath,
                        isPermanent,
                      ),
                      _buildNavItem(
                        context,
                        '/transferencias/registrar',
                        'Transferencias',
                        Icons.swap_horiz_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    ],

                    const SizedBox(height: 16),
                    _buildSectionTitle(context, 'CATÁLOGOS'),
                    if (puede(Permiso.clientesVer))
                      _buildNavItem(
                        context,
                        '/clientes',
                        'Clientes',
                        Icons.people_outline,
                        currentPath,
                        isPermanent,
                      ),
                    if (puede(Permiso.catalogoGestionar))
                      _buildNavItem(
                        context,
                        '/proveedores',
                        'Proveedores',
                        Icons.business_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (puede(Permiso.catalogoGestionar))
                      _buildNavItem(
                        context,
                        '/categorias',
                        'Categorías',
                        Icons.category_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (puede(Permiso.catalogoGestionar))
                      _buildNavItem(
                        context,
                        '/marcas',
                        'Marcas',
                        Icons.branding_watermark_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (puede(Permiso.catalogoGestionar))
                      _buildNavItem(
                        context,
                        '/unidades',
                        'Unidades',
                        Icons.straighten_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (!modoSimplificado &&
                        permiteAlmacenesLicencia &&
                        puede(Permiso.catalogoGestionar))
                      _buildNavItem(
                        context,
                        '/almacenes',
                        'Almacenes',
                        Icons.warehouse_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    if (puede(Permiso.catalogoGestionar))
                      _buildNavItem(
                        context,
                        '/presentaciones',
                        'Presentaciones',
                        Icons.view_module_outlined,
                        currentPath,
                        isPermanent,
                      ),

                    const SizedBox(height: 16),
                    _buildSectionTitle(context, 'SISTEMA'),
                    _buildNavItem(
                      context,
                      '/usuarios',
                      esAdmin ? 'Usuarios' : 'Mi usuario',
                      Icons.manage_accounts_outlined,
                      currentPath,
                      isPermanent,
                    ),
                    Consumer(
                      builder: (contextO, refO, _) {
                        final vig =
                            refO.watch(campanasVigentesProvider).valueOrNull ??
                            const <CampanaPromocional>[];
                        final aplicadas =
                            refO
                                .watch(misCampanasAplicadasProvider)
                                .valueOrNull ??
                            const <String>{};
                        final licO = refO
                            .watch(licenciaActualProvider)
                            .valueOrNull;
                        bool elegible(CampanaPromocional c) {
                          switch (c.segmentoObjetivo) {
                            case 'negocios_activos':
                              return licO?.estado == 'activa';
                            case 'plan_especifico':
                              return licO != null &&
                                  licO.plan.toLowerCase() ==
                                      (c.planAplicar ?? '').toLowerCase();
                            case 'nuevas_cuentas':
                              return false;
                            default:
                              return true;
                          }
                        }

                        final badgeO = vig
                            .where(
                              (c) => elegible(c) && !aplicadas.contains(c.id),
                            )
                            .length;
                        return _buildNavItem(
                          context,
                          '/ofertas-disponibles',
                          'Ofertas disponibles',
                          Icons.local_offer_outlined,
                          currentPath,
                          isPermanent,
                          badgeCount: badgeO,
                        );
                      },
                    ),
                    if (puede(Permiso.configAdmin))
                      _buildNavItem(
                        context,
                        '/configuracion',
                        'Configuración',
                        Icons.settings_outlined,
                        currentPath,
                        isPermanent,
                      ),
                    _buildNavAction(
                      context,
                      title: 'Contactar',
                      icon: Icons.mail_outline,
                      isPermanent: isPermanent,
                      onTap: () async {
                        final uri = Uri(
                          scheme: 'mailto',
                          path: 'fiscogestrd@gmail.com',
                          queryParameters: {'subject': 'Contacto FiscoGest'},
                        );
                        try {
                          final ok = await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ServicioIdioma.t(
                                    context,
                                    'No hay una app de correo configurada. Escríbenos a fiscogestrd@gmail.com',
                                  ),
                                ),
                              ),
                            );
                          }
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ServicioIdioma.t(
                                    context,
                                    'No se pudo abrir el correo. Escríbenos a fiscogestrd@gmail.com',
                                  ),
                                ),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    _buildNavAction(
                      context,
                      title: 'Acerca de la App',
                      icon: Icons.info_outline,
                      isPermanent: isPermanent,
                      onTap: () async {
                        final uri = Uri.parse('https://fiscogest-web.web.app');
                        try {
                          final ok = await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ServicioIdioma.t(
                                    context,
                                    'No se pudo abrir el sitio. Revisa la conexión o el navegador.',
                                  ),
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('No se pudo abrir el enlace: $e'),
                              ),
                            );
                          }
                        }
                      },
                    ),

                    const SizedBox(height: 8),
                    Divider(
                      color: isPermanent
                          ? AppColors.divider
                          : Colors.white.withValues(alpha: 0.15),
                      height: 24,
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                      ),
                      // Splash visible sobre sidebar navy (evita assert Flutter)
                      hoverColor: const Color(0x33FFFFFF),
                      splashColor: const Color(0x44FFFFFF),
                      focusColor: const Color(0x22FFFFFF),
                      leading: const Icon(
                        Icons.logout,
                        color: AppColors.grey400,
                        size: 20,
                      ),
                      title: Text(
                        ServicioIdioma.t(context, 'Cerrar sesión'),
                        style: AppTypography.bodyMedium.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      onTap: onLogout,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 7),
      child: Text(
        ServicioIdioma.t(context, title),
        style: AppTypography.labelSmall.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          fontSize: 11.5,
        ),
      ),
    );
  }

  /// Acción externa (correo / web) con el mismo look del menú lateral.
  Widget _buildNavAction(
    BuildContext context, {
    required String title,
    required IconData icon,
    required bool isPermanent,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: AppRadius.allM,
          hoverColor: const Color(0x33FFFFFF),
          splashColor: const Color(0x44FFFFFF),
          highlightColor: const Color(0x22FFFFFF),
          onTap: () {
            if (!isPermanent &&
                (Scaffold.maybeOf(context)?.isDrawerOpen ?? false)) {
              Navigator.of(context).pop();
            }
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: Colors.white.withValues(alpha: 0.72),
                  size: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ServicioIdioma.t(context, title),
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    style: AppTypography.labelMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    String routePath,
    String title,
    IconData icon,
    String currentPath,
    bool isPermanent, {
    int badgeCount = 0,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    const sidebarBase = Color(0xFF111827);
    final sidebarBg = Color.lerp(sidebarBase, primary, 0.48)!;
    final esSeleccionado =
        currentPath == routePath || currentPath.startsWith('$routePath/');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Material(
        color: esSeleccionado
            ? Color.lerp(sidebarBg, primary, 0.52)!
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: AppRadius.allM,
          hoverColor: const Color(0x33FFFFFF),
          splashColor: const Color(0x44FFFFFF),
          highlightColor: const Color(0x22FFFFFF),
          onTap: () {
            final router = GoRouter.of(context);
            if (!isPermanent) {
              final scaffold = Scaffold.maybeOf(context);
              if (scaffold?.isDrawerOpen == true) scaffold!.closeDrawer();
            }
            if (currentPath != routePath) {
              router.go(routePath);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: esSeleccionado
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.72),
                  size: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ServicioIdioma.t(context, title),
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    style: AppTypography.labelMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      height: 1.2,
                    ),
                  ),
                ),
                if (badgeCount > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB91C1C),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                if (esSeleccionado)
                  Container(
                    width: 3.5,
                    height: 16,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.tertiary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBusinessLogo(
    BuildContext context,
    String logoUrl,
    String nombreEmpresa,
  ) {
    final tieneLogo = logoUrl.isNotEmpty && File(logoUrl).existsSync();
    final colorMarca = Theme.of(context).colorScheme.primary;
    final ladoCache = (40 * MediaQuery.devicePixelRatioOf(context)).round();
    final iniciales = nombreEmpresa
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    Widget logoAlternativo() => ColoredBox(
      color: Colors.white,
      child: Center(
        child: Text(
          iniciales.isEmpty ? 'VF' : iniciales,
          style: TextStyle(
            color: colorMarca,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ),
    );

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colorMarca.withValues(alpha: 0.72)),
      ),
      clipBehavior: Clip.antiAlias,
      child: tieneLogo
          ? Image.file(
              File(logoUrl),
              fit: BoxFit.cover,
              cacheWidth: ladoCache,
              gaplessPlayback: true,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded || frame != null) return child;
                return logoAlternativo();
              },
              errorBuilder: (_, __, ___) => logoAlternativo(),
            )
          : logoAlternativo(),
    );
  }
}

/// Keeps the sidebar position while GoRouter replaces a top-level route.
class _SidebarMenuList extends StatefulWidget {
  const _SidebarMenuList({
    super.key,
    required this.padding,
    required this.children,
  });

  final EdgeInsetsGeometry padding;
  final List<Widget> children;

  @override
  State<_SidebarMenuList> createState() => _SidebarMenuListState();
}

class _SidebarMenuListState extends State<_SidebarMenuList> {
  late final ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController(
      initialScrollOffset: AppShell._sidebarScrollOffset,
    )..addListener(_saveOffset);
  }

  void _saveOffset() {
    final positions = _controller.positions;
    if (positions.length != 1) return;

    final position = positions.single;
    if (!position.hasPixels || !position.haveDimensions) return;

    final offset = position.pixels;
    if (!offset.isFinite) return;

    AppShell._sidebarScrollOffset = offset
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
  }

  @override
  void dispose() {
    _controller.removeListener(_saveOffset);
    _saveOffset();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    controller: _controller,
    padding: widget.padding,
    children: widget.children,
  );
}

class _UpdatePromptGate {
  static bool done = false;
}
