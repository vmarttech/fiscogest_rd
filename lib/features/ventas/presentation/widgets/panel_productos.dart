import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/ui/app_spacing.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/producto.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/producto_providers.dart';
import 'package:fiscogest_rd/core/ui/scanner/barcode_scanner_page.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

typedef AgregarProductoCallback =
    Future<void> Function(Producto producto, double cantidad);

class PanelProductos extends ConsumerStatefulWidget {
  const PanelProductos({
    super.key,
    required this.alAgregar,
    this.compact = false,
  });

  final AgregarProductoCallback alAgregar;

  /// Modo banda superior: el campo queda arriba y los resultados flotan.
  final bool compact;

  @override
  ConsumerState<PanelProductos> createState() => _PanelProductosState();
}

class _PanelProductosState extends ConsumerState<PanelProductos> {
  final TextEditingController _buscador = TextEditingController();
  final FocusNode _focusBuscador = FocusNode(debugLabel: 'buscador-productos');
  List<Producto> _resultados = [];
  String _ultimoTexto = '';
  String _modoBusqueda = 'scan';
  final LayerLink _linkBuscador = LayerLink();
  OverlayEntry? _resultadosOverlay;

  void _ocultarTecladoBusqueda() {
    _focusBuscador.unfocus();
  }

  void _cerrarOverlayBusqueda() {
    _resultadosOverlay?.remove();
    _resultadosOverlay = null;
  }

  void _actualizarOverlayBusqueda() {
    if (!mounted || !widget.compact) {
      _cerrarOverlayBusqueda();
      return;
    }

    final mostrar = _buscador.text.trim().isNotEmpty && _resultados.isNotEmpty;
    if (!mostrar) {
      _cerrarOverlayBusqueda();
      return;
    }

    if (_resultadosOverlay == null) {
      final entry = OverlayEntry(builder: _construirOverlayResultados);
      _resultadosOverlay = entry;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final overlay = Overlay.maybeOf(context);
        if (overlay == null || _resultadosOverlay != entry) return;
        if (!entry.mounted) overlay.insert(entry);
      });
    } else {
      _resultadosOverlay!.markNeedsBuild();
    }
  }

  Widget _construirOverlayResultados(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Align(
      alignment: AlignmentDirectional.topStart,
      widthFactor: 1,
      heightFactor: 1,
      child: CompositedTransformFollower(
        link: _linkBuscador,
        targetAnchor: Alignment.bottomLeft,
        followerAnchor: Alignment.topLeft,
        offset: const Offset(0, 6),
        showWhenUnlinked: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints.tightFor(width: 380),
          child: Material(
            elevation: 8,
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colors.outlineVariant),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints.loose(const Size(380, 220)),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: _resultados.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, indent: 12, endIndent: 12),
                itemBuilder: (context, i) {
                  final prod = _resultados[i];
                  final codigoEtiqueta = prod.codigo.trim().isEmpty
                      ? 'SN'
                      : prod.codigo.trim();

                  return ListTile(
                    dense: false,
                    visualDensity: const VisualDensity(vertical: -1),
                    onTap: () => _agregarProducto(prod),
                    leading: const Icon(Icons.inventory_2_outlined, size: 20),
                    title: Text(
                      prod.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      '$codigoEtiqueta · ${formatRd(prod.precioVenta)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    trailing: Icon(
                      Icons.add_circle_outline,
                      size: 20,
                      color: colors.primary,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _cerrarOverlayBusqueda();
    _buscador.dispose();
    _focusBuscador.dispose();
    super.dispose();
  }

  void _buscar(String texto) {
    final limpio = texto.trim().toLowerCase();
    if (limpio == _ultimoTexto) return;
    _ultimoTexto = limpio;
    final todos = ref.read(productoControllerProvider);
    final resultados = todos.maybeWhen(
      data: (lista) {
        if (limpio.isEmpty) return <Producto>[];
        return lista.where((p) {
          if (!p.activo) return false;
          final nombre = p.nombre.toLowerCase();
          final codigo = p.codigo.toLowerCase();
          final barras = (p.codigoBarras ?? '').toLowerCase();
          return nombre.contains(limpio) ||
              codigo.contains(limpio) ||
              (barras.isNotEmpty && barras.contains(limpio));
        }).toList();
      },
      orElse: () => <Producto>[],
    );
    setState(() {
      _resultados = resultados;
    });
    _actualizarOverlayBusqueda();
  }

  Future<void> _agregarProducto(Producto prod) async {
    _cerrarOverlayBusqueda();
    _ocultarTecladoBusqueda();
    await widget.alAgregar(prod, 1);

    if (!mounted) return;
    setState(() {
      _resultados = [];
    });
    _ultimoTexto = '';
    _buscador.clear();
    _actualizarOverlayBusqueda();
  }

  Future<void> _escanearCodigoBarras() async {
    _ocultarTecladoBusqueda();
    final codigo = await BarcodeScannerPage.abrir(
      context,
      titulo: 'Escanear producto',
    );
    if (!mounted || codigo == null) return;
    final limpio = codigo.trim();
    if (limpio.isEmpty) return;
    _buscador.text = limpio;
    _buscador.selection = TextSelection.collapsed(offset: limpio.length);
    _buscar(limpio);
    final todos = ref.read(productoControllerProvider);
    final match = todos.maybeWhen(
      data: (lista) {
        final q = limpio.toLowerCase();
        for (final prod in lista) {
          if (!prod.activo) continue;
          if (prod.codigo.toLowerCase() == q) return prod;
          final b = (prod.codigoBarras ?? '').toLowerCase();
          if (b.isNotEmpty && b == q) return prod;
        }
        if (_resultados.length == 1) return _resultados.first;
        return null;
      },
      orElse: () => null,
    );
    if (match != null && mounted) {
      await _agregarProducto(match);
    }
  }

  Widget _buildModosBusqueda(ColorScheme colors) {
    Widget boton({
      required IconData icon,
      required String etiqueta,
      required String modo,
      required bool destacado,
    }) {
      final activo = _modoBusqueda == modo;
      final label = Text(
        etiqueta,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: destacado
              ? colors.onPrimary
              : (activo ? colors.primary : colors.onSurfaceVariant),
        ),
      );
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.only(right: 6),
          child: destacado
              ? FilledButton.icon(
                  onPressed: () {
                    setState(() => _modoBusqueda = modo);
                    _escanearCodigoBarras();
                  },
                  icon: Icon(icon, size: 14, color: colors.onPrimary),
                  label: label,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    minimumSize: const Size(0, 38),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                )
              : OutlinedButton.icon(
                  onPressed: () {
                    setState(() => _modoBusqueda = modo);
                    if (modo == 'producto') {
                      _focusBuscador.requestFocus();
                    } else if (modo == 'ticket') {
                      _buscador.clear();
                      _buscar('');
                      _focusBuscador.unfocus();
                    }
                  },
                  icon: Icon(
                    icon,
                    size: 14,
                    color: activo ? colors.primary : colors.onSurfaceVariant,
                  ),
                  label: label,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    minimumSize: const Size(0, 38),
                    side: BorderSide(
                      color: activo ? colors.primary : colors.outlineVariant,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
        ),
      );
    }

    return Row(
      children: [
        boton(
          icon: Icons.receipt_long_outlined,
          etiqueta: 'Ticket',
          modo: 'ticket',
          destacado: false,
        ),
        boton(
          icon: Icons.inventory_2_outlined,
          etiqueta: 'Producto',
          modo: 'producto',
          destacado: false,
        ),
        boton(
          icon: Icons.qr_code_scanner,
          etiqueta: 'Escáner',
          modo: 'scan',
          destacado: true,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final productosAsync = ref.watch(productoControllerProvider);

    if (widget.compact) {
      final colors = Theme.of(context).colorScheme;

      return CompositedTransformTarget(
        link: _linkBuscador,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildModosBusqueda(colors),
            const SizedBox(height: 8),
            TextField(
          controller: _buscador,
          focusNode: _focusBuscador,
          onTapOutside: (_) => _ocultarTecladoBusqueda(),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Nombre, código o barras',
            prefixIcon: const Icon(Icons.search, size: 18),
            suffixIcon: IconButton(
              tooltip: 'Escanear código de barras',
              icon: const Icon(Icons.qr_code_scanner, size: 18),
              onPressed: _escanearCodigoBarras,
            ),
            filled: true,
            fillColor: colors.surface,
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
              horizontal: 12,
              vertical: 11,
            ),
          ),
          onChanged: _buscar,
          onSubmitted: (valor) {
            _ocultarTecladoBusqueda();
            _buscar(valor);
            _actualizarOverlayBusqueda();
            if (_resultados.length == 1) {
              _agregarProducto(_resultados.first);
            }
          },
            ),
            ],
          ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _buscador,
          focusNode: _focusBuscador,
          onTapOutside: (_) => _ocultarTecladoBusqueda(),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Nombre, código o barras',
            hintStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF94A3B8),
            ),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Escanear código de barras',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: _escanearCodigoBarras,
            ),
            border: const OutlineInputBorder(),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
          ),
          onChanged: _buscar,
          onSubmitted: (v) {
            _ocultarTecladoBusqueda();
            _buscar(v);
            // Si hay un único match por código/barras, agregar directo
            if (_resultados.length == 1) {
              _agregarProducto(_resultados.first);
            }
          },
        ),
        const SizedBox(height: AppSpacing.s),
        productosAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text(
            'Error al cargar productos: $e',
            style: const TextStyle(color: AppColors.error),
          ),
          data: (_) {
            final lista = _resultados;
            if (_buscador.text.trim().isEmpty) {
              return Text(
                ServicioIdioma.t(
                  context,
                  'Escriba o escanee el código de barras del producto',
                ),
                style: AppTypography.bodySmall,
              );
            }
            if (lista.isEmpty) {
              return Text(
                ServicioIdioma.t(context, 'No se encontraron productos'),
                style: AppTypography.bodySmall,
              );
            }
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.builder(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                itemCount: lista.length,
                itemBuilder: (context, i) {
                  final prod = lista[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: ListTile(
                      onTap: () => _agregarProducto(prod),
                      title: Text(prod.nombre),
                      subtitle: Text(
                        '${prod.codigo.trim().isNotEmpty ? '[${prod.codigo}] · ' : ''}'
                        'Precio: ${formatRd(prod.precioVenta)}'
                        '${prod.stock != null ? ' • Stock: ${prod.stock}' : ''}',
                        style: AppTypography.bodySmall,
                      ),
                      trailing: ElevatedButton(
                        onPressed: () => _agregarProducto(prod),
                        child: Text(ServicioIdioma.t(context, 'Agregar')),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}
