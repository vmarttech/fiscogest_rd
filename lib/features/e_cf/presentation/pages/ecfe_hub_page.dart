import 'package:fiscogest_rd/features/e_cf/presentation/ecfe_solo_lectura.dart';
import 'dart:io';
import 'package:fiscogest_rd/features/e_cf/domain/services/certificado_info_service.dart';
import 'package:fiscogest_rd/features/e_cf/domain/entities/ecfe_documento.dart';
import 'package:fiscogest_rd/features/e_cf/domain/services/ecfe_siguiente_accion.dart';
import 'package:fiscogest_rd/features/e_cf/domain/enums/estado_ecf_interno.dart';
import 'package:fiscogest_rd/features/e_cf/data/repositories/ecfe_secuencia_service.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/ui/app_breakpoints.dart';
import 'package:fiscogest_rd/core/ui/app_button.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/core/navigation/safe_back.dart';
import 'package:fiscogest_rd/core/ui/app_textfield.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/features/e_cf/domain/entities/ecfe_config.dart';
import 'package:fiscogest_rd/features/e_cf/domain/enums/ambiente_dgii.dart';
import 'package:fiscogest_rd/features/e_cf/presentation/providers/ecfe_providers.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

/// Hub del módulo e-CF. No interviene en ventas ni caja.
class EcfeHubPage extends ConsumerStatefulWidget {
  const EcfeHubPage({super.key});
  static const routeName = 'ecfe-hub';

  @override
  ConsumerState<EcfeHubPage> createState() => _EcfeHubPageState();
}

class _EcfeHubPageState extends ConsumerState<EcfeHubPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    return AppScaffold(
      showAppBar: !AppBreakpoints.isDesktop(context),
      actions: [
        if (mobile)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Tooltip(
              message: 'Especificación y checklist',
              child: SizedBox(
                width: 44,
                height: 42,
                child: FilledButton(
                  onPressed: () => context.push('/ecfe/spec'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Icon(Icons.rule_folder_rounded, size: 23),
                ),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              onPressed: () => context.push('/ecfe/spec'),
              icon: const Icon(Icons.rule_folder_rounded, size: 19),
              label: Text(ServicioIdioma.t(context, 'Especificación')),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Theme.of(context).colorScheme.primary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
      ],

      title: 'e-CF · DGII',
      subtitle: 'Caja igual · vea la pestaña Cómo usar',
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: mobile ? 720 : 1200),
            child: Column(
              children: [
                if (AppBreakpoints.isDesktop(context))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Volver',
                          onPressed: () =>
                              safeBack(context, fallback: '/sales'),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'e-CF · DGII',
                                style: TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0D1E34),
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Facturación electrónica y configuración',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => context.push('/ecfe/spec'),
                          icon: const Icon(Icons.rule_folder_rounded, size: 19),
                          label: Text(
                            ServicioIdioma.t(context, 'Especificación'),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const EcfeSoloLecturaBanner(),
                Expanded(
                  child: TabBarView(
                    controller: _tabs,
                    children: const [_ColaTab(), _ConfigTab(), _GuiaTab()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColaTab extends ConsumerStatefulWidget {
  const _ColaTab();

  @override
  ConsumerState<_ColaTab> createState() => _ColaTabState();
}

class _ColaTabState extends ConsumerState<_ColaTab> {
  String? _filtro;

  static const _filtros = <(String?, String)>[
    (null, 'Todos'),
    ('pendiente', 'Pendientes'),
    ('enviado', 'Enviados'),
    ('error', 'Errores'),
    ('aceptado', 'Aceptados'),
  ];

  List<EcfeDocumento> _filtrar(List<EcfeDocumento> lista) {
    final f = _filtro;
    if (f == null) return lista;
    return lista.where((EcfeDocumento d) {
      final e = d.estado;
      switch (f) {
        case 'pendiente':
          return e == EstadoEcfInterno.borrador ||
              e == EstadoEcfInterno.validacionFallida ||
              e == EstadoEcfInterno.xmlListo ||
              e == EstadoEcfInterno.firmado;
        case 'enviado':
          return e == EstadoEcfInterno.enviado ||
              e == EstadoEcfInterno.enProceso;
        case 'error':
          return e == EstadoEcfInterno.errorTecnico ||
              e == EstadoEcfInterno.rechazado;
        case 'aceptado':
          return e.esTerminalExito;
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ecfeColaProvider);
    final certAsync = ref.watch(certificadoInfoProvider);
    final mobile = AppBreakpoints.isMobile(context);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(ecfeColaProvider);
        ref.invalidate(certificadoInfoProvider);
        await ref.read(ecfeColaProvider.future);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // ── Panel + KPIs + accesos (scroll unificado) ──
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) {
                final colaAsync = ref.watch(ecfeColaProvider);
                final cfgAsync = ref.watch(ecfeConfigProvider);
                int nPend = 0, nEnv = 0, nErr = 0, nAcept = 0, nTotal = 0;
                final listaCola = colaAsync.valueOrNull;
                if (listaCola != null) {
                  nTotal = listaCola.length;
                  for (final d in listaCola) {
                    final e = d.estado;
                    if (e == EstadoEcfInterno.borrador ||
                        e == EstadoEcfInterno.validacionFallida ||
                        e == EstadoEcfInterno.xmlListo ||
                        e == EstadoEcfInterno.firmado) {
                      nPend++;
                    } else if (e == EstadoEcfInterno.enviado ||
                        e == EstadoEcfInterno.enProceso) {
                      nEnv++;
                    } else if (e == EstadoEcfInterno.errorTecnico ||
                        e == EstadoEcfInterno.rechazado) {
                      nErr++;
                    } else if (e.esTerminalExito) {
                      nAcept++;
                    }
                  }
                }
                final cfg = cfgAsync.valueOrNull;
                final habilitado = cfg?.habilitado ?? false;
                final ambienteLabel = cfg?.ambiente.name ?? '—';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        mobile ? 12 : 16,
                        mobile ? 10 : 14,
                        mobile ? 12 : 16,
                        0,
                      ),
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(mobile ? 16 : 22),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color(0xFF0F172A),
                              Theme.of(context).colorScheme.primary,
                              Theme.of(context).colorScheme.tertiary,
                            ],
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PANEL e-CF',
                              style: AppTypography.labelSmall.copyWith(
                                color: Colors.white70,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Comprobantes electrónicos DGII',
                              style: AppTypography.h4.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: mobile ? 18 : 22,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              habilitado
                                  ? 'Módulo habilitado · ambiente $ambienteLabel'
                                  : 'Módulo en preparación o deshabilitado · ventas y caja no se afectan',
                              style: AppTypography.bodySmall.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _EcfeHeroPill(
                                  icon: Icons.inbox_outlined,
                                  label: 'En cola: $nTotal',
                                ),
                                _EcfeHeroPill(
                                  icon: habilitado
                                      ? Icons.check_circle_outline
                                      : Icons.pause_circle_outline,
                                  label: habilitado ? 'Activo' : 'Inactivo',
                                ),
                                _EcfeHeroPill(
                                  icon: Icons.cloud_outlined,
                                  label: ambienteLabel,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        mobile ? 12 : 16,
                        12,
                        mobile ? 12 : 16,
                        0,
                      ),
                      child: mobile
                          ? Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _EcfeKpiCard(
                                        label: 'Pendientes',
                                        value: '$nPend',
                                        color: AppColors.warning,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _EcfeKpiCard(
                                        label: 'Enviados',
                                        value: '$nEnv',
                                        color: AppColors.info,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _EcfeKpiCard(
                                        label: 'Errores',
                                        value: '$nErr',
                                        color: AppColors.error,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _EcfeKpiCard(
                                        label: 'Aceptados',
                                        value: '$nAcept',
                                        color: AppColors.success,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: _EcfeKpiCard(
                                    label: 'Pendientes',
                                    value: '$nPend',
                                    color: AppColors.warning,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _EcfeKpiCard(
                                    label: 'Enviados',
                                    value: '$nEnv',
                                    color: AppColors.info,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _EcfeKpiCard(
                                    label: 'Errores',
                                    value: '$nErr',
                                    color: AppColors.error,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _EcfeKpiCard(
                                    label: 'Aceptados',
                                    value: '$nAcept',
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                    ),

                    // Nav: Cola · Configuración · Cómo usar (debajo del panel/KPIs)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        mobile ? 12 : 16,
                        12,
                        mobile ? 12 : 16,
                        0,
                      ),
                      child: Builder(
                        builder: (ctx) {
                          final hub = ctx
                              .findAncestorStateOfType<_EcfeHubPageState>();
                          final tabIdx = hub?._tabs.index ?? 0;
                          Widget card(
                            IconData icon,
                            String t,
                            String s,
                            int idx,
                          ) {
                            return _EcfeAccesoCard(
                              icon: icon,
                              titulo: t,
                              subtitulo: s,
                              destacado: tabIdx == idx,
                              onTap: () => hub?._tabs.animateTo(idx),
                            );
                          }

                          if (mobile) {
                            return Column(
                              children: [
                                card(
                                  Icons.inbox_outlined,
                                  'Cola',
                                  'Comprobantes en pipeline',
                                  0,
                                ),
                                const SizedBox(height: 8),
                                card(
                                  Icons.settings_outlined,
                                  'Configuración',
                                  'Emisor y certificado',
                                  1,
                                ),
                                const SizedBox(height: 8),
                                card(
                                  Icons.menu_book_outlined,
                                  'Cómo usar',
                                  'Guía rápida',
                                  2,
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(
                                child: card(
                                  Icons.inbox_outlined,
                                  'Cola',
                                  'Comprobantes en pipeline',
                                  0,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: card(
                                  Icons.settings_outlined,
                                  'Configuración',
                                  'Emisor y certificado',
                                  1,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: card(
                                  Icons.menu_book_outlined,
                                  'Cómo usar',
                                  'Guía rápida',
                                  2,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          // Certificado PSC
          SliverToBoxAdapter(
            child: certAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (info) {
                if (info == null || !info.requiereAviso) {
                  return const SizedBox.shrink();
                }
                return Material(
                  color: info.vencido
                      ? AppColors.error.withValues(alpha: 0.12)
                      : const Color(0xFFFFF3E0),
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.warning_amber_rounded,
                      color: info.vencido
                          ? AppColors.error
                          : const Color(0xFFE65100),
                    ),
                    title: Text(
                      info.mensaje,
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      ServicioIdioma.t(
                        context,
                        'Renueva el certificado del PSC antes de firmar/enviar.',
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // Filtros en tarjeta
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in _filtros)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(
                              entry.$2,
                              style: TextStyle(
                                fontWeight: _filtro == entry.$1
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                            selected: _filtro == entry.$1,
                            showCheckmark: true,
                            selectedColor: Theme.of(
                              context,
                            ).colorScheme.primary.withValues(alpha: 0.14),
                            backgroundColor: AppColors.grey50,
                            side: BorderSide(
                              color: _filtro == entry.$1
                                  ? Theme.of(context).colorScheme.primary
                                  : AppColors.border,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            onSelected: (_) => setState(() {
                              _filtro = entry.$1;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Lista / vacío
          ...async.when(
            loading: () => [
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (e, _) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('$e')),
              ),
            ],
            data: (lista) {
              final view = _filtrar(lista);
              if (view.isEmpty) {
                return [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              size: 48,
                              color: AppColors.grey400,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              lista.isEmpty
                                  ? 'Sin comprobantes e-CF en cola'
                                  : 'No hay documentos en este filtro',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              lista.isEmpty
                                  ? 'Se encolan al facturar si el módulo está habilitado.'
                                  : 'Prueba otro estado o actualiza la cola.',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ];
              }
              return [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    mobile ? 12 : 16,
                    8,
                    mobile ? 12 : 16,
                    24,
                  ),
                  sliver: SliverList.separated(
                    itemCount: view.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final EcfeDocumento d = view[i];
                      final String accion = EcfeSiguienteAccion.etiqueta(
                        d.estado,
                        trackId: d.trackId,
                      );
                      final String err = (d.ultimoError ?? d.mensajeDgii ?? '')
                          .trim();
                      final String track = (d.trackId ?? '').trim();
                      return Material(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => context.push('/ecfe/${d.id}'),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: mobile ? 12 : 16,
                              vertical: mobile ? 12 : 14,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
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
                                        '${d.tipoEcf.codigo} · ${d.tipoEcf.descripcion}',
                                        style: AppTypography.bodyMedium
                                            .copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${d.estado.etiqueta}'
                                        '${d.encf != null ? ' · ${d.encf}' : ''}'
                                        '${d.ventaId != null ? ' · venta #${d.ventaId}' : ''}'
                                        '${track.isNotEmpty ? ' · Track $track' : ''}',
                                        style: AppTypography.bodySmall.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '→ $accion',
                                        style: AppTypography.bodySmall.copyWith(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (err.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          '⚠ $err',
                                          style: AppTypography.bodySmall
                                              .copyWith(color: AppColors.error),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  color: AppColors.grey400,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}

class _ConfigTab extends ConsumerStatefulWidget {
  const _ConfigTab();
  @override
  ConsumerState<_ConfigTab> createState() => _ConfigTabState();
}

class _ConfigTabState extends ConsumerState<_ConfigTab> {
  final _rnc = TextEditingController();
  final _razon = TextEditingController();
  final _rutaCert = TextEditingController();
  final _claveCert = TextEditingController();
  final _rutaXsd = TextEditingController();
  bool _habilitado = false;
  AmbienteDgii _ambiente = AmbienteDgii.deshabilitado;
  bool _loaded = false;

  @override
  void dispose() {
    _rnc.dispose();
    _razon.dispose();
    _rutaCert.dispose();
    _claveCert.dispose();
    _rutaXsd.dispose();
    super.dispose();
  }

  void _hydrate(EcfeConfig c) {
    if (_loaded) return;
    _habilitado = c.habilitado;
    _ambiente = c.ambiente;
    _rnc.text = c.rncEmisor;
    _razon.text = c.razonSocialEmisor;
    _rutaCert.text = c.rutaCertificado;
    _claveCert.clear(); // La clave guardada nunca se precarga en la interfaz.
    _rutaXsd.text = c.xsdVersion;
    _loaded = true;
  }

  Future<void> _guardar() async {
    final c = EcfeConfig(
      habilitado: _habilitado,
      ambiente: _ambiente,
      rncEmisor: _rnc.text.trim(),
      razonSocialEmisor: _razon.text.trim(),
      rutaCertificado: _rutaCert.text.trim(),
      claveCertificado: _claveCert.text,
      xsdVersion: _rutaXsd.text.trim(),
    );
    late final List<(String, bool, String)> checks;
    try {
      final repository = ref.read(ecfeRepositoryProvider);
      await repository.guardarConfig(c);

      // Leer lo persistido: si el campo quedó vacío, la clave anterior
      // se conserva y el checklist debe usar la configuración recuperada.
      final guardada = await repository.obtenerConfig();

      ref.invalidate(ecfeConfigProvider);
      ref.invalidate(ecfeHabilitadoProvider);
      _claveCert.clear();

      checks = await _evaluarChecklistConfig(guardada);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo guardar la configuración e-CF. '
            'Comprueba el almacenamiento seguro del sistema e inténtalo '
            'de nuevo. No se confirmó el guardado.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final todosOk = checks.every((e) => e.$2);
        return AlertDialog(
          title: Text(
            todosOk
                ? 'Configuración lista para e-CF'
                : 'Configuración guardada — revisar checklist',
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, ok, detail) in checks) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        ok ? Icons.check_circle : Icons.warning_amber_rounded,
                        color: ok ? AppColors.success : AppColors.warning,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (detail.isNotEmpty)
                              Text(
                                detail,
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ServicioIdioma.t(ctx, 'Entendido')),
            ),
          ],
        );
      },
    );
  }

  Future<List<(String, bool, String)>> _evaluarChecklistConfig(
    EcfeConfig c,
  ) async {
    final out = <(String, bool, String)>[];

    // 1) Módulo + ambiente
    final ambOk = c.habilitado && c.ambiente.permiteEnvio;
    out.add((
      'Módulo y ambiente DGII',
      ambOk,
      ambOk
          ? 'Habilitado · ${c.ambiente.etiqueta}'
          : 'Active el módulo y elija precertificación, certificación o producción',
    ));

    // 2) RNC + razón
    final rnc = c.rncEmisor.replaceAll(RegExp(r'\D'), '');
    final emisorOk = rnc.length >= 9 && c.razonSocialEmisor.trim().length >= 3;
    out.add((
      'Datos del emisor',
      emisorOk,
      emisorOk
          ? 'RNC $rnc · ${c.razonSocialEmisor.trim()}'
          : 'RNC (≥9 dígitos) y razón social requeridos',
    ));

    // 3) OpenSSL
    var opensslOk = false;
    var opensslDetail = 'No se encontró openssl en el PATH';
    try {
      final r = await Process.run('openssl', ['version']);
      opensslOk = r.exitCode == 0;
      opensslDetail = opensslOk
          ? '${r.stdout}'.trim().split('\n').first
          : opensslDetail;
    } catch (_) {}
    out.add(('OpenSSL (firma XMLDSig)', opensslOk, opensslDetail));

    // 4) Certificado .p12
    final ruta = c.rutaCertificado.trim();
    var certOk = false;
    var certDetail = 'Indique ruta y clave del .p12 / .pfx';
    if (ruta.isEmpty) {
      certDetail = 'Ruta de certificado vacía';
    } else if (!await File(ruta).exists()) {
      certDetail = 'Archivo no encontrado: $ruta';
    } else if (c.claveCertificado.isEmpty) {
      certDetail = 'Clave del certificado vacía';
    } else {
      final info = await CertificadoInfoService.inspeccionar(
        ruta: ruta,
        clave: c.claveCertificado,
      );
      if (info.vencido) {
        certDetail = info.mensaje;
      } else if (info.error != null) {
        certDetail = info.error!;
      } else {
        certOk = true;
        certDetail = info.mensaje;
      }
    }
    out.add(('Certificado digital PSC', certOk, certDetail));

    // 5) XSD
    final xsd = c.xsdVersion.trim();
    var xsdOk = false;
    var xsdDetail = 'Recomendado (obligatorio en cert/prod al generar XML)';
    if (xsd.isEmpty) {
      xsdDetail = 'Sin ruta XSD — solo validación estructural interna';
      // no bloquea checklist como error duro
      xsdOk =
          c.ambiente != AmbienteDgii.certificacion &&
          c.ambiente != AmbienteDgii.produccion;
      if (!xsdOk) {
        xsdDetail = 'En certificación/producción configure el XSD oficial DGII';
      }
    } else if (await File(xsd).exists() || await Directory(xsd).exists()) {
      xsdOk = true;
      xsdDetail = xsd;
    } else {
      xsdDetail = 'Ruta XSD no existe: $xsd';
    }
    out.add(('Esquema XSD DGII', xsdOk, xsdDetail));

    // 6) Secuencias e-NCF
    var seqOk = false;
    var seqDetail = 'Configure al menos un rango e-NCF activo (31/32/34…)';
    try {
      final seqs = await ref.read(ecfeSecuenciaServiceProvider).listar();
      final activas = seqs.where((s) => s.activo && !s.vencida).toList();
      if (activas.isNotEmpty) {
        seqOk = true;
        seqDetail = activas
            .map((s) => '${s.tipoLabel} (${s.disponibles} disp.)')
            .join(' · ');
      } else if (seqs.isNotEmpty) {
        seqDetail =
            'Hay secuencias pero ninguna activa/vigente. Active un rango válido.';
      }
    } catch (e) {
      seqDetail = 'No se pudieron leer secuencias: $e';
    }
    out.add(('Secuencias e-NCF', seqOk, seqDetail));

    return out;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ecfeConfigProvider);
    final mobile = AppBreakpoints.isMobile(context);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No se pudo cargar la configuración e-CF.\n'
            'Comprueba el almacenamiento seguro del sistema y vuelve a intentar.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium.copyWith(color: AppColors.error),
          ),
        ),
      ),
      data: (cfg) {
        _hydrate(cfg);

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final gap = wide ? 18.0 : 12.0;
            final cardWidth = wide
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;

            final cardDecoration = BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE1E7EF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A10243A),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            );

            Widget sectionTitle(IconData icon, String title, Color iconColor) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(icon, color: iconColor, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: AppTypography.bodyLarge.copyWith(
                          color: const Color(0xFF10243A),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            Widget credentialCard() {
              return Container(
                width: cardWidth,
                padding: EdgeInsets.all(mobile ? 16 : 22),
                decoration: cardDecoration,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    sectionTitle(
                      Icons.verified_user_outlined,
                      'Credenciales y firma digital',
                      const Color(0xFF008F83),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: const Color(0xFF008F83),
                      title: Text(
                        ServicioIdioma.t(context, 'Habilitar módulo e-CF'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        ServicioIdioma.t(
                          context,
                          'Controla la habilitación del módulo fiscal electrónico.',
                        ),
                      ),
                      value: _habilitado,
                      onChanged: (v) => setState(() {
                        _habilitado = v;
                      }),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<AmbienteDgii>(
                      initialValue: _ambiente,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: ServicioIdioma.t(context, 'Ambiente DGII'),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        for (final a in AmbienteDgii.values)
                          DropdownMenuItem(value: a, child: Text(a.etiqueta)),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _ambiente = v;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    AppTextField(label: 'RNC emisor', controller: _rnc),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Razón social emisor',
                      controller: _razon,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Ruta certificado (.p12 / .pfx)',
                      controller: _rutaCert,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Clave del certificado',
                      controller: _claveCert,
                      obscureText: true,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'La clave guardada no se muestra. Deja este campo vacío '
                      'para conservarla; escribe otra solo para cambiarla.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Consumer(
                      builder: (context, ref, _) {
                        final cert = ref.watch(certificadoInfoProvider);
                        return cert.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (_, __) => Text(
                            'No se pudo verificar el certificado.',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.warning,
                            ),
                          ),
                          data: (info) {
                            if (info == null) {
                              return Text(
                                'La verificación estará disponible cuando '
                                'se indiquen la ruta y la clave.',
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              );
                            }
                            final color = info.vencido
                                ? AppColors.error
                                : (info.requiereAviso
                                      ? const Color(0xFFE65100)
                                      : AppColors.success);
                            return Text(
                              info.mensaje,
                              style: AppTypography.bodySmall.copyWith(
                                color: color,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'La firma se ejecuta en este equipo mediante OpenSSL. '
                      'Utiliza el certificado correspondiente al emisor.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    AppTextField(
                      label: 'Ruta XSD oficial DGII (.xsd o carpeta)',
                      controller: _rutaXsd,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'En certificación y producción configura los esquemas '
                      'oficiales requeridos para validar el XML.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: AppButton(
                        text: 'Guardar configuración',
                        onPressed: _guardar,
                      ),
                    ),
                  ],
                ),
              );
            }

            Widget sequencesCard() {
              return Container(
                width: cardWidth,
                padding: EdgeInsets.all(mobile ? 12 : 18),
                decoration: cardDecoration,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                      child: sectionTitle(
                        Icons.format_list_numbered_rounded,
                        'Secuencias autorizadas e-NCF',
                        const Color(0xFF2765C7),
                      ),
                    ),
                    const _SecuenciasEncfSection(),
                  ],
                ),
              );
            }

            return ListView(
              padding: EdgeInsets.all(mobile ? 12 : 22),
              children: [
                Container(
                  padding: EdgeInsets.all(mobile ? 14 : 18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF8F7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFB9E4DE)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        color: Color(0xFF008F83),
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Configuración fiscal del emisor',
                              style: AppTypography.bodyMedium.copyWith(
                                color: const Color(0xFF075B55),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Verifica las credenciales, el ambiente, el '
                              'certificado y las secuencias antes de operar. '
                              'Los datos mostrados corresponden a tu configuración.',
                              style: AppTypography.bodySmall.copyWith(
                                color: const Color(0xFF376965),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: credentialCard()),
                      SizedBox(width: gap),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            sequencesCard(),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: cardDecoration,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  sectionTitle(
                                    Icons.fact_check_outlined,
                                    'Verificación de configuración',
                                    const Color(0xFF27834A),
                                  ),
                                  Text(
                                    'Al guardar se comprueban los datos del '
                                    'emisor, OpenSSL, el certificado, el XSD '
                                    'y las secuencias e-NCF. Revisa los '
                                    'resultados y corrige los puntos pendientes. '
                                    'Guardar no equivale a estar certificado '
                                    'por la DGII.',
                                    style: AppTypography.bodySmall.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      credentialCard(),
                      SizedBox(height: gap),
                      sequencesCard(),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: cardDecoration,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            sectionTitle(
                              Icons.fact_check_outlined,
                              'Verificación de configuración',
                              const Color(0xFF27834A),
                            ),
                            Text(
                              'Al guardar se comprueban los datos del emisor, '
                              'OpenSSL, el certificado, el XSD y las secuencias '
                              'e-NCF. Revisa los resultados y corrige los puntos '
                              'pendientes. Guardar no equivale a estar '
                              'certificado por la DGII.',
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Rangos e-NCF (autorización DGII) — obligatorio antes de generar XML.
class _SecuenciasEncfSection extends ConsumerWidget {
  const _SecuenciasEncfSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ecfeSecuenciasProvider);
    final fmt = DateFormat('dd/MM/yyyy');
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text('$e'),
      data: (list) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),
            Text(
              'Secuencias e-NCF',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Usa los rangos autorizados por la DGII. Sin secuencia activa '
              'no se puede generar XML. Formato: E + tipo + 10 dígitos.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final s in list)
              Card(
                child: ListTile(
                  title: Text(s.tipoLabel),
                  subtitle: Text(
                    'Actual: ${s.secuenciaActual} · '
                    'Rango: ${s.secuenciaDesde}–${s.secuenciaHasta} · '
                    'Disp.: ${s.disponibles}'
                    '${s.fechaVencimiento != null ? ' · Vence: ${fmt.format(s.fechaVencimiento!)}' : ''}'
                    '${s.vencida ? ' · VENCIDA' : ''}'
                    '${s.activo ? '' : ' · INACTIVA'}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _editar(context, ref, s),
                  ),
                ),
              ),
            TextButton.icon(
              onPressed: () => _editar(context, ref, null),
              icon: const Icon(Icons.add),
              label: Text(ServicioIdioma.t(context, 'Agregar / otro tipo')),
            ),
          ],
        );
      },
    );
  }

  Future<void> _editar(
    BuildContext context,
    WidgetRef ref,
    EcfeSecuenciaInfo? existing,
  ) async {
    // H-22: no proponer rangos de ejemplo que parezcan autorización DGII.
    // Alta nueva → campos vacíos / inactiva; el usuario debe digitar el rango real.
    final tipoCtrl = TextEditingController(
      text: existing != null ? '${existing.tipoEcf}' : '',
    );
    final actualCtrl = TextEditingController(
      text: existing != null ? '${existing.secuenciaActual}' : '0',
    );
    final desdeCtrl = TextEditingController(
      text: existing != null ? '${existing.secuenciaDesde}' : '',
    );
    final hastaCtrl = TextEditingController(
      text: existing != null ? '${existing.secuenciaHasta}' : '',
    );
    var activo = existing?.activo ?? false;
    DateTime? venc = existing?.fechaVencimiento;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSt) {
            return AlertDialog(
              title: Text(
                existing == null ? 'Nueva secuencia' : 'Editar secuencia',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: tipoCtrl,
                      decoration: InputDecoration(
                        labelText: ServicioIdioma.t(
                          ctx,
                          'Tipo e-CF (31, 32, 34…)',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: actualCtrl,
                      decoration: InputDecoration(
                        labelText: ServicioIdioma.t(
                          ctx,
                          'Último usado (actual)',
                        ),
                        border: const OutlineInputBorder(),
                        helperText: ServicioIdioma.t(
                          ctx,
                          'El próximo será actual+1',
                        ),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: desdeCtrl,
                      decoration: InputDecoration(
                        labelText: ServicioIdioma.t(
                          ctx,
                          'Desde (autorizado DGII)',
                        ),
                        border: const OutlineInputBorder(),
                        helperText: ServicioIdioma.t(
                          ctx,
                          'Inicio del rango asignado por la DGII',
                        ),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: hastaCtrl,
                      decoration: InputDecoration(
                        labelText: ServicioIdioma.t(
                          ctx,
                          'Hasta (autorizado DGII)',
                        ),
                        border: const OutlineInputBorder(),
                        helperText: ServicioIdioma.t(
                          ctx,
                          'Fin del rango asignado por la DGII',
                        ),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    SwitchListTile(
                      title: Text(ServicioIdioma.t(ctx, 'Activa para emisión')),
                      subtitle: Text(
                        ServicioIdioma.t(
                          ctx,
                          'Solo active cuando el rango coincida con la autorización DGII',
                        ),
                      ),
                      value: activo,
                      onChanged: (v) => setSt(() => activo = v),
                    ),
                    ListTile(
                      title: Text(
                        venc == null
                            ? 'Sin vencimiento'
                            : 'Vence: ${DateFormat('dd/MM/yyyy').format(venc!)}',
                      ),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: venc ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2040),
                        );
                        if (d != null) setSt(() => venc = d);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(ServicioIdioma.t(ctx, 'Cancelar')),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(ServicioIdioma.t(ctx, 'Guardar')),
                ),
              ],
            );
          },
        );
      },
    );
    if (ok != true) return;
    try {
      await ref
          .read(ecfeSecuenciaServiceProvider)
          .guardar(
            id: existing?.id,
            tipoEcf: int.parse(tipoCtrl.text.trim()),
            secuenciaActual: int.parse(actualCtrl.text.trim()),
            secuenciaDesde: int.parse(desdeCtrl.text.trim()),
            secuenciaHasta: int.parse(hastaCtrl.text.trim()),
            fechaVencimiento: venc,
            activo: activo,
          );
      ref.invalidate(ecfeSecuenciasProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Secuencia e-NCF guardada')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}

class _GuiaTab extends StatelessWidget {
  const _GuiaTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(
          'Cómo usar e-CF',
          style: AppTypography.h4.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Esto es la factura electrónica de la DGII. '
          'En caja usted cobra igual. Aquí solo se mira si el comprobante '
          'ya se envió bien.',
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.textSecondary,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),

        const _GuiaPaso(
          numero: '1',
          color: Color(0xFF1565C0),
          icon: Icons.point_of_sale_outlined,
          titulo: 'Usted vende normal',
          texto:
              'Haga la venta como siempre. '
              'Si e-CF está activo, el sistema prepara el comprobante solo. '
              'No tiene que hacer nada raro en caja.',
        ),
        const _GuiaPaso(
          numero: '2',
          color: Color(0xFF6A1B9A),
          icon: Icons.list_alt_outlined,
          titulo: 'Mire la Cola',
          texto:
              'Entre a la pestaña Cola. '
              'Ahí salen los comprobantes: pendientes, enviados, errores o aceptados. '
              'Toque uno para ver el detalle.',
        ),
        const _GuiaPaso(
          numero: '3',
          color: Color(0xFF2E7D32),
          icon: Icons.play_arrow_rounded,
          titulo: 'Siga el botón que le indica',
          texto:
              'En el detalle vaya en este orden:\n'
              '① Generar XML\n'
              '② Firmar\n'
              '③ Enviar a la DGII\n'
              '④ Consultar estado\n'
              '⑤ Imprimir RI (si necesita el papel con QR)\n\n'
              'La tarjeta de la Cola le dice qué falta (ejemplo: “Firmar XML”).',
        ),
        const _GuiaPaso(
          numero: '4',
          color: Color(0xFF00838F),
          icon: Icons.verified_outlined,
          titulo: '¿Qué significa cada estado?',
          texto:
              '• Pendiente / borrador: aún no se envió.\n'
              '• Firmado: listo para enviar.\n'
              '• Enviado / en proceso: ya está en la DGII; espere o consulte.\n'
              '• Aceptado: listo, cumplió.\n'
              '• Error o rechazado: lea el mensaje rojo y avise a quien administra el sistema.\n'
              '• Anulado: se detuvo a propósito; no se vuelve a enviar.',
        ),
        const _GuiaPaso(
          numero: '5',
          color: Color(0xFFEF6C00),
          icon: Icons.print_outlined,
          titulo: 'Imprimir la representación (RI)',
          texto:
              'Cuando el comprobante ya tiene su número e-NCF, use '
              '“Imprimir RI (QR)”. '
              'Eso es el papel o PDF con el código y el cuadrito QR para consultar.',
        ),
        const _GuiaPaso(
          numero: '6',
          color: Color(0xFFC62828),
          icon: Icons.warning_amber_rounded,
          titulo: 'Si algo falla',
          texto:
              '1. Lea el mensaje en el detalle (está en español).\n'
              '2. Si dice “ya estaba enviado”, no reenvíe: use Consultar estado.\n'
              '3. Si no firma: el certificado (.p12) o la clave están mal o vencidos.\n'
              '4. Si no hay internet, el envío espera; cuando haya red, reintente.\n'
              '5. Si no entiende el error, no invente: llame a quien le instaló FiscoGest.',
        ),

        const SizedBox(height: 8),
        Text(
          'Solo para quien configura el sistema',
          style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const _GuiaMini(
          icon: Icons.settings_outlined,
          titulo: 'Configuración',
          texto:
              'Ahí se prende el módulo, se elige si es prueba o producción, '
              'se pone el certificado y los números e-NCF autorizados. '
              'El cajero no necesita entrar aquí todos los días.',
        ),
        const _GuiaMini(
          icon: Icons.note_alt_outlined,
          titulo: 'Nota de crédito (tipo 34)',
          texto:
              'Antes de generar el XML hay que poner el e-NCF de la factura '
              'que se está corrigiendo (botón “e-NCF de referencia”).',
        ),
        const _GuiaMini(
          icon: Icons.schedule_outlined,
          titulo: 'Certificado por vencer',
          texto:
              'Si sale un aviso naranja o rojo arriba en la Cola, '
              'hay que renovar el certificado con el PSC. '
              'Si se vence, no se puede firmar ni enviar.',
        ),

        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.25),
            ),
          ),
          child: Text(
            'Resumen en una frase:\n'
            'Venda normal → mire la Cola → abra el comprobante → '
            'pulse el botón que falta → cuando diga Aceptado, ya cumplió con la DGII.',
            style: AppTypography.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _GuiaPaso extends StatelessWidget {
  const _GuiaPaso({
    required this.numero,
    required this.color,
    required this.icon,
    required this.titulo,
    required this.texto,
  });

  final String numero;
  final Color color;
  final IconData icon;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: color,
              radius: 18,
              child: Text(
                numero,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 20, color: color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          titulo,
                          style: AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    texto,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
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

class _GuiaMini extends StatelessWidget {
  const _GuiaMini({
    required this.icon,
    required this.titulo,
    required this.texto,
  });

  final IconData icon;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  texto,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Solo presentación UI — no afecta pipeline e-CF.
class _EcfeHeroPill extends StatelessWidget {
  const _EcfeHeroPill({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EcfeKpiCard extends StatelessWidget {
  const _EcfeKpiCard({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTypography.labelSmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTypography.h3.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
              fontSize: 26,
            ),
          ),
        ],
      ),
    );
  }
}

class _EcfeAccesoCard extends StatelessWidget {
  const _EcfeAccesoCard({
    required this.icon,
    required this.titulo,
    required this.subtitulo,
    required this.onTap,
    this.destacado = false,
  });
  final IconData icon;
  final String titulo;
  final String subtitulo;
  final VoidCallback onTap;
  final bool destacado;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: destacado
                  ? Theme.of(context).colorScheme.primary
                  : AppColors.border,
              width: destacado ? 1.5 : 1,
            ),
            color: destacado
                ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.06)
                : AppColors.white,
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitulo,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.grey400),
            ],
          ),
        ),
      ),
    );
  }
}
