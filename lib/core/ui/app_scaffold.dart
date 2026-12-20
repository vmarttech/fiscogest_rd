import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/ui/app_breakpoints.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/core/ui/app_page.dart';
import 'package:fiscogest_rd/core/ui/app_atmosphere.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/core/presentation/widgets/app_shell.dart';
import 'package:fiscogest_rd/core/presentation/widgets/shell_drawer_scope.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:fiscogest_rd/core/navigation/rutas_principales.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.body,
    this.backgroundColor,
    this.actions,
    this.leading,
    this.showBackButton = true,
    this.appBar,
    this.bottom,
    this.padding,
    this.floatingActionButton,
    this.centerTitle = false,
    this.showAppBar = true,
    this.useAppPage = true,
    this.bottomBar,
    this.contentMaxWidth,
  });

  final String? title;
  final String? subtitle;
  final Widget? body;
  final Color? backgroundColor;
  final List<Widget>? actions;
  final Widget? leading;
  final bool showBackButton;
  final PreferredSizeWidget? appBar;
  final PreferredSizeWidget? bottom;
  final EdgeInsetsGeometry? padding;
  final Widget? floatingActionButton;
  final bool centerTitle;
  final bool showAppBar;

  /// Limita y centra el body (PC con menú oculto).
  final bool useAppPage;

  /// Barra inferior (acciones Guardar/Cancelar).
  final Widget? bottomBar;

  /// Si se indica, AppPage usa este maxWidth (formularios ~720).
  final double? contentMaxWidth;

  /// Rutas de módulo: menú sándwich, sin flecha atrás.
  static const rutasPrincipales = rutasPrincipalesApp;

  static bool esRutaPrincipal(String path) => esRutaPrincipalApp(path);

  static bool esRutaTrabajoAmplia(String path) {
    return path == '/ventas' ||
        path.startsWith('/ventas/cotizaciones') ||
        path.startsWith('/ventas/cobro') ||
        path.startsWith('/ventas/fios') ||
        path.startsWith('/ventas/historial');
  }


  @override
  Widget build(BuildContext context) {
    final rutaActual = GoRouterState.of(context).uri.path;
    final pantallaTrabajoAmplia =
        AppBreakpoints.useWideChrome(context) &&
        esRutaTrabajoAmplia(rutaActual);

    final Widget? contenido = padding != null && body != null
        ? Padding(padding: padding!, child: body!)
        : body;

    final Widget? bodyWidget = contenido == null
        ? null
        : ((useAppPage && !pantallaTrabajoAmplia)
              ? AppPage(maxWidth: contentMaxWidth, child: contenido)
              : contenido);

    final mostrarAppBar =
        showAppBar && (appBar != null || !pantallaTrabajoAmplia);

    return Scaffold(
      backgroundColor: backgroundColor ?? const Color(0xFFEEF2F6),
      appBar: mostrarAppBar ? (appBar ?? _buildAppBar(context)) : null,
      body: bodyWidget == null ? null : AppAtmosphere(child: bodyWidget),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomBar,
    );
  }

  PreferredSizeWidget? _buildAppBar(BuildContext context) {
    if (title == null && bottom == null) return null;

    final path = GoRouterState.of(context).uri.path;
    final principal = esRutaPrincipal(path);
    final underShell =
        context.findAncestorWidgetOfExactType<AppShell>() != null;

    final isDesktop = AppBreakpoints.useWideChrome(context);
    final canReturnToPrevious = GoRouter.of(context).canPop();
    Widget? resolvedLeading;
    if (underShell &&
        !isDesktop &&
        (canReturnToPrevious || path == '/compras/rapida')) {
      // Una misma ruta puede abrirse desde el menú o desde otra pantalla.
      // Si hay historial, conserva la vuelta a ese origen.
      resolvedLeading = IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Atrás',
        onPressed: () => safeBack(context),
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.1),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } else if (principal && underShell && !isDesktop) {
      // Un destino principal siempre conserva acceso al menú; no vuelve a
      // mostrar un retorno aunque la página haya definido un leading propio.
      resolvedLeading = IconButton(
        icon: const Icon(Icons.menu),
        tooltip: 'Menú',
        onPressed: () => ShellDrawerScope.open(context),
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.1),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } else {
      resolvedLeading = leading;
      if (resolvedLeading == null &&
          showBackButton &&
          (!principal || canReturnToPrevious)) {
        resolvedLeading = IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Atrás',
          onPressed: () => safeBack(context),
          style: IconButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: 0.1),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }

    final leadingWidget = resolvedLeading == null
        ? null
        : IconButtonTheme(
            data: IconButtonThemeData(
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.1),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            child: resolvedLeading,
          );

    return AppBar(
      toolbarHeight: subtitle != null ? 56 : 48,
      automaticallyImplyLeading: false,
      leading: leadingWidget,
      backgroundColor: Theme.of(context).colorScheme.primary,
      flexibleSpace: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Theme.of(context).colorScheme.primary,
              Theme.of(context).colorScheme.primary,
            ],
          ),
        ),
      ),
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      titleSpacing: 4,
      centerTitle: centerTitle,
      title: title == null
          ? null
          : Column(
              crossAxisAlignment: centerTitle
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ServicioIdioma.t(context, title!),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.h4.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    ServicioIdioma.t(context, subtitle!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
      actions: actions == null
          ? null
          : [
              for (final action in actions!)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconTheme(
                    data: const IconThemeData(color: Colors.white, size: 22),
                    child: DefaultTextStyle(
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          textButtonTheme: TextButtonThemeData(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                          iconButtonTheme: IconButtonThemeData(
                            style: IconButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.1,
                              ),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          filledButtonTheme: FilledButtonThemeData(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                          ),
                          elevatedButtonTheme: ElevatedButtonThemeData(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          outlinedButtonTheme: OutlinedButtonThemeData(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        child: action,
                      ),
                    ),
                  ),
                ),
            ],
      iconTheme: const IconThemeData(color: Colors.white, size: 24),
      actionsIconTheme: const IconThemeData(color: Colors.white, size: 23),
      bottom:
          bottom ??
          PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: Container(
              height: 3,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
    );
  }
}
