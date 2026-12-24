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
