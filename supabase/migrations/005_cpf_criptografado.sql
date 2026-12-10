-- 005: CPF cifrado em repouso.
-- O CPF deixa de ficar em texto no banco: fica cifrado (pgp_sym_encrypt) com uma chave guardada no Supabase Vault,
-- e a busca por duplicidade usa um HMAC (cpf_hash), que não revela o CPF. A tela do cliente e o painel do
-- administrador continuam vendo o CPF (descriptografado por funções que checam o acesso).
-- Proteção contra: vazamento de backup/export da tabela, leitura pelo Table Editor, falha de RLS futura.
-- Não protege contra quem tem acesso total ao projeto Supabase (esse acesso também alcança o Vault).

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to service_role;

do $$
begin
  if not exists (select 1 from vault.secrets where name = 'cpf_key') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'cpf_key', 'Chave que cifra o CPF dos clientes');
  end if;
  if not exists (select 1 from vault.secrets where name = 'cpf_pepper') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'cpf_pepper', 'Segredo do índice de busca do CPF');
  end if;
end $$;

create or replace function private.secret(p_name text) returns text
language sql stable security definer set search_path = ''
as $$ select decrypted_secret from vault.decrypted_secrets where name = p_name $$;

create or replace function private.cpf_hash(p_cpf text) returns text
language sql stable security definer set search_path = ''
as $$ select encode(extensions.hmac(regexp_replace(p_cpf, '\D', '', 'g'), private.secret('cpf_pepper'), 'sha256'), 'hex') $$;

create or replace function private.cpf_encrypt(p_cpf text) returns bytea
language sql stable security definer set search_path = ''
as $$ select extensions.pgp_sym_encrypt(regexp_replace(p_cpf, '\D', '', 'g'), private.secret('cpf_key')) $$;

create or replace function private.cpf_decrypt(p_enc bytea) returns text
language sql stable security definer set search_path = ''
as $$ select extensions.pgp_sym_decrypt(p_enc, private.secret('cpf_key')) $$;

create or replace function private.cpf_mask(p_cpf text) returns text
language sql immutable set search_path = ''
as $$ select '***.***.' || substr(regexp_replace(p_cpf, '\D', '', 'g'), 7, 3) || '-**' $$;

revoke all on all functions in schema private from public, anon, authenticated;
grant execute on all functions in schema private to service_role;

-- Colunas novas e migração dos clientes existentes
alter table public.customers add column if not exists cpf_enc bytea, add column if not exists cpf_hash text, add column if not exists cpf_mask text;
update public.customers set cpf_enc = private.cpf_encrypt(cpf), cpf_hash = private.cpf_hash(cpf), cpf_mask = private.cpf_mask(cpf)
 where cpf is not null and cpf_enc is null;
alter table public.customers alter column cpf_enc set not null, alter column cpf_hash set not null, alter column cpf_mask set not null;
create unique index if not exists customers_cpf_hash_key on public.customers (cpf_hash);
alter table public.customers drop column if exists cpf;

-- Pedidos antigos: remove CPF do instantâneo do cliente
update public.orders set customer = customer - 'cpf' where customer ? 'cpf';

-- Cadastro: usa o índice cifrado
create or replace function public.save_customer(p jsonb, p_token uuid default null)
returns jsonb language plpgsql security definer set search_path = ''
as $$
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

  select * into v_cur from public.customers where cpf_hash = private.cpf_hash(v_cpf);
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
    insert into public.customers (nome,cpf_enc,cpf_hash,cpf_mask,email,whatsapp,cep,endereco,numero,complemento,bairro,cidade,uf)
    values (v_nome,private.cpf_encrypt(v_cpf),private.cpf_hash(v_cpf),private.cpf_mask(v_cpf),v_email,v_wpp,v_cep,btrim(p->>'endereco'),btrim(p->>'numero'),btrim(coalesce(p->>'complemento','')),btrim(p->>'bairro'),btrim(p->>'cidade'),v_uf)
    returning * into v_row;
  end if;
  return jsonb_build_object('id', v_row.id, 'token', v_row.edit_token, 'existing', false);
end $$;

-- Tela "Meus dados": devolve o CPF só para quem tem a chave de edição do cadastro
create or replace function public.get_customer(p_token uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select (to_jsonb(c) - 'edit_token' - 'created_at' - 'updated_at' - 'cpf_enc' - 'cpf_hash' - 'cpf_mask')
         || jsonb_build_object('cpf', private.cpf_decrypt(c.cpf_enc))
  from public.customers c where c.edit_token = p_token;
$$;

-- Pedido: o instantâneo do cliente guarda só o CPF mascarado
create or replace function public.create_order(p_customer uuid, p_snapshot jsonb, p_items jsonb, p_shipping jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare it jsonb; pr public.products; q int; sub numeric := 0; lines jsonb := '[]'::jsonb; ship numeric; oid bigint; v_mask text;
begin
  select cpf_mask into v_mask from public.customers where id = p_customer;
  if not found then raise exception 'Cliente não encontrado'; end if;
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
  values (p_customer, (coalesce(p_snapshot,'{}'::jsonb) - 'cpf') || jsonb_build_object('cpf_mask', v_mask), lines, sub, p_shipping, ship, sub + ship)
  returning id into oid;
  return jsonb_build_object('id', oid, 'subtotal', sub, 'shipping', ship, 'total', sub + ship, 'items', lines);
end $$;
