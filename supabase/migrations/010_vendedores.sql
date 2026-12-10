-- Vendedores: nome e foto para cada WhatsApp; o pedido guarda para qual vendedor foi enviado.
alter table public.settings
  add column if not exists whats_name   text not null default '',
  add column if not exists whats_photo  text not null default '',
  add column if not exists whats2_name  text not null default '',
  add column if not exists whats2_photo text not null default '';

-- create_order: o pedido sem cadastro (retirada) também guarda o vendedor escolhido
create or replace function public.create_order(p_customer uuid, p_snapshot jsonb, p_items jsonb, p_shipping jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare it jsonb; pr public.products; q int; sub numeric := 0; lines jsonb := '[]'::jsonb; ship numeric; oid bigint; v_mask text; v_snap jsonb;
        v_vend text := left(btrim(coalesce(p_snapshot->>'vendedor','')), 60);
begin
  if p_customer is null then
    if coalesce(p_shipping->>'code','') <> 'retirada' then raise exception 'Cadastro obrigatório para entrega'; end if;
    if length(btrim(coalesce(p_snapshot->>'nome',''))) < 5 or length(regexp_replace(coalesce(p_snapshot->>'whatsapp',''),'\D','','g')) not between 10 and 11 then
      raise exception 'Informe nome completo e WhatsApp';
    end if;
    v_snap := jsonb_build_object('nome', btrim(p_snapshot->>'nome'), 'whatsapp', regexp_replace(p_snapshot->>'whatsapp','\D','','g'), 'retirada_sem_cadastro', true, 'vendedor', v_vend);
  else
    select cpf_mask into v_mask from public.customers where id = p_customer;
    if not found then raise exception 'Cliente não encontrado'; end if;
    v_snap := (coalesce(p_snapshot,'{}'::jsonb) - 'cpf') || jsonb_build_object('cpf_mask', v_mask, 'vendedor', v_vend);
  end if;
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
  values (p_customer, v_snap, lines, sub, p_shipping, ship, sub + ship)
  returning id into oid;
  return jsonb_build_object('id', oid, 'subtotal', sub, 'shipping', ship, 'total', sub + ship, 'items', lines);
end $$;
