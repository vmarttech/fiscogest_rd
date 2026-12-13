import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Hace que el primer retroceso del sistema oculte el teclado sin cerrar
/// el diálogo que contiene los campos de texto.
class DialogoConRetrocesoDeTeclado extends StatelessWidget {
  const DialogoConRetrocesoDeTeclado({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        final tecladoVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
        return PopScope<void>(
          canPop: !tecladoVisible,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || !tecladoVisible) return;
            FocusManager.instance.primaryFocus?.unfocus();
            unawaited(
              SystemChannels.textInput.invokeMethod<void>('TextInput.hide'),
            );
          },
          child: child,
        );
      },
    );
  }
}
