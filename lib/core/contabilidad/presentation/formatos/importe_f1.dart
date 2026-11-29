// F1 · Importes en centavos enteros (plano §5: ningun double en el dinero
// guardado). La UI captura pesos como texto y los convierte a centavos aqui.
class ImporteF1 {
  const ImporteF1._();

  // Convierte "1,25" / "1234.5" a centavos enteros, sin punto flotante.
  static int desdePesos(String texto) {
    final limpio = texto.trim().replaceAll(',', '.');
    final coincidencia = RegExp(r'-?\d+(?:\.\d+)?').firstMatch(limpio);
    if (coincidencia == null) {
      return 0;
    }
    var crudo = coincidencia.group(0)!;
    final negativo = crudo.startsWith('-');
    crudo = crudo.replaceAll('-', '');
    final partes = crudo.split('.');
    final enteros = int.tryParse(partes[0]) ?? 0;
    var decimales = partes.length > 1 ? partes[1] : '';
    decimales = decimales.padRight(2, '0').substring(0, 2);
    final resto = int.tryParse(decimales) ?? 0;
    final total = enteros * 100 + resto;
    return negativo ? -total : total;
  }

  // Convierte centavos a texto con separador de miles y dos decimales.
  static String aPesos(int centavos) {
    final negativo = centavos < 0;
    final valor = centavos.abs();
    final enteros = valor ~/ 100;
    final centenas = valor % 100;
    final conSeparador = enteros.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => ',',
        );
    final signo = negativo ? '-' : '';
    return '$signo$conSeparador.${centenas.toString().padLeft(2, '0')}';
  }
}
