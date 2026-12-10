-- 001 · Base da loja: administradores, configurações, categorias, produtos e fotos.
-- Já aplicado no projeto "joaoealice". Guardado aqui para recriar o banco do zero.

create table public.admins (email text primary key);
alter table public.admins enable row level security;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.admins a where lower(a.email) = lower(coalesce(auth.jwt() ->> 'email', '')));
$$;

create table public.settings (
  id int primary key default 1 check (id = 1),
  name text not null default 'João e Alice Kids',
  whats text default '',
  notice text default '',
  banner_title text default '',
  banner_text text default '',
  hours text default '',
  address text default '',
  instagram text default '',
  maps_url text default '',
  updated_at timestamptz not null default now()
);

create table public.categories (
  id text primary key,
  name text not null,
  emoji text default '',
  "order" int default 0,
  parent text references public.categories(id) on delete set null
);

create table public.products (
  id text primary key,
  name text not null,
  ref text default '',
  price numeric(10,2) not null default 0,
  old_price numeric(10,2) default 0,
  cat text references public.categories(id) on delete set null,
  sizes text default '',
  emoji text default '',
  "desc" text default '',
  featured boolean not null default false,
  active boolean not null default true,
  sold_out boolean not null default false,
  img text default '',
  wlink text default '',
  created_at timestamptz not null default now()
);
create index products_cat_idx on public.products (cat);

alter table public.settings enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;

-- Vitrine é pública para leitura; só administradores escrevem.
create policy "settings_read"   on public.settings   for select to anon, authenticated using (true);
create policy "categories_read" on public.categories for select to anon, authenticated using (true);
create policy "products_read"   on public.products   for select to anon, authenticated using (active or public.is_admin());

create policy "settings_write"   on public.settings   for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "categories_write" on public.categories for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "products_write"   on public.products   for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Bucket opcional para fotos enviadas pelo painel (as fotos atuais ficam na pasta imagens/ do site).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('produtos', 'produtos', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;
create policy "produtos_insert" on storage.objects for insert to authenticated with check (bucket_id = 'produtos' and public.is_admin());
create policy "produtos_update" on storage.objects for update to authenticated using (bucket_id = 'produtos' and public.is_admin());
create policy "produtos_delete" on storage.objects for delete to authenticated using (bucket_id = 'produtos' and public.is_admin());

grant select on public.settings, public.categories, public.products to anon, authenticated;
grant insert, update, delete on public.settings, public.categories, public.products to authenticated;
