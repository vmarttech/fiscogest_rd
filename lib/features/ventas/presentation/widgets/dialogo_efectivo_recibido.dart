import 'package:fiscogest_rd/core/navigation/teclado_global.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';

/// Captura el efectivo entregado antes de confirmar una venta.
class DialogoEfectivoRecibido extends StatefulWidget {
  const DialogoEfectivoRecibido({super.key, required this.total});

  final double total;

  @override
  State<DialogoEfectivoRecibido> createState() =>
      _DialogoEfectivoRecibidoState();
}

class _DialogoEfectivoRecibidoState extends State<DialogoEfectivoRecibido> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final texto = widget.total.toStringAsFixed(2);
    _controller = TextEditingController.fromValue(
      TextEditingValue(
        text: texto,
        selection: TextSelection(baseOffset: 0, extentOffset: texto.length),
      ),
    );
  }

  double? get _recibido {
    final texto = _controller.text.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d{1,9}(\.\d{0,2})?$').hasMatch(texto)) return null;
    return double.tryParse(texto);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recibido = _recibido;
    final suficiente =
        recibido != null &&
        (recibido * 100).round() >= (widget.total * 100).round();
    final cambio = suficiente
        ? (recibido - widget.total).clamp(0.0, double.infinity)
        : 0.0;
    final color = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Pago en efectivo'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Total a cobrar  ${formatRd(widget.total)}'),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: autofocusEntradaEscritorio,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Efectivo recibido',
                prefixText: 'RD\$ ',
                border: const OutlineInputBorder(),
                errorText: suficiente
                    ? null
                    : 'El efectivo debe cubrir el total',
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Cambio a devolver  ${formatRd(cambio.toDouble())}',
                style: TextStyle(
                  color: color.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: suficiente ? () => Navigator.pop(context, recibido) : null,
          child: const Text('Confirmar pago'),
        ),
      ],
    );
  }
}
