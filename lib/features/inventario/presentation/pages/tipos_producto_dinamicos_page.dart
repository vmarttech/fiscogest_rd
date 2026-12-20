import 'package:fiscogest_rd/core/navigation/teclado_global.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/inventario_dinamico_providers.dart';
import 'package:fiscogest_rd/features/inventario/presentation/widgets/dialogo_con_retroceso_de_teclado.dart';

class TiposProductoDinamicosPage extends ConsumerStatefulWidget {
  const TiposProductoDinamicosPage({super.key});

  static const String routeName = 'tipos-producto-dinamicos';

  @override
  ConsumerState<TiposProductoDinamicosPage> createState() =>
      _TiposProductoDinamicosPageState();
}

class _TiposProductoDinamicosPageState
    extends ConsumerState<TiposProductoDinamicosPage> {
  final _buscar = TextEditingController();
  String _filtro = '';

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tipos = ref.watch(tipoProductoDinamicoControllerProvider);
    final theme = Theme.of(context);
    return AppScaffold(
      title: 'Tipos de producto',
      subtitle: 'Administra las clasificaciones y los campos personalizados.',
      contentMaxWidth: 1100,
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final search = TextField(
                  controller: _buscar,
                  onChanged: (value) =>
                      setState(() => _filtro = value.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Buscar por nombre o clave',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                );
                final create = FilledButton.icon(
                  onPressed: () => _editar(),
                  icon: const Icon(Icons.add),
                  label: const Text('Nuevo tipo'),
                );
                if (constraints.maxWidth < 560) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [search, const SizedBox(height: 10), create],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: search),
                    const SizedBox(width: 12),
                    create,
                  ],
                );
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _mostrarInstrucciones,
                icon: const Icon(Icons.help_outline),
                label: const Text('Instrucciones de uso'),
              ),
            ),
            Expanded(
              child: tipos.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => _ErrorPanel(
                  message: _mensajeError(error),
                  onRetry: () =>
                      ref.invalidate(tipoProductoDinamicoControllerProvider),
                ),
                data: (items) {
                  final filtrados = items
                      .where((item) {
                        return _filtro.isEmpty ||
                            item.nombre.toLowerCase().contains(_filtro) ||
                            item.clave.toLowerCase().contains(_filtro);
                      })
                      .toList(growable: false);
                  if (filtrados.isEmpty) {
                    return _Vacio(
                      icon: Icons.category_outlined,
                      titulo: _filtro.isEmpty
                          ? 'Aún no hay tipos configurados'
                          : 'No hay resultados',
                      detalle: _filtro.isEmpty
                          ? 'Crea un tipo para organizar atributos propios de tus productos.'
                          : 'Prueba con otro nombre o clave.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: filtrados.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) =>
                        _tarjeta(filtrados[index], theme),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(TipoProductoDinamico tipo, ThemeData theme) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundColor: theme.colorScheme.primary,
          child: Icon(
            tipo.esSistema ? Icons.lock_outline : Icons.category_outlined,
          ),
        ),
        title: Text(
          tipo.nombre,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            [
              'Clave: ${tipo.clave}',
              if ((tipo.descripcion ?? '').trim().isNotEmpty)
                tipo.descripcion!.trim(),
              tipo.esSistema
                  ? 'Tipo protegido del sistema'
                  : (tipo.activo ? 'Activo' : 'Inactivo'),
            ].join(' · '),
          ),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Acciones del tipo',
          onSelected: (accion) {
            if (accion == 'atributos' && tipo.id != null) {
              context.pushNamed(
                AtributosProductoDinamicosPage.routeName,
                pathParameters: {'tipoId': '${tipo.id}'},
              );
            } else if (accion == 'editar') {
              _editar(tipo);
            } else if (accion == 'estado' && tipo.id != null) {
              _alternar(tipo, !tipo.activo);
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'atributos',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.tune),
                title: Text('Administrar atributos'),
              ),
            ),
            if (!tipo.esSistema) ...[
              const PopupMenuItem(
                value: 'editar',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Editar tipo'),
                ),
              ),
              PopupMenuItem(
                value: 'estado',
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    tipo.activo
                        ? Icons.pause_circle_outline
                        : Icons.play_circle_outline,
                  ),
                  title: Text(tipo.activo ? 'Desactivar tipo' : 'Activar tipo'),
                ),
              ),
            ],
          ],
        ),
        onTap: tipo.id == null
            ? null
            : () => context.pushNamed(
                AtributosProductoDinamicosPage.routeName,
                pathParameters: {'tipoId': '${tipo.id}'},
              ),
      ),
    );
  }

  Future<void> _alternar(TipoProductoDinamico tipo, bool value) async {
    try {
      await ref
          .read(tipoProductoDinamicoControllerProvider.notifier)
          .alternarActivo(tipo.id!, value);
    } catch (error) {
      if (mounted) _aviso(_mensajeError(error));
    }
  }

  Future<void> _editar([TipoProductoDinamico? existente]) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DialogoConRetrocesoDeTeclado(
        child: _TipoProductoDialog(existente: existente),
      ),
    );
  }

  Future<void> _mostrarInstrucciones() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final maxHeight = (MediaQuery.sizeOf(dialogContext).height * .7)
            .clamp(180.0, 560.0)
            .toDouble();
        return DialogoConRetrocesoDeTeclado(
          child: AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 20,
            ),
            title: const Row(
              children: [
                Icon(Icons.lightbulb_outline),
                SizedBox(width: 10),
                Expanded(child: Text('Instrucciones de uso')),
              ],
            ),
            content: SizedBox(
              width: 520,
              height: maxHeight,
              child: const SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1. Un TIPO es una clasificación: Celulares, Pinturas o Repuestos.',
                    ),
                    SizedBox(height: 10),
                    Text(
                      '2. Dentro del tipo crea los CAMPOS que necesitas, como IMEI, color, garantía o estado.',
                    ),
                    SizedBox(height: 10),
                    Text(
                      '3. Al registrar un producto, eliges el tipo y aparecen sus campos.',
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Ejemplo: una tienda de celulares puede crear el tipo Celulares y agregar IMEI (texto), Capacidad (lista: 64/128/256 GB), ¿En reparación? (Sí/No) y Garantía en meses (número).',
                      style: TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _aviso(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _TipoProductoDialog extends ConsumerStatefulWidget {
  const _TipoProductoDialog({this.existente});

  final TipoProductoDinamico? existente;

  @override
  ConsumerState<_TipoProductoDialog> createState() =>
      _TipoProductoDialogState();
}

class _TipoProductoDialogState extends ConsumerState<_TipoProductoDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _clave;
  late final TextEditingController _descripcion;
  late bool _activo;
  bool _guardando = false;

  TipoProductoDinamico? get _existente => widget.existente;

  @override
  void initState() {
    super.initState();
    _nombre = TextEditingController(text: _existente?.nombre ?? '');
    _clave = TextEditingController(text: _existente?.clave ?? '');
    _descripcion = TextEditingController(text: _existente?.descripcion ?? '');
    _activo = _existente?.activo ?? true;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _clave.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxContentHeight =
        (media.size.height -
                media.viewPadding.vertical -
                media.viewInsets.vertical -
                300)
            .clamp(120.0, 360.0)
            .toDouble();

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      title: Text(
        _existente == null
            ? 'Crear tipo de producto'
            : 'Editar tipo de producto',
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxContentHeight),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nombre,
                  autofocus: autofocusEntradaEscritorio,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Nombre *',
                    hintText: 'Ej.: Electrónica, Repuestos',
                  ),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Escribe el nombre del tipo.'
                      : null,
                ),
                TextFormField(
                  controller: _clave,
                  maxLength: 64,
                  enabled: _existente?.esSistema != true,
                  decoration: const InputDecoration(
                    labelText: 'Clave única *',
                    hintText: 'ej: electronica',
                  ),
                  validator: (value) {
                    final normalized = (value ?? '').trim().toLowerCase();
                    if (normalized.isEmpty) return 'Escribe una clave.';
                    if (!RegExp(
                      r'^[a-z0-9][a-z0-9_-]{0,63}$',
                    ).hasMatch(normalized)) {
                      return 'Usa letras minúsculas, números, _ o -.';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _descripcion,
                  maxLength: 240,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Descripción (opcional)',
                  ),
                ),
                if (_existente?.esSistema != true)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tipo activo'),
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
                ? 'Crear tipo'
                : 'Guardar cambios',
          ),
        ),
      ],
    );
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _guardando = true);
    try {
      final controller = ref.read(
        tipoProductoDinamicoControllerProvider.notifier,
      );
      final item = TipoProductoDinamico(
        id: _existente?.id,
        nombre: _nombre.text.trim(),
        clave: _clave.text.trim().toLowerCase(),
        descripcion: _descripcion.text.trim().isEmpty
            ? null
            : _descripcion.text.trim(),
        esSistema: _existente?.esSistema ?? false,
        activo: _activo,
        createdAt: _existente?.createdAt,
      );
      if (_existente == null) {
        await controller.guardar(item);
      } else {
        await controller.actualizar(item);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_mensajeError(error))));
    }
  }
}

String _mensajeError(Object error) {
  final code = error.toString();
  if (code.contains('clave_duplicada')) {
    return 'Esa clave ya está en uso. Elige otra.';
  }
  if (code.contains('sistema_protegido')) {
    return 'Este tipo está protegido y no se puede modificar.';
  }
  if (code.contains('nombre_demasiado_largo')) {
    return 'El nombre supera el máximo permitido.';
  }
  if (code.contains('clave_invalida')) {
    return 'La clave solo admite minúsculas, números, guion y guion bajo.';
  }
  if (code.contains('nombre_requerido')) {
    return 'El nombre es obligatorio.';
  }
  return 'No se pudo completar la operación. Revisa los datos e inténtalo otra vez.';
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.cloud_off_outlined, size: 36),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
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

class _Vacio extends StatelessWidget {
  const _Vacio({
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
