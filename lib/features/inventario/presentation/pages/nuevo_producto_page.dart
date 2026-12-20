import 'package:fiscogest_rd/core/navigation/teclado_global.dart';
// ignore_for_file: avoid_dynamic_calls
import 'package:flutter/material.dart';
import 'package:fiscogest_rd/core/ui/scanner/barcode_scanner_page.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/producto.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/categoria.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/marca.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/unidad_medida.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/producto_providers.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/categoria_providers.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/marca_providers.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/unidad_medida_providers.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/inventario_dinamico_providers.dart';
import 'package:fiscogest_rd/features/impuestos/presentation/providers/impuesto_providers.dart';
import 'package:fiscogest_rd/core/ui/app_colors.dart';
import 'package:fiscogest_rd/core/ui/app_typography.dart';
import 'package:fiscogest_rd/core/ui/app_scaffold.dart';
import 'package:fiscogest_rd/core/ui/app_page.dart';
import 'package:fiscogest_rd/core/ui/app_sizes.dart';
import 'package:fiscogest_rd/core/ui/app_textfield.dart';
import 'package:fiscogest_rd/core/ui/app_dropdown.dart';
import 'package:fiscogest_rd/core/ui/app_button.dart';
import 'package:fiscogest_rd/core/ui/app_action_bar.dart';
import 'package:fiscogest_rd/core/ui/app_layout.dart';
import 'package:fiscogest_rd/core/ui/fisco_gest_notifications.dart';
import 'package:fiscogest_rd/features/configuracion/presentation/providers/configuracion_providers.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';
import 'package:fiscogest_rd/core/fiscal/fiscal_ui_labels.dart';
import 'package:fiscogest_rd/core/auth/sesion_provider.dart';
import 'package:fiscogest_rd/core/auth/permisos_roles.dart';
import 'package:intl/intl.dart';

class NuevoProductoPage extends ConsumerStatefulWidget {
  const NuevoProductoPage({super.key, this.producto});

  final Producto? producto;
  static const String routeName = 'nuevo-producto';

  @override
  ConsumerState<NuevoProductoPage> createState() => _NuevoProductoPageState();
}

class _NuevoProductoPageState extends ConsumerState<NuevoProductoPage> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  bool _skuAutomatico = true;
  bool _actualizandoSkuAutomaticamente = false;
  final _stockCtrl = TextEditingController(text: '0');
  final _stockMinCtrl = TextEditingController(text: '0');

  // Nuevos controladores para precios
  final _precioCompraCtrl = TextEditingController(text: '0.00');
  final _gastosAsocCtrl = TextEditingController(text: '0.00');
  final _margenCtrl = TextEditingController(text: '0.00');
  final _precioVentaCtrl = TextEditingController(text: '0.00');
  final _precioMinCtrl = TextEditingController(text: '0.00');
  final _precioMayCtrl = TextEditingController(text: '0.00');
  final _precioEspCtrl = TextEditingController(text: '0.00');

  int? _catSel;
  int? _impSel;
  int? _marcaSel;
  int? _unidadSel;
  bool _activo = true;
  Producto? _productoEditar;
  bool _esEdicion = false;
  int? _tipoDinamicoSel;
  int? _tipoDinamicoOriginal;
  final Map<int, TextEditingController> _ctrlAtributos = {};
  final Map<int, bool?> _valorBooleano = {};
  final Map<int, String?> _valorOpcion = {};
  final Map<int, String?> _valorFechaIso = {};
  final Map<int, Map<int, String>> _valoresPorTipoDinamico = {};
  bool _cargandoDinamicos = false;
  bool _errorCargaDinamicos = false;
  bool _guardandoProducto = false;

  /// En edición, costos/stock los define Compra (solo lectura).
  bool get _costesSoloLectura => _esEdicion;

  bool get _puedeVerCostos =>
      ref.watch(sesionProvider)?.puede(Permiso.inventarioCostosVer) ?? false;
  bool _precioManual =
      false; // Si el usuario edita precio venta, no recalcular automáticamente

  List<T> _unicosPorId<T>(List<T> elementos, int? Function(T) obtenerId) {
    final vistos = <int>{};
    return elementos.where((elemento) {
      final id = obtenerId(elemento);
      return id != null && vistos.add(id);
    }).toList();
  }

  /// Si [id] no está en [opciones], añade un ítem placeholder para que el dropdown lo muestre.
  List<DropdownMenuItem<int>> _itemsConSeleccion({
    required List<dynamic> opciones,
    required int? Function(dynamic) idOf,
    required String Function(dynamic) nombreOf,
    required int? seleccionado,
  }) {
    final items = <DropdownMenuItem<int>>[
      for (final o in opciones)
        DropdownMenuItem(
          value: idOf(o),
          child: Text(nombreOf(o), style: AppTypography.bodyMedium),
        ),
    ];
    if (seleccionado != null &&
        seleccionado > 0 &&
        items.every((i) => i.value != seleccionado)) {
      items.insert(
        0,
        DropdownMenuItem(
          value: seleccionado,
          child: Text(
            '#$seleccionado (no listada)',
            style: AppTypography.bodyMedium,
          ),
        ),
      );
    }
    return items;
  }

  int? _valorDisponible<T>(
    List<T> elementos,
    int? Function(T) obtenerId,
    int? seleccionado,
  ) {
    if (seleccionado == null) return null;
    return elementos
                .where((elemento) => obtenerId(elemento) == seleccionado)
                .length ==
            1
        ? seleccionado
        : null;
  }

  @override
  void initState() {
    super.initState();
    final args = widget.producto;
    if (args != null) {
      _productoEditar = args;
      _esEdicion = true;
      _cargarDatosProducto(args);
      _skuAutomatico = false;
      _cargandoDinamicos = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _cargarDatosDinamicos(args);
      });
    }
    _skuCtrl.addListener(_alCambiarSkuManualmente);
  }

  void _cargarDatosProducto(Producto p) {
    _nombreCtrl.text = p.nombre;
    _skuCtrl.text = p.codigo;
    _stockCtrl.text = (p.stock ?? 0.0).toStringAsFixed(2);
    _stockMinCtrl.text = (p.stockMinimo ?? 0.0).toStringAsFixed(2);

    // Cargar campos de precios
    _precioCompraCtrl.text = p.precioCompra.toStringAsFixed(2);
    _gastosAsocCtrl.text = p.gastosAsociados.toStringAsFixed(2);
    _margenCtrl.text = (p.margenGanancia ?? 0.0).toStringAsFixed(2);
    _precioVentaCtrl.text = p.precioVenta.toStringAsFixed(2);
    _precioMinCtrl.text = (p.precioMinimo ?? 0.0).toStringAsFixed(2);
    _precioMayCtrl.text = (p.precioMayorista ?? 0.0).toStringAsFixed(2);
    _precioEspCtrl.text = (p.precioEspecial ?? 0.0).toStringAsFixed(2);

    _catSel = p.categoriaId > 0 ? p.categoriaId : null;
    _marcaSel = p.marcaId > 0 ? p.marcaId : null;
    _unidadSel = p.unidadMedidaId > 0 ? p.unidadMedidaId : null;
    debugPrint(
      'EDIT producto id=${p.id} cat=${p.categoriaId} marca=${p.marcaId} uni=${p.unidadMedidaId}',
    );
    _impSel = p.impuestoId;
    _activo = p.activo;
    _precioManual = false;
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _skuCtrl.dispose();
    _stockCtrl.dispose();
    _stockMinCtrl.dispose();
    _precioCompraCtrl.dispose();
    _gastosAsocCtrl.dispose();
    _margenCtrl.dispose();
    _precioVentaCtrl.dispose();
    _precioMinCtrl.dispose();
    _precioMayCtrl.dispose();
    _precioEspCtrl.dispose();
    for (final controller in _ctrlAtributos.values) {
      controller.dispose();
    }
    super.dispose();
  }

  // Cálculo automático
  double _getCostoReal() {
    final compra = double.tryParse(_precioCompraCtrl.text) ?? 0.0;
    final gastos = double.tryParse(_gastosAsocCtrl.text) ?? 0.0;
    return compra + gastos;
  }

  void _recalcularPrecioVenta() {
    if (_precioManual) return; // Si el usuario escribió manualmente, no tocar

    final costo = _getCostoReal();
    final margen = double.tryParse(_margenCtrl.text) ?? 0.0;
    if (costo > 0 && margen > 0) {
      final precio = Producto.calcularPrecioDesdeMargen(costo, margen);
      _precioVentaCtrl.text = precio.toStringAsFixed(2);
    }
  }

  void _marcarPrecioManual() {
    _precioManual = true;
  }

  Future<({String nombre, String? abreviatura})?> _pedirDatosCatalogo({
    required String titulo,
    required String etiqueta,
    bool conAbreviatura = false,
  }) async {
    return showDialog<({String nombre, String? abreviatura})>(
      context: context,
      builder: (dialogContext) => _CatalogoRapidoDialog(
        titulo: titulo,
        etiqueta: etiqueta,
        conAbreviatura: conAbreviatura,
      ),
    );
  }

  Widget _campoConCreacionRapida({
    required Widget campo,
    required String tooltip,
    required VoidCallback onCrear,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: campo),
      const SizedBox(width: 4),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: IconButton.filledTonal(
          tooltip: tooltip,
          onPressed: onCrear,
          icon: const Icon(Icons.add_rounded),
        ),
      ),
    ],
  );

  Future<void> _crearCategoriaRapida() async {
    final datos = await _pedirDatosCatalogo(
      titulo: 'Nueva categoría',
      etiqueta: 'Nombre de la categoría',
    );
    if (datos == null || !mounted) return;
    final actual = ref.read(categoriaControllerProvider).valueOrNull ?? [];
    final existente = actual.where(
      (item) => item.nombre.trim().toLowerCase() == datos.nombre.toLowerCase(),
    );
    if (existente.isNotEmpty) {
      setState(() {
        _catSel = existente.first.id;
      });
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            ServicioIdioma.t(
              context,
              'La categoría ya existía y fue seleccionada',
            ),
          ),
        ),
      );
      return;
    }
    await ref
        .read(categoriaControllerProvider.notifier)
        .guardar(Categoria(nombre: datos.nombre, creadoEn: DateTime.now()));
    if (!mounted) return;
    final estado = ref.read(categoriaControllerProvider);
    final creada = estado.valueOrNull?.where(
      (item) => item.nombre.trim().toLowerCase() == datos.nombre.toLowerCase(),
    );
    if (creada == null || creada.isEmpty) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            '${ServicioIdioma.t(context, 'No se pudo crear la categoría:')} ${estado.error ?? ServicioIdioma.t(context, 'verifica los datos')}',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    setState(() {
      _catSel = creada.first.id;
    });
    FiscoGestNotifications.show(
      SnackBar(
        content: Text(
          ServicioIdioma.t(context, 'Categoría creada y seleccionada'),
        ),
      ),
    );
  }

  Future<void> _crearMarcaRapida() async {
    final datos = await _pedirDatosCatalogo(
      titulo: 'Nueva marca',
      etiqueta: 'Nombre de la marca',
    );
    if (datos == null || !mounted) return;
    final actual = ref.read(marcaControllerProvider).valueOrNull ?? [];
    final existente = actual.where(
      (item) => item.nombre.trim().toLowerCase() == datos.nombre.toLowerCase(),
    );
    if (existente.isNotEmpty) {
      setState(() {
        _marcaSel = existente.first.id;
      });
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            ServicioIdioma.t(context, 'La marca ya existía y fue seleccionada'),
          ),
        ),
      );
      return;
    }
    await ref
        .read(marcaControllerProvider.notifier)
        .guardar(Marca(nombre: datos.nombre, creadoEn: DateTime.now()));
    if (!mounted) return;
    final estado = ref.read(marcaControllerProvider);
    final creada = estado.valueOrNull?.where(
      (item) => item.nombre.trim().toLowerCase() == datos.nombre.toLowerCase(),
    );
    if (creada == null || creada.isEmpty) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            'No se pudo crear la marca: ${estado.error ?? 'verifica los datos'}',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    setState(() {
      _marcaSel = creada.first.id;
    });
    FiscoGestNotifications.show(
      SnackBar(
        content: Text(ServicioIdioma.t(context, 'Marca creada y seleccionada')),
      ),
    );
  }

  Future<void> _crearUnidadRapida() async {
    final datos = await _pedirDatosCatalogo(
      titulo: 'Nueva unidad de medida',
      etiqueta: 'Nombre de la unidad',
      conAbreviatura: true,
    );
    if (datos == null || !mounted) return;
    final actual = ref.read(unidadMedidaControllerProvider).valueOrNull ?? [];
    final existente = actual.where(
      (item) => item.nombre.trim().toLowerCase() == datos.nombre.toLowerCase(),
    );
    if (existente.isNotEmpty) {
      setState(() {
        _unidadSel = existente.first.id;
      });
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            ServicioIdioma.t(
              context,
              'La unidad ya existía y fue seleccionada',
            ),
          ),
        ),
      );
      return;
    }
    await ref
        .read(unidadMedidaControllerProvider.notifier)
        .guardar(
          UnidadMedida(
            nombre: datos.nombre,
            abreviatura: datos.abreviatura,
            creadoEn: DateTime.now(),
          ),
        );
    if (!mounted) return;
    final estado = ref.read(unidadMedidaControllerProvider);
    final creada = estado.valueOrNull?.where(
      (item) => item.nombre.trim().toLowerCase() == datos.nombre.toLowerCase(),
    );
    if (creada == null || creada.isEmpty) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            '${ServicioIdioma.t(context, 'No se pudo crear la unidad:')} ${estado.error ?? ServicioIdioma.t(context, 'verifica los datos')}',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    setState(() {
      _unidadSel = creada.first.id;
    });
    FiscoGestNotifications.show(
      SnackBar(
        content: Text(
          ServicioIdioma.t(context, 'Unidad creada y seleccionada'),
        ),
      ),
    );
  }

  void _alCambiarSkuManualmente() {
    if (!_actualizandoSkuAutomaticamente) {
      _skuAutomatico = false;
    }
  }

  void _actualizarSkuAutomatico() {
    if (!_skuAutomatico || _catSel == null) return;

    final categorias = ref.read(categoriaControllerProvider).valueOrNull ?? [];
    final productos = ref.read(productoControllerProvider).valueOrNull ?? [];

    Categoria? categoria;
    for (final c in categorias) {
      if (c.id == _catSel) {
        categoria = c;
        break;
      }
    }
    if (categoria == null) return;

    // Si la categoría no tiene código, buscar el de su categoría padre.
    var prefijo = categoria.codigo.trim().toUpperCase();
    var padreId = categoria.padreId;
    var intentos = 0;

    while (prefijo.isEmpty && padreId != null && intentos < 20) {
      Categoria? padre;
      for (final c in categorias) {
        if (c.id == padreId) {
          padre = c;
          break;
        }
      }
      if (padre == null) break;
      prefijo = padre.codigo.trim().toUpperCase();
      padreId = padre.padreId;
      intentos++;
    }

    // Respaldo si ninguna categoría de la jerarquía tiene código.
    if (prefijo.isEmpty) prefijo = 'SKU';

    // El siguiente número se calcula con los códigos ya utilizados.
    final patron = RegExp('^${RegExp.escape(prefijo)}-(\\d+)\$');
    var mayor = 0;

    for (final producto in productos) {
      final coincidencia = patron.firstMatch(producto.codigo.trim());
      if (coincidencia != null) {
        final numero = int.tryParse(coincidencia.group(1) ?? '');
        if (numero != null && numero > mayor) mayor = numero;
      }
    }

    final sugerido = '$prefijo-${(mayor + 1).toString().padLeft(4, '0')}';
    _actualizandoSkuAutomaticamente = true;
    _skuCtrl.value = _skuCtrl.value.copyWith(
      text: sugerido,
      selection: TextSelection.collapsed(offset: sugerido.length),
      composing: TextRange.empty,
    );
    _actualizandoSkuAutomaticamente = false;
  }

  Future<void> _cargarDatosDinamicos(Producto producto) async {
    final productoId = producto.id;
    if (productoId == null || productoId <= 0) {
      if (mounted) setState(() => _cargandoDinamicos = false);
      return;
    }
    try {
      final repo = ref.read(valoresAtributosRepositoryProvider);
      final tipoId = await repo.leerTipoProducto(productoId);
      final valores = await repo.leerValores(productoId);
      List<AtributoProductoDinamico> atributos = const [];
      if (tipoId != null) {
        atributos = await ref.read(
          atributosPorTipoControllerProvider(tipoId).future,
        );
      }
      if (!mounted) return;
      if (tipoId != null) _valoresPorTipoDinamico[tipoId] = valores;
      _hidratarAtributos(atributos, valores);
      setState(() {
        _tipoDinamicoOriginal = tipoId;
        _tipoDinamicoSel = tipoId;
        _cargandoDinamicos = false;
        _errorCargaDinamicos = false;
      });
    } catch (error, stackTrace) {
      debugPrint(
        'No se pudieron cargar los atributos del producto: $error\n$stackTrace',
      );
      if (!mounted) return;
      setState(() {
        _cargandoDinamicos = false;
        _errorCargaDinamicos = true;
      });
    }
  }

  void _hidratarAtributos(
    List<AtributoProductoDinamico> atributos,
    Map<int, String> valores,
  ) {
    for (final atributo in atributos) {
      final id = atributo.id;
      if (id == null) continue;
      final valor = valores[id] ?? '';
      switch (atributo.tipoDato) {
        case AtributoProductoDinamico.booleano:
          _valorBooleano[id] = switch (valor.trim().toLowerCase()) {
            '1' || 'true' || 'si' || 'sí' => true,
            '0' || 'false' || 'no' => false,
            _ => null,
          };
          break;
        case AtributoProductoDinamico.opcionesTipo:
          _valorOpcion[id] = valor.isEmpty ? null : valor;
          break;
        case AtributoProductoDinamico.fecha:
          final parsed = DateTime.tryParse(valor);
          if (parsed != null) {
            _valorFechaIso[id] = DateFormat('yyyy-MM-dd').format(parsed);
            _ctrlAtributos[id] = TextEditingController(
              text: DateFormat('dd/MM/yyyy').format(parsed),
            );
          } else {
            _ctrlAtributos[id] = TextEditingController(text: valor);
          }
          break;
        default:
          _ctrlAtributos[id] = TextEditingController(text: valor);
      }
    }
  }

  Future<void> _cambiarTipoDinamico(int? tipoId) async {
    if (_tipoDinamicoSel == tipoId) return;
    final tipoAnterior = _tipoDinamicoSel;
    if (tipoAnterior != null) {
      final atributosAnteriores =
          ref
              .read(atributosPorTipoControllerProvider(tipoAnterior))
              .valueOrNull ??
          const <AtributoProductoDinamico>[];
      _valoresPorTipoDinamico[tipoAnterior] = _valoresAtributos(
        atributosAnteriores,
      );
    }
    for (final controller in _ctrlAtributos.values) {
      controller.dispose();
    }
    setState(() {
      _tipoDinamicoSel = tipoId;
      _ctrlAtributos.clear();
      _valorBooleano.clear();
      _valorOpcion.clear();
      _valorFechaIso.clear();
    });
    if (tipoId == null) return;
    try {
      final atributos = await ref.read(
        atributosPorTipoControllerProvider(tipoId).future,
      );
      if (!mounted || _tipoDinamicoSel != tipoId) return;
      final guardados =
          _valoresPorTipoDinamico[tipoId] ?? const <int, String>{};
      setState(() => _hidratarAtributos(atributos, guardados));
    } catch (error) {
      debugPrint(
        'No se pudieron cargar los atributos del tipo $tipoId: $error',
      );
    }
  }

  Widget _seccionAtributosDinamicos() {
    final tiposAsync = ref.watch(tipoProductoDinamicoControllerProvider);
    if (tiposAsync.isLoading) {
      if (!_esEdicion && _tipoDinamicoSel == null) {
        return const SizedBox.shrink();
      }
      return _seccionCard(
        titulo: 'Tipo y atributos personalizados',
        icono: Icons.tune,
        children: const [
          LinearProgressIndicator(),
          AppLayout.vM,
          Text('Cargando tipos de producto…'),
        ],
      );
    }
    if (tiposAsync.hasError) {
      if (!_esEdicion && _tipoDinamicoSel == null) {
        return const SizedBox.shrink();
      }
      return _seccionCard(
        titulo: 'Tipo y atributos personalizados',
        icono: Icons.tune,
        children: [
          Text(
            _errorCargaDinamicos
                ? 'No se pudieron recuperar los datos personalizados existentes. Reintenta la carga antes de guardar.'
                : 'No se pudieron cargar los tipos. Revisa la conexión local e inténtalo de nuevo.',
            style: AppTypography.bodyMedium.copyWith(color: AppColors.error),
          ),
          TextButton.icon(
            onPressed: () {
              ref.invalidate(tipoProductoDinamicoControllerProvider);
              if (_esEdicion && _productoEditar != null) {
                setState(() {
                  _cargandoDinamicos = true;
                  _errorCargaDinamicos = false;
                });
                _cargarDatosDinamicos(_productoEditar!);
              }
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      );
    }

    final todos = tiposAsync.valueOrNull ?? const <TipoProductoDinamico>[];
    final tiposVisibles = todos
        .where((tipo) => tipo.activo || tipo.id == _tipoDinamicoOriginal)
        .toList();
    if (_tipoDinamicoSel != null &&
        tiposVisibles.every((tipo) => tipo.id != _tipoDinamicoSel)) {
      tiposVisibles.add(
        TipoProductoDinamico(
          id: _tipoDinamicoSel,
          nombre: 'Tipo no disponible',
          clave: 'tipo_no_disponible',
          activo: false,
        ),
      );
    }
    final tipos = tiposVisibles.toList(growable: false);
    if (tipos.isEmpty && _tipoDinamicoSel == null) {
      return const SizedBox.shrink();
    }
    final tipoSeleccionado = tipos
        .where((tipo) => tipo.id == _tipoDinamicoSel)
        .firstOrNull;
    final AsyncValue<List<AtributoProductoDinamico>> atributosAsync =
        _tipoDinamicoSel == null
        ? const AsyncValue<List<AtributoProductoDinamico>>.data([])
        : ref.watch(atributosPorTipoControllerProvider(_tipoDinamicoSel!));
    final atributos = (atributosAsync.valueOrNull ?? const [])
        .where((atributo) => atributo.activo)
        .toList(growable: false);

    return _seccionCard(
      titulo: 'Tipo y atributos personalizados',
      icono: Icons.tune,
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                key: ValueKey<int?>(_tipoDinamicoSel),
                initialValue: _tipoDinamicoSel,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Tipo de producto (opcional)',
                  hintText: 'Selecciona una clasificación',
                ),
                items: [
                  for (final tipo in tipos)
                    DropdownMenuItem<int>(
                      value: tipo.id,
                      enabled: tipo.activo || _tipoDinamicoSel == tipo.id,
                      child: Text(
                        tipo.activo ? tipo.nombre : '${tipo.nombre} (inactivo)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _guardandoProducto ? null : _cambiarTipoDinamico,
              ),
            ),
            if (_tipoDinamicoSel != null) ...[
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Quitar tipo y atributos',
                onPressed: _guardandoProducto
                    ? null
                    : () => _cambiarTipoDinamico(null),
                icon: const Icon(Icons.clear),
              ),
            ],
          ],
        ),
        if (tipoSeleccionado?.activo == false &&
            tipoSeleccionado?.id == _tipoDinamicoOriginal) ...[
          AppLayout.vS,
          Text(
            'Este tipo fue desactivado. Sus datos existentes se conservarán; selecciona otro tipo si deseas cambiar la clasificación.',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (_tipoDinamicoSel != null) ...[
          AppLayout.vM,
          if (atributosAsync.isLoading)
            const LinearProgressIndicator()
          else if (atributosAsync.hasError)
            Text(
              'No se pudieron cargar los campos de este tipo. Reintenta antes de guardar.',
              style: AppTypography.bodyMedium.copyWith(color: AppColors.error),
            )
          else if (atributos.isEmpty)
            Text(
              'Este tipo no tiene atributos activos configurados.',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            )
          else
            for (final atributo in atributos) ...[
              _campoAtributoDinamico(
                atributo,
                editable: tipoSeleccionado?.activo ?? false,
              ),
              AppLayout.vM,
            ],
        ],
      ],
    );
  }

  Widget _campoAtributoDinamico(
    AtributoProductoDinamico atributo, {
    required bool editable,
  }) {
    final id = atributo.id!;
    final etiqueta = '${atributo.nombre}${atributo.requerido ? ' *' : ''}';
    final controller = _ctrlAtributos.putIfAbsent(
      id,
      TextEditingController.new,
    );
    switch (atributo.tipoDato) {
      case AtributoProductoDinamico.booleano:
        return DropdownButtonFormField<bool>(
          key: ValueKey('booleano-$id'),
          initialValue: _valorBooleano[id],
          isExpanded: true,
          decoration: InputDecoration(labelText: etiqueta),
          items: const [
            DropdownMenuItem<bool>(value: true, child: Text('Sí')),
            DropdownMenuItem<bool>(value: false, child: Text('No')),
          ],
          validator: (value) => editable && atributo.requerido && value == null
              ? 'Selecciona Sí o No para "$etiqueta".'
              : null,
          onChanged: !editable || _guardandoProducto
              ? null
              : (value) => setState(() => _valorBooleano[id] = value),
        );
      case AtributoProductoDinamico.opcionesTipo:
        final valorGuardado = _valorOpcion[id];
        final opcionActual = valorGuardado;
        return DropdownButtonFormField<String>(
          key: ValueKey('opciones-$id'),
          initialValue: opcionActual,
          isExpanded: true,
          decoration: InputDecoration(labelText: etiqueta),
          items: [
            if (opcionActual != null &&
                !atributo.opciones.contains(opcionActual))
              DropdownMenuItem<String>(
                value: opcionActual,
                enabled: false,
                child: Text(
                  '$opcionActual (opción anterior)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            for (final opcion in atributo.opciones)
              DropdownMenuItem<String>(
                value: opcion,
                child: Text(opcion, overflow: TextOverflow.ellipsis),
              ),
          ],
          validator: (value) =>
              editable &&
                  atributo.requerido &&
                  (value == null || value.trim().isEmpty)
              ? 'Selecciona una opción para "$etiqueta".'
              : editable && value != null && !atributo.opciones.contains(value)
              ? 'La opción guardada ya no está disponible. Selecciona una opción vigente.'
              : null,
          onChanged: !editable || _guardandoProducto
              ? null
              : (value) => setState(() => _valorOpcion[id] = value),
        );
      case AtributoProductoDinamico.fecha:
        return TextFormField(
          key: ValueKey('fecha-$id'),
          controller: controller,
          readOnly: true,
          decoration: InputDecoration(
            labelText: etiqueta,
            suffixIcon: const Icon(Icons.calendar_today_outlined),
          ),
          validator: (value) =>
              editable &&
                  atributo.requerido &&
                  (_valorFechaIso[id] == null || value?.trim().isEmpty == true)
              ? 'Selecciona una fecha para "$etiqueta".'
              : null,
          onTap: !editable || _guardandoProducto
              ? null
              : () async {
                  final parsed = DateTime.tryParse(_valorFechaIso[id] ?? '');
                  final hoy = DateTime.now();
                  final inicial =
                      parsed != null &&
                          parsed.year >= 1900 &&
                          parsed.year <= 2100
                      ? parsed
                      : hoy;
                  final elegida = await showDatePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2100),
                    initialDate: inicial,
                  );
                  if (elegida == null || !mounted) return;
                  setState(() {
                    _valorFechaIso[id] = DateFormat(
                      'yyyy-MM-dd',
                    ).format(elegida);
                    controller.text = DateFormat('dd/MM/yyyy').format(elegida);
                  });
                },
        );
      case AtributoProductoDinamico.numero:
        return TextFormField(
          key: ValueKey('numero-$id'),
          controller: controller,
          enabled: editable && !_guardandoProducto,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          decoration: InputDecoration(labelText: etiqueta),
          validator: (value) {
            final normalized = (value ?? '').trim().replaceAll(',', '.');
            if (!editable) return null;
            if (atributo.requerido && normalized.isEmpty) {
              return 'Completa "$etiqueta".';
            }
            if (normalized.isNotEmpty) {
              final number = num.tryParse(normalized);
              if (number == null || !number.isFinite) {
                return 'Escribe un número válido.';
              }
            }
            return null;
          },
        );
      default:
        return TextFormField(
          key: ValueKey('texto-$id'),
          controller: controller,
          enabled: editable && !_guardandoProducto,
          maxLength: 2000,
          decoration: InputDecoration(labelText: etiqueta),
          validator: (value) =>
              editable && atributo.requerido && (value?.trim().isEmpty ?? true)
              ? 'Completa "$etiqueta".'
              : null,
        );
    }
  }

  Map<int, String> _valoresAtributos(List<AtributoProductoDinamico> atributos) {
    final valores = <int, String>{};
    for (final atributo in atributos.where((item) => item.activo)) {
      final id = atributo.id!;
      switch (atributo.tipoDato) {
        case AtributoProductoDinamico.booleano:
          final value = _valorBooleano[id];
          valores[id] = value == null
              ? ''
              : value
              ? '1'
              : '0';
          break;
        case AtributoProductoDinamico.opcionesTipo:
          final opcion = _valorOpcion[id];
          valores[id] = atributo.opciones.contains(opcion) ? opcion! : '';
          break;
        case AtributoProductoDinamico.fecha:
          valores[id] = _valorFechaIso[id] ?? '';
          break;
        default:
          final raw = _ctrlAtributos[id]?.text.trim() ?? '';
          valores[id] = atributo.tipoDato == AtributoProductoDinamico.numero
              ? raw.replaceAll(',', '.')
              : raw;
      }
    }
    return valores;
  }

  String? _validarDinamicos() {
    if (_cargandoDinamicos || _errorCargaDinamicos) {
      return 'Espera o reintenta la carga de los datos personalizados antes de guardar.';
    }
    final tipoId = _tipoDinamicoSel;
    if (tipoId == null) return null;
    final tipo =
        (ref.read(tipoProductoDinamicoControllerProvider).valueOrNull ?? [])
            .where((item) => item.id == tipoId)
            .firstOrNull;
    if (tipo == null) return 'El tipo seleccionado ya no está disponible.';
    if (!tipo.activo && tipoId != _tipoDinamicoOriginal) {
      return 'Selecciona un tipo activo para asignarlo al producto.';
    }
    final estado = ref.read(atributosPorTipoControllerProvider(tipoId));
    if (estado.hasError) {
      return 'No se pudieron cargar los campos personalizados. Inténtalo de nuevo.';
    }
    if (!estado.hasValue) {
      return 'Los campos personalizados todavía se están cargando. Inténtalo de nuevo.';
    }
    return null;
  }

  String _mensajeErrorAlGuardar(
    Object error, {
    required bool productoGuardado,
  }) {
    final detalle = error.toString();
    if (detalle.contains('atributo_dinamico_requerido')) {
      return 'Completa todos los atributos obligatorios antes de guardar.';
    }
    if (detalle.contains('numero_invalido')) {
      return 'Uno de los atributos numéricos tiene un valor inválido.';
    }
    if (detalle.contains('fecha_invalida')) {
      return 'Una de las fechas personalizadas no es válida.';
    }
    if (detalle.contains('opcion_invalida')) {
      return 'Una opción seleccionada ya no está disponible. Revisa los campos.';
    }
    if (detalle.contains('texto_demasiado_largo')) {
      return 'Un atributo supera el máximo de 2,000 caracteres.';
    }
    if (detalle.contains('tipo_dinamico_inactivo') ||
        detalle.contains('tipo_producto_dinamico_inactivo')) {
      return 'El tipo seleccionado se desactivó. Elige un tipo activo.';
    }
    if (productoGuardado) {
      return 'El producto quedó guardado, pero no se pudieron guardar sus atributos. Vuelve a guardar para reintentar sin crear otro producto.';
    }
    return 'No se pudo guardar el producto. Verifica los datos e inténtalo otra vez.';
  }

  Future<void> _guardarProducto() async {
    if (_guardandoProducto) return;
    if (!_formKey.currentState!.validate()) return;
    final errorDinamico = _validarDinamicos();
    if (errorDinamico != null) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(errorDinamico),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    final categorias = ref.read(categoriaControllerProvider).valueOrNull ?? [];
    final unidades = ref.read(unidadMedidaControllerProvider).valueOrNull ?? [];
    final marcas = ref.read(marcaControllerProvider).valueOrNull ?? [];
    final categoriaId = _valorDisponible(
      _unicosPorId(categorias, (c) => c.id),
      (c) => c.id,
      _catSel,
    );
    final unidadId = _valorDisponible(
      _unicosPorId(unidades, (u) => u.id),
      (u) => u.id,
      _unidadSel,
    );
    final marcaId = _valorDisponible(
      _unicosPorId(marcas, (m) => m.id),
      (m) => m.id,
      _marcaSel,
    );
    if (categoriaId == null) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(ServicioIdioma.t(context, 'Seleccione una categoría')),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (unidadId == null) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            ServicioIdioma.t(context, 'Seleccione unidad de medida'),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final stockVal = double.tryParse(_stockCtrl.text) ?? 0.0;
    final stockMinVal = double.tryParse(_stockMinCtrl.text) ?? 0.0;
    if (stockVal < 0.0 || stockMinVal < 0.0) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            ServicioIdioma.t(context, 'Las cantidades no pueden ser negativas'),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final precioCompra = double.tryParse(_precioCompraCtrl.text) ?? 0.0;
    final gastosAsoc = double.tryParse(_gastosAsocCtrl.text) ?? 0.0;
    final margen = double.tryParse(_margenCtrl.text);
    final precioVenta = double.tryParse(_precioVentaCtrl.text) ?? 0.0;
    final precioMin = double.tryParse(_precioMinCtrl.text);
    final precioMay = double.tryParse(_precioMayCtrl.text);
    final precioEsp = double.tryParse(_precioEspCtrl.text);

    // Validar precio venta no menor al mínimo
    if (precioMin != null && precioMin > 0 && precioVenta < precioMin) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            '${ServicioIdioma.t(context, 'El precio de venta (')}${formatRd(precioVenta)}) ${ServicioIdioma.t(context, 'no puede ser menor al mínimo')} (${formatRd(precioMin)})',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_skuCtrl.text.trim().isEmpty) {
      _skuAutomatico = true;
      _actualizarSkuAutomatico();
    }

    final sku = _skuCtrl.text.trim().isEmpty
        ? 'SKU-${DateTime.now().millisecondsSinceEpoch}'
        : _skuCtrl.text.trim();

    // Evitar códigos repetidos entre los productos cargados.
    final productosActuales =
        ref.read(productoControllerProvider).valueOrNull ?? [];
    final skuDuplicado = productosActuales.any(
      (p) =>
          p.codigo.trim().toLowerCase() == sku.toLowerCase() &&
          p.id != _productoEditar?.id,
    );

    if (skuDuplicado) {
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            ServicioIdioma.t(
              context,
              'Ese SKU ya está asignado a otro producto.',
            ),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final productoActual = _productoEditar;
    final esActualizacion = productoActual?.id != null;
    final producto = esActualizacion
        ? productoActual!.copyWith(
            codigo: sku,
            nombre: _nombreCtrl.text.trim(),
            precioCompra: precioCompra,
            gastosAsociados: gastosAsoc,
            margenGanancia: margen,
            precioVenta: precioVenta,
            precioMinimo: precioMin,
            precioMayorista: precioMay,
            precioEspecial: precioEsp,
            stock: stockVal,
            stockMinimo: stockMinVal,
            categoriaId: categoriaId,
            marcaId: marcaId ?? 1,
            unidadMedidaId: unidadId,
            impuestoId: _impSel,
            clearImpuesto: _impSel == null,
            activo: _activo,
          )
        : Producto(
            codigo: sku,
            nombre: _nombreCtrl.text.trim(),
            descripcion: null,
            precioCompra: precioCompra,
            gastosAsociados: gastosAsoc,
            precioVenta: precioVenta,
            margenGanancia: margen,
            precioMinimo: precioMin,
            precioMayorista: precioMay,
            precioEspecial: precioEsp,
            stock: stockVal,
            stockMinimo: stockMinVal,
            categoriaId: categoriaId,
            marcaId: marcaId ?? 1,
            unidadMedidaId: unidadId,
            impuestoId: _impSel,
            activo: _activo,
          );

    final tipoId = _tipoDinamicoSel;
    final atributos = tipoId == null
        ? const <AtributoProductoDinamico>[]
        : ref
                  .read(atributosPorTipoControllerProvider(tipoId))
                  .valueOrNull
                  ?.where((atributo) => atributo.activo)
                  .toList(growable: false) ??
              const <AtributoProductoDinamico>[];
    final valores = _valoresAtributos(atributos);
    final tipoSeleccionado =
        (ref.read(tipoProductoDinamicoControllerProvider).valueOrNull ??
                const <TipoProductoDinamico>[])
            .where((tipo) => tipo.id == tipoId)
            .firstOrNull;
    final conservarTipoInactivo =
        tipoId != null &&
        tipoId == _tipoDinamicoOriginal &&
        tipoSeleccionado?.activo == false;

    setState(() => _guardandoProducto = true);
    int? idGuardado;
    try {
      idGuardado = await ref
          .read(productoControllerProvider.notifier)
          .guardar(producto);
      if (idGuardado == null || idGuardado <= 0) {
        throw StateError('producto_id_no_generado');
      }

      // Si la persistencia dinámica falla después de crear el producto, se
      // convierte el formulario en edición para que el reintento no duplique.
      if (!esActualizacion) {
        _productoEditar = producto.copyWith(id: idGuardado);
        _esEdicion = true;
      }

      if (!conservarTipoInactivo) {
        await ref
            .read(valoresAtributosRepositoryProvider)
            .guardarTipoYValores(idGuardado, tipoId, valores);
      }

      if (!mounted) return;
      setState(() => _guardandoProducto = false);
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            ServicioIdioma.t(
              context,
              esActualizacion
                  ? '¡Producto actualizado correctamente!'
                  : '¡Producto registrado correctamente!',
            ),
          ),
        ),
      );
      if (context.canPop()) context.pop();
    } catch (error, stackTrace) {
      debugPrint(
        'Error guardando producto y atributos dinámicos: $error\n$stackTrace',
      );
      if (!mounted) return;
      setState(() => _guardandoProducto = false);
      FiscoGestNotifications.show(
        SnackBar(
          content: Text(
            _mensajeErrorAlGuardar(error, productoGuardado: idGuardado != null),
          ),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  Widget _seccionCard({
    required String titulo,
    required List<Widget> children,
    IconData? icono,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.grey300.withValues(alpha: 0.85)),
      ),
      color: AppColors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icono != null) ...[
                  Icon(
                    icono,
                    size: 20,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    titulo,
                    style: AppTypography.h4,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final costoReal = _getCostoReal();
    final verCostos = _puedeVerCostos;

    return AppScaffold(
      title: _esEdicion ? 'Editar Producto' : 'Registrar Producto',
      body: SafeArea(
        bottom: true,
        child: AppPage(
          maxWidth: AppSizes.formMaxWidth,
          padding: AppLayout.pantallaPadding,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Consumer(
                builder: (ctx, ref, _) {
                  final cats = ref.watch(categoriaControllerProvider);
                  final imps = ref.watch(impuestoControllerProvider);
                  final marcas = ref.watch(marcaControllerProvider);
                  final unids = ref.watch(unidadMedidaControllerProvider);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _seccionCard(
                        titulo: 'Información General',
                        icono: Icons.info_outline,
                        children: [
                          AppTextField(
                            label: 'Nombre del Producto',
                            hint: 'Nombre comercial del producto',
                            controller: _nombreCtrl,
                            prefixIcon: Icons.shopping_bag_outlined,
                          ),
                          AppLayout.vM,
                          ResponsiveRow(
                            child1: AppTextField(
                              label: 'SKU / Código de Barra',
                              hint: 'Código único del producto',
                              controller: _skuCtrl,
                              prefixIcon: Icons.qr_code,
                              suffixIcon: Icons.qr_code_scanner,
                              onSuffixTap: () async {
                                final codigo = await BarcodeScannerPage.abrir(
                                  context,
                                  titulo: 'Escanear código',
                                  subtitulo:
                                      'Centre el código de barras del producto',
                                );
                                if (!mounted || codigo == null) return;
                                _skuAutomatico = false;
                                _skuCtrl.text = codigo.trim();
                              },
                            ),
                            child2: cats.when(
                              data: (lista) {
                                final opciones = _unicosPorId(
                                  lista,
                                  (c) => c.id,
                                );
                                final items = _itemsConSeleccion(
                                  opciones: opciones,
                                  idOf: (c) => c.id as int?,
                                  nombreOf: (c) => c.nombre as String,
                                  seleccionado: _catSel,
                                );
                                return _campoConCreacionRapida(
                                  tooltip: 'Crear categoría',
                                  onCrear: _crearCategoriaRapida,
                                  campo: AppDropdown<int>(
                                    key: ValueKey(
                                      'cat_${_catSel}_${items.length}',
                                    ),
                                    label: 'Categoría',
                                    hint: 'Seleccione categoría',
                                    value:
                                        _catSel != null &&
                                            items.any((i) => i.value == _catSel)
                                        ? _catSel
                                        : null,
                                    items: items,
                                    onChanged: (v) {
                                      setState(() {
                                        _catSel = v;
                                        _actualizarSkuAutomatico();
                                      });
                                    },
                                  ),
                                );
                              },
                              loading: () => const Center(
                                child: CircularProgressIndicator(),
                              ),
                              error: (e, _) => Text(
                                'Error: $e',
                                style: AppTypography.bodyMedium.copyWith(
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                          ),
                          AppLayout.vM,
                          ResponsiveRow(
                            child1: marcas.when(
                              data: (lista) {
                                final opciones = _unicosPorId(
                                  lista,
                                  (m) => m.id,
                                );
                                final items = _itemsConSeleccion(
                                  opciones: opciones,
                                  idOf: (m) => m.id as int?,
                                  nombreOf: (m) => m.nombre as String,
                                  seleccionado: _marcaSel,
                                );
                                return _campoConCreacionRapida(
                                  tooltip: 'Crear marca',
                                  onCrear: _crearMarcaRapida,
                                  campo: AppDropdown<int>(
                                    key: ValueKey(
                                      'marca_${_marcaSel}_${items.length}',
                                    ),
                                    label: 'Marca',
                                    hint: 'Seleccione marca',
                                    value:
                                        _marcaSel != null &&
                                            items.any(
                                              (i) => i.value == _marcaSel,
                                            )
                                        ? _marcaSel
                                        : null,
                                    items: items,
                                    onChanged: (v) => setState(() {
                                      _marcaSel = v;
                                    }),
                                  ),
                                );
                              },
                              loading: () => const Center(
                                child: CircularProgressIndicator(),
                              ),
                              error: (e, _) => Text(
                                'Error: $e',
                                style: AppTypography.bodyMedium.copyWith(
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                            child2: unids.when(
                              data: (lista) {
                                final opciones = _unicosPorId(
                                  lista,
                                  (u) => u.id,
                                );
                                final items = _itemsConSeleccion(
                                  opciones: opciones,
                                  idOf: (u) => u.id as int?,
                                  nombreOf: (u) => u.nombre as String,
                                  seleccionado: _unidadSel,
                                );
                                return _campoConCreacionRapida(
                                  tooltip: 'Crear unidad',
                                  onCrear: _crearUnidadRapida,
                                  campo: AppDropdown<int>(
                                    key: ValueKey(
                                      'uni_${_unidadSel}_${items.length}',
                                    ),
                                    label: 'Unidad de Medida',
                                    hint: 'Seleccione unidad',
                                    value:
                                        _unidadSel != null &&
                                            items.any(
                                              (i) => i.value == _unidadSel,
                                            )
                                        ? _unidadSel
                                        : null,
                                    items: items,
                                    onChanged: (v) => setState(() {
                                      _unidadSel = v;
                                    }),
                                  ),
                                );
                              },
                              loading: () => const Center(
                                child: CircularProgressIndicator(),
                              ),
                              error: (e, _) => Text(
                                'Error: $e',
                                style: AppTypography.bodyMedium.copyWith(
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (!(ref
                                  .watch(configuracionControllerProvider)
                                  .valueOrNull
                                  ?.modoSimplificadoActivo ==
                              true))
                            imps.when(
                              data: (lista) {
                                final activos = _unicosPorId(
                                  lista.where((i) => i.activo).toList(),
                                  (i) => i.id,
                                );
                                return AppDropdown<int?>(
                                  key: ValueKey(
                                    'imp_${_impSel}_${activos.length}',
                                  ),
                                  label:
                                      FiscalUiLabels.impuestoSlashImpuestoLower,
                                  hint: 'Automático (categoría o default)',
                                  value:
                                      _impSel == null ||
                                          activos
                                                  .where((i) => i.id == _impSel)
                                                  .length ==
                                              1
                                      ? _impSel
                                      : null,
                                  items: [
                                    const DropdownMenuItem<int?>(
                                      value: null,
                                      child: Text(
                                        'Automático (categoría / default)',
                                      ),
                                    ),
                                    ...activos.map(
                                      (i) => DropdownMenuItem<int?>(
                                        value: i.id,
                                        child: Text(
                                          '${i.nombre} (${i.porcentaje.toStringAsFixed(i.porcentaje == i.porcentaje.roundToDouble() ? 0 : 2)}%)',
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (v) => setState(() {
                                    _impSel = v;
                                  }),
                                );
                              },
                              loading: () => const Center(
                                child: CircularProgressIndicator(),
                              ),
                              error: (e, _) => Text('Error impuestos: $e'),
                            ),
                        ],
                      ),
                      _seccionCard(
                        titulo: 'Costos y Precios',
                        icono: Icons.attach_money,
                        children: [
                          ResponsiveRow(
                            child1: verCostos
                                ? AppTextField(
                                    label: 'Costo de Compra',
                                    controller: _precioCompraCtrl,
                                    enabled: !_costesSoloLectura,
                                    prefixIcon: Icons.shopping_cart,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d+\.?\d{0,2}'),
                                      ),
                                    ],
                                    onChanged: (_) => setState(() {
                                      _recalcularPrecioVenta();
                                    }),
                                  )
                                : const SizedBox.shrink(),
                            child2: verCostos
                                ? AppTextField(
                                    label: 'Gastos Asociados',
                                    controller: _gastosAsocCtrl,
                                    enabled: !_costesSoloLectura,
                                    prefixIcon: Icons.receipt_long,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d+\.?\d{0,2}'),
                                      ),
                                    ],
                                    onChanged: (_) => setState(() {
                                      _recalcularPrecioVenta();
                                    }),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          AppLayout.vM,

                          // Costo Real calculado
                          if (verCostos)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Costo Real Total:',
                                    style: AppTypography.labelMedium.copyWith(
                                      color: Colors.blue.shade800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatRd(costoReal),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '(Compra + Gastos = Base para margen)',
                                    style: AppTypography.bodySmall.copyWith(
                                      color: Colors.blue.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          AppLayout.vM,

                          ResponsiveRow(
                            child1: verCostos
                                ? AppTextField(
                                    label: 'Margen de Ganancia %',
                                    controller: _margenCtrl,
                                    prefixIcon: Icons.percent,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d+\.?\d{0,2}'),
                                      ),
                                    ],
                                    onChanged: (_) => setState(() {
                                      _recalcularPrecioVenta();
                                    }),
                                  )
                                : const SizedBox.shrink(),
                            child2: AppTextField(
                              label: 'Precio de Venta',
                              controller: _precioVentaCtrl,
                              prefixIcon: Icons.attach_money,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}'),
                                ),
                              ],
                              onChanged: (_) =>
                                  _marcarPrecioManual(), // Si edita, dejar de recalcular
                            ),
                          ),
                          AppLayout.vS,
                          if (!_precioManual && costoReal > 0)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '💡 Precio sugerido calculado automáticamente',
                                style: AppTypography.bodySmall.copyWith(
                                  color: Colors.green.shade700,
                                ),
                              ),
                            ),
                          if (_precioManual)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '✏️ Precio establecido manualmente — ya no se recalcula',
                                style: AppTypography.bodySmall.copyWith(
                                  color: Colors.orange.shade700,
                                ),
                              ),
                            ),
                          AppLayout.vS,

                          ResponsiveRow(
                            child1: AppTextField(
                              label: 'Precio Mínimo',
                              controller: _precioMinCtrl,
                              prefixIcon: Icons.trending_down,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}'),
                                ),
                              ],
                            ),
                            child2: AppTextField(
                              label: 'Precio Mayorista',
                              controller: _precioMayCtrl,
                              prefixIcon: Icons.people,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}'),
                                ),
                              ],
                            ),
                          ),
                          AppLayout.vM,

                          AppTextField(
                            label: 'Precio Especial / Oferta',
                            controller: _precioEspCtrl,
                            prefixIcon: Icons.local_offer,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d+\.?\d{0,2}'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      _seccionCard(
                        titulo: 'Inventario',
                        icono: Icons.inventory_2_outlined,
                        children: [
                          ResponsiveRow(
                            child1: AppTextField(
                              label: 'Existencia Actual',
                              controller: _stockCtrl,
                              enabled: !_costesSoloLectura,
                              prefixIcon: Icons.format_list_numbered,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}'),
                                ),
                              ],
                            ),
                            child2: AppTextField(
                              label: 'Stock Mínimo (Alerta)',
                              controller: _stockMinCtrl,
                              prefixIcon: Icons.warning_amber_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      _seccionAtributosDinamicos(),
                      _seccionCard(
                        titulo: 'Estado',
                        icono: Icons.toggle_on_outlined,
                        children: [
                          Text(
                            'Producto Activo para la Venta',
                            style: AppTypography.labelLarge.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Switch(
                              value: _activo,
                              activeThumbColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              onChanged: (v) => setState(() {
                                _activo = v;
                              }),
                            ),
                          ),
                        ],
                      ),
                      AppLayout.vL,

                      AppActionBar(
                        actions: [
                          AppButton(
                            text: 'Cancelar',
                            icon: Icons.close,
                            onPressed: _guardandoProducto
                                ? null
                                : () => context.pop(),
                          ),
                          AppButton(
                            text: _guardandoProducto
                                ? 'Guardando…'
                                : _esEdicion
                                ? 'Actualizar'
                                : 'Guardar',
                            icon: Icons.check_circle_outline,
                            onPressed: _guardarProducto,
                            isLoading: _guardandoProducto,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Diálogo que posee sus TextEditingController (evita dispose prematuro).
class _CatalogoRapidoDialog extends StatefulWidget {
  const _CatalogoRapidoDialog({
    required this.titulo,
    required this.etiqueta,
    this.conAbreviatura = false,
  });

  final String titulo;
  final String etiqueta;
  final bool conAbreviatura;

  @override
  State<_CatalogoRapidoDialog> createState() => _CatalogoRapidoDialogState();
}

class _CatalogoRapidoDialogState extends State<_CatalogoRapidoDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _abreviaturaCtrl = TextEditingController();

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _abreviaturaCtrl.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, (
      nombre: _nombreCtrl.text.trim(),
      abreviatura:
          widget.conAbreviatura && _abreviaturaCtrl.text.trim().isNotEmpty
          ? _abreviaturaCtrl.text.trim()
          : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nombreCtrl,
              autofocus: autofocusEntradaEscritorio,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: widget.etiqueta,
                border: const OutlineInputBorder(),
                counterText: '',
              ),
              validator: (value) {
                final nombre = value?.trim() ?? '';
                if (nombre.isEmpty) return 'Escribe un nombre';
                if (nombre.length > 60) return 'Máximo 60 caracteres';
                return null;
              },
              onFieldSubmitted: (_) => _confirmar(),
            ),
            if (widget.conAbreviatura) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _abreviaturaCtrl,
                maxLength: 12,
                decoration: InputDecoration(
                  labelText: ServicioIdioma.t(
                    context,
                    'Abreviatura (opcional)',
                  ),
                  border: const OutlineInputBorder(),
                  counterText: '',
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ServicioIdioma.t(context, 'Cancelar')),
        ),
        FilledButton(
          onPressed: _confirmar,
          child: Text(ServicioIdioma.t(context, 'Crear y seleccionar')),
        ),
      ],
    );
  }
}
