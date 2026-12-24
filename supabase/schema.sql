-- =====================================================================
-- BUNKERDWELL — Backend Supabase (schema completo)
-- =====================================================================
-- Cómo usarlo (Axel, sin programar):
--   1. Crea tu proyecto gratis en https://supabase.com
--   2. En el panel de Supabase abre "SQL Editor" → "New query"
--   3. Pega TODO este archivo y dale "Run"
--   4. Copia la URL y la anon key (Settings → API) a lib/config.dart
--
-- Reglas que este schema impone EN EL SERVIDOR (nadie las puede saltar
-- desde la app):
--   * Axel Sánchez (axelsanchez607@gmail.com) es el ÚNICO administrador.
--   * Nadie puede hacerse administrador ni verificarse a sí mismo.
--   * El tipo de cuenta queda fijo al registrarse (solo Axel lo cambia,
--     previa solicitud por correo a bunkerdwell@gmail.com).
--   * Solo inmobiliarias / vendedores independientes VERIFICADOS por
--     Axel pueden publicar, y cada publicación nace "pendiente" hasta
--     que Axel la aprueba (con feedback si la rechaza).
--   * El público solo ve propiedades aprobadas.
--   * Favoritos, citas y valuaciones son privados de cada usuario;
--     Axel (admin) ve todo.
-- Es idempotente: se puede correr de nuevo sin duplicar nada.
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
-- Tipos
-- ---------------------------------------------------------------------
do $$ begin
  create type public.account_type as enum
    ('inmobiliaria', 'vendedor_independiente', 'comprador', 'comprar_y_vender');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.property_status as enum
    ('pendiente', 'aprobada', 'rechazada', 'despublicada');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.listing_type as enum ('venta', 'renta');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.property_kind as enum
    ('casa', 'departamento', 'local_comercial', 'terreno', 'oficina', 'bodega');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.appointment_mode as enum ('zoom', 'presencial');
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------------
-- profiles: un registro por usuario de Supabase Auth
-- ---------------------------------------------------------------------
create table if not exists public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  email        text not null unique,
  name         text not null default '',
  phone        text not null default '',
  account_type public.account_type not null default 'comprador',
  verified     boolean not null default false,
  -- Administrador ÚNICO: se calcula del correo, nadie lo puede editar.
  is_admin     boolean generated always as
                 (lower(email) = 'axelsanchez607@gmail.com') stored,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- properties: publicaciones del marketplace
-- id es texto para conservar los ids de la app (semilla y generados).
-- ---------------------------------------------------------------------
create table if not exists public.properties (
  id                 text primary key default gen_random_uuid()::text,
  title              text not null,
  city               text not null default 'Ciudad de México',
  neighborhood       text not null default '',        -- colonia / zona
  address            text not null default '',
  price              numeric(14,2) not null default 0, -- MXN
  type               public.listing_type not null default 'venta',
  kind               public.property_kind not null default 'departamento',
  bedrooms           int not null default 0,
  bathrooms          numeric(4,1) not null default 0,
  area_m2            numeric(10,2) not null default 0,
  photos             text[] not null default '{}',
  amenities          text[] not null default '{}',
  description        text not null default '',
  featured           boolean not null default false,
  status             public.property_status not null default 'pendiente',
  admin_feedback     text,                              -- motivo de rechazo de Axel
  video_url          text,
  panorama360_urls   text[] not null default '{}',
  external_tour_url  text,
  publisher_id       uuid references public.profiles (id) on delete set null,
  owner_email        text,
  -- Snapshot del publicador para mostrar en la ficha sin joins:
  publisher_name     text not null default 'Bunkerdwell',
  publisher_type     public.account_type not null default 'inmobiliaria',
  publisher_verified boolean not null default false,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index if not exists properties_status_idx on public.properties (status);
create index if not exists properties_publisher_idx on public.properties (publisher_id);

-- ---------------------------------------------------------------------
-- favorites / appointments / valuations
-- ---------------------------------------------------------------------
create table if not exists public.favorites (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  property_id text not null references public.properties (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, property_id)
);

create table if not exists public.appointments (
  id                       text primary key default gen_random_uuid()::text,
  user_id                  uuid references public.profiles (id) on delete cascade,
  user_email               text not null default '',
  property_id              text,
  property_title           text not null default '',
  property_address         text not null default '',
  date_time                timestamptz not null,
  mode                     public.appointment_mode not null default 'presencial',
  zoom_link                text,
  calendly_event_uri       text,  -- si la cita vino de Calendly (webhook futuro)
  confirmation_email_sent  boolean not null default false,
  created_at               timestamptz not null default now()
);
create index if not exists appointments_user_idx on public.appointments (user_id);

create table if not exists public.valuations (
  id          text primary key default gen_random_uuid()::text,
  user_id     uuid references public.profiles (id) on delete cascade,
  user_email  text not null default '',
  address     text not null default '',
  city        text not null default '',
  area_m2     numeric(10,2) not null default 0,
  created_at  timestamptz not null default now()
);
create index if not exists valuations_user_idx on public.valuations (user_id);

-- ---------------------------------------------------------------------
-- Helpers de seguridad (security definer para evitar recursión en RLS)
-- ---------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(
    (select p.is_admin from public.profiles p where p.id = auth.uid()),
    false);
$$;

create or replace function public.my_profile()
returns public.profiles language sql stable security definer set search_path = public as $$
  select p from public.profiles p where p.id = auth.uid();
$$;

-- ¿El usuario actual puede publicar? Tipo publicador + verificado por Axel.
create or replace function public.can_publish()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(
    (select p.is_admin or (p.verified and p.account_type <> 'comprador')
       from public.profiles p where p.id = auth.uid()),
    false);
$$;

-- ---------------------------------------------------------------------
-- Trigger: al registrarse (correo, Google o Apple) se crea el profile.
-- El tipo de cuenta y nombre/teléfono vienen de los metadatos que la
-- app manda en el registro; con Google/Apple sin metadatos entra como
-- comprador y Axel lo ajusta si solicita cambio por correo.
-- verified SIEMPRE nace en false (salvo Axel, que es admin por correo).
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_type public.account_type;
begin
  begin
    v_type := coalesce(
      nullif(new.raw_user_meta_data ->> 'account_type', '')::public.account_type,
      'comprador');
  exception when others then
    v_type := 'comprador';
  end;
  insert into public.profiles (id, email, name, phone, account_type, verified)
  values (
    new.id,
    lower(new.email),
    coalesce(new.raw_user_meta_data ->> 'name',
             new.raw_user_meta_data ->> 'full_name', ''),
    coalesce(new.raw_user_meta_data ->> 'phone', ''),
    v_type,
    lower(new.email) = 'axelsanchez607@gmail.com'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- Trigger: protección de profiles.
--  * El tipo de cuenta es INMUTABLE para el propio usuario; solo Axel
--    (admin) puede cambiarlo (solicitud por correo a bunkerdwell@gmail.com).
--  * Nadie puede verificarse a sí mismo: verified solo lo cambia Axel.
--  * El correo del profile no se cambia desde la app.
-- ---------------------------------------------------------------------
create or replace function public.protect_profile()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := now();
  if public.is_admin() then
    return new; -- Axel puede verificar y cambiar tipos de cuenta.
  end if;
  if new.account_type is distinct from old.account_type then
    raise exception 'El tipo de cuenta no se puede cambiar en la app. Solicítalo a bunkerdwell@gmail.com';
  end if;
  if new.verified is distinct from old.verified then
    raise exception 'Solo el administrador de Bunkerdwell puede verificar cuentas.';
  end if;
  if lower(new.email) is distinct from lower(old.email) then
    raise exception 'El correo de la cuenta no se puede cambiar desde la app.';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_profile_update on public.profiles;
create trigger protect_profile_update
  before update on public.profiles
  for each row execute function public.protect_profile();

-- ---------------------------------------------------------------------
-- Trigger: protección de properties.
--  * Publicación de terceros: nace SIEMPRE pendiente, sin feedback,
--    con publisher_id = el propio usuario y snapshot desde su profile
--    (no puede fingir ser otra inmobiliaria ni venir "verificado"
--    si Axel no lo verificó).
--  * Al editarla su dueño, regresa a pendiente (revisión de Axel).
--  * Solo Axel aprueba/rechaza/despublica y escribe admin_feedback.
-- ---------------------------------------------------------------------
create or replace function public.protect_property()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  me public.profiles;
begin
  new.updated_at := now();
  if public.is_admin() then
    return new; -- Axel publica al instante y edita todo.
  end if;
  me := public.my_profile();
  if tg_op = 'INSERT' then
    new.status := 'pendiente';
    new.admin_feedback := null;
    new.publisher_id := auth.uid();
    new.owner_email := me.email;
    new.publisher_name := coalesce(nullif(me.name, ''), me.email);
    new.publisher_type := me.account_type;
    new.publisher_verified := me.verified;
    new.featured := false;
  elsif tg_op = 'UPDATE' then
    -- El dueño edita: vuelve a revisión; no toca estado/feedback/snapshot.
    new.status := 'pendiente';
    new.admin_feedback := null;
    new.publisher_id := old.publisher_id;
    new.owner_email := old.owner_email;
    new.publisher_name := old.publisher_name;
    new.publisher_type := old.publisher_type;
    new.publisher_verified := old.publisher_verified;
    new.featured := old.featured;
  end if;
  return new;
end;
$$;

drop trigger if exists protect_property_write on public.properties;
create trigger protect_property_write
  before insert or update on public.properties
  for each row execute function public.protect_property();

-- =====================================================================
-- ROW LEVEL SECURITY
-- =====================================================================
alter table public.profiles     enable row level security;
alter table public.properties   enable row level security;
alter table public.favorites    enable row level security;
alter table public.appointments enable row level security;
alter table public.valuations   enable row level security;

-- ---- profiles --------------------------------------------------------
drop policy if exists profiles_select_own_or_admin on public.profiles;
create policy profiles_select_own_or_admin on public.profiles
  for select using (id = auth.uid() or public.is_admin());

-- El profile lo crea el trigger handle_new_user; nadie inserta a mano.
drop policy if exists profiles_insert_none on public.profiles;
create policy profiles_insert_none on public.profiles
  for insert with check (public.is_admin());

drop policy if exists profiles_update_own_or_admin on public.profiles;
create policy profiles_update_own_or_admin on public.profiles
  for update using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

drop policy if exists profiles_delete_admin on public.profiles;
create policy profiles_delete_admin on public.profiles
  for delete using (public.is_admin());

-- ---- properties ------------------------------------------------------
-- Público (sin cuenta también): solo aprobadas.
-- Dueño: ve las suyas en cualquier estado. Axel: ve todo.
drop policy if exists properties_select_public on public.properties;
create policy properties_select_public on public.properties
  for select using (
    status = 'aprobada'
    or publisher_id = auth.uid()
    or public.is_admin()
  );

-- Publicar: solo cuentas verificadas tipo publicador (o Axel).
drop policy if exists properties_insert_verified on public.properties;
create policy properties_insert_verified on public.properties
  for insert with check (public.can_publish());

-- Editar: el dueño la suya (regresa a pendiente por trigger) o Axel todo.
drop policy if exists properties_update_own_or_admin on public.properties;
create policy properties_update_own_or_admin on public.properties
  for update using (publisher_id = auth.uid() or public.is_admin())
  with check (publisher_id = auth.uid() or public.is_admin());

drop policy if exists properties_delete_own_or_admin on public.properties;
create policy properties_delete_own_or_admin on public.properties
  for delete using (publisher_id = auth.uid() or public.is_admin());

-- ---- favorites: solo propios -----------------------------------------
drop policy if exists favorites_all_own on public.favorites;
create policy favorites_all_own on public.favorites
  for all using (user_id = auth.uid() or public.is_admin())
  with check (user_id = auth.uid());

-- ---- appointments: propias; Axel ve todas -----------------------------
drop policy if exists appointments_select_own_or_admin on public.appointments;
create policy appointments_select_own_or_admin on public.appointments
  for select using (user_id = auth.uid() or public.is_admin());
drop policy if exists appointments_insert_own on public.appointments;
create policy appointments_insert_own on public.appointments
  for insert with check (user_id = auth.uid());
drop policy if exists appointments_update_own_or_admin on public.appointments;
create policy appointments_update_own_or_admin on public.appointments
  for update using (user_id = auth.uid() or public.is_admin())
  with check (user_id = auth.uid() or public.is_admin());
drop policy if exists appointments_delete_own_or_admin on public.appointments;
create policy appointments_delete_own_or_admin on public.appointments
  for delete using (user_id = auth.uid() or public.is_admin());

-- ---- valuations: propias; Axel ve todas -------------------------------
drop policy if exists valuations_select_own_or_admin on public.valuations;
create policy valuations_select_own_or_admin on public.valuations
  for select using (user_id = auth.uid() or public.is_admin());
drop policy if exists valuations_insert_own on public.valuations;
create policy valuations_insert_own on public.valuations
  for insert with check (user_id = auth.uid());
drop policy if exists valuations_delete_own_or_admin on public.valuations;
create policy valuations_delete_own_or_admin on public.valuations
  for delete using (user_id = auth.uid() or public.is_admin());

-- =====================================================================
-- STORAGE: fotos, video y 360° de cada propiedad
-- Lectura pública (para que Explorar se vea sin cuenta);
-- escritura solo cuentas verificadas tipo publicador o Axel.
-- =====================================================================
insert into storage.buckets (id, name, public)
values ('property-photos', 'property-photos', true),
       ('property-videos', 'property-videos', true),
       ('property-360',    'property-360',    true)
on conflict (id) do update set public = true;

drop policy if exists storage_read_public on storage.objects;
create policy storage_read_public on storage.objects
  for select using (bucket_id in ('property-photos', 'property-videos', 'property-360'));

drop policy if exists storage_write_verified on storage.objects;
create policy storage_write_verified on storage.objects
  for insert with check (
    bucket_id in ('property-photos', 'property-videos', 'property-360')
    and public.can_publish()
  );

drop policy if exists storage_update_verified on storage.objects;
create policy storage_update_verified on storage.objects
  for update using (
    bucket_id in ('property-photos', 'property-videos', 'property-360')
    and (owner = auth.uid() or public.is_admin())
  );

drop policy if exists storage_delete_verified on storage.objects;
create policy storage_delete_verified on storage.objects
  for delete using (
    bucket_id in ('property-photos', 'property-videos', 'property-360')
    and (owner = auth.uid() or public.is_admin())
  );

-- =====================================================================
-- FIN. Siguiente paso: Authentication → Providers (Email, Google,
-- Apple) y copiar URL + anon key a lib/config.dart. Ver README §16.
-- =====================================================================
-- =====================================================================
-- BUNKERDWELL — GRANT de privilegios para la API de Supabase
-- =====================================================================
-- Pega TODO este archivo en Supabase → SQL Editor → New query → Run.
-- Es seguro correrlo más de una vez.
--
-- Por qué: el proyecto se creó sin "Grant API access to new tables
-- automatically", así que los roles de la API (anon = visitante sin
-- cuenta, authenticated = usuario con sesión) no tenían permiso ni de
-- tocar las tablas (error 42501 permission denied).
--
-- Estos GRANT solo abren la puerta a nivel tabla; quién ve o modifica
-- cada fila lo sigue decidiendo Row Level Security (las políticas de
-- schema.sql): el público solo ve propiedades aprobadas, cada usuario
-- solo lo suyo, y solo Axel (admin) aprueba/verifica/edita todo.
-- =====================================================================

-- Acceso al esquema public para los roles de la API.
grant usage on schema public to anon, authenticated;

-- properties: el visitante sin cuenta solo LEE (RLS limita a las
-- aprobadas); con sesión se puede publicar/editar/borrar (RLS exige
-- cuenta verificada para publicar y dueño o admin para editar/borrar).
grant select on public.properties to anon;
grant select, insert, update, delete on public.properties to authenticated;

-- profiles: solo con sesión (RLS: cada quien el suyo; Axel todos).
-- El insert lo hace el trigger al registrarse; el grant permite
-- además que Axel administre perfiles desde la app.
grant select, insert, update, delete on public.profiles to authenticated;

-- favorites: solo con sesión y solo los propios (RLS).
grant select, insert, update, delete on public.favorites to authenticated;

-- appointments: solo con sesión; propias, Axel ve todas (RLS).
grant select, insert, update, delete on public.appointments to authenticated;

-- valuations: solo con sesión; propias, Axel ve todas (RLS).
-- Sin update: la política no lo permite y la app no lo necesita.
grant select, insert, delete on public.valuations to authenticated;

-- Funciones que las políticas RLS evalúan en cada consulta.
grant execute on function public.is_admin() to anon, authenticated;
grant execute on function public.my_profile() to anon, authenticated;
grant execute on function public.can_publish() to anon, authenticated;

-- Secuencias: hoy las tablas usan gen_random_uuid() (sin secuencias),
-- pero se otorga el uso por si se agrega alguna columna serial después.
grant usage, select on all sequences in schema public to anon, authenticated;

-- =====================================================================
-- FIN. Después de Run, recarga la app: Explorar debe cargar las
-- propiedades aprobadas y el registro debe crear tu perfil.
-- =====================================================================
