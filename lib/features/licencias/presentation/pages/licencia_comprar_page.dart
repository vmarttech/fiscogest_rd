import 'package:fiscogest_rd/core/navigation/teclado_global.dart';
import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/sync/supabase/emitir_token.dart';
import 'package:fiscogest_rd/core/sync/supabase/renovar_token.dart';
import 'package:fiscogest_rd/core/sync/supabase/sesion_nube.dart';
import 'package:fiscogest_rd/core/auth/sesion_provider.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/database/database_provider.dart';
import 'package:fiscogest_rd/core/sync/supabase/pedido_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync.dart';
import 'package:fiscogest_rd/core/ui/app_breakpoints.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/features/licencias/domain/medios_cobro.dart';
import 'package:fiscogest_rd/features/licencias/domain/planes_precios.dart';
import 'package:fiscogest_rd/features/licencias/presentation/widgets/equivalente_dop_texto.dart';

import 'package:fiscogest_rd/features/licencias/data/paypal_service.dart';
import 'package:fiscogest_rd/features/licencias/presentation/pages/paypal_checkout_page.dart';
import 'package:fiscogest_rd/features/licencias/presentation/providers/licencia_providers.dart';
import 'package:fiscogest_rd/features/campanas/data/oferta_reserva_pago_store.dart';
import 'package:fiscogest_rd/features/campanas/presentation/providers/campanas_providers.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

/// Compra: solo PayPal en USD. PC sin AppBar; móvil con AppBar + scroll.
class LicenciaComprarPage extends ConsumerStatefulWidget {
  const LicenciaComprarPage({super.key});

  static const routeName = 'licencia-comprar';
  static const path = '/licencia/comprar';

  @override
  ConsumerState<LicenciaComprarPage> createState() =>
      _LicenciaComprarPageState();
}

class _LicenciaComprarPageState extends ConsumerState<LicenciaComprarPage> {
  bool _cargando = false;
  String? _planEnProceso;
  double? _ofertaPct;
  String? _campanaIdReservada;

  static const _planes = ['gratis', 'basico', 'simplificado', 'pro'];
  static const _ink = Color(0xFF0D1E34);

  @override
  void initState() {
    super.initState();
    _cargarOfertaReservada();
  }

  Future<void> _cargarOfertaReservada() async {
    await _actualizarOfertaReservada();
  }

  /// Una selección local es solo una reserva temporal: la campaña debe seguir
  /// vigente y conservar los mismos términos antes de mostrar o cobrar un
  /// precio promocional.
  Future<bool> _actualizarOfertaReservada() async {
    OfertaReserva? lectura;
    try {
      lectura = await OfertaReservaPagoStore.leer();
    } catch (error) {
      if (mounted) {
        setState(() {
          _ofertaPct = null;
          _campanaIdReservada = null;
        });
        _snack(
          'No se pudo validar la oferta. Se muestran los precios vigentes.',
        );
      }
      debugPrint('Leer oferta reservada: $error');
      return false;
    }
    final reserva = lectura;
    if (reserva == null) {
      if (mounted) {
        setState(() {
          _ofertaPct = null;
          _campanaIdReservada = null;
        });
      }
      return true;
    }

    try {
      final campanas = await ref.read(campanasRemoteProvider).vigentes();
      final coincidencias = campanas
          .where((c) => c.id == reserva.campanaId)
          .toList(growable: false);
      final campana = coincidencias.isEmpty ? null : coincidencias.first;
      final coincide =
          campana != null &&
          campana.vigente &&
          campana.nombre == reserva.titulo &&
          campana.valor == reserva.valor &&
          campana.tipo == reserva.efectoTipo;

      if (!coincide) {
        await OfertaReservaPagoStore.limpiar();
        if (mounted) {
          setState(() {
            _ofertaPct = null;
            _campanaIdReservada = null;
          });
          _snack(
            'La oferta ya no está disponible. Se muestran los precios vigentes.',
          );
        }
        return false;
      }

      double? porcentaje;
      if (reserva.efectoTipo == 'descuento') {
        final match = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(reserva.valor);
        final valor = double.tryParse(
          match?.group(1)?.replaceAll(',', '.') ?? '',
        );
        if (valor == null || valor <= 0 || valor > 100) {
          await OfertaReservaPagoStore.limpiar();
          if (mounted) {
            setState(() {
              _ofertaPct = null;
              _campanaIdReservada = null;
            });
            _snack(
              'La oferta tiene un descuento inválido. Se muestran los precios vigentes.',
            );
          }
          return false;
        }
        porcentaje = valor;
      }
      if (mounted) {
        setState(() {
          _ofertaPct = porcentaje;
          _campanaIdReservada = porcentaje == null ? null : reserva.campanaId;
        });
      }
      return true;
    } catch (error) {
      // Si no se puede confirmar la vigencia, no se permite cobrar con un
      // descuento guardado que podría pertenecer a una campaña eliminada.
      await OfertaReservaPagoStore.limpiar();
      if (mounted) {
        setState(() {
          _ofertaPct = null;
          _campanaIdReservada = null;
        });
        _snack(
          'No se pudo validar la oferta. Se muestran los precios vigentes.',
        );
      }
      debugPrint('Validar oferta reservada: $error');
      return false;
    }
  }

  double _montoConDescuento(String plan) {
    final base = precioMensualUsd(plan) ?? 0.0;
    final p = _ofertaPct ?? 0.0;
    if (p <= 0 || p > 100) return base;
    final valor = base * (1 - p / 100);
    return valor < 0 ? 0.0 : valor;
  }

  static const _planesPagoPaypal = {'basico', 'simplificado', 'pro'};

  /// Asegura JWT de nube antes de PayPal.
  /// Sesión local puede existir sin token de nube (entrada sin clave / refresh caído).
  Future<bool> _asegurarSesionNubeParaPago() async {
    await RenovarToken.asegurar();
    var jwt = await SesionNube.tokenVigente();
    if (jwt != null && jwt.isNotEmpty) return true;

    final ses = ref.read(sesionProvider);
    if (ses == null || ses.username.isEmpty) {
      _snack(
        'No hay usuario activo en este equipo. Inicia sesión una vez para pagar.',
      );
      return false;
    }
    if (!mounted) return false;

    final clave = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final ctrl = TextEditingController();
        return AlertDialog(
          title: const Text('Reconectar nube'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tu sesión en este equipo sigue activa como «${ses.username}».\n'
                'Para pagar hace falta reconectar la nube (no es un cierre de sesión).',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                obscureText: true,
                autofocus: autofocusEntradaEscritorio,
                decoration: const InputDecoration(
                  labelText: 'Clave del usuario',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => Navigator.of(ctx).pop(ctrl.text),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text),
              child: const Text('Reconectar'),
            ),
          ],
        );
      },
    );

    if (clave == null) {
      _snack('Pago cancelado: se necesita reconectar la nube.');
      return false;
    }
    if (clave.trim().isEmpty) {
      _snack('Indica la clave para reconectar la nube.');
      return false;
    }

    await EmitirToken.trasLogin(username: ses.username, password: clave.trim());
    jwt = await SesionNube.tokenVigente();
    if (jwt == null || jwt.isEmpty) {
      _snack(
        'No se pudo reconectar la nube. Verifica la clave y la conexión e inténtalo de nuevo.',
      );
      return false;
    }
    return true;
  }

  Future<void> _pagarPayPal(String plan) async {
    if (_cargando) return;
    if (!await _actualizarOfertaReservada()) return;
    if (!mounted) return;
    if (!await _asegurarSesionNubeParaPago()) return;
    if (!mounted) return;
    final planCodigo = plan.trim().toLowerCase();
    if (!_planesPagoPaypal.contains(planCodigo) && planCodigo != 'gratis') {
      _snack('Plan no reconocido ($plan). Actualiza la pantalla de planes.');
      return;
    }
    if (planCodigo == 'gratis' || plan == 'gratis') {
      _snack(
        'El plan Gratis no requiere pago. '
        'Se aplica al terminar la prueba o desde Mi licencia.',
      );
      return;
    }
    final montoBase = precioMensualUsd(plan);
    if (montoBase == null) {
      _snack('Este plan no tiene precio de suscripción.');
      return;
    }
    final montoUsd = _montoConDescuento(plan);
    if (montoUsd <= 0) {
      _snack('La oferta cubre el pago de este plan; no se genera cargo.');
      return;
    }
    setState(() {
      _cargando = true;
      _planEnProceso = plan;
    });
    try {
      final paypal = PaypalService();
      final order = await paypal.createOrder(
        plan: planCodigo,
        campaignId: _campanaIdReservada,
      );
      if ((order.amountUsd - montoUsd).abs() > 0.01) {
        throw Exception(
          'El precio de la oferta cambió. Actualiza la pantalla e inténtalo otra vez.',
        );
      }
      if (!mounted) return;
      final result = await Navigator.of(context).push<PaypalCheckoutResult>(
        MaterialPageRoute(
          builder: (_) => PaypalCheckoutPage(
            approveUrl: order.approveUrl,
            orderId: order.orderId,
          ),
        ),
      );
      if (!mounted) return;
      if (result == null || result.cancelled) {
        _snack('Pago cancelado.');
        return;
      }
      if (!result.success) {
        _snack(result.error ?? 'No se completó el pago.');
        return;
      }

      // Supabase emitió la licencia dentro de la misma confirmación del pago.
      // Leerla de vuelta antes de informar que ya está aplicada en este equipo.
      final licenciaActualizada = await LicenciaSync(
        ref.read(databaseProvider),
      ).pullDesdeNegocio();
      ref.invalidate(licenciaActualProvider);
      await _aplicarOfertaReservada();
      if (!mounted) return;
      _snack(
        licenciaActualizada
            ? '¡Pago recibido! Tu plan ${nombrePlanUi(plan)} ya está activo.'
            : 'Pago confirmado. La licencia se actualizará al recuperar conexión.',
      );
      if (licenciaActualizada) await Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _cargando = false;
          _planEnProceso = null;
        });
      }
    }
  }

  void _snack(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  /// Flujo depósito / transferencia: elige plan → genera FG- → muestra cuentas.
  Future<void> _iniciarPagoTransferencia() async {
    final plan = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final planesPago = _planes.where((p) => p != 'gratis').toList();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  ServicioIdioma.t(ctx, 'Pago por depósito o transferencia'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  ServicioIdioma.t(
                    ctx,
                    'Elige el plan. Se generará tu referencia FG- y verás las cuentas para depositar.',
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 16),
                for (final p in planesPago) ...[
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    title: Text(
                      nombrePlanUi(p),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'US\$ ${_montoConDescuento(p).toStringAsFixed(2)} / mes',
                        ),
                        const SizedBox(height: 2),
                        EquivalenteDopTexto(
                          montoUsd: _montoConDescuento(p),
                          compacto: true,
                          color: Colors.black54,
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, p),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (plan == null || !mounted) return;

    setState(() {
      _cargando = true;
      _planEnProceso = plan;
    });
    try {
      final svc = ref.read(licenciaServiceProvider);
      final refCode = await svc.crearPedido(
        plan: plan,
        vigenciaTipo: 'mensual',
        medioPreferido: 'transferencia',
      );
      // Subir pedido a la nube para que el admin lo vea
      try {
        final db = ref.read(databaseProvider);
        await PedidoSync(db).pushPedidoPorReferencia(refCode);
      } catch (_) {}

      if (!mounted) return;
      await _mostrarInstruccionesTransferencia(
        referencia: refCode,
        plan: plan,
        montoUsd: _montoConDescuento(plan),
      );
    } catch (e) {
      if (mounted) _snack('No se pudo generar la referencia: $e');
    } finally {
      if (mounted) {
        setState(() {
          _cargando = false;
          _planEnProceso = null;
        });
      }
    }
  }

  Future<void> _mostrarInstruccionesTransferencia({
    required String referencia,
    required String plan,
    required double montoUsd,
  }) async {
    final irActivar = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.viewPaddingOf(ctx).bottom;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.80,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  ServicioIdioma.t(ctx, 'Tu referencia de pago'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${nombrePlanUi(plan)} · US\$ ${montoUsd.toStringAsFixed(2)}',
                  style: const TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 4),
                EquivalenteDopTexto(
                  montoUsd: montoUsd,
                  compacto: false,
                  permitirCopiar: true,
                  color: Colors.black87,
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          referencia,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copiar',
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: referencia),
                          );
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Referencia copiada')),
                          );
                        },
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Incluye esta referencia en el concepto del depósito o transferencia. '
                  'Cuando confirmemos el pago, activa la licencia con el mismo código FG-.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  ServicioIdioma.t(ctx, 'Cuentas para depositar'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 10),
                for (final m in kMediosCobroMartTech) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      color: const Color(0xFFF8FAFC),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.nombre,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${m.etiquetaDato}: ${m.dato}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'Titular: ${m.titular}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          m.instruccionCorta.replaceAll('FG-XXXXX', referencia),
                          style: const TextStyle(fontSize: 12.5, height: 1.35),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: m.dato),
                              );
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${m.etiquetaDato} copiado'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy, size: 16),
                            label: Text(ServicioIdioma.t(ctx, 'Copiar dato')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(
                    ServicioIdioma.t(ctx, 'Ya pagué · Activar con mi FG-'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    if (irActivar == true && mounted) {
      await context.push('/licencia/activar');
    }
  }

  String _planActualId() {
    final async = ref.watch(licenciaActualProvider);
    return async.maybeWhen(
      data: (info) {
        final p = (info?.plan ?? 'gratis').toLowerCase().trim();
        if (p == 'profesional') return 'pro';
        return p;
      },
      orElse: () => 'gratis',
    );
  }

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    final planActual = _planActualId();
    final padH = mobile ? 16.0 : 28.0;

    return AppScaffold(
      title: 'Planes y pago',
      showAppBar: mobile,
      showBackButton: true,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!mobile)
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(12, 10, 20, 10),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(
                        Icons.arrow_back,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      tooltip: 'Volver',
                    ),
                    Text(
                      ServicioIdioma.t(context, 'Planes y pago'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ],
                ),
              ),
            if (!mobile) const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxW = mobile ? 560.0 : 1100.0;
                  final contentW = constraints.maxWidth > maxW
                      ? maxW
                      : constraints.maxWidth;
                  return Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxW),
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(
                          padH,
                          mobile ? 16 : 28,
                          padH,
                          32,
                        ),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Elige tu plan: Solo PayPal en USD. Tu plan queda activo al instante.',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          _PricingGrid(
                            descuentoPct: _ofertaPct,
                            planes: _planes,
                            planActual: planActual,
                            cargando: _cargando,
                            planEnProceso: _planEnProceso,
                            onSelect: _pagarPayPal,
                            maxWidth: contentW - padH * 2,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            ServicioIdioma.t(
                              context,
                              'Tras el pago, la licencia se activa sola. No hace falta enviar comprobantes.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.center,
                            child: TextButton(
                              onPressed: _cargando
                                  ? null
                                  : _iniciarPagoTransferencia,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.textSecondary,
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  decoration: TextDecoration.underline,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                ServicioIdioma.t(
                                  context,
                                  '¿Prefieres depósito o transferencia? Generar código FG-',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _aplicarOfertaReservada() async {
    try {
      final reserva = await OfertaReservaPagoStore.leer();
      if (reserva == null) return;
      final res = await ref
          .read(campanasRemoteProvider)
          .aplicar(reserva.campanaId);
      await OfertaReservaPagoStore.limpiar();
      if (mounted) setState(() => _ofertaPct = null);
      ref.read(campanasTickProvider.notifier).state++;
      ref.invalidate(licenciaActualProvider);
      final efecto = res['efecto'];
      if (efecto is Map && efecto['tipo'] == 'meses_gratis') {
        final meses = (efecto['meses'] as num?)?.toInt() ?? 0;
        if (meses > 0) {
          await ref
              .read(licenciaServiceProvider)
              .aplicarMesesGratisOferta(meses);
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Oferta aplicada: ${reserva.titulo}')),
        );
      }
    } catch (e) {
      debugPrint('Aplicar oferta reservada: $e');
    }
  }
}

class _PricingGrid extends StatelessWidget {
  const _PricingGrid({
    required this.planes,
    required this.planActual,
    required this.cargando,
    required this.planEnProceso,
    required this.onSelect,
    required this.maxWidth,
    this.descuentoPct,
  });

  final List<String> planes;
  final String planActual;
  final bool cargando;
  final String? planEnProceso;
  final void Function(String plan) onSelect;
  final double maxWidth;
  final double? descuentoPct;

  @override
  Widget build(BuildContext context) {
    int cols;
    if (maxWidth < 560) {
      cols = 1;
    } else if (maxWidth < 900) {
      cols = 2;
    } else {
      cols = planes.length >= 4 ? 4 : 3;
    }
    const gap = 20.0;
    final cardW = ((maxWidth - gap * (cols - 1)) / cols).clamp(240.0, 340.0);

    return Wrap(
      spacing: gap,
      runSpacing: gap,
      alignment: WrapAlignment.center,
      children: [
        for (final p in planes)
          SizedBox(
            width: cardW,
            child: _PriceCard(
              plan: p,
              descuentoPct: descuentoPct,
              esActivo: _esMismoPlan(p, planActual),
              cargando: cargando && planEnProceso == p,
              disabled: cargando,
              onAction: () => onSelect(p),
            ),
          ),
      ],
    );
  }

  bool _esMismoPlan(String a, String b) {
    final x = a.toLowerCase();
    final y = b.toLowerCase();
    if (x == y) return true;
    if ((x == 'pro' || x == 'profesional') &&
        (y == 'pro' || y == 'profesional')) {
      return true;
    }
    return false;
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({
    required this.plan,
    required this.esActivo,
    required this.cargando,
    required this.disabled,
    required this.onAction,
    this.descuentoPct,
  });

  final String plan;
  final bool esActivo;
  final bool cargando;
  final bool disabled;
  final VoidCallback onAction;
  final double? descuentoPct;
  static const _ink = Color(0xFF0D1E34);

  @override
  Widget build(BuildContext context) {
    final precio = precioMensualUsd(plan) ?? 0;
    final pct = descuentoPct ?? 0;
    final precioOferta = pct > 0 && pct <= 100
        ? precio * (1 - pct / 100)
        : precio;
    final features = _features(plan);

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esActivo
              ? Theme.of(context).colorScheme.primary
              : const Color(0xFFE2E8F0),
          width: esActivo ? 2.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: esActivo
                ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: esActivo ? 16 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (esActivo)
            Align(
              alignment: Alignment.centerRight,
              child: Transform.translate(
                offset: const Offset(0, -14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'PLAN ACTIVO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ),
          Text(
            nombrePlanUi(plan),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'US\$ ${precioOferta.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const TextSpan(
                  text: ' / mes',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          if (precioOferta > 0) ...[
            const SizedBox(height: 4),
            EquivalenteDopTexto(montoUsd: precioOferta, compacto: true),
          ],
          if (pct > 0 && precio > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Antes US\$ ${precio.toStringAsFixed(2)} · '
                '${pct.toStringAsFixed(0)}% dto.',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            ),
          const SizedBox(height: 20),
          for (final f in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    f.ok ? Icons.check_rounded : Icons.close_rounded,
                    size: 18,
                    color: f.ok
                        ? const Color(0xFF10B981)
                        : const Color(0xFFEF4444),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      f.text,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.3,
                        color: f.ok
                            ? const Color(0xFF475569)
                            : const Color(0xFF94A3B8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: esActivo
                ? OutlinedButton(
                    onPressed: null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF475569),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      ServicioIdioma.t(context, 'Tu plan actual'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  )
                : FilledButton(
                    onPressed: disabled ? null : onAction,
                    style: FilledButton.styleFrom(
                      backgroundColor: plan == 'gratis'
                          ? Colors.white
                          : Theme.of(context).colorScheme.primary,
                      foregroundColor: plan == 'gratis'
                          ? const Color(0xFF475569)
                          : Colors.white,
                      side: plan == 'gratis'
                          ? const BorderSide(color: Color(0xFFCBD5E1))
                          : BorderSide.none,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: cargando
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: plan == 'gratis'
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.white,
                            ),
                          )
                        : Text(
                            plan == 'pro'
                                ? 'Mejorar a Pro'
                                : 'Cambiar a este plan',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  List<_Feat> _features(String plan) {
    switch (plan.toLowerCase()) {
      case 'gratis':
        return const [
          _Feat(true, '15 ventas al mes'),
          _Feat(true, '20 productos registrados al mes'),
          _Feat(true, '30 clientes registrados al mes'),
          _Feat(true, '1 equipo · datos operativos locales'),
          _Feat(false, 'Sin sincronización operativa en la nube'),
        ];
      case 'basico':
        return const [
          _Feat(true, 'Hasta 300 facturas al mes'),
          _Feat(true, 'Ventas, compras, inventario y caja'),
          _Feat(true, 'Catálogo sin tope'),
          _Feat(true, 'Reportes básicos'),
          _Feat(true, 'Sync en la nube + backup'),
          _Feat(true, 'Fiao · 1 equipo'),
        ];
      case 'simplificado':
        return const [
          _Feat(true, 'Todo lo de Esencial'),
          _Feat(true, 'Ventas sin tope'),
          _Feat(true, 'Hasta 3 equipos · 3 usuarios'),
          _Feat(true, 'Fiao sin tope'),
          _Feat(true, 'Reportes avanzados + dashboard'),
          _Feat(true, 'Importar / Exportar'),
          _Feat(false, 'Sin módulo fiscal ni e-CF'),
        ];
      case 'pro':
        return const [
          _Feat(true, 'Todo lo de Avanzado'),
          _Feat(true, 'Crédito formal (CxC, solicitudes, cuotas)'),
          _Feat(true, 'RNC + NCF + ITBIS'),
          _Feat(true, 'e-CF factura electrónica DGII'),
          _Feat(true, '606 / 607'),
          _Feat(true, 'Almacenes + transferencias'),
          _Feat(true, 'Usuarios ilimitados + onboarding'),
        ];
      default:
        return const [];
    }
  }
}

class _Feat {
  const _Feat(this.ok, this.text);
  final bool ok;
  final String text;
}
