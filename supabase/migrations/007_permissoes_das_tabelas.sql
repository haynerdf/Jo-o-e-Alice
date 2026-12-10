-- 007: permissões das tabelas (grants). As regras de linha (RLS) continuam decidindo QUEM pode o quê;
-- sem estes grants o navegador recebia "permission denied" ao ler a vitrine.

-- Vitrine (visitante sem login): só lê o que é público.
grant usage on schema public to anon, authenticated;
grant select on public.products, public.categories, public.settings to anon;

-- Painel (usuário logado; as regras RLS ainda exigem is_admin()).
grant select, insert, update, delete on public.products, public.categories to authenticated;
grant select, update on public.settings, public.shipping_config to authenticated;
grant select on public.orders to authenticated;
grant update (status) on public.orders to authenticated;
-- Clientes: leitura só das colunas necessárias (sem CPF cifrado, índice do CPF nem chave de edição).
grant select (id, nome, email, whatsapp, cep, endereco, numero, complemento, bairro, cidade, uf, cpf_mask, created_at, updated_at) on public.customers to authenticated;

-- Servidor (Edge Functions)
grant all on all tables in schema public to service_role;
grant usage on all sequences in schema public to service_role;
