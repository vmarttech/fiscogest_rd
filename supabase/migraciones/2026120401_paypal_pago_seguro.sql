-- Pago de licencias con PayPal verificado en Supabase Edge Functions.
-- Pegar y ejecutar una sola vez en Supabase > SQL Editor.

create table if not exists public.pagos_paypal (
  paypal_order_id text primary key,
  negocio_id uuid not null references public.negocios(id) on delete cascade,
  referencia text not null unique,
  plan text not null check (plan in ('basico', 'simplificado', 'pro')),
  vigencia_tipo text not null default 'mensual' check (vigencia_tipo = 'mensual'),
  monto numeric(12,2) not null check (monto > 0),
  moneda text not null default 'USD' check (moneda = 'USD'),
  campana_id uuid null,
  descuento_pct numeric(5,2) not null default 0
    check (descuento_pct >= 0 and descuento_pct <= 100),
  estado text not null default 'pendiente'
    check (estado in ('pendiente', 'capturado')),
  paypal_capture_id text unique,
  created_at timestamptz not null default now(),
  captured_at timestamptz
);

create index if not exists idx_pagos_paypal_negocio_fecha
  on public.pagos_paypal (negocio_id, created_at desc);

alter table public.pagos_paypal enable row level security;
revoke all on table public.pagos_paypal from anon, authenticated;
grant all on table public.pagos_paypal to service_role;

create or replace function public.confirmar_pago_paypal(
  p_paypal_order_id text,
  p_capture_id text,
  p_monto numeric,
  p_moneda text
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_pago public.pagos_paypal%rowtype;
  v_negocio public.negocios%rowtype;
  v_inicio timestamptz;
  v_fin timestamptz;
  v_max_dispositivos integer;
  v_max_cajas integer;
  v_ecf boolean;
begin
  if coalesce(
       nullif(current_setting('request.jwt.claim.role', true), ''),
       (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role'),
       ''
     ) <> 'service_role' then
    raise exception 'forbidden';
  end if;

  if nullif(trim(p_capture_id), '') is null or upper(trim(p_moneda)) <> 'USD' then
    raise exception 'invalid_capture';
  end if;

  select * into v_pago
  from public.pagos_paypal
  where paypal_order_id = p_paypal_order_id
  for update;

  if not found then
    raise exception 'payment_order_not_found';
  end if;

  if v_pago.estado = 'capturado' then
    if v_pago.paypal_capture_id <> p_capture_id then
      raise exception 'capture_conflict';
    end if;
    select * into v_negocio from public.negocios where id = v_pago.negocio_id;
    return jsonb_build_object(
      'confirmed', true,
      'idempotent', true,
      'negocio_id', v_negocio.id,
      'plan', v_negocio.plan,
      'fecha_fin', v_negocio.fecha_fin
    );
  end if;

  if round(v_pago.monto, 2) <> round(p_monto, 2) then
    raise exception 'amount_mismatch';
  end if;

  select * into v_negocio
  from public.negocios
  where id = v_pago.negocio_id
  for update;
  if not found then
    raise exception 'business_not_found';
  end if;

  case v_pago.plan
    when 'basico' then
      v_max_dispositivos := 1; v_max_cajas := 1; v_ecf := false;
    when 'simplificado' then
      v_max_dispositivos := 3; v_max_cajas := 3; v_ecf := false;
    when 'pro' then
      v_max_dispositivos := 99; v_max_cajas := 99; v_ecf := true;
    else
      raise exception 'unsupported_plan';
  end case;

  v_inicio := now();
  if v_negocio.estado = 'activa'
     and v_negocio.fecha_fin is not null
     and v_negocio.fecha_fin > v_inicio then
    v_inicio := v_negocio.fecha_fin;
  end if;
  v_fin := v_inicio + interval '30 days';

  update public.negocios
  set plan = v_pago.plan,
      estado = 'activa',
      max_dispositivos = v_max_dispositivos,
      max_cajas = v_max_cajas,
      ecf_habilitado = v_ecf,
      vitalicia = false,
      vigencia_tipo = 'mensual',
      fecha_inicio = v_inicio,
      fecha_fin = v_fin
  where id = v_pago.negocio_id;

  insert into public.pedidos_licencia (
    negocio_id, referencia, plan, vigencia_tipo, monto, estado, created_at, expires_at
  ) values (
    v_pago.negocio_id, v_pago.referencia, v_pago.plan, 'mensual', v_pago.monto,
    'licencia_emitida', now(), now() + interval '7 days'
  ) on conflict (referencia) do update
    set negocio_id = excluded.negocio_id,
        plan = excluded.plan,
        vigencia_tipo = excluded.vigencia_tipo,
        monto = excluded.monto,
        estado = 'licencia_emitida';

  update public.pagos_paypal
  set estado = 'capturado',
      paypal_capture_id = p_capture_id,
      captured_at = now()
  where paypal_order_id = p_paypal_order_id;

  return jsonb_build_object(
    'confirmed', true,
    'idempotent', false,
    'negocio_id', v_negocio.id,
    'plan', v_pago.plan,
    'fecha_inicio', v_inicio,
    'fecha_fin', v_fin,
    'referencia', v_pago.referencia
  );
end;
$$;

revoke all on function public.confirmar_pago_paypal(text, text, numeric, text)
  from public, anon, authenticated;
grant execute on function public.confirmar_pago_paypal(text, text, numeric, text)
  to service_role;

