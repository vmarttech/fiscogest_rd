import 'package:fiscogest_rd/core/navigation/teclado_global.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/inventario_dinamico_providers.dart';
import 'package:fiscogest_rd/features/inventario/presentation/widgets/dialogo_con_retroceso_de_teclado.dart';

class AtributosProductoDinamicosPage extends ConsumerStatefulWidget {
  const AtributosProductoDinamicosPage({super.key, required this.tipoId});
  final int tipoId;
  static const String routeName = 'atributos-producto-dinamicos';

  @override
  ConsumerState<AtributosProductoDinamicosPage> createState() =>
      _AtributosProductoDinamicosPageState();
}

class _AtributosProductoDinamicosPageState
    extends ConsumerState<AtributosProductoDinamicosPage> {
  @override
  Widget build(BuildContext context) {
    final tipos = ref.watch(tipoProductoDinamicoControllerProvider);
    final atributos = ref.watch(
      atributosPorTipoControllerProvider(widget.tipoId),
    );
    final tipo = tipos.valueOrNull
        ?.where((item) => item.id == widget.tipoId)
        .firstOrNull;
    final titulo = tipo?.nombre ?? 'Atributos del producto';
    return AppScaffold(
      title: titulo,
      subtitle:
          'Define los campos y opciones que se capturan en cada producto.',
      contentMaxWidth: 1100,
      actions: [
        IconButton(
          tooltip: 'Volver a tipos de producto',
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.category_outlined),
        ),
      ],
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final heading = Expanded(
                      child: Text(
                        tipo == null
                            ? 'Tipo no disponible'
                            : 'Campos para ${tipo.nombre}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                    final addButton = FilledButton.icon(
                      onPressed:
                          tipo == null || !tipo.activo || widget.tipoId <= 0
                          ? null
                          : () => _editar(),
                      icon: const Icon(Icons.add),
                      label: const Text('Nuevo atributo'),
                    );
                    if (constraints.maxWidth < 520) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.tune,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 10),
                              heading,
                            ],
                          ),
                          const SizedBox(height: 10),
                          addButton,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Icon(
                          Icons.tune,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        heading,
                        addButton,
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: widget.tipoId <= 0
                  ? const _MensajeAtributos(
                      icon: Icons.error_outline,
                      titulo: 'Identificador de tipo inválido',
                      detalle:
                          'Vuelve a tipos de producto y abre una clasificación válida.',
                    )
                  : atributos.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => _ErrorAtributos(
                        onRetry: () => ref.invalidate(
                          atributosPorTipoControllerProvider(widget.tipoId),
                        ),
                      ),
                      data: (items) {
                        if (tipo == null) {
                          return const _MensajeAtributos(
                            icon: Icons.category_outlined,
                            titulo: 'No se encontró este tipo',
                            detalle:
                                'Puede que se haya desactivado o eliminado localmente.',
                          );
                        }
                        if (items.isEmpty) {
                          return const _MensajeAtributos(
                            icon: Icons.playlist_add_outlined,
                            titulo: 'Este tipo todavía no tiene campos',
                            detalle:
                                'Agrega atributos como color, tamaño, garantía o presentación.',
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.only(bottom: 12),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) =>
                              _tarjeta(items[index], tipo.activo),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(AtributoProductoDinamico atributo, bool tipoActivo) {
    final tipoDato = switch (atributo.tipoDato) {
      AtributoProductoDinamico.texto => 'Texto',
      AtributoProductoDinamico.numero => 'Número',
      AtributoProductoDinamico.fecha => 'Fecha',
      AtributoProductoDinamico.booleano => 'Sí / No',
      AtributoProductoDinamico.opcionesTipo => 'Lista de opciones',
      _ => atributo.tipoDato,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final controls = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: tipoActivo
                      ? 'Editar atributo'
                      : 'Activa primero el tipo de producto',
                  onPressed: tipoActivo ? () => _editar(atributo) : null,
                  icon: const Icon(Icons.edit_outlined),
                ),
                Switch.adaptive(
                  value: atributo.activo,
                  onChanged: atributo.id == null || !tipoActivo
                      ? null
                      : (value) => _alternar(atributo, value),
                ),
              ],
            );
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  atributo.nombre,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  'Clave: ${atributo.clave} · $tipoDato · Orden ${atributo.orden}${atributo.requerido ? ' · Obligatorio' : ''}',
                ),
                if (atributo.esOpciones && atributo.opciones.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Opciones: ${atributo.opciones.join(', ')}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            );
            if (constraints.maxWidth < 540) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  details,
                  Align(alignment: Alignment.centerRight, child: controls),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: details),
                controls,
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _alternar(AtributoProductoDinamico atributo, bool value) async {
    try {
      await ref
          .read(atributosPorTipoControllerProvider(widget.tipoId).notifier)
          .alternarActivo(atributo.id!, value);
    } catch (error) {
      if (mounted) _aviso(_mensajeErrorAtributo(error));
    }
  }

  Future<void> _editar([AtributoProductoDinamico? existente]) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DialogoConRetrocesoDeTeclado(
        child: _AtributoDialog(tipoId: widget.tipoId, existente: existente),
      ),
    );
  }

  void _aviso(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
}

class _AtributoDialog extends ConsumerStatefulWidget {
  const _AtributoDialog({required this.tipoId, this.existente});

  final int tipoId;
  final AtributoProductoDinamico? existente;

  @override
  ConsumerState<_AtributoDialog> createState() => _AtributoDialogState();
}

class _AtributoDialogState extends ConsumerState<_AtributoDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _clave;
  late final TextEditingController _opciones;
  late final TextEditingController _orden;
  late String _tipoDato;
  late bool _requerido;
  late bool _activo;
  bool _guardando = false;

  AtributoProductoDinamico? get _existente => widget.existente;

  @override
  void initState() {
    super.initState();
    _nombre = TextEditingController(text: _existente?.nombre ?? '');
    _clave = TextEditingController(text: _existente?.clave ?? '');
    _opciones = TextEditingController(
      text: _existente?.opciones.join(', ') ?? '',
    );
    _orden = TextEditingController(text: '${_existente?.orden ?? 0}');
    _tipoDato = _existente?.tipoDato ?? AtributoProductoDinamico.texto;
    _requerido = _existente?.requerido ?? false;
    _activo = _existente?.activo ?? true;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _clave.dispose();
    _opciones.dispose();
    _orden.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxContentHeight =
        (media.size.height -
                media.viewPadding.vertical -
                media.viewInsets.vertical -
                220)
            .clamp(120.0, 420.0)
            .toDouble();
    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      title: Text(_existente == null ? 'Nuevo atributo' : 'Editar atributo'),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxContentHeight),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _seccion('Información del campo', Icons.tune, cs),
                TextFormField(
                  controller: _nombre,
                  autofocus: autofocusEntradaEscritorio,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nombre *',
                    hintText: 'Ej.: Garantía, color, tamaño',
                    prefixIcon: Icon(Icons.label_outline),
                  ),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Escribe el nombre del atributo.'
                      : null,
                ),
                TextFormField(
                  controller: _clave,
                  maxLength: 64,
                  textCapitalization: TextCapitalization.none,
                  decoration: const InputDecoration(
                    labelText: 'Clave única *',
                    hintText: 'ej: garantia_meses',
                    prefixIcon: Icon(Icons.key_outlined),
                  ),
                  validator: (value) {
                    final normalized = (value ?? '').trim().toLowerCase();
                    if (normalized.isEmpty) return 'Escribe una clave.';
                    if (!RegExp(
                      r'^[a-z0-9][a-z0-9_-]{0,63}$',
                    ).hasMatch(normalized)) {
                      return 'Usa minúsculas, números, guion o guion bajo.';
                    }
                    return null;
                  },
                ),
                DropdownButtonFormField<String>(
                  initialValue: _tipoDato,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de dato',
                    prefixIcon: Icon(Icons.data_object_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: AtributoProductoDinamico.texto,
                      child: Text('Texto'),
                    ),
                    DropdownMenuItem(
                      value: AtributoProductoDinamico.numero,
                      child: Text('Número'),
                    ),
                    DropdownMenuItem(
                      value: AtributoProductoDinamico.fecha,
                      child: Text('Fecha'),
                    ),
                    DropdownMenuItem(
                      value: AtributoProductoDinamico.booleano,
                      child: Text('Sí / No'),
                    ),
                    DropdownMenuItem(
                      value: AtributoProductoDinamico.opcionesTipo,
                      child: Text('Lista de opciones'),
                    ),
                  ],
                  onChanged: _guardando
                      ? null
                      : (value) => setState(
                          () => _tipoDato =
                              value ?? AtributoProductoDinamico.texto,
                        ),
                ),
                if (_tipoDato == AtributoProductoDinamico.opcionesTipo)
                  TextFormField(
                    controller: _opciones,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Opciones separadas por coma *',
                      hintText: 'Pequeño, Mediano, Grande',
                      prefixIcon: Icon(Icons.list_alt_outlined),
                    ),
                    validator: (value) =>
                        _tipoDato == AtributoProductoDinamico.opcionesTipo &&
                            (value ?? '')
                                .split(',')
                                .where((item) => item.trim().isNotEmpty)
                                .isEmpty
                        ? 'Agrega al menos una opción.'
                        : null,
                  ),
                TextFormField(
                  controller: _orden,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Orden de presentación',
                    prefixIcon: Icon(Icons.format_list_numbered),
                  ),
                  validator: (value) {
                    final number = int.tryParse((value ?? '').trim());
                    if (number == null || number < 0) {
                      return 'Escribe un entero igual o mayor que cero.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                _seccion('Comportamiento', Icons.tune_outlined, cs),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Campo obligatorio'),
                  subtitle: const Text(
                    'El producto deberá completar el campo.',
                  ),
                  value: _requerido,
                  onChanged: _guardando
                      ? null
                      : (value) => setState(() => _requerido = value),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Atributo activo'),
                  subtitle: const Text(
                    'Disponible en el formulario del producto.',
                  ),
                  value: _activo,
                  onChanged: _guardando
                      ? null
                      : (value) => setState(() => _activo = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actionsOverflowButtonSpacing: 8,
      actionsOverflowDirection: VerticalDirection.down,
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _guardando ? null : _guardar,
          icon: _guardando
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check),
          label: Text(
            _guardando
                ? 'Guardando…'
                : _existente == null
                ? 'Crear atributo'
                : 'Guardar cambios',
          ),
        ),
      ],
    );
  }

  Widget _seccion(String titulo, IconData icono, ColorScheme colors) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: Row(
      children: [
        Icon(icono, size: 18, color: colors.primary),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            titulo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Divider(color: colors.outlineVariant)),
      ],
    ),
  );

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _guardando = true);
    try {
      final controller = ref.read(
        atributosPorTipoControllerProvider(widget.tipoId).notifier,
      );
      final atributo = AtributoProductoDinamico(
        id: _existente?.id,
        tipoId: widget.tipoId,
        nombre: _nombre.text.trim(),
        clave: _clave.text.trim().toLowerCase(),
        tipoDato: _tipoDato,
        requerido: _requerido,
        opcionesJson: _tipoDato == AtributoProductoDinamico.opcionesTipo
            ? _opciones.text.trim()
            : null,
        orden: int.tryParse(_orden.text.trim()) ?? 0,
        activo: _activo,
      );
      if (_existente == null) {
        await controller.guardar(atributo);
      } else {
        await controller.actualizar(atributo);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_mensajeErrorAtributo(error))));
    }
  }
}

String _mensajeErrorAtributo(Object error) {
  final code = error.toString();
  if (code.contains('clave_duplicada')) {
    return 'Esa clave ya está en uso para este tipo.';
  }
  if (code.contains('con_valores_no_migrable')) {
    return 'No se puede cambiar el tipo de dato porque ya hay productos con valores guardados.';
  }
  if (code.contains('opciones_requeridas')) {
    return 'Agrega opciones para este campo.';
  }
  if (code.contains('tipo_invalido')) {
    return 'El tipo de producto está inactivo o no existe.';
  }
  if (code.contains('clave_invalida')) {
    return 'La clave debe usar minúsculas, números, guion o guion bajo.';
  }
  return 'No se pudo guardar el atributo. Revisa los datos e inténtalo otra vez.';
}

class _MensajeAtributos extends StatelessWidget {
  const _MensajeAtributos({
    required this.icon,
    required this.titulo,
    required this.detalle,
  });
  final IconData icon;
  final String titulo;
  final String detalle;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(detalle, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _ErrorAtributos extends StatelessWidget {
  const _ErrorAtributos({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.error_outline, size: 36),
        const SizedBox(height: 8),
        const Text('No se pudieron cargar los atributos.'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      ],
    ),
  );
}
