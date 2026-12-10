-- Foto da loja exibida no cartão de endereço do rodapé
alter table public.settings add column if not exists store_photo text not null default '';
