import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/database/database_provider.dart';
import 'package:fiscogest_rd/features/transferencias/data/services/manifiesto_carga_service.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_gates.dart';
import 'package:fiscogest_rd/features/licencias/presentation/providers/licencia_providers.dart';

/// Ajuste global del manifiesto. Solo visible en planes multiempresa.
/// Abre toda la edición en un diálogo premium desde Configuración Global.
class SeccionConfiguracionManifiestoGlobal extends ConsumerStatefulWidget {
  const SeccionConfiguracionManifiestoGlobal({super.key});

  @override
  ConsumerState<SeccionConfiguracionManifiestoGlobal> createState() =>
      _SeccionConfiguracionManifiestoGlobalState();
}

class _SeccionConfiguracionManifiestoGlobalState
    extends ConsumerState<SeccionConfiguracionManifiestoGlobal> {
  final _controllers = <String, TextEditingController>{};
  final _switches = <String, bool>{};
  bool _cargando = true;
  bool _guardando = false;

  static const _textKeys = [
    'titulo',
    'subtitulo',
    'prefijo_numero',
    'tipo_operacion',
    'tipo_transporte',
    'transportista',
    'rnc_transportista',
    'conductor',
    'conductor_documento',
    'conductor_licencia',
    'conductor_telefono',
    'vehiculo',
    'placa',
    'precinto',
    'observaciones',
    'texto_precaucion',
  ];

  static const _switchKeys = [
    'imprimir',
    'mostrar_transporte',
    'mostrar_vehiculo',
    'mostrar_conductor',
    'mostrar_precinto',
    'mostrar_recepcion',
    'mostrar_bultos_peso',
    'mostrar_firmas',
    'mostrar_retorno',
  ];

  static const _etiquetas = {
    'imprimir': 'Imprimir al completar transferencia',
    'mostrar_transporte': 'Mostrar datos del transporte',
    'mostrar_vehiculo': 'Mostrar vehículo y placa',
    'mostrar_conductor': 'Mostrar conductor, documento y licencia',
    'mostrar_precinto': 'Mostrar precinto / sello',
    'mostrar_recepcion': 'Mostrar cantidades de recepción',
    'mostrar_bultos_peso': 'Mostrar bultos y peso',
    'mostrar_firmas': 'Mostrar firmas / POD',
    'mostrar_retorno': 'Mostrar bloque de retorno',
  };

  static const _colorPrimario = Color(0xFF009AA6);
  static const _colorTexto = Color(0xFF1F2937);
  static const _colorMuted = Color(0xFF64748B);
  static const _colorBorde = Color(0xFFE2E8F0);

  @override
  void initState() {
    super.initState();
    for (final k in _textKeys) {
      _controllers[k] = TextEditingController();
    }
    for (final k in _switchKeys) {
      _switches[k] = true;
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final cfg = await ManifiestoCargaService(
        ref.read(databaseProvider),
      ).leerGlobal();
      if (!mounted) return;
      for (final k in _textKeys) {
        _controllers[k]!.text = cfg.s(k);
      }
      for (final k in _switchKeys) {
        _switches[k] = cfg.b(k, true);
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('No se pudo leer la configuración del manifiesto.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _guardar(BuildContext dialogContext) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(dialogContext);
    setState(() => _guardando = true);
    try {
      final valores = <String, Object?>{};
      for (final k in _textKeys) {
        valores[k] = _controllers[k]!.text.trim();
      }
      for (final k in _switchKeys) {
        valores[k] = _switches[k]! ? 1 : 0;
      }
      valores['longitud_secuencia'] = 6;

      await ManifiestoCargaService(
        ref.read(databaseProvider),
      ).guardarGlobal(valores);

      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Configuración del manifiesto guardada.'),
          backgroundColor: Color(0xFF059669),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _abrirDialogo() async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Ajustes del manifiesto de transporte',
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, _, __) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 640,
                maxHeight: MediaQuery.of(dialogContext).size.height * 0.9,
              ),
              child: Dialog(
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 24,
                ),
                backgroundColor: Colors.white,
                elevation: 14,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _header(dialogContext),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _seccion(
                                'Documento y consecutivo',
                                Icons.description_outlined,
                              ),
                              _interruptor('imprimir'),
                              _campo('titulo', 'Título del documento'),
                              _campo('subtitulo', 'Subtítulo / packing list'),
                              _campo(
                                'prefijo_numero',
                                'Prefijo del N° de manifiesto',
                              ),
                              _campo('tipo_operacion', 'Tipo de operación'),
                              _campo('tipo_transporte', 'Tipo de flota'),
                              _interruptor('mostrar_firmas'),
                              _interruptor('mostrar_retorno'),
                              _seccion(
                                'Transporte y custodia',
                                Icons.local_shipping_outlined,
                              ),
                              _interruptor('mostrar_transporte'),
                              _campo(
                                'transportista',
                                'Transportista predeterminado',
                              ),
                              _campo(
                                'rnc_transportista',
                                'RNC del transportista',
                              ),
                              _interruptor('mostrar_conductor'),
                              _campo('conductor', 'Conductor predeterminado'),
                              _campo(
                                'conductor_documento',
                                'Cédula / ID del conductor',
                              ),
                              _campo(
                                'conductor_licencia',
                                'Licencia del conductor',
                              ),
                              _campo(
                                'conductor_telefono',
                                'Teléfono del conductor',
                              ),
                              _interruptor('mostrar_vehiculo'),
                              _campo('vehiculo', 'Vehículo predeterminado'),
                              _campo('placa', 'Placa predeterminada'),
                              _interruptor('mostrar_precinto'),
                              _campo('precinto', 'Precinto / sello'),
                              _seccion(
                                'Recepción y notas',
                                Icons.assignment_turned_in_outlined,
                              ),
                              _interruptor('mostrar_recepcion'),
                              _interruptor('mostrar_bultos_peso'),
                              _campo(
                                'observaciones',
                                'Observaciones de carga predeterminadas',
                                maxLines: 3,
                              ),
                              _campo(
                                'texto_precaucion',
                                'Nota de custodia / precaución',
                                maxLines: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                      _footer(dialogContext),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (dialogContext, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Widget _header(BuildContext dialogContext) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 20, 14, 18),
      decoration: const BoxDecoration(
        color: _colorPrimario,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.local_shipping_outlined,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Manifiesto de transporte y POD',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Packing list, conductor, vehículo, precinto y recepción firmada.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(dialogContext).maybePop(),
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: 'Cerrar',
          ),
        ],
      ),
    );
  }

  Widget _seccion(String titulo, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: _colorPrimario),
          const SizedBox(width: 8),
          Text(
            titulo,
            style: const TextStyle(
              color: _colorTexto,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _interruptor(String key) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile.adaptive(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          title: Text(
            _etiquetas[key] ?? key,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          value: _switches[key] ?? true,
          onChanged: _guardando
              ? null
              : (valor) => setState(() => _switches[key] = valor),
        ),
      ),
    );
  }

  Widget _campo(String key, String etiqueta, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: _controllers[key],
        minLines: maxLines > 1 ? 1 : null,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: etiqueta,
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _colorBorde),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _colorBorde),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _colorPrimario, width: 1.6),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _footer(BuildContext dialogContext) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEEF2F7))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: _guardando
                ? null
                : () => Navigator.of(dialogContext).maybePop(),
            child: const Text('Cancelar'),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: _guardando ? null : () => _guardar(dialogContext),
            style: FilledButton.styleFrom(
              backgroundColor: _colorPrimario,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: _guardando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_guardando ? 'Guardando…' : 'Guardar ajustes'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final habilitado = LicenciaGates(
      ref.watch(licenciaActualProvider).valueOrNull,
    ).permiteMultiempresa;
    if (!habilitado) return const SizedBox.shrink();

    if (_cargando) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _cargando) _cargar();
      });
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _colorBorde, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: _colorPrimario.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _cargando ? null : _abrirDialogo,
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.local_shipping_outlined, color: _colorPrimario),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manifiesto de transporte y POD',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: _colorTexto,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Packing list, conductor, vehículo, precinto y recepción firmada.',
                      style: TextStyle(fontSize: 12, color: _colorMuted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, size: 16, color: _colorMuted),
            ],
          ),
        ),
      ),
    );
  }
}
