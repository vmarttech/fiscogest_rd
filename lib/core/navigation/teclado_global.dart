import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// En móvil el usuario decide cuándo abrir el teclado al tocar un campo.
bool get autofocusEntradaEscritorio =>
    defaultTargetPlatform != TargetPlatform.android &&
    defaultTargetPlatform != TargetPlatform.iOS &&
    defaultTargetPlatform != TargetPlatform.fuchsia;

/// Gestiona el primer retroceso de Android antes de que llegue al navegador.
class TecladoGlobal with WidgetsBindingObserver {
  bool _estabaVisible = false;

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _visible => WidgetsBinding.instance.platformDispatcher.views.any(
    (view) => view.viewInsets.bottom > 0,
  );

  void iniciar() {
    if (!_android) return;
    _estabaVisible = _visible;
    WidgetsBinding.instance.addObserver(this);
  }

  void detener() {
    if (_android) WidgetsBinding.instance.removeObserver(this);
  }

  @override
  Future<bool> didPopRoute() async {
    if (!_android || !_visible) return false;
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
    return true;
  }

  @override
  void didChangeMetrics() {
    final visible = _visible;
    // Android también puede ocultar el teclado sin enviar un retroceso a Flutter.
    if (_estabaVisible && !visible) {
      final focus = FocusManager.instance.primaryFocus;
      final context = focus?.context;
      if (context?.findAncestorStateOfType<EditableTextState>() != null) {
        scheduleMicrotask(() {
          if (!_visible && FocusManager.instance.primaryFocus == focus) {
            focus?.unfocus();
          }
        });
      }
    }
    _estabaVisible = visible;
  }
}

/// Extiende el cierre al tocar fuera a campos normales y numéricos.
class ToquesFueraDelTeclado extends StatelessWidget {
  const ToquesFueraDelTeclado({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: <Type, Action<Intent>>{
      EditableTextTapOutsideIntent:
          CallbackAction<EditableTextTapOutsideIntent>(
            onInvoke: (intent) {
              intent.focusNode.unfocus();
              return null;
            },
          ),
    },
    child: child,
  );
}
