-- ============================================================================
--  AD INNOVATION SERVICES PLUS — Schéma de base de données Supabase
--  À exécuter dans Supabase Studio > SQL Editor > New query > Run
--  Le script est idempotent : vous pouvez le relancer sans risque.
-- ============================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
--  Utilitaire : met à jour la colonne updated_at
-- ---------------------------------------------------------------------------
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
--  Autorisation administrateur.
--
--  `authenticated` signifie simplement « possède une session valide », ce qui
--  n'est PAS la même chose que « administrateur ». On restreint donc toutes les
--  écritures (et les lectures sensibles) à une liste blanche d'utilisateurs
--  enregistrés dans public.admins.
--
--  Pour désigner un administrateur :
--      insert into public.admins (user_id)
--      select id from auth.users where email = 'vous@exemple.com';
-- ---------------------------------------------------------------------------
create table if not exists public.admins (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

-- La table elle-même est protégée : RLS activée, aucune policy → inaccessible
-- via l'API avec la clé anon. Seul le SQL Editor (service role) peut la gérer.
alter table public.admins enable row level security;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admins a where a.user_id = auth.uid()
  );
$$;

grant execute on function public.is_admin() to anon, authenticated;

-- ---------------------------------------------------------------------------
--  Profils utilisateurs + fonctions d'administration des comptes.
--  Permet au tableau de bord /admin d'afficher tous les utilisateurs inscrits,
--  leurs informations et leur statut (admin / utilisateur simple).
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  full_name  text,
  email      text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists profiles_touch_updated_at on public.profiles;
create trigger profiles_touch_updated_at
  before update on public.profiles
  for each row execute function public.touch_updated_at();

alter table public.profiles enable row level security;

drop policy if exists "profiles_read_own_or_admin" on public.profiles;
create policy "profiles_read_own_or_admin"
  on public.profiles for select
  to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_update_own_or_admin" on public.profiles;
create policy "profiles_update_own_or_admin"
  on public.profiles for update
  to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, email, created_at)
  values (
    new.id,
    nullif(trim(coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', '')), ''),
    new.email,
    coalesce(new.created_at, now())
  )
  on conflict (id) do update set
    full_name = coalesce(
      nullif(trim(coalesce(excluded.full_name, '')), ''),
      public.profiles.full_name
    ),
    email = coalesce(excluded.email, public.profiles.email),
    updated_at = now();
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert or update of email, raw_user_meta_data on auth.users
  for each row execute function public.handle_new_user();

-- Synchronise les comptes déjà existants dans auth.users
insert into public.profiles (id, full_name, email, created_at)
select
  u.id,
  nullif(trim(coalesce(u.raw_user_meta_data->>'full_name', u.raw_user_meta_data->>'name', '')), ''),
  u.email,
  coalesce(u.created_at, now())
from auth.users u
on conflict (id) do update set
  full_name = coalesce(
    nullif(trim(coalesce(excluded.full_name, '')), ''),
    public.profiles.full_name
  ),
  email = coalesce(excluded.email, public.profiles.email),
  updated_at = now();

-- Liste tous les comptes enregistrés (réservé strictement aux administrateurs).
create or replace function public.list_users_admin()
returns table (
  id                 uuid,
  full_name          text,
  email              text,
  role               text,
  is_admin           boolean,
  email_confirmed_at timestamptz,
  last_sign_in_at    timestamptz,
  created_at         timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
begin
  if not public.is_admin() then
    raise exception 'Accès refusé : droits administrateur requis.';
  end if;

  return query
  select
    u.id,
    coalesce(
      nullif(trim(p.full_name), ''),
      nullif(trim(coalesce(u.raw_user_meta_data->>'full_name', u.raw_user_meta_data->>'name', '')), '')
    ) as full_name,
    u.email::text as email,
    case when a.user_id is not null then 'admin' else 'user' end as role,
    (a.user_id is not null) as is_admin,
    u.email_confirmed_at,
    u.last_sign_in_at,
    u.created_at
  from auth.users u
  left join public.profiles p on p.id = u.id
  left join public.admins a on a.user_id = u.id
  order by u.created_at desc;
end;
$$;

revoke all on function public.list_users_admin() from public, anon;
grant execute on function public.list_users_admin() to authenticated;

-- Promouvoir ou rétrograder un utilisateur (réservé strictement aux admins).
create or replace function public.set_user_admin(target_user_id uuid, make_admin boolean)
returns boolean
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if not public.is_admin() then
    raise exception 'Accès refusé : droits administrateur requis.';
  end if;

  if target_user_id is null then
    raise exception 'Utilisateur invalide.';
  end if;

  if target_user_id = auth.uid() and not make_admin then
    raise exception 'Vous ne pouvez pas retirer vos propres droits administrateur.';
  end if;

  if make_admin then
    insert into public.admins (user_id)
    values (target_user_id)
    on conflict (user_id) do nothing;
  else
    delete from public.admins where user_id = target_user_id;
  end if;

  return make_admin;
end;
$$;

revoke all on function public.set_user_admin(uuid, boolean) from public, anon;
grant execute on function public.set_user_admin(uuid, boolean) to authenticated;

-- ===========================================================================
--  1. SERVICES
-- ===========================================================================
create table if not exists public.services (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique,
  title       text not null,
  description text,
  icon        text not null default '✨',
  category    text not null default 'Divers',
  price_from  text,
  featured    boolean not null default false,
  active      boolean not null default true,
  sort_order  integer not null default 100,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists services_category_idx on public.services (category);
create index if not exists services_sort_idx on public.services (sort_order);

drop trigger if exists services_touch_updated_at on public.services;
create trigger services_touch_updated_at
  before update on public.services
  for each row execute function public.touch_updated_at();

alter table public.services enable row level security;

-- Lecture publique (catalogue affiché sur le site).
drop policy if exists "services_read_all" on public.services;
create policy "services_read_all"
  on public.services for select
  using (true);

-- Écriture réservée aux administrateurs.
drop policy if exists "services_write_authenticated" on public.services;
drop policy if exists "services_write_admin" on public.services;
create policy "services_write_admin"
  on public.services for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- ===========================================================================
--  2. MESSAGES (formulaire de contact)
-- ===========================================================================
create table if not exists public.messages (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  email      text,
  phone      text,
  subject    text,
  message    text not null,
  status     text not null default 'nouveau',   -- nouveau | traite | archive
  created_at timestamptz not null default now()
);

create index if not exists messages_created_idx on public.messages (created_at desc);

alter table public.messages enable row level security;

-- Insertion publique (formulaire de contact) avec garde-fous : on limite la
-- taille des champs et on impose le statut initial, pour empêcher un visiteur
-- malveillant d'injecter des statuts arbitraires ou des contenus démesurés.
drop policy if exists "messages_insert_public" on public.messages;
create policy "messages_insert_public"
  on public.messages for insert
  to anon, authenticated
  with check (
    char_length(coalesce(name, ''))    between 1 and 200
    and char_length(coalesce(message, '')) between 1 and 5000
    and char_length(coalesce(email, ''))   <= 320
    and char_length(coalesce(phone, ''))   <= 40
    and char_length(coalesce(subject, '')) <= 200
    and status = 'nouveau'
  );

-- Lecture / modification / suppression réservées aux administrateurs.
drop policy if exists "messages_read_authenticated" on public.messages;
drop policy if exists "messages_read_admin" on public.messages;
create policy "messages_read_admin"
  on public.messages for select
  to authenticated using (public.is_admin());

drop policy if exists "messages_update_authenticated" on public.messages;
drop policy if exists "messages_update_admin" on public.messages;
create policy "messages_update_admin"
  on public.messages for update
  to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "messages_delete_authenticated" on public.messages;
drop policy if exists "messages_delete_admin" on public.messages;
create policy "messages_delete_admin"
  on public.messages for delete
  to authenticated using (public.is_admin());

-- ===========================================================================
--  3. DEVIS (demandes de devis)
-- ===========================================================================
create table if not exists public.quotes (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  phone      text not null,
  email      text,
  service    text not null,
  city       text,
  budget     text,
  deadline   date,
  details    text,
  status     text not null default 'nouveau',   -- nouveau | en_cours | envoye | clos
  created_at timestamptz not null default now()
);

create index if not exists quotes_created_idx on public.quotes (created_at desc);

alter table public.quotes enable row level security;

-- Insertion publique (demande de devis) avec garde-fous de taille/statut.
drop policy if exists "quotes_insert_public" on public.quotes;
create policy "quotes_insert_public"
  on public.quotes for insert
  to anon, authenticated
  with check (
    char_length(coalesce(name, ''))    between 1 and 200
    and char_length(coalesce(phone, '')) between 1 and 40
    and char_length(coalesce(service, '')) between 1 and 200
    and char_length(coalesce(email, ''))   <= 320
    and char_length(coalesce(city, ''))    <= 200
    and char_length(coalesce(budget, ''))  <= 200
    and char_length(coalesce(details, '')) <= 5000
    and status = 'nouveau'
  );

-- Lecture / modification / suppression réservées aux administrateurs.
drop policy if exists "quotes_read_authenticated" on public.quotes;
drop policy if exists "quotes_read_admin" on public.quotes;
create policy "quotes_read_admin"
  on public.quotes for select
  to authenticated using (public.is_admin());

drop policy if exists "quotes_update_authenticated" on public.quotes;
drop policy if exists "quotes_update_admin" on public.quotes;
create policy "quotes_update_admin"
  on public.quotes for update
  to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "quotes_delete_authenticated" on public.quotes;
drop policy if exists "quotes_delete_admin" on public.quotes;
create policy "quotes_delete_admin"
  on public.quotes for delete
  to authenticated using (public.is_admin());

-- ===========================================================================
--  4. PARAMÈTRES DU SITE (clé / valeur)
-- ===========================================================================
create table if not exists public.site_settings (
  key        text primary key,
  value      text,
  updated_at timestamptz not null default now()
);

alter table public.site_settings enable row level security;

drop policy if exists "settings_read_all" on public.site_settings;
create policy "settings_read_all"
  on public.site_settings for select
  using (true);

-- Attention : cette table est lisible publiquement — n'y stockez JAMAIS de
-- secret (clé API, mot de passe, e-mail privé, etc.).
drop policy if exists "settings_write_authenticated" on public.site_settings;
drop policy if exists "settings_write_admin" on public.site_settings;
create policy "settings_write_admin"
  on public.site_settings for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- ===========================================================================
--  5. ÉQUIPE
-- ===========================================================================
create table if not exists public.team (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  role       text,
  bio        text,
  photo      text,                                -- URL de la photo
  active     boolean not null default true,
  sort_order integer not null default 100,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists team_sort_idx on public.team (sort_order);

drop trigger if exists team_touch_updated_at on public.team;
create trigger team_touch_updated_at
  before update on public.team
  for each row execute function public.touch_updated_at();

alter table public.team enable row level security;

drop policy if exists "team_read_all" on public.team;
create policy "team_read_all"
  on public.team for select
  using (true);

drop policy if exists "team_write_authenticated" on public.team;
drop policy if exists "team_write_admin" on public.team;
create policy "team_write_admin"
  on public.team for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- ===========================================================================
--  6. RÉALISATIONS (portfolio)
-- ===========================================================================
create table if not exists public.realisations (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  description text,
  image       text,                               -- URL de l'image
  category    text,
  featured    boolean not null default false,
  active      boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists realisations_created_idx on public.realisations (created_at desc);

drop trigger if exists realisations_touch_updated_at on public.realisations;
create trigger realisations_touch_updated_at
  before update on public.realisations
  for each row execute function public.touch_updated_at();

alter table public.realisations enable row level security;

drop policy if exists "realisations_read_all" on public.realisations;
create policy "realisations_read_all"
  on public.realisations for select
  using (true);

drop policy if exists "realisations_write_authenticated" on public.realisations;
drop policy if exists "realisations_write_admin" on public.realisations;
create policy "realisations_write_admin"
  on public.realisations for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- ===========================================================================
--  7. PRIVILÈGES SQL (GRANT)
--  Nécessaires en plus des policies RLS, sinon Postgres renvoie
--  « permission denied for table ... ».
--  Note : public.admins reste volontairement inaccessible via l'API.
-- ===========================================================================
grant usage on schema public to anon, authenticated;

-- Lecture publique du catalogue, paramètres, équipe et réalisations
grant select on table public.services, public.site_settings, public.team, public.realisations
  to anon, authenticated;

-- Formulaires publics (contact & devis)
grant insert on table public.messages, public.quotes
  to anon, authenticated;

-- Administration (les policies RLS vérifient public.is_admin() sur chaque opération)
grant insert, update, delete on table public.services, public.site_settings, public.team, public.realisations
  to authenticated;
grant select, update, delete on table public.messages, public.quotes
  to authenticated;

-- Profils utilisateurs (les policies RLS limitent au propre profil ou admin)
grant select, update on table public.profiles
  to authenticated;

-- Aucune donnée de démonstration : renseignez le catalogue et les paramètres
-- depuis l'espace d'administration (/admin) ou avec vos propres INSERT.
