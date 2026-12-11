-- Cores por produto, guia de medidas (texto editável) e avaliações moderadas.
alter table public.products add column if not exists colors text not null default '';
alter table public.settings add column if not exists size_guide text not null default '';

-- Avaliações: o cliente envia (Edge Function "checkout", ação review); só aparecem as aprovadas.
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  product_id text not null references public.products(id) on delete cascade,
  nome text not null check (char_length(nome) between 2 and 40),
  rating int not null check (rating between 1 and 5),
  comment text not null default '' check (char_length(comment) <= 500),
  approved boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists reviews_product_idx on public.reviews (product_id) where approved;
alter table public.reviews enable row level security;
create policy reviews_read_approved on public.reviews for select to anon, authenticated using (approved);
create policy reviews_admin_all on public.reviews for all to authenticated using (public.is_admin()) with check (public.is_admin());
grant select on public.reviews to anon, authenticated;
grant update, delete on public.reviews to authenticated;
grant all on public.reviews to service_role;

create or replace view public.product_ratings with (security_invoker = on) as
  select product_id, round(avg(rating)::numeric, 1) as avg, count(*)::int as n from public.reviews where approved group by product_id;
grant select on public.product_ratings to anon, authenticated;

-- create_order: guarda a cor escolhida e confere se ela existe no produto
create or replace function public.create_order(p_customer uuid, p_snapshot jsonb, p_items jsonb, p_shipping jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare it jsonb; pr public.products; q int; sub numeric := 0; lines jsonb := '[]'::jsonb; ship numeric; oid bigint; v_mask text; v_snap jsonb; v_color text;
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
    v_color := left(btrim(coalesce(it->>'color','')), 40);
    if btrim(pr.colors) <> '' then
      if v_color = '' or not (v_color = any (array(select btrim(split_part(c, ':', 1)) from unnest(string_to_array(pr.colors, ',')) c))) then
        raise exception 'Escolha uma cor disponível para %', pr.name;
      end if;
    else
      v_color := '';
    end if;
    sub := sub + pr.price * q;
    lines := lines || jsonb_build_object('id',pr.id,'name',pr.name,'ref',pr.ref,'size',coalesce(it->>'size',''),'color',v_color,'qty',q,'price',pr.price);
  end loop;
  ship := greatest(coalesce((p_shipping->>'price')::numeric, 0), 0);
  insert into public.orders (customer_id, customer, items, subtotal, shipping, shipping_price, total)
  values (p_customer, v_snap, lines, sub, p_shipping, ship, sub + ship)
  returning id into oid;
  return jsonb_build_object('id', oid, 'subtotal', sub, 'shipping', ship, 'total', sub + ship, 'items', lines);
end $$;
