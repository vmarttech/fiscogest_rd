// F1 · Textos de presentacion centralizados por clave ARB (plano §10).
// El dominio emite claves acct_*; aqui solo se traducen para la UI. Cuando
// el proyecto genere AppLocalizations con gen-l10n, estas mismas claves se
// copian a app_es.arb / app_en.arb sin cambiar la UI.
import 'package:flutter/widgets.dart';

class AcctF1Strings {
  const AcctF1Strings._();

  static const Map<String, String> es = <String, String>{
    'acct_f1_periods_title': 'Períodos fiscales',
    'acct_f1_period_open': 'Abierto',
    'acct_f1_period_closed': 'Cerrado',
    'acct_f1_period_locked': 'Bloqueado',
    'acct_f1_period_close': 'Cerrar período',
    'acct_f1_period_reopen': 'Reabrir',
    'acct_f1_period_lock': 'Bloquear',
    'acct_f1_period_motivo': 'Motivo del cierre',
    'acct_f1_period_firma': 'Usuario que firma',
    'acct_f1_period_next': 'Próximo número de asiento',
    'acct_f1_cajas_title': 'Cajas y bancos',
    'acct_f1_caja_name': 'Nombre de caja',
    'acct_f1_caja_type': 'Tipo',
    'acct_f1_caja_efectivo': 'Efectivo',
    'acct_f1_caja_banco': 'Banco',
    'acct_f1_caja_account': 'Cuenta del plan (código)',
    'acct_f1_caja_opening': 'Saldo inicial (RD\$)',
    'acct_f1_caja_add': 'Nueva caja',
    'acct_f1_caja_cash_total': 'Efectivo disponible',
    'acct_f1_caja_bank_total': 'Bancos disponibles',
    'acct_f1_currency': 'RD\$',
    'acct_f1_ap_title': 'Saldo de apertura',
    'acct_f1_ap_date': 'Fecha de apertura (YYYY-MM-DD)',
    'acct_f1_ap_concept': 'Concepto',
    'acct_f1_ap_account': 'Cuenta (código)',
    'acct_f1_ap_debit': 'Debe',
    'acct_f1_ap_credit': 'Haber',
    'acct_f1_ap_amount': 'Monto (RD\$)',
    'acct_f1_ap_add': 'Agregar línea',
    'acct_f1_ap_total_debit': 'Total debe',
    'acct_f1_ap_total_credit': 'Total haber',
    'acct_f1_ap_generate': 'Generar asiento de apertura',
    'acct_f1_ap_ok': 'Apertura válida: debe = haber',
    'acct_f1_ap_saved': 'Borrador de apertura guardado localmente',
    'acct_f1_common_cancel': 'Cancelar',
    'acct_f1_common_save': 'Guardar',
    'acct_f1_common_confirm': 'Confirmar',
    'acct_f1_common_loading': 'Cargando…',
    'acct_f1_error_required': 'El nombre es obligatorio',
    'acct_f1_error_account': 'Indique el código de la cuenta del plan',
    'acct_f1_error_negative': 'El saldo inicial no puede ser negativo',
    'acct_error_unbalanced': 'El asiento no cuadra (debe distinto a haber)',
    'acct_error_missing_line': 'La línea no tiene cuenta o monto válido',
    'acct_error_period_closed': 'El período está cerrado y no admite asientos',
  };

  static const Map<String, String> en = <String, String>{
    'acct_f1_periods_title': 'Fiscal periods',
    'acct_f1_period_open': 'Open',
    'acct_f1_period_closed': 'Closed',
    'acct_f1_period_locked': 'Locked',
    'acct_f1_period_close': 'Close period',
    'acct_f1_period_reopen': 'Reopen',
    'acct_f1_period_lock': 'Lock',
    'acct_f1_period_motivo': 'Close reason',
    'acct_f1_period_firma': 'Signing user',
    'acct_f1_period_next': 'Next entry number',
    'acct_f1_cajas_title': 'Cash boxes and banks',
    'acct_f1_caja_name': 'Box name',
    'acct_f1_caja_type': 'Type',
    'acct_f1_caja_efectivo': 'Cash',
    'acct_f1_caja_banco': 'Bank',
    'acct_f1_caja_account': 'Chart account (code)',
    'acct_f1_caja_opening': 'Opening balance (RD\$)',
    'acct_f1_caja_add': 'New box',
    'acct_f1_caja_cash_total': 'Cash available',
    'acct_f1_caja_bank_total': 'Banks available',
    'acct_f1_currency': 'RD\$',
    'acct_f1_ap_title': 'Opening balances',
    'acct_f1_ap_date': 'Opening date (YYYY-MM-DD)',
    'acct_f1_ap_concept': 'Concept',
    'acct_f1_ap_account': 'Account (code)',
    'acct_f1_ap_debit': 'Debit',
    'acct_f1_ap_credit': 'Credit',
    'acct_f1_ap_amount': 'Amount (RD\$)',
    'acct_f1_ap_add': 'Add line',
    'acct_f1_ap_total_debit': 'Total debit',
    'acct_f1_ap_total_credit': 'Total credit',
    'acct_f1_ap_generate': 'Generate opening entry',
    'acct_f1_ap_ok': 'Opening balanced: debit = credit',
    'acct_f1_ap_saved': 'Opening draft saved locally',
    'acct_f1_common_cancel': 'Cancel',
    'acct_f1_common_save': 'Save',
    'acct_f1_common_confirm': 'Confirm',
    'acct_f1_common_loading': 'Loading…',
    'acct_f1_error_required': 'Name is required',
    'acct_f1_error_account': 'Provide the chart account code',
    'acct_f1_error_negative': 'Opening balance cannot be negative',
    'acct_error_unbalanced': 'Entry does not balance (debit differs from credit)',
    'acct_error_missing_line': 'Line has no valid account or amount',
    'acct_error_period_closed': 'Period is closed and rejects entries',
  };

  static String of(BuildContext context, String key) {
    final locale = Localizations.maybeLocaleOf(context);
    final idioma = locale?.languageCode ?? 'es';
    final mapa = idioma == 'en' ? en : es;
    return mapa[key] ?? es[key] ?? key;
  }
}
