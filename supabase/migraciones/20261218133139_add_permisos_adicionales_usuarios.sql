alter table public.usuarios
  add column if not exists permisos_adicionales jsonb;

update public.usuarios
set permisos_adicionales = '[]'::jsonb
where permisos_adicionales is null;

alter table public.usuarios
  alter column permisos_adicionales set default '[]'::jsonb;

alter table public.usuarios
  alter column permisos_adicionales set not null;
