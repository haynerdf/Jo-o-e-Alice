-- 006: acesso do painel de edição.
-- is_admin() (já existente) libera as regras de escrita de produtos, categorias, loja, frete, pedidos e clientes.
-- Aqui ficam: (1) o primeiro acesso do dono, com código de uso único; (2) a leitura do CPF para nota fiscal.

-- (1) Primeiro acesso: quem estiver logado e souber o código vira administrador (uma única vez).
create or replace function public.claim_admin(p_code text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare v_email text := lower(coalesce(auth.jwt() ->> 'email', '')); v_hash text;
begin
  if v_email = '' then raise exception 'Faça login primeiro'; end if;
  if exists (select 1 from public.admins where lower(email) = v_email) then return true; end if;
  if exists (select 1 from public.admins) then raise exception 'O administrador já foi definido'; end if;
  if not public.rate_hit('claim:' || v_email, 5, interval '1 hour') then raise exception 'Muitas tentativas. Aguarde um pouco.'; end if;
  select decrypted_secret into v_hash from vault.decrypted_secrets where name = 'admin_claim_hash';
  if v_hash is null or encode(extensions.digest(coalesce(btrim(p_code), ''), 'sha256'), 'hex') <> v_hash then
    raise exception 'Código inválido';
  end if;
  insert into public.admins (email) values (v_email);
  delete from vault.secrets where name = 'admin_claim_hash';   -- código de uso único
  return true;
end $$;
revoke execute on function public.claim_admin(text) from public, anon;
grant  execute on function public.claim_admin(text) to authenticated;

-- (2) CPF completo só para administrador (nota fiscal). A lista de clientes mostra apenas o CPF mascarado.
create or replace function public.admin_customer_cpf(p_id uuid)
returns text language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_admin() then raise exception 'Acesso negado'; end if;
  return (select private.cpf_decrypt(cpf_enc) from public.customers where id = p_id);
end $$;
revoke execute on function public.admin_customer_cpf(uuid) from public, anon;
grant  execute on function public.admin_customer_cpf(uuid) to authenticated;
