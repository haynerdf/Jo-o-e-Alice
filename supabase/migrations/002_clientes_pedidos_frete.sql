-- 002 · Cadastro de clientes, pedidos e configuração de frete.
-- Já aplicado no projeto "joaoealice".

-- Peso e dimensões por produto (base do cálculo de frete)
alter table public.products
  add column if not exists weight_kg numeric(7,3) not null default 0.35,
  add column if not exists height_cm numeric(6,1) not null default 5,
  add column if not exists width_cm  numeric(6,1) not null default 20,
  add column if not exists length_cm numeric(6,1) not null default 25;

-- Configuração de frete: leitura pública, escrita só administrador
create table public.shipping_config (
  id int primary key default 1 check (id = 1),
  origin_cep text not null default '77006000',      -- CEP de origem (loja)
  free_min numeric(10,2) not null default 200,       -- subtotal mínimo para frete grátis
  local_city text not null default 'Palmas',
  local_uf char(2) not null default 'TO',
  motoboy_price numeric(10,2) not null default 10,
  car_price numeric(10,2) not null default 35,
  local_days int not null default 1,
  handling_days int not null default 1,              -- dias para separar/embalar
  local_free_ceps jsonb not null default '[]'::jsonb, -- faixas locais com frete grátis: [["77006000","77006999"]]
  free_applies text[] not null default array['motoboy','entrega_local','pac'],
  pickup_enabled boolean not null default true,
  updated_at timestamptz not null default now()
);
insert into public.shipping_config (id) values (1);
alter table public.shipping_config enable row level security;
create policy "ship_cfg_read"  on public.shipping_config for select to anon, authenticated using (true);
create policy "ship_cfg_write" on public.shipping_config for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Validação de CPF (dígitos verificadores) também no servidor
create or replace function public.valid_cpf(c text) returns boolean
language plpgsql immutable set search_path = '' as $$
declare d text := regexp_replace(coalesce(c,''), '\D', '', 'g'); s int := 0; i int; dv int;
begin
  if length(d) <> 11 or d ~ '^(\d)\1{10}$' then return false; end if;
  for i in 1..9 loop s := s + substr(d,i,1)::int * (11 - i); end loop;
  dv := (s * 10) % 11; if dv = 10 then dv := 0; end if;
  if dv <> substr(d,10,1)::int then return false; end if;
  s := 0;
  for i in 1..10 loop s := s + substr(d,i,1)::int * (12 - i); end loop;
  dv := (s * 10) % 11; if dv = 10 then dv := 0; end if;
  return dv = substr(d,11,1)::int;
end $$;

-- Clientes: dados pessoais, SEM política pública. O site só acessa por funções (abaixo).
create table public.customers (
  id uuid primary key default gen_random_uuid(),
  edit_token uuid not null default gen_random_uuid(), -- chave de edição, guardada só no navegador do cliente
  nome text not null,
  cpf char(11) not null unique,
  email text not null,
  whatsapp text not null,
  cep char(8) not null,
  endereco text not null,
  numero text not null,
  complemento text default '',
  bairro text not null,
  cidade text not null,
  uf char(2) not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.customers enable row level security;
create policy "customers_admin" on public.customers for all to authenticated using (public.is_admin()) with check (public.is_admin());

create table public.orders (
  id bigint generated always as identity (start with 1001) primary key,
  customer_id uuid not null references public.customers(id),
  customer jsonb not null,
  items jsonb not null,
  subtotal numeric(10,2) not null,
  shipping jsonb not null,
  shipping_price numeric(10,2) not null default 0,
  total numeric(10,2) not null,
  status text not null default 'novo',
  created_at timestamptz not null default now()
);
alter table public.orders enable row level security;
create policy "orders_admin" on public.orders for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Cadastro/edição rápida (valida tudo no servidor)
create or replace function public.save_customer(p jsonb, p_token uuid default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_cpf text := regexp_replace(coalesce(p->>'cpf',''), '\D', '', 'g');
  v_wpp text := regexp_replace(coalesce(p->>'whatsapp',''), '\D', '', 'g');
  v_cep text := regexp_replace(coalesce(p->>'cep',''), '\D', '', 'g');
  v_nome text := btrim(coalesce(p->>'nome',''));
  v_email text := lower(btrim(coalesce(p->>'email','')));
  v_uf text := upper(btrim(coalesce(p->>'uf','')));
  v_cur public.customers;
  v_row public.customers;
begin
  if length(v_nome) < 5 or position(' ' in v_nome) = 0 then raise exception 'Informe o nome completo'; end if;
  if not public.valid_cpf(v_cpf) then raise exception 'CPF inválido'; end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'E-mail inválido'; end if;
  if length(v_wpp) not in (10,11) then raise exception 'WhatsApp inválido'; end if;
  if length(v_cep) <> 8 then raise exception 'CEP inválido'; end if;
  if btrim(coalesce(p->>'endereco','')) = '' or btrim(coalesce(p->>'numero','')) = ''
     or btrim(coalesce(p->>'bairro','')) = '' or btrim(coalesce(p->>'cidade','')) = '' then
    raise exception 'Preencha endereço, número, bairro e cidade';
  end if;
  if v_uf !~ '^(AC|AL|AP|AM|BA|CE|DF|ES|GO|MA|MT|MS|MG|PA|PB|PR|PE|PI|RJ|RN|RS|RO|RR|SC|SP|SE|TO)$' then raise exception 'Estado inválido'; end if;

  select * into v_cur from public.customers where cpf = v_cpf;
  if found and (p_token is null or v_cur.edit_token <> p_token) then
    -- CPF já cadastrado e o visitante não tem a chave de edição: não altera nada
    return jsonb_build_object('id', v_cur.id, 'token', null, 'existing', true);
  end if;

  if found then
    update public.customers set nome=v_nome, email=v_email, whatsapp=v_wpp, cep=v_cep,
      endereco=btrim(p->>'endereco'), numero=btrim(p->>'numero'), complemento=btrim(coalesce(p->>'complemento','')),
      bairro=btrim(p->>'bairro'), cidade=btrim(p->>'cidade'), uf=v_uf, updated_at=now()
    where id = v_cur.id returning * into v_row;
  else
    insert into public.customers (nome,cpf,email,whatsapp,cep,endereco,numero,complemento,bairro,cidade,uf)
    values (v_nome,v_cpf,v_email,v_wpp,v_cep,btrim(p->>'endereco'),btrim(p->>'numero'),btrim(coalesce(p->>'complemento','')),btrim(p->>'bairro'),btrim(p->>'cidade'),v_uf)
    returning * into v_row;
  end if;
  return jsonb_build_object('id', v_row.id, 'token', v_row.edit_token, 'existing', false);
end $$;

-- O cliente lê os próprios dados pela chave de edição
create or replace function public.get_customer(p_token uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select to_jsonb(c) - 'edit_token' - 'created_at' - 'updated_at'
  from public.customers c where c.edit_token = p_token;
$$;

-- Cria o pedido recalculando os preços dos produtos no servidor
create or replace function public.create_order(p_customer uuid, p_snapshot jsonb, p_items jsonb, p_shipping jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare it jsonb; pr public.products; q int; sub numeric := 0; lines jsonb := '[]'::jsonb; ship numeric; oid bigint;
begin
  if not exists (select 1 from public.customers where id = p_customer) then raise exception 'Cliente não encontrado'; end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 50 then
    raise exception 'Carrinho vazio ou inválido';
  end if;
  for it in select * from jsonb_array_elements(p_items) loop
    select * into pr from public.products where id = it->>'id' and active and not sold_out;
    if not found then raise exception 'Produto indisponível'; end if;
    q := coalesce((it->>'qty')::int, 1);
    if q < 1 or q > 20 then raise exception 'Quantidade inválida'; end if;
    sub := sub + pr.price * q;
    lines := lines || jsonb_build_object('id',pr.id,'name',pr.name,'ref',pr.ref,'size',coalesce(it->>'size',''),'qty',q,'price',pr.price);
  end loop;
  ship := greatest(coalesce((p_shipping->>'price')::numeric, 0), 0);
  insert into public.orders (customer_id, customer, items, subtotal, shipping, shipping_price, total)
  values (p_customer, p_snapshot, lines, sub, p_shipping, ship, sub + ship) returning id into oid;
  return jsonb_build_object('id', oid, 'subtotal', sub, 'shipping', ship, 'total', sub + ship, 'items', lines);
end $$;

grant execute on function public.save_customer(jsonb, uuid) to anon, authenticated;
grant execute on function public.get_customer(uuid) to anon, authenticated;
grant execute on function public.create_order(uuid, jsonb, jsonb, jsonb) to anon, authenticated;

grant select on public.shipping_config to anon, authenticated;
grant insert, update, delete on public.shipping_config to authenticated;
grant select, insert, update, delete on public.customers, public.orders to authenticated;
-- A Edge Function lê produtos/configuração com a service_role
grant all on all tables in schema public to service_role;
grant usage on schema public to anon, authenticated, service_role;
