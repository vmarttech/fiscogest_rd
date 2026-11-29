/// F1 · Reglas puras de periodos fiscales (plano §6 R4, R6, R7).
///
/// La pantalla de administracion de periodos (settings/periods_screen) y el
/// asistente de asientos consultan estas reglas sin mezclar logica contable
/// en la UI. Sin Flutter ni Drift.
enum EstadoPeriodoF1 { abierto, cerrado, bloqueado }

class ReglasPeriodoF1 {
  const ReglasPeriodoF1();

  /// R4: una fecha solo admite asientos en periodo abierto. El periodo cerrado
  /// solo deja pasar correcciones con autorizacion senior (reversa P8); el
  /// bloqueado no admite ningun movimiento.
  bool admiteAsiento(
    EstadoPeriodoF1 estado, {
    bool autorizadoPorSenior = false,
  }) {
    switch (estado) {
      case EstadoPeriodoF1.abierto:
        return true;
      case EstadoPeriodoF1.cerrado:
        return autorizadoPorSenior;
      case EstadoPeriodoF1.bloqueado:
        return false;
    }
  }

  /// R6: numeracion continua por ejercicio, sin huecos.
  int proximoNumeroContable(int ultimoNumeroContabilizado) =>
      ultimoNumeroContabilizado + 1;

  /// Clave ARB del bloqueo para que la presentacion traduzca el estado.
  String claveEstado(EstadoPeriodoF1 estado) {
    switch (estado) {
      case EstadoPeriodoF1.abierto:
        return 'acct_period_open';
      case EstadoPeriodoF1.cerrado:
        return 'acct_error_period_closed';
      case EstadoPeriodoF1.bloqueado:
        return 'acct_period_locked';
    }
  }
}
