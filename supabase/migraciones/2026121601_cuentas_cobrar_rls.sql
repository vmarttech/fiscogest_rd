-- FiscoGest RD — CXC: cuentas por cobrar y cobros.
-- Esquema real observado en Supabase; idempotente.

create table if not exists public.cuentas_cobrar (
  id uuid not null default gen_random_uuid() primary key,
  negocio_id uuid not null references public.negocios(id) on delete cascade,
  id_local bigint not null,
  cliente_id_local bigint,
  venta_id_local bigint,
  nombre_cliente text,
  monto_original numeric(14,4) not null default 0,
  monto_pagado numeric(14,4) not null default 0,
  saldo numeric(14,4) not null default 0,
  fecha timestamptz,
  vencimiento timestamptz,
  estado text,
  numero_cuotas integer,
  updated_at timestamptz not null default now()
);

alter table public.cuentas_cobrar
  add column if not exists cliente_id_local bigint,
  add column if not exists venta_id_local bigint,
  add column if not exists nombre_cliente text,
  add column if not exists monto_original numeric(14,4) not null default 0,
  add column if not exists monto_pagado numeric(14,4) not null default 0,
  add column if not exists saldo numeric(14,4) not null default 0,
  add column if not exists fecha timestamptz,
  add column if not exists vencimiento timestamptz,
  add column if not exists estado text,
  add column if not exists numero_cuotas integer,
  add column if not exists updated_at timestamptz not null default now();

create unique index if not exists cuentas_cobrar_negocio_local_uniq
  on public.cuentas_cobrar (negocio_id, id_local);

create index if not exists cuentas_cobrar_negocio_cliente_idx
  on public.cuentas_cobrar (negocio_id, cliente_id_local);

create table if not exists public.cobros_cxc (
  negocio_id uuid not null references public.negocios(id) on delete cascade,
  id_local bigint not null,
  cuenta_id_local bigint not null,
  fecha timestamptz,
  monto_abonado numeric(14,4) not null default 0,
  forma_pago text not null default 'efectivo',
  saldo_anterior numeric(14,4) not null default 0,
  saldo_actual numeric(14,4) not null default 0,
  updated_at timestamptz not null default now(),
  primary key (negocio_id, id_local),
  foreign key (negocio_id, cuenta_id_local)
    references public.cuentas_cobrar (negocio_id, id_local)
    on delete cascade
);

alter table public.cobros_cxc
  add column if not exists cuenta_id_local bigint,
  add column if not exists fecha timestamptz,
  add column if not exists monto_abonado numeric(14,4) not null default 0,
  add column if not exists forma_pago text not null default 'efectivo',
  add column if not exists saldo_anterior numeric(14,4) not null default 0,
  add column if not exists saldo_actual numeric(14,4) not null default 0,
  add column if not exists updated_at timestamptz not null default now();

create unique index if not exists cobros_cxc_negocio_local_uniq
  on public.cobros_cxc (negocio_id, id_local);

create index if not exists cobros_cxc_negocio_cuenta_idx
  on public.cobros_cxc (negocio_id, cuenta_id_local, id_local);

alter table public.cuentas_cobrar enable row level security;
alter table public.cobros_cxc enable row level security;

drop policy if exists cuentas_cobrar_select_negocio on public.cuentas_cobrar;
create policy cuentas_cobrar_select_negocio
  on public.cuentas_cobrar for select to authenticated
  using (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''));

drop policy if exists cuentas_cobrar_insert_negocio on public.cuentas_cobrar;
create policy cuentas_cobrar_insert_negocio
  on public.cuentas_cobrar for insert to authenticated
  with check (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''));

drop policy if exists cuentas_cobrar_update_negocio on public.cuentas_cobrar;
create policy cuentas_cobrar_update_negocio
  on public.cuentas_cobrar for update to authenticated
  using (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''))
  with check (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''));

drop policy if exists cuentas_cobrar_delete_negocio on public.cuentas_cobrar;
create policy cuentas_cobrar_delete_negocio
  on public.cuentas_cobrar for delete to authenticated
  using (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''));

drop policy if exists cobros_cxc_select_negocio on public.cobros_cxc;
create policy cobros_cxc_select_negocio
  on public.cobros_cxc for select to authenticated
  using (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''));

drop policy if exists cobros_cxc_insert_negocio on public.cobros_cxc;
create policy cobros_cxc_insert_negocio
  on public.cobros_cxc for insert to authenticated
  with check (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''));

drop policy if exists cobros_cxc_update_negocio on public.cobros_cxc;
create policy cobros_cxc_update_negocio
  on public.cobros_cxc for update to authenticated
  using (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''))
  with check (negocio_id::text = coalesce(auth.jwt() -> 'app_metadata' ->> 'negocio_id', ''));

grant select, insert, update, delete
  on public.cuentas_cobrar to authenticated;
grant select, insert, update, delete
  on public.cobros_cxc to authenticated;
