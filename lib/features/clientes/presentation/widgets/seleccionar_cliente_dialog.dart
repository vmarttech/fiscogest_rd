import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/features/clientes/domain/entities/cliente_entity.dart';
import 'package:fiscogest_rd/features/clientes/domain/entities/cliente_completo.dart';
import 'package:fiscogest_rd/features/clientes/presentation/providers/cliente_completo_providers.dart';
import 'package:fiscogest_rd/core/ui/fisco_gest_notifications.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

class SeleccionarClienteDialog extends ConsumerStatefulWidget {
  const SeleccionarClienteDialog._interno();

  static Future<ClienteEntity?> mostrar(BuildContext contexto) async {
    final seleccionado = await showDialog<ClienteCompleto>(
      context: contexto,
      builder: (_) => const SeleccionarClienteDialog._interno(),
    );
    if (seleccionado == null) return null;
    return ClienteEntity(
      id: seleccionado.id,
      codigo: seleccionado.rncCedula.isNotEmpty
          ? seleccionado.rncCedula
          : 'CLI-${seleccionado.id}',
      nombre: seleccionado.nombre,
      rncCedula: seleccionado.rncCedula,
      telefono: seleccionado.telefono,
      correo: seleccionado.correo,
      direccion: seleccionado.direccion,
      activo: seleccionado.activo,
    );
  }

  @override
  ConsumerState<SeleccionarClienteDialog> createState() =>
      _SeleccionarClienteDialogState();
}

class _SeleccionarClienteDialogState
    extends ConsumerState<SeleccionarClienteDialog> {
  final _busqueda = TextEditingController();
  String _termino = '';

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _abrirNuevoCliente() async {
    final creado = await showDialog<ClienteCompleto>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _NuevoClienteFormDialog(),
    );
    if (creado != null && mounted) {
      Navigator.of(context).pop(creado);
    } else if (mounted) {
      setState(() {});
    }
  }

  String _iniciales(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((parte) => parte.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) return partes.first.substring(0, 1).toUpperCase();
    return (partes.first.substring(0, 1) + partes.last.substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AlertDialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      title: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: colors.primary.withValues(alpha: 0.12),
            child: Icon(Icons.person_outline, color: colors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Seleccionar cliente',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Busque por nombre, RNC, cédula o teléfono',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _busqueda,
              onChanged: (valor) => setState(() => _termino = valor),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Nombre, RNC, cédula o teléfono',
                prefixIcon: const Icon(Icons.search, size: 19),
                suffixIcon: _busqueda.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          setState(() {
                            _busqueda.clear();
                            _termino = '';
                          });
                        },
                      ),
                filled: true,
                fillColor: colors.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: colors.outlineVariant),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: colors.outlineVariant),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: colors.primary, width: 1.4),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: FutureBuilder<List<ClienteCompleto>>(
                future: ref
                    .read(clienteCompletoControllerProvider.notifier)
                    .buscarPorNombre(_termino),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const SizedBox(
                      height: 180,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final lista = snap.data ?? [];
                  if (lista.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.search_off_outlined,
                            size: 34,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _termino.trim().isEmpty
                                ? 'Escriba para buscar un cliente.'
                                : 'Sin resultados para “$_termino”.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return SizedBox(
                    height: 300,
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: lista.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 58, endIndent: 8),
                      itemBuilder: (context, i) {
                        final c = lista[i];
                        final informacion = [
                          if (c.rncCedula.trim().isNotEmpty) c.rncCedula.trim(),
                          if (c.telefono.trim().isNotEmpty) c.telefono.trim(),
                          if (c.limiteCuotaMensual > 0)
                            'Crédito: RD\$ ${c.limiteCuotaMensual.toStringAsFixed(0)}',
                          if (c.saldoPendiente > 0)
                            'Saldo: RD\$ ${c.saldoPendiente.toStringAsFixed(0)}',
                        ].join(' · ');

                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.of(context).pop(c),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor: colors.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  child: Text(
                                    _iniciales(c.nombre),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: colors.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        c.nombre,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        informacion.isEmpty
                                            ? 'Sin datos adicionales'
                                            : informacion,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  size: 18,
                                  color: colors.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(ServicioIdioma.t(context, 'Cancelar')),
        ),
        FilledButton.icon(
          onPressed: _abrirNuevoCliente,
          icon: const Icon(Icons.person_add_outlined, size: 18),
          label: Text(ServicioIdioma.t(context, 'Nuevo cliente')),
        ),
      ],
    );
  }
}

/// Formulario de alta: el State es dueño de los controllers (sin dispose prematuro).
class _NuevoClienteFormDialog extends ConsumerStatefulWidget {
  const _NuevoClienteFormDialog();

  @override
  ConsumerState<_NuevoClienteFormDialog> createState() =>
      _NuevoClienteFormDialogState();
}

class _NuevoClienteFormDialogState
    extends ConsumerState<_NuevoClienteFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _rnc;
  late final TextEditingController _telefono;
  late final TextEditingController _correo;
  late final TextEditingController _direccion;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _nombre = TextEditingController();
    _rnc = TextEditingController();
    _telefono = TextEditingController();
    _correo = TextEditingController();
    _direccion = TextEditingController();
  }

  @override
  void dispose() {
    _nombre.dispose();
    _rnc.dispose();
    _telefono.dispose();
    _correo.dispose();
    _direccion.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() {
      _guardando = true;
    });
    try {
      final cli = ClienteCompleto(
        nombre: _nombre.text.trim(),
        rncCedula: _rnc.text.trim(),
        telefono: _telefono.text.trim(),
        correo: _correo.text.trim(),
        direccion: _direccion.text.trim(),
        activo: true,
      );
      await ref.read(clienteCompletoControllerProvider.notifier).guardar(cli);
      final lista = await ref
          .read(clienteCompletoControllerProvider.notifier)
          .buscarPorNombre(cli.nombre);
      ClienteCompleto? encontrado;
      for (final c in lista) {
        if (c.rncCedula == cli.rncCedula || c.nombre == cli.nombre) {
          encontrado = c;
          break;
        }
      }
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(encontrado ?? (lista.isNotEmpty ? lista.first : cli));
    } catch (e) {
      if (mounted) {
        FiscoGestNotifications.show(
          SnackBar(
            content: Text('Error al guardar cliente: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _guardando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(ServicioIdioma.t(context, 'Nuevo cliente')),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nombre,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(
                      context,
                      'Nombre / Razón Social *',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _rnc,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(
                      context,
                      'RNC o Cédula (opcional)',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _telefono,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(
                      context,
                      'Teléfono / Celular *',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _correo,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(
                      context,
                      'Correo electrónico (opcional)',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _direccion,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(context, 'Dirección'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: Text(ServicioIdioma.t(context, 'Cancelar')),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: _guardando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(ServicioIdioma.t(context, 'Guardar')),
        ),
      ],
    );
  }
}
