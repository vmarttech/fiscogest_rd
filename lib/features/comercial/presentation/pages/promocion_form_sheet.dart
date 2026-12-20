import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/promocion.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/producto.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/categoria.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

/// Formulario de promoción (móvil/desktop).
/// Controllers propios → evita pantalla roja al cerrar.
class PromocionFormSheet extends StatefulWidget {
  const PromocionFormSheet({
    super.key,
    required this.promocion,
    required this.productos,
    required this.categorias,
  });

  final Promocion? promocion;
  final List<Producto> productos;
  final List<Categoria> categorias;

  @override
  State<PromocionFormSheet> createState() => _PromocionFormSheetState();
}

class _PromocionFormSheetState extends State<PromocionFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _descripcion;
  late final TextEditingController _valor;
  late final TextEditingController _cantidad;
  late final TextEditingController _minimoMonto;
  late final TextEditingController _buscarProducto;
  late final TextEditingController _buscarCategoria;
  late final Set<int> _productosMarcados;
  late final Set<int> _categoriasMarcadas;
  late String _tipo;
  late bool _activa;
  DateTime? _inicio;
  DateTime? _fin;

  @override
  void initState() {
    super.initState();
    final p = widget.promocion;
    _nombre = TextEditingController(text: p?.nombre ?? '');
    _descripcion = TextEditingController(text: p?.descripcion ?? '');
    _valor = TextEditingController(text: p?.valor.toString() ?? '10');
    _cantidad = TextEditingController(
      text: p?.minimoCantidad?.toString() ?? '',
    );
    _minimoMonto = TextEditingController(
      text: p?.minimoMonto?.toString() ?? '',
    );
    _buscarProducto = TextEditingController();
    _buscarCategoria = TextEditingController();
    _productosMarcados = {...p?.productoIds ?? const <int>[]};
    _categoriasMarcadas = {...p?.categoriaIds ?? const <int>[]};
    // Una promoción antigua con ambos no hereda la categoría completa.
    if (_productosMarcados.isNotEmpty && _categoriasMarcadas.isNotEmpty) {
      _categoriasMarcadas.clear();
    }
    _tipo = p?.tipo ?? 'porcentaje';
    _activa = p?.activa ?? true;
    _inicio = p?.fechaInicio;
    _fin = p?.fechaFin;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _descripcion.dispose();
    _valor.dispose();
    _cantidad.dispose();
    _minimoMonto.dispose();
    _buscarProducto.dispose();
    _buscarCategoria.dispose();
    super.dispose();
  }

  Future<void> _pickFecha({required bool esInicio}) async {
    final base = esInicio
        ? (_inicio ?? DateTime.now())
        : (_fin ?? _inicio ?? DateTime.now());
    final fecha = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: esInicio ? 'Fecha inicial' : 'Fecha final',
      builder: (ctx, child) {
        if (child == null) return const SizedBox.shrink();
        final size = MediaQuery.sizeOf(ctx);
        return MediaQuery(
          data: MediaQuery.of(
            ctx,
          ).copyWith(textScaler: const TextScaler.linear(1.0)),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: size.width * 0.94,
                maxHeight: size.height * 0.72,
              ),
              child: child,
            ),
          ),
        );
      },
    );
    if (fecha == null || !mounted) return;
    setState(() {
      if (esInicio) {
        _inicio = DateTime(fecha.year, fecha.month, fecha.day);
      } else {
        _fin = DateTime(fecha.year, fecha.month, fecha.day, 23, 59, 59);
      }
    });
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;
    if (_inicio != null && _fin != null && _fin!.isBefore(_inicio!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La fecha final no puede ser anterior a la inicial.'),
        ),
      );
      return;
    }
    final importe = _tipo == 'lleve2Pague1'
        ? 1.0
        : double.parse(_valor.text.replaceAll(',', '.'));
    Navigator.pop(
      context,
      Promocion(
        id: widget.promocion?.id ?? 0,
        nombre: _nombre.text.trim(),
        descripcion: _descripcion.text.trim(),
        tipo: _tipo,
        valor: importe,
        fechaInicio: _inicio,
        fechaFin: _fin,
        activa: _activa,
        minimoCantidad: _cantidad.text.trim().isEmpty
            ? null
            : int.parse(_cantidad.text.trim()),
        minimoMonto: _minimoMonto.text.trim().isEmpty
            ? null
            : double.parse(_minimoMonto.text.replaceAll(',', '.')),
        productoIds: _productosMarcados.toList(),
        categoriaIds: _productosMarcados.isEmpty
            ? _categoriasMarcadas.toList()
            : const <int>[],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listaProductos = widget.productos;
    final listaCategorias = widget.categorias;

    final textoProducto = _buscarProducto.text.trim().toLowerCase();
    final productosFiltrados = listaProductos.where((p) {
      if (p.id == null) return false;
      if (textoProducto.isEmpty) return true;
      final codigoBarras = p.codigoBarras ?? '';
      return p.nombre.toLowerCase().contains(textoProducto) ||
          p.codigo.toLowerCase().contains(textoProducto) ||
          codigoBarras.toLowerCase().contains(textoProducto);
    }).toList();

    final textoCategoria = _buscarCategoria.text.trim().toLowerCase();
    final categoriasFiltradas = listaCategorias.where((c) {
      if (c.id == null) return false;
      if (textoCategoria.isEmpty) return true;
      return c.nombre.toLowerCase().contains(textoCategoria);
    }).toList();

    final productosSeleccionados = listaProductos
        .where((p) => p.id != null && _productosMarcados.contains(p.id!))
        .toList();
    final categoriasSeleccionadas = listaCategorias
        .where((c) => c.id != null && _categoriasMarcadas.contains(c.id!))
        .toList();

    return Column(
      children: [
        const SizedBox(height: 8),
        Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: const Color(0xFFCBD5E1),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.promocion == null
                      ? 'Nueva promoción'
                      : 'Editar promoción',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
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
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
              children: [
                TextFormField(
                  controller: _nombre,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(
                      context,
                      'Nombre de la promoción *',
                    ),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Escribe un nombre.'
                      : null,
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _descripcion,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(context, 'Descripción'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _tipo,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(context, 'Tipo de promoción'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'porcentaje',
                      child: Text('Descuento por porcentaje'),
                    ),
                    DropdownMenuItem(
                      value: 'lleve2Pague1',
                      child: Text('Lleve 2 y pague 1'),
                    ),
                    DropdownMenuItem(
                      value: 'montoFijo',
                      child: Text('Descuento de monto fijo'),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    _tipo = v ?? 'porcentaje';
                    _valor.text = _tipo == 'porcentaje'
                        ? '10'
                        : _tipo == 'montoFijo'
                        ? '100'
                        : '1';
                  }),
                ),
                if (_tipo != 'lleve2Pague1') ...[
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _valor,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _tipo == 'porcentaje'
                          ? 'Porcentaje de descuento *'
                          : 'Monto de descuento (RD\$) *',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                      if (n == null || n <= 0) {
                        return 'Introduce un valor mayor que cero.';
                      }
                      if (_tipo == 'porcentaje' && n > 100) {
                        return 'El porcentaje no puede superar 100.';
                      }
                      return null;
                    },
                  ),
                ],
                if (_tipo == 'lleve2Pague1')
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'El descuento se calcula por cada línea: dos unidades del mismo producto y una gratis.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  ServicioIdioma.t(context, 'Vigencia'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          _inicio == null
                              ? 'Inicio'
                              : DateFormat('dd/MM/yy').format(_inicio!),
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => _pickFecha(esInicio: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.event, size: 16),
                        label: Text(
                          _fin == null
                              ? 'Fin'
                              : DateFormat('dd/MM/yy').format(_fin!),
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => _pickFecha(esInicio: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  ServicioIdioma.t(context, 'Condiciones mínimas (opcionales)'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _cantidad,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(context, 'Cantidad mínima'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final n = int.tryParse(v);
                    return n == null || n < 0 ? 'Cantidad inválida.' : null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _minimoMonto,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: ServicioIdioma.t(
                      context,
                      'Compra mínima (RD\$)',
                    ),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final n = double.tryParse(v.replaceAll(',', '.'));
                    return n == null || n < 0 ? 'Monto inválido.' : null;
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  ServicioIdioma.t(context, 'Aplicación de la promoción'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  ServicioIdioma.t(
                    context,
                    'Elige productos o categorías: si hay productos, la oferta no se extiende a toda la categoría.',
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                if (productosSeleccionados.isNotEmpty ||
                    categoriasSeleccionadas.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...productosSeleccionados.map(
                        (p) => Chip(
                          label: Text(
                            p.nombre,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onDeleted: () =>
                              setState(() => _productosMarcados.remove(p.id)),
                        ),
                      ),
                      ...categoriasSeleccionadas.map(
                        (c) => Chip(
                          label: Text(
                            c.nombre,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onDeleted: () =>
                              setState(() => _categoriasMarcadas.remove(c.id)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Productos (${_productosMarcados.length})',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      if (_productosMarcados.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => setState(_productosMarcados.clear),
                          icon: const Icon(Icons.clear_all, size: 16),
                          label: const Text('Quitar'),
                        ),
                    ],
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: TextField(
                        controller: _buscarProducto,
                        onChanged: (_) => setState(() {}),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: const Icon(Icons.search, size: 18),
                          suffixIcon: textoProducto.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () =>
                                      setState(_buscarProducto.clear),
                                ),
                          labelText:
                              'Buscar por nombre, SKU o código de barras',
                          hintText: 'Ej. Fuente, 202604, 740...',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    Text(
                      '${productosFiltrados.length} de ${listaProductos.length} productos',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    if (listaProductos.isEmpty)
                      const ListTile(
                        dense: true,
                        title: Text('No hay productos disponibles.'),
                      )
                    else if (productosFiltrados.isEmpty)
                      const ListTile(
                        dense: true,
                        title: Text(
                          'Ningún producto coincide con la búsqueda.',
                        ),
                      )
                    else
                      ...productosFiltrados.map(
                        (p) => CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          enabled: _categoriasMarcadas.isEmpty,
                          value: _productosMarcados.contains(p.id),
                          title: Text(
                            p.nombre,
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: Text(
                            'SKU ${p.codigo}${p.codigoBarras == null || p.codigoBarras!.isEmpty ? '' : ' · ${p.codigoBarras}'}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onChanged: (marcado) {
                            setState(() {
                              if (marcado == true) {
                                _categoriasMarcadas.clear();
                                _productosMarcados.add(p.id!);
                              } else {
                                _productosMarcados.remove(p.id);
                              }
                            });
                          },
                        ),
                      ),
                  ],
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Categorías (${_categoriasMarcadas.length})',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      if (_categoriasMarcadas.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => setState(_categoriasMarcadas.clear),
                          icon: const Icon(Icons.clear_all, size: 16),
                          label: const Text('Quitar'),
                        ),
                    ],
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: TextField(
                        controller: _buscarCategoria,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: const Icon(Icons.search, size: 18),
                          suffixIcon: textoCategoria.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () =>
                                      setState(_buscarCategoria.clear),
                                ),
                          labelText: 'Buscar categoría',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    if (listaCategorias.isEmpty)
                      ListTile(
                        dense: true,
                        title: Text(
                          ServicioIdioma.t(
                            context,
                            'No hay categorías disponibles.',
                          ),
                        ),
                      )
                    else
                      ...categoriasFiltradas.map(
                        (c) => CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          enabled: _productosMarcados.isEmpty,
                          value: _categoriasMarcadas.contains(c.id),
                          title: Text(
                            c.nombre,
                            style: const TextStyle(fontSize: 13),
                          ),
                          onChanged: (marcado) {
                            setState(() {
                              if (marcado == true) {
                                _productosMarcados.clear();
                                _categoriasMarcadas.add(c.id!);
                              } else {
                                _categoriasMarcadas.remove(c.id);
                              }
                            });
                          },
                        ),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ServicioIdioma.t(context, 'Promoción activa')),
                  value: _activa,
                  onChanged: (v) => setState(() {
                    _activa = v;
                  }),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(ServicioIdioma.t(context, 'Cancelar')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _guardar,
                    child: Text(ServicioIdioma.t(context, 'Guardar')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
