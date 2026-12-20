import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Consume el retroceso mientras el teclado del sistema está visible.
bool ocultarTecladoSiVisible(BuildContext context) {
  if (MediaQuery.viewInsetsOf(context).bottom <= 0) return false;
  FocusManager.instance.primaryFocus?.unfocus();
  unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
  return true;
}

class TecladoAntesDeRetroceder extends StatelessWidget {
  const TecladoAntesDeRetroceder({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final visible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope<void>(
      canPop: !visible,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && visible) ocultarTecladoSiVisible(context);
      },
      child: child,
    );
  }
}

/// Aplica el comportamiento a la ruta modal que contiene el formulario.
WidgetBuilder protegerBuilderTeclado(WidgetBuilder builder) =>
    (context) => TecladoAntesDeRetroceder(child: Builder(builder: builder));
