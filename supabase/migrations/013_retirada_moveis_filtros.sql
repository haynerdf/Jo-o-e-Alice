-- Prioridades 1 e 2: móveis só com retirada, unidades de retirada, tamanhos esgotados,
-- gênero, selos (Novidade / Últimas peças).
alter table public.products
  add column if not exists pickup_only boolean not null default false,
  add column if not exists gender text not null default '' check (gender in ('', 'menina', 'menino', 'unissex')),
  add column if not exists sizes_out text not null default '',
  add column if not exists is_new boolean not null default false,
  add column if not exists last_units boolean not null default false;
alter table public.categories add column if not exists pickup_only boolean not null default false;
alter table public.settings add column if not exists pickup_units text not null default '';

-- Produto só pode ser retirado? (marcado no produto ou na categoria / categoria-mãe)
create or replace function public.product_pickup_only(p public.products) returns boolean
language sql stable set search_path = '' as $$
  select p.pickup_only or exists (
    select 1 from public.categories c
    where c.pickup_only and (c.id = p.cat or c.id = (select parent from public.categories where id = p.cat))
  );
$$;

create or replace function public.create_order(p_customer uuid, p_snapshot jsonb, p_items jsonb, p_shipping jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare it jsonb; pr public.products; q int; sub numeric := 0; lines jsonb := '[]'::jsonb; ship numeric; oid bigint; v_mask text; v_snap jsonb; v_color text; v_size text;
        v_vend text := left(btrim(coalesce(p_snapshot->>'vendedor','')), 60);
        v_unit text := left(btrim(coalesce(p_shipping->>'unit','')), 120);
        v_pickup boolean := coalesce(p_shipping->>'code','') = 'retirada';
begin
  if p_customer is null then
    if not v_pickup then raise exception 'Cadastro obrigatório para entrega'; end if;
    if length(btrim(coalesce(p_snapshot->>'nome',''))) < 5 or length(regexp_replace(coalesce(p_snapshot->>'whatsapp',''),'\D','','g')) not between 10 and 11 then
      raise exception 'Informe nome completo e WhatsApp';
    end if;
    v_snap := jsonb_build_object('nome', btrim(p_snapshot->>'nome'), 'whatsapp', regexp_replace(p_snapshot->>'whatsapp','\D','','g'), 'retirada_sem_cadastro', true, 'vendedor', v_vend);
  else
    select cpf_mask into v_mask from public.customers where id = p_customer;
    if not found then raise exception 'Cliente não encontrado'; end if;
    v_snap := (coalesce(p_snapshot,'{}'::jsonb) - 'cpf') || jsonb_build_object('cpf_mask', v_mask, 'vendedor', v_vend);
  end if;
  if v_pickup and v_unit <> '' then v_snap := v_snap || jsonb_build_object('unidade', v_unit); end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 50 then
    raise exception 'Carrinho vazio ou inválido';
  end if;
  for it in select * from jsonb_array_elements(p_items) loop
    select * into pr from public.products where id = it->>'id' and active and not sold_out;
    if not found then raise exception 'Produto indisponível'; end if;
    if not v_pickup and public.product_pickup_only(pr) then
      raise exception '% só pode ser retirado na loja', pr.name;
    end if;
    q := coalesce((it->>'qty')::int, 1);
    if q < 1 or q > 20 then raise exception 'Quantidade inválida'; end if;
    v_size := left(btrim(coalesce(it->>'size','')), 20);
    if v_size <> '' and v_size = any (array(select btrim(x) from unnest(string_to_array(pr.sizes_out, ',')) x)) then
      raise exception 'O tamanho % de % está esgotado', v_size, pr.name;
    end if;
    v_color := left(btrim(coalesce(it->>'color','')), 40);
    if btrim(pr.colors) <> '' then
      if v_color = '' or not (v_color = any (array(select btrim(split_part(c, ':', 1)) from unnest(string_to_array(pr.colors, ',')) c))) then
        raise exception 'Escolha uma cor disponível para %', pr.name;
      end if;
    else
      v_color := '';
    end if;
    sub := sub + pr.price * q;
    lines := lines || jsonb_build_object('id',pr.id,'name',pr.name,'ref',pr.ref,'size',v_size,'color',v_color,'qty',q,'price',pr.price);
  end loop;
  ship := greatest(coalesce((p_shipping->>'price')::numeric, 0), 0);
  insert into public.orders (customer_id, customer, items, subtotal, shipping, shipping_price, total)
  values (p_customer, v_snap, lines, sub, p_shipping, ship, sub + ship)
  returning id into oid;
  return jsonb_build_object('id', oid, 'subtotal', sub, 'shipping', ship, 'total', sub + ship, 'items', lines);
end $$;
revoke all on function public.create_order(uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.create_order(uuid, jsonb, jsonb, jsonb) to service_role;
