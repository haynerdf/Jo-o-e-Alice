-- 2º número de WhatsApp (opcional) exibido no rodapé
alter table public.settings add column if not exists whats2 text not null default '';
