import 'package:fiscogest_rd/features/facturacion/presentation/pdf/comprobante_pdf.dart';
import 'package:fiscogest_rd/features/e_cf/presentation/widgets/ecfe_estado_chip.dart';

import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/enums/estado_documento.dart';
import 'package:fiscogest_rd/features/ventas/presentation/contenedor/enums_ventas.dart';
import 'package:fiscogest_rd/features/ventas/presentation/providers/venta_cargada_desde_historial_provider.dart';
import 'package:fiscogest_rd/features/ventas/presentation/providers/venta_borrador_servicio_provider.dart';
import 'package:fiscogest_rd/features/ventas/presentation/providers/convertir_cotizacion_provider.dart';
import 'package:fiscogest_rd/features/ventas/presentation/providers/listas_ventas_providers.dart'
    as venta_providers;
import 'package:fiscogest_rd/features/ventas/presentation/providers/ventas_navegacion_provider.dart';
import 'package:fiscogest_rd/features/ventas/presentation/vistas/vista_inicio_vacia.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/features/configuracion/presentation/providers/configuracion_providers.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:fiscogest_rd/core/ui/fisco_gest_notifications.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:fiscogest_rd/features/impuestos/domain/services/resolver_tasa_itbis.dart';
import 'package:fiscogest_rd/features/e_cf/presentation/providers/ecfe_providers.dart';
import 'package:fiscogest_rd/features/ventas/presentation/services/recibo_digital_service.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

class VistaDetalle extends ConsumerWidget {
  const VistaDetalle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Venta? ventaCargada = ref.watch(ventaCargadaDesdeHistorialProvider);
    if (ventaCargada != null) {
      return _MostrarDetalleVenta(venta: ventaCargada);
    }
    return const VistaInicioVacia();
  }
}

class _MostrarDetalleVenta extends ConsumerWidget {
  const _MostrarDetalleVenta({required this.venta});
  final Venta venta;

  String _formatearFecha(DateTime fecha) {
    return '${fecha.day.toString().padLeft(2, '0')}/'
        '${fecha.month.toString().padLeft(2, '0')}/'
        '${fecha.year} · ${DateFormat.Hm().format(fecha)}';
  }

  String _formatearMonto(double valor) => formatRd(valor);

  String _etiquetaEstado(EstadoDocumento estado) => switch (estado) {
    EstadoDocumento.cotizado => 'Vigente',
    EstadoDocumento.enCredito => 'En aprobación',
    EstadoDocumento.aprobado => 'Aprobado',
    EstadoDocumento.anulado => 'Rechazado',
    EstadoDocumento.facturado => 'Facturada',
    _ => 'Borrador',
  };

  Color _colorEstado(EstadoDocumento estado, BuildContext context) =>
      switch (estado) {
        EstadoDocumento.cotizado => Theme.of(context).colorScheme.primary,
        EstadoDocumento.enCredito => const Color(0xFFE65100),
        EstadoDocumento.aprobado => AppColors.success,
        EstadoDocumento.anulado => AppColors.error,
        EstadoDocumento.facturado => AppColors.success,
        _ => AppColors.textSecondary,
      };

  Color _colorFondoEstado(EstadoDocumento estado, BuildContext context) =>
      switch (estado) {
        EstadoDocumento.cotizado => Theme.of(
          context,
        ).colorScheme.primary.withValues(alpha: 0.12),
        EstadoDocumento.enCredito => const Color(
          0xFFE65100,
        ).withValues(alpha: 0.12),
        EstadoDocumento.aprobado => AppColors.success.withValues(alpha: 0.12),
        EstadoDocumento.anulado => AppColors.error.withValues(alpha: 0.12),
        EstadoDocumento.facturado => AppColors.success.withValues(alpha: 0.12),
        _ => AppColors.textSecondary.withValues(alpha: 0.12),
      };

  String get _ncf {
    return (venta.numeroFactura ?? '').trim();
  }

  String get _tipoComprobante {
    final n = _ncf;
    if (n.startsWith('B01')) return 'Crédito fiscal (B01)';
    if (n.startsWith('B02')) return 'Consumidor final (B02)';
    if (n.startsWith('B04')) return 'Nota de crédito (B04)';
    if (n.startsWith('B11')) return 'Compras (B11)';
    if (n.startsWith('B13')) return 'Gastos menores (B13)';
    if (n.startsWith('B14')) return 'Regímenes especiales (B14)';
    if (n.isEmpty) return 'Sin NCF';
    return 'Comprobante: $n';
  }

  bool get _esCredito {
    if (venta.esCredito) return true;
    final pago = venta.formaPago.toLowerCase();
    if (pago.contains('credito') || pago.contains('crédito')) return true;
    return venta.numeroCotizacion.startsWith('CR-');
  }

  Future<void> _imprimirEntrega(BuildContext context, WidgetRef ref) async {
    if (venta.comprobanteEntregaImpreso) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          const SnackBar(
            content: Text('El comprobante de entrega ya fue impreso'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    try {
      Venta v = venta;
      if (v.detalles.isEmpty && v.id != null) {
        final repo = ref.read(venta_providers.ventasRepositoryProvider);
        v = await repo.obtenerVentaPorId(v.id!) ?? v;
      }
      await ComprobantePdf.imprimirComprobanteInterno(
        v,
        empresa: ref.read(configuracionControllerProvider).valueOrNull,
        telefonoCliente: v.clienteTelefono,
        direccionCliente: v.clienteDireccion,
      );
      final repo = ref.read(venta_providers.ventasRepositoryProvider);
      final ok = await repo.marcarComprobanteEntregaImpreso(v.id!);
      if (!context.mounted) return;
      if (ok) {
        final actualizada = await repo.obtenerVentaPorId(v.id!);
        if (actualizada != null) {
          final n = ref.read(ventaCargadaDesdeHistorialProvider.notifier);
          try {
            // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
            n.state = actualizada;
          } catch (_) {
            ref.invalidate(ventaCargadaDesdeHistorialProvider);
          }
        }
        if (!context.mounted) return;
        FiscoGestNotifications.show(
          const SnackBar(
            content: Text('Comprobante de entrega registrado'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text(
              ServicioIdioma.t(
                context,
                'No se pudo registrar (¿ya impreso o no facturada?)',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Entrega: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _imprimir(BuildContext context, WidgetRef ref) async {
    try {
      // Misma ruta que Caja: venta completa + ComprobantePdf + empresa
      Venta v = venta;
      if (v.id != null) {
        final full = await ref
            .read(venta_providers.ventasRepositoryProvider)
            .obtenerVentaPorId(v.id!);
        if (full != null) v = full;
      }
      if (v.detalles.isEmpty) {
        if (context.mounted) {
          FiscoGestNotifications.show(
            const SnackBar(
              content: Text(
                'Esta venta no tiene líneas de producto. No se puede reimprimir.',
              ),
              backgroundColor: AppColors.warning,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      final emp = ref.read(configuracionControllerProvider).valueOrNull;
      final codigoTicket2 = v.id == null
          ? null
          : await ref
                .read(ecfeRepositoryProvider)
                .codigoSeguridadPorVenta(v.id!);
      final ambienteTicket2 =
          (await ref.read(ecfeRepositoryProvider).obtenerConfig()).ambiente;
      await ComprobantePdf.imprimirFactura(
        v,
        empresa: emp,
        codigoSeguridad: codigoTicket2,
        ambienteDgii: ambienteTicket2,
      );
    } catch (e) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Error al imprimir: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _exportarPDF(BuildContext context, WidgetRef ref) async {
    try {
      // compartir: true → hoja del sistema (WhatsApp, Bluetooth, Guardar…)
      Venta v = venta;
      if (v.detalles.isEmpty && v.id != null) {
        final repo = ref.read(venta_providers.ventasRepositoryProvider);
        v = await repo.obtenerVentaPorId(v.id!) ?? v;
      }
      final codigoTicket3 = v.id == null
          ? null
          : await ref
                .read(ecfeRepositoryProvider)
                .codigoSeguridadPorVenta(v.id!);
      final ambienteTicket3 =
          (await ref.read(ecfeRepositoryProvider).obtenerConfig()).ambiente;
      await ComprobantePdf.imprimirFactura(
        v,
        compartir: true,
        empresa: ref.read(configuracionControllerProvider).valueOrNull,
        codigoSeguridad: codigoTicket3,
        ambienteDgii: ambienteTicket3,
      );
      if (context.mounted) {
        FiscoGestNotifications.show(
          const SnackBar(
            content: Text('Elige WhatsApp, Bluetooth o Guardar…'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Error al generar archivo: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _compartirReciboDigital(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      Venta v = venta;
      if (v.detalles.isEmpty && v.id != null) {
        final repo = ref.read(venta_providers.ventasRepositoryProvider);
        v = await repo.obtenerVentaPorId(v.id!) ?? v;
      }
      if (v.detalles.isEmpty) {
        if (context.mounted) {
          FiscoGestNotifications.show(
            SnackBar(
              content: Text(
                ServicioIdioma.t(
                  context,
                  'Esta venta no tiene líneas de producto.',
                ),
              ),
              backgroundColor: AppColors.warning,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      final emp = ref.read(configuracionControllerProvider).valueOrNull;
      await const ReciboDigitalService().compartir(venta: v, empresa: emp);
    } catch (e) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Recibo digital: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _enviarPorCorreo(BuildContext context, WidgetRef ref) async {
    try {
      final servicio = ref.read(ventaBorradorServicioProvider);
      await servicio.enviarPorCorreo(venta, '');
    } catch (e) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Error al enviar: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _enviarAprobacion(BuildContext context, WidgetRef ref) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(ServicioIdioma.t(context, 'Enviar a Aprobación')),
        content: Text(
          '¿Enviar la Cotización N° ${venta.numero} a aprobación de crédito?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(ServicioIdioma.t(context, 'Cancelar')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: AppColors.white,
            ),
            child: Text(ServicioIdioma.t(context, 'Enviar')),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;
    try {
      final servicio = ref.read(cotizacionAprobacionProvider);
      await servicio.enviarAprobacion(venta.id!);
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text(
              '${ServicioIdioma.t(context, 'Cotización')} ${venta.numero} ${ServicioIdioma.t(context, 'enviada a aprobación')}',
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.invalidate(venta_providers.listaVentasBorradorProvider);
      }
    } catch (e) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _aprobarCredito(BuildContext context, WidgetRef ref) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(ServicioIdioma.t(context, 'Aprobar Crédito')),
        content: Text(
          '¿Aprobar la cotización N° ${venta.numero}?\nPasará a estado Aprobado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(ServicioIdioma.t(context, 'Cancelar')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(ServicioIdioma.t(context, 'Aprobar')),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;
    try {
      final servicio = ref.read(cotizacionAprobacionProvider);
      await servicio.aprobarCredito(venta.id!);
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text(
              'Cotización ${venta.numero} aprobada. Ya puede ir a Caja.',
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
        ref.invalidate(venta_providers.listaVentasBorradorProvider);
      }
    } catch (e) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _rechazarCredito(BuildContext context, WidgetRef ref) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(ServicioIdioma.t(context, 'Rechazar Crédito')),
        content: Text(
          '¿Rechazar la cotización N° ${venta.numero}? Quedará anulada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(ServicioIdioma.t(context, 'Cancelar')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(ServicioIdioma.t(context, 'Rechazar')),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;
    try {
      final servicio = ref.read(cotizacionAprobacionProvider);
      await servicio.rechazarCredito(venta.id!);
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text(
              '${ServicioIdioma.t(context, 'Cotización')} ${venta.numero} ${ServicioIdioma.t(context, 'rechazada y anulada')}',
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.invalidate(venta_providers.listaVentasBorradorProvider);
      }
    } catch (e) {
      if (context.mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Solo navega a Caja. La factura se genera exclusivamente allí.
  Future<void> _irACaja(BuildContext context, WidgetRef ref) async {
    if (venta.id == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(ServicioIdioma.t(ctx, 'Ir a Caja')),
        content: Text(
          '¿Cobrar la cotización N° ${venta.numero} en Caja?\n\n'
          'Allí se generará el número de factura fiscal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ServicioIdioma.t(ctx, 'Cancelar')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            child: Text(ServicioIdioma.t(ctx, 'Ir a Caja')),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;

    ref.read(ventaCargadaDesdeHistorialProvider.notifier).limpiarVenta();
    ref
        .read(ventasNavegacionProvider.notifier)
        .cambiarVista(VistaActual.inicio);

    if (!context.mounted) return;
    // Abrir Caja unificada (no CobroVentaPage) y cargar la cotización.
    context.go(
      '/ventas/cobro',
      extra: <String, dynamic>{
        'ventaId': venta.id,
        'montoTotal': venta.montoTotal,
        'esCredito': _esCredito,
        'numeroCotizacion': venta.numeroCotizacion,
        'nombreCliente': venta.nombreCliente,
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = venta.estadoDocumento;
    final esCotizacionActiva =
        estado != EstadoDocumento.facturado &&
        estado != EstadoDocumento.anulado;
    final puedeEnviarAprobacion =
        estado == EstadoDocumento.cotizado && venta.id != null;
    // Aprobar/rechazar crédito SOLO en módulo Créditos (no ventas).
    const puedeAprobarRechazar = false;
    final puedeIrACaja = estado == EstadoDocumento.aprobado && venta.id != null;
    final esPantallaPequena = MediaQuery.of(context).size.width < 600;
    final padding = esPantallaPequena ? 12.0 : 16.0;
    final tamanoCuerpo = esPantallaPequena ? 13.0 : 14.0;
    final tamanoTotal = esPantallaPequena ? 20.0 : 22.0;
    final tamanoEtiqueta = esPantallaPequena ? 11.0 : 12.0;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padding, padding, padding, 8),
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () {
                        ref
                            .read(ventaCargadaDesdeHistorialProvider.notifier)
                            .limpiarVenta();
                        ref
                            .read(ventasNavegacionProvider.notifier)
                            .cambiarVista(VistaActual.inicio);
                      },
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'N° ${venta.numero}',
                            style: AppTypography.h4.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: esPantallaPequena ? 16 : 18,
                              color: AppColors.textPrimary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _formatearFecha(venta.fecha),
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: tamanoEtiqueta,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _colorFondoEstado(estado, context),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _etiquetaEstado(estado),
                                  style: TextStyle(
                                    fontSize: tamanoEtiqueta,
                                    color: _colorEstado(estado, context),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (venta.id != null) ...[
                            const SizedBox(height: 6),
                            EcfeEstadoChip(ventaId: venta.id!),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                SizedBox(height: esPantallaPequena ? 16 : 20),
                _seccionCard(
                  esPantallaPequena: esPantallaPequena,
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.person_outline,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cliente',
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.textSecondary,
                                fontSize: tamanoEtiqueta,
                              ),
                            ),
                            Text(
                              venta.nombreCliente ?? 'Consumidor final',
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: tamanoCuerpo,
                                color: AppColors.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (_ncf.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'NCF: $_ncf',
                                style: AppTypography.labelSmall.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: tamanoEtiqueta,
                                ),
                              ),
                              Text(
                                _tipoComprobante,
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: tamanoEtiqueta,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (venta.tipoPago.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.grey50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            venta.tipoPago,
                            style: AppTypography.labelSmall.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: tamanoEtiqueta,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: esPantallaPequena ? 12 : 14),
                Text(
                  'Productos',
                  style: AppTypography.labelMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: esPantallaPequena ? 13 : 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                _seccionCard(
                  esPantallaPequena: esPantallaPequena,
                  child: Column(
                    children: [
                      ...venta.detalles.asMap().entries.map((entrada) {
                        final linea = entrada.value;
                        final esUltimo =
                            entrada.key == venta.detalles.length - 1;
                        return Column(
                          children: [
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: esPantallaPequena ? 8 : 10,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          linea.nombreProducto ?? 'Producto',
                                          style: AppTypography.bodyMedium
                                              .copyWith(
                                                fontWeight: FontWeight.w500,
                                                fontSize: tamanoCuerpo,
                                                color: AppColors.textPrimary,
                                              ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Cant: ${linea.cantidad}  ×  ${_formatearMonto(linea.precioUnitario)}',
                                          style: AppTypography.bodySmall
                                              .copyWith(
                                                fontSize: tamanoEtiqueta,
                                                color: AppColors.textSecondary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatearMonto(
                                      linea.subtotalLinea ?? linea.subtotal,
                                    ),
                                    style: AppTypography.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                      fontSize: tamanoCuerpo,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!esUltimo)
                              const Divider(height: 1, indent: 0, endIndent: 0),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
                SizedBox(height: esPantallaPequena ? 12 : 14),
                _seccionCard(
                  esPantallaPequena: esPantallaPequena,
                  child: Column(
                    children: [
                      _FilaResumen(
                        'Subtotal',
                        _formatearMonto(venta.subtotal),
                        fontSize: tamanoCuerpo,
                      ),
                      if (!(ref
                              .watch(configuracionControllerProvider)
                              .valueOrNull
                              ?.modoSimplificadoActivo ??
                          false))
                        _FilaResumen(
                          etiquetaItbisLineas(
                            venta.detalles.map((d) => d.tasaImpuesto),
                          ),
                          _formatearMonto(venta.itbis),
                          fontSize: tamanoCuerpo,
                        ),
                      if (venta.montoDescuento > 0)
                        _FilaResumen(
                          'Descuento',
                          '- ${_formatearMonto(venta.montoDescuento)}',
                          fontSize: tamanoCuerpo,
                          colorValor: AppColors.error,
                        ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'TOTAL',
                            style: AppTypography.h4.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: esPantallaPequena ? 15 : 16,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            _formatearMonto(venta.total),
                            style: AppTypography.h3.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: tamanoTotal,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: esPantallaPequena ? 12 : 14),
                Text(
                  'Documentos',
                  style: AppTypography.labelMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: esPantallaPequena ? 13 : 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (esCotizacionActiva)
                      _chipAccion(
                        context: context,
                        icon: Icons.print_outlined,
                        label: 'Imprimir',
                        onTap: () => _imprimir(context, ref),
                        esPantallaPequena: esPantallaPequena,
                      ),
                    if ((venta.estadoDocumento == EstadoDocumento.facturado ||
                            _ncf.isNotEmpty) &&
                        !venta.comprobanteEntregaImpreso)
                      _chipAccion(
                        context: context,
                        icon: Icons.local_shipping_outlined,
                        label: 'Entrega',
                        onTap: () => _imprimirEntrega(context, ref),
                        esPantallaPequena: esPantallaPequena,
                      ),
                    if (venta.comprobanteEntregaImpreso)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          venta.fechaComprobanteEntrega != null
                              ? 'Entrega impresa · ${_formatearFecha(venta.fechaComprobanteEntrega!)}'
                              : 'Entrega ya impresa',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    if (esCotizacionActiva)
                      _chipAccion(
                        context: context,
                        icon: Icons.picture_as_pdf_outlined,
                        label: 'PDF',
                        onTap: () => _exportarPDF(context, ref),
                        esPantallaPequena: esPantallaPequena,
                      ),
                    if (esCotizacionActiva)
                      _chipAccion(
                        context: context,
                        icon: Icons.chat_outlined,
                        label: 'Recibo digital',
                        onTap: () => _compartirReciboDigital(context, ref),
                        esPantallaPequena: esPantallaPequena,
                      ),
                    if (esCotizacionActiva)
                      _chipAccion(
                        context: context,
                        icon: Icons.email_outlined,
                        label: 'Enviar',
                        onTap: () => _enviarPorCorreo(context, ref),
                        esPantallaPequena: esPantallaPequena,
                      ),
                    _chipAccion(
                      context: context,
                      icon: Icons.receipt_long_outlined,
                      label: 'Devolución',
                      onTap: () {
                        FiscoGestNotifications.show(
                          const SnackBar(
                            content: Text(
                              'Vaya a Facturación → Nota de Crédito / Devolución.',
                            ),
                            backgroundColor: AppColors.info,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      esPantallaPequena: esPantallaPequena,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
        if (puedeEnviarAprobacion || puedeAprobarRechazar || puedeIrACaja)
          _barraAccionesEstado(
            context: context,
            ref: ref,
            puedeEnviarAprobacion: puedeEnviarAprobacion,
            puedeAprobarRechazar: puedeAprobarRechazar,
            puedeIrACaja: puedeIrACaja,
            esPantallaPequena: esPantallaPequena,
          ),
      ],
    );
  }

  Widget _seccionCard({
    required bool esPantallaPequena,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(esPantallaPequena ? 12 : 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _chipAccion({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool esPantallaPequena,
  }) {
    return Material(
      color: AppColors.grey50,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: esPantallaPequena ? 10 : 12,
            vertical: esPantallaPequena ? 8 : 9,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.labelSmall.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: esPantallaPequena ? 12 : 13,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barraAccionesEstado({
    required BuildContext context,
    required WidgetRef ref,
    required bool puedeEnviarAprobacion,
    required bool puedeAprobarRechazar,
    required bool puedeIrACaja,
    required bool esPantallaPequena,
  }) {
    if (!esPantallaPequena) {
      final botonAccion = puedeEnviarAprobacion || puedeIrACaja;
      return Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 24, 12),
          child: SafeArea(
            top: false,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (puedeAprobarRechazar) ...[
                  SizedBox(
                    width: 150,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: () => _rechazarCredito(context, ref),
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: Text(ServicioIdioma.t(context, 'Rechazar')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 210,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () => _aprobarCredito(context, ref),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text(ServicioIdioma.t(context, 'APROBAR CRÉDITO')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: AppColors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ] else if (botonAccion)
                  SizedBox(
                    width: 280,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: puedeEnviarAprobacion
                          ? () => _enviarAprobacion(context, ref)
                          : () => _irACaja(context, ref),
                      icon: Icon(
                        puedeEnviarAprobacion
                            ? Icons.send_outlined
                            : Icons.point_of_sale,
                        size: 18,
                      ),
                      label: Text(
                        puedeEnviarAprobacion
                            ? 'ENVIAR A APROBACIÓN'
                            : 'IR A CAJA / COBRAR',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: puedeIrACaja
                            ? AppColors.success
                            : Theme.of(context).colorScheme.primary,
                        foregroundColor: AppColors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final altura = esPantallaPequena ? 48.0 : 52.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        esPantallaPequena ? 12 : 16,
        10,
        esPantallaPequena ? 12 : 16,
        esPantallaPequena ? 12 : 14,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: const Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: puedeAprobarRechazar
            ? Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: altura,
                      child: OutlinedButton.icon(
                        onPressed: () => _rechazarCredito(context, ref),
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: Text(
                          'Rechazar',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: esPantallaPequena ? 13 : 14,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: altura,
                      child: ElevatedButton.icon(
                        onPressed: () => _aprobarCredito(context, ref),
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: Text(
                          'APROBAR CRÉDITO',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: esPantallaPequena ? 13 : 14,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.success,
                          foregroundColor: AppColors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : SizedBox(
                width: double.infinity,
                height: altura,
                child: ElevatedButton.icon(
                  onPressed: puedeEnviarAprobacion
                      ? () => _enviarAprobacion(context, ref)
                      : puedeIrACaja
                      ? () => _irACaja(context, ref)
                      : null,
                  icon: Icon(
                    puedeEnviarAprobacion
                        ? Icons.send_outlined
                        : Icons.point_of_sale,
                    size: 18,
                  ),
                  label: Text(
                    puedeEnviarAprobacion
                        ? 'ENVIAR A APROBACIÓN'
                        : 'IR A CAJA / COBRAR',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: esPantallaPequena ? 13 : 14,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: puedeIrACaja
                        ? AppColors.success
                        : Theme.of(context).colorScheme.primary,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _FilaResumen extends StatelessWidget {
  const _FilaResumen(
    this.etiqueta,
    this.valor, {
    this.fontSize = 14,
    this.colorValor,
  });

  final String etiqueta;
  final String valor;
  final double fontSize;
  final Color? colorValor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            etiqueta,
            style: AppTypography.bodyMedium.copyWith(
              fontSize: fontSize,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            valor,
            style: AppTypography.bodyMedium.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w500,
              color: colorValor ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
