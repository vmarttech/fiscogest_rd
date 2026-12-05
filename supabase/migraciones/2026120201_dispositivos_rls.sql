-- Fix C1: RLS de public.dispositivos_licencia sin policy.
-- Ejecutar en Supabase > SQL Editor.

drop policy if exists dispositivos_select_propio_negocio on public.dispositivos_licencia;

create policy dispositivos_select_propio_negocio
on public.dispositivos_licencia
for select
to authenticated
using (
  negocio_id::text = coalesce(
    auth.jwt() -> 'app_metadata' ->> 'negocio_id',
    ''
  )
);
-- El registro lo hace la RPC security definer; no se expone INSERT directo al cliente.
