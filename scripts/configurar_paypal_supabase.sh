#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_REF="${SUPABASE_PROJECT_REF:-eyfxyndvvhsjuxqqlfxh}"
TMP_ENV=""

cleanup() {
  if [[ -n "$TMP_ENV" && -f "$TMP_ENV" ]]; then
    shred -u "$TMP_ENV" 2>/dev/null || rm -f "$TMP_ENV"
  fi
}
trap cleanup EXIT

fail() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

command -v supabase >/dev/null 2>&1 || fail "Instala Supabase CLI antes de continuar."
[[ -f "$ROOT/supabase/functions/paypal-pago/index.ts" ]] ||
  fail "No se encontró la función paypal-pago dentro del proyecto."

printf 'Proyecto Supabase: %s\n' "$PROJECT_REF"
printf 'Antes de continuar, ejecuta una vez la migración SQL en Supabase SQL Editor.\n'
printf 'Se guardarán las credenciales PayPal solo como secretos de Edge Functions.\n'

read -r -p 'Entorno PayPal (live/sandbox) [live]: ' PAYPAL_ENV
PAYPAL_ENV="${PAYPAL_ENV:-live}"
[[ "$PAYPAL_ENV" == "live" || "$PAYPAL_ENV" == "sandbox" ]] ||
  fail "El entorno debe ser live o sandbox."

read -r -s -p 'PayPal Client ID: ' PAYPAL_CLIENT_ID
printf '\n'
read -r -s -p 'PayPal Secret: ' PAYPAL_SECRET
printf '\n'
[[ -n "$PAYPAL_CLIENT_ID" && -n "$PAYPAL_SECRET" ]] ||
  fail "Client ID y Secret son obligatorios."

TMP_ENV="$(mktemp "${TMPDIR:-/tmp}/fiscogest-paypal.XXXXXX")"
chmod 600 "$TMP_ENV"
printf 'PAYPAL_CLIENT_ID=%s\nPAYPAL_SECRET=%s\nPAYPAL_ENV=%s\n' \
  "$PAYPAL_CLIENT_ID" "$PAYPAL_SECRET" "$PAYPAL_ENV" > "$TMP_ENV"
unset PAYPAL_CLIENT_ID PAYPAL_SECRET

supabase secrets set --env-file "$TMP_ENV" --project-ref "$PROJECT_REF" \
  || fail "Supabase rechazó el cambio de secretos por permisos. Tu usuario debe tener rol Owner o Administrator en este proyecto; volver a iniciar sesión no lo corrige."

supabase functions deploy paypal-pago --project-ref "$PROJECT_REF" --workdir "$ROOT" \
  || fail "Los secretos quedaron guardados, pero falló el despliegue de la función."

printf '\nPayPal quedó configurado en Supabase y paypal-pago fue desplegada.\n'
printf 'Compila y publica una versión nueva de FiscoGest para activar el flujo en la app.\n'
