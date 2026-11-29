// F1 · Barril de providers del nucleo contable. Las pantallas solo
// escuchan; las reglas contables viven en el dominio, aqui no hay logica.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fiscogest_rd/core/contabilidad/presentation/providers/apertura_f1_provider.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/providers/cajas_f1_provider.dart';
import 'package:fiscogest_rd/core/contabilidad/presentation/providers/periodos_f1_provider.dart';

final periodosF1Provider =
    ChangeNotifierProvider<PeriodosF1Provider>((ref) => PeriodosF1Provider());

final cajasF1Provider =
    ChangeNotifierProvider<CajasF1Provider>((ref) => CajasF1Provider());

final aperturaF1Provider =
    ChangeNotifierProvider<AperturaF1Provider>((ref) => AperturaF1Provider());
