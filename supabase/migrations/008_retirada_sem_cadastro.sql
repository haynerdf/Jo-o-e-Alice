-- Retirada na loja: pedido sem cadastro completo (só nome e WhatsApp).
alter table public.orders alter column customer_id drop not null;

create or replace function public.create_order(p_customer uuid, p_snapshot jsonb, p_items jsonb, p_shipping jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare it jsonb; pr public.products; q int; sub numeric := 0; lines jsonb := '[]'::jsonb; ship numeric; oid bigint; v_mask text; v_snap jsonb;
begin
  if p_customer is null then
    -- sem cadastro: só vale para retirada na loja, com nome e telefone
    if coalesce(p_shipping->>'code','') <> 'retirada' then raise exception 'Cadastro obrigatório para entrega'; end if;
    if length(btrim(coalesce(p_snapshot->>'nome',''))) < 5 or length(regexp_replace(coalesce(p_snapshot->>'whatsapp',''),'\D','','g')) not between 10 and 11 then
      raise exception 'Informe nome completo e WhatsApp';
    end if;
    v_snap := jsonb_build_object('nome', btrim(p_snapshot->>'nome'), 'whatsapp', regexp_replace(p_snapshot->>'whatsapp','\D','','g'), 'retirada_sem_cadastro', true);
  else
    select cpf_mask into v_mask from public.customers where id = p_customer;
    if not found then raise exception 'Cliente não encontrado'; end if;
    v_snap := (coalesce(p_snapshot,'{}'::jsonb) - 'cpf') || jsonb_build_object('cpf_mask', v_mask);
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
