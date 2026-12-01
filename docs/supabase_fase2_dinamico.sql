-- Fase 2 · Inventario dinámico · tablas remotas para recepción de PUSH.
-- Ejecutar en Supabase SQL Editor solo después de revisar las políticas RLS.
-- La app usa JWT de sesión; no debe habilitarse escritura pública con anon key.

create table if not exists public.tipos_producto_dinamicos (
  negocio_id uuid not null references public.negocios(id) on delete cascade,
  id_local bigint not null,
  nombre text not null,
  clave text not null,
  descripcion text,
  es_sistema boolean not null default false,
  activo boolean not null default true,
  created_at text,
  updated_at text,
  primary key (negocio_id, id_local),
  unique (negocio_id, clave)
);

create table if not exists public.atributos_producto_dinamicos (
  negocio_id uuid not null references public.negocios(id) on delete cascade,
  id_local bigint not null,
  tipo_id_local bigint not null,
  nombre text not null,
  clave text not null,
  tipo_dato text not null default 'texto',
  requerido boolean not null default false,
  opciones_json text,
  orden bigint not null default 0,
  activo boolean not null default true,
  updated_at text,
  primary key (negocio_id, id_local),
  unique (negocio_id, tipo_id_local, clave)
);

create table if not exists public.producto_tipo_dinamico (
  negocio_id uuid not null references public.negocios(id) on delete cascade,
  producto_id_local bigint not null,
  tipo_id_local bigint not null,
  updated_at text,
  primary key (negocio_id, producto_id_local)
);

create table if not exists public.producto_atributos_dinamicos (
  negocio_id uuid not null references public.negocios(id) on delete cascade,
  producto_id_local bigint not null,
  atributo_id_local bigint not null,
  valor text,
  updated_at text,
  primary key (negocio_id, producto_id_local, atributo_id_local)
);

create index if not exists idx_atrib_din_tipo
  on public.atributos_producto_dinamicos (negocio_id, tipo_id_local, activo);
create index if not exists idx_p_atrib_din_producto
  on public.producto_atributos_dinamicos (negocio_id, producto_id_local);

-- Denegar por defecto: habilitar RLS no concede acceso mientras no haya una
-- política específica. Copiar y adaptar la política REAL de public.productos
-- para cada tabla antes de activar la sincronización en una instalación.
alter table public.tipos_producto_dinamicos enable row level security;
alter table public.atributos_producto_dinamicos enable row level security;
alter table public.producto_tipo_dinamico enable row level security;
alter table public.producto_atributos_dinamicos enable row level security;

-- Importante: el uso de IDs SQLite como id_local requiere que el negocio tenga
-- un único origen de escritura por instalación. Antes de habilitar varios
-- dispositivos locales del mismo negocio, migrar a claves remotas estables y
-- definir resolución de conflictos; esta fase todavía no incluye ese mapeo.
