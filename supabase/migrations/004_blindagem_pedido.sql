-- 004: pedido e cadastro só passam pela Edge Function "checkout".
-- Motivo: o navegador não pode decidir o valor do frete nem criar clientes/pedidos em massa.

-- Controle de tentativas por IP (acessível apenas pelo servidor)
create table if not exists public.rate_limits (
  key text not null,
  at  timestamptz not null default now()
);
create index if not exists rate_limits_key_at on public.rate_limits (key, at desc);
alter table public.rate_limits enable row level security;   -- sem policies: anon/authenticated não leem nem escrevem
revoke all on public.rate_limits from anon, authenticated;

-- Registra uma tentativa e diz se ainda está dentro do limite.
create or replace function public.rate_hit(p_key text, p_max int, p_window interval)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare n int;
begin
  delete from public.rate_limits where at < now() - interval '1 day';
  select count(*) into n from public.rate_limits where key = p_key and at > now() - p_window;
  if n >= p_max then return false; end if;
  insert into public.rate_limits (key) values (p_key);
  return true;
end $$;

-- A partir de agora só o servidor (service_role) executa estas funções.
revoke execute on function public.rate_hit(text, int, interval) from public, anon, authenticated;
revoke execute on function public.save_customer(jsonb, uuid)    from public, anon, authenticated;
revoke execute on function public.create_order(uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant  execute on function public.rate_hit(text, int, interval) to service_role;
grant  execute on function public.save_customer(jsonb, uuid)    to service_role;
grant  execute on function public.create_order(uuid, jsonb, jsonb, jsonb) to service_role;
-- get_customer continua público: exige a chave de edição (uuid) que só o próprio aparelho possui.
