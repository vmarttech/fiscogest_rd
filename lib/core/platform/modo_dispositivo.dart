import 'package:flutter/foundation.dart';

/// El modo simplificado se aplica únicamente en Android e iOS.
bool modoSimplificadoEnDispositivo(bool configurado) {
  final plataforma = defaultTargetPlatform;
  return configurado &&
      (plataforma == TargetPlatform.android || plataforma == TargetPlatform.iOS);
}
