import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/core/ui/ui.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/enums/estado_documento.dart';
import 'package:fiscogest_rd/features/ventas/presentation/providers/listas_ventas_providers.dart';
import 'package:fiscogest_rd/core/ui/fisco_gest_notifications.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';
import 'package:fiscogest_rd/features/configuracion/presentation/providers/configuracion_providers.dart';
import 'package:fiscogest_rd/features/ventas/presentation/providers/cotizacion_service_provider.dart';
import 'package:fiscogest_rd/features/impuestos/domain/services/resolver_tasa_itbis.dart';
import 'package:share_plus/share_plus.dart';

class CotizacionesHistorialPage extends ConsumerStatefulWidget {
  const CotizacionesHistorialPage({super.key});
  static const String routeName = 'historial-cotizaciones';

  @override
  ConsumerState<CotizacionesHistorialPage> createState() =>
      _CotizacionesHistorialPageState();
}

class _VistaCotizacionDialog extends StatelessWidget {
  const _VistaCotizacionDialog({
    required this.cotizacion,
    required this.estado,
    required this.estadoColor,
    required this.onImprimir,
    required this.onEnviar,
    required this.onCompartirPdf,
  });

  final Venta cotizacion;
  final String estado;
  final Color estadoColor;
  final VoidCallback onImprimir;
  final VoidCallback onEnviar;
  final VoidCallback onCompartirPdf;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final fecha =
        '${cotizacion.fecha.day.toString().padLeft(2, '0')}/'
        '${cotizacion.fecha.month.toString().padLeft(2, '0')}/'
        '${cotizacion.fecha.year}  '
        '${cotizacion.fecha.hour.toString().padLeft(2, '0')}:'
        '${cotizacion.fecha.minute.toString().padLeft(2, '0')}';
    final impuesto = etiquetaItbisLineas(
      cotizacion.detalles.map((detalle) => detalle.tasaImpuesto),
    );

    Widget totalFila(String label, double valor, {bool total = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: total ? const Color(0xFF172033) : AppColors.grey600,
                    fontWeight: total ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formatRd(valor),
                style: TextStyle(
                  fontSize: total ? 18 : 14,
                  fontWeight: FontWeight.w800,
                  color: total
                      ? Theme.of(context).colorScheme.primary
                      : const Color(0xFF172033),
                ),
              ),
            ],
          ),
        );

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SizedBox(
        width: (size.width - 40).clamp(240.0, 680.0),
        height: (size.height * 0.84).clamp(240.0, 760.0),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.request_quote_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Vista de cotización',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          cotizacion.numeroCotizacion,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _DatoCotizacionChip(
                          icon: Icons.person_outline,
                          text:
                              cotizacion.nombreCliente?.trim().isNotEmpty ==
                                  true
                              ? cotizacion.nombreCliente!.trim()
                              : 'Consumidor Final',
                        ),
                        _DatoCotizacionChip(
                          icon: Icons.calendar_today_outlined,
                          text: fecha,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: estadoColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            estado,
                            style: TextStyle(
                              color: estadoColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Productos cotizados',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (cotizacion.detalles.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Text('Esta cotización no contiene productos.'),
                      )
                    else
                      ...cotizacion.detalles.map((detalle) {
                        final cantidad = detalle.cantidad % 1 == 0
                            ? detalle.cantidad.toInt().toString()
                            : detalle.cantidad.toStringAsFixed(2);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      detalle.nombreProducto ?? 'Producto',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '$cantidad × ${formatRd(detalle.precioUnitario)}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                formatRd(
                                  detalle.subtotalLinea ?? detalle.subtotal,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    const SizedBox(height: 8),
                    const Divider(),
                    totalFila('Subtotal', cotizacion.subtotal),
                    if (cotizacion.montoDescuento > 0)
                      totalFila('Descuento', -cotizacion.montoDescuento),
                    if (cotizacion.itbis > 0)
                      totalFila(impuesto, cotizacion.itbis),
                    if (cotizacion.costoEnvio > 0)
                      totalFila('Envío', cotizacion.costoEnvio),
                    const Divider(),
                    totalFila('TOTAL COTIZADO', cotizacion.total, total: true),
                    const SizedBox(height: 6),
                    const Text(
                      'Propuesta comercial; no representa una factura.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: onImprimir,
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Imprimir'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onCompartirPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Compartir PDF'),
                  ),
                  FilledButton.icon(
                    onPressed: onEnviar,
                    icon: const Icon(Icons.email_outlined),
                    label: const Text('Correo'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DatoCotizacionChip extends StatelessWidget {
  const _DatoCotizacionChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _CotizacionesHistorialPageState
    extends ConsumerState<CotizacionesHistorialPage> {
  String _etiquetaEstado(EstadoDocumento estado) => switch (estado) {
    EstadoDocumento.borrador => 'Borrador',
    EstadoDocumento.cotizado => 'Vigente',
    EstadoDocumento.enCredito => 'En aprobación',
    EstadoDocumento.aprobado => 'Aprobado',
    EstadoDocumento.anulado => 'Rechazado',
    EstadoDocumento.facturado => 'Facturada',
  };

  Color _colorEstado(EstadoDocumento estado) => switch (estado) {
    EstadoDocumento.borrador => AppColors.textSecondary,
    EstadoDocumento.cotizado => Theme.of(context).colorScheme.primary,
    EstadoDocumento.enCredito => const Color(0xFFE65100),
    EstadoDocumento.aprobado => AppColors.success,
    EstadoDocumento.anulado => AppColors.error,
    EstadoDocumento.facturado => AppColors.success,
  };

  Color _colorFondoEstado(EstadoDocumento estado) => switch (estado) {
    EstadoDocumento.borrador => AppColors.textSecondary.withValues(alpha: 0.12),
    EstadoDocumento.cotizado => Theme.of(
      context,
    ).colorScheme.primary.withValues(alpha: 0.12),
    EstadoDocumento.enCredito => const Color(
      0xFFE65100,
    ).withValues(alpha: 0.12),
    EstadoDocumento.aprobado => AppColors.success.withValues(alpha: 0.12),
    EstadoDocumento.anulado => AppColors.error.withValues(alpha: 0.12),
    EstadoDocumento.facturado => AppColors.success.withValues(alpha: 0.12),
  };

  @override
  Widget build(BuildContext context) {
    final cotizacionesAsync = ref.watch(listaCotizacionesProvider);
    final esPantallaPequena = MediaQuery.of(context).size.width < 600;
    final padding = esPantallaPequena ? 12.0 : 16.0;

    return AppScaffold(
      title: 'HISTORIAL DE COTIZACIONES',
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Atrás',
        onPressed: () => safeBack(context, fallback: '/ventas'),
      ),
      body: SafeArea(
        bottom: true,
        maintainBottomViewPadding: true,
        child: cotizacionesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: EdgeInsets.all(padding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 48,
                    color: AppColors.error,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Error al cargar cotizaciones:\n$e',
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          data: (lista) {
            if (lista.isEmpty) {
              return Center(
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(padding),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.description_outlined,
                        size: esPantallaPequena ? 48 : 56,
                        color: AppColors.grey300,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'No hay cotizaciones',
                        style: AppTypography.bodyLarge.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Cree una desde "Nueva Cotización"',
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: esPantallaPequena ? 13 : 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.add, size: 20),
                        label: Text(
                          ServicioIdioma.t(context, 'NUEVA COTIZACIÓN'),
                        ),
                        onPressed: () =>
                            context.push('/ventas/cotizaciones/nueva'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primary,
                          foregroundColor: AppColors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return RefreshIndicator(
              color: Theme.of(context).colorScheme.primary,
              onRefresh: () async {
                ref.invalidate(listaCotizacionesProvider);
              },
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columnas = constraints.maxWidth >= 900 ? 2 : 1;
                  return GridView.builder(
                    padding: EdgeInsets.fromLTRB(
                      padding,
                      padding,
                      padding,
                      padding + 32,
                    ),
                    physics: const AlwaysScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columnas,
                      crossAxisSpacing: columnas == 2 ? 16 : 0,
                      mainAxisSpacing: esPantallaPequena ? 10 : 14,
                      mainAxisExtent: esPantallaPequena ? 174 : 178,
                    ),
                    itemCount: lista.length,
                    itemBuilder: (context, i) =>
                        _buildTarjetaCotizacion(lista[i], esPantallaPequena),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTarjetaCotizacion(Venta cot, bool esPantallaPequena) {
    final numero = cot.numeroCotizacion;
    final estado = cot.estadoDocumento;
    final tamanoEtiqueta = esPantallaPequena ? 11.0 : 12.0;
    final tamanoTotal = esPantallaPequena ? 16.0 : 18.0;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'N° $numero',
                    style: AppTypography.h4.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: esPantallaPequena ? 15 : 16,
                      color: AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _colorFondoEstado(estado),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _etiquetaEstado(estado),
                    style: AppTypography.labelSmall.copyWith(
                      color: _colorEstado(estado),
                      fontWeight: FontWeight.w600,
                      fontSize: tamanoEtiqueta,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                const Icon(
                  Icons.person_outline,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    cot.nombreCliente ?? 'Consumidor Final',
                    style: AppTypography.bodyMedium.copyWith(
                      fontSize: esPantallaPequena ? 13 : 14,
                      color: AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 13,
                  color: AppColors.grey600,
                ),
                const SizedBox(width: 6),
                Text(
                  '${cot.fecha.day.toString().padLeft(2, '0')}/'
                  '${cot.fecha.month.toString().padLeft(2, '0')}/'
                  '${cot.fecha.year}',
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: tamanoEtiqueta,
                    color: AppColors.grey600,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    formatRd(cot.montoTotal),
                    style: AppTypography.h4.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: tamanoTotal,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                _iconoAccion(
                  icon: Icons.visibility_outlined,
                  label: 'Ver cotización',
                  onTap: () => _verCotizacion(cot),
                ),
                _iconoAccion(
                  icon: Icons.print_outlined,
                  label: 'Imprimir',
                  onTap: () => _imprimirCotizacion(cot),
                ),
                _iconoAccion(
                  icon: Icons.email_outlined,
                  label: 'Enviar por correo',
                  onTap: () => _enviarPorCorreo(cot),
                ),
                if (estado == EstadoDocumento.aprobado ||
                    estado == EstadoDocumento.cotizado)
                  _iconoAccion(
                    icon: Icons.shopping_cart_checkout,
                    label: 'Convertir en venta',
                    onTap: () => _convertirEnVenta(numero),
                    destacado: true,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconoAccion({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool destacado = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 5),
      child: Material(
        color: destacado
            ? AppColors.success.withValues(alpha: 0.12)
            : AppColors.grey50,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Tooltip(
            message: label,
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Icon(
                icon,
                size: 18,
                color: destacado
                    ? AppColors.success
                    : Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<Venta> _cargarCompleta(Venta cotizacion) async {
    final id = cotizacion.id;
    if (id == null) return cotizacion;
    return await ref.read(ventasRepositoryProvider).obtenerVentaPorId(id) ??
        cotizacion;
  }

  Future<void> _imprimirCotizacion(Venta cotizacion) async {
    try {
      final completa = await _cargarCompleta(cotizacion);
      final empresa = ref.read(configuracionControllerProvider).valueOrNull;
      await ref
          .read(cotizacionServiceProvider)
          .imprimirPdf(completa, empresa: empresa);
    } catch (e) {
      if (!mounted) return;
      FiscoGestNotifications.show(
        SnackBar(
          content: Text('No se pudo abrir la impresión: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _enviarPorCorreo(Venta cotizacion) async {
    if (!mounted) return;
    try {
      final completa = await _cargarCompleta(cotizacion);
      final empresa = ref.read(configuracionControllerProvider).valueOrNull;
      await ref
          .read(cotizacionServiceProvider)
          .enviarPorCorreo(completa, '', empresa: empresa);
    } catch (e) {
      if (!mounted) return;
      FiscoGestNotifications.show(
        SnackBar(
          content: Text('No se pudo compartir la cotización: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _verCotizacion(Venta cotizacion) async {
    try {
      final completa = await _cargarCompleta(cotizacion);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => _VistaCotizacionDialog(
          cotizacion: completa,
          estado: _etiquetaEstado(completa.estadoDocumento),
          estadoColor: _colorEstado(completa.estadoDocumento),
          onImprimir: () {
            Navigator.pop(dialogContext);
            _imprimirCotizacion(completa);
          },
          onEnviar: () {
            Navigator.pop(dialogContext);
            _enviarPorCorreo(completa);
          },
          onCompartirPdf: () async {
            Navigator.pop(dialogContext);
            try {
              final empresa = ref
                  .read(configuracionControllerProvider)
                  .valueOrNull;
              final ruta = await ref
                  .read(cotizacionServiceProvider)
                  .exportarPDF(completa, empresa: empresa);
              await Share.shareXFiles([
                XFile(ruta, mimeType: 'application/pdf'),
              ], subject: 'Cotización ${completa.numeroCotizacion}.pdf');
            } catch (e) {
              if (!mounted) return;
              FiscoGestNotifications.show(
                SnackBar(
                  content: Text('No se pudo compartir el PDF: $e'),
                  backgroundColor: AppColors.error,
                ),
              );
            }
          },
        ),
      );
    } catch (e) {
      if (!mounted) return;
      FiscoGestNotifications.show(
        SnackBar(
          content: Text('No se pudo abrir la cotización: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _convertirEnVenta(String numero) async {
    final tipo = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          ServicioIdioma.t(context, 'Convertir a Venta'),
          style: AppTypography.h4,
        ),
        content: Text(
          '¿Cómo deseas convertir la cotización N° $numero?\n\n'
          'Se descontará inventario y generará el documento.',
          style: AppTypography.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            style: TextButton.styleFrom(foregroundColor: AppColors.grey600),
            child: Text(ServicioIdioma.t(context, 'Cancelar')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'credito'),
            child: Text(ServicioIdioma.t(context, 'A Crédito')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, 'contado'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: AppColors.white,
            ),
            child: Text(ServicioIdioma.t(context, 'De Contado')),
          ),
        ],
      ),
    );

    if (tipo == null) return;
    if (!mounted) return;

    final msg = tipo == 'contado'
        ? '$numero convertida en Venta de Contado.'
        : '$numero enviada a Crédito.';

    FiscoGestNotifications.show(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
    ref.invalidate(listaCotizacionesProvider);
  }
}
