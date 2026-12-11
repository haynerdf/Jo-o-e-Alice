---
name: produto-por-codigo
description: Use quando o usuário mandar foto de produto/etiqueta da loja João e Alice, ou pedir para localizar, cadastrar, acertar estoque ou preço de um produto. O produto é sempre identificado pelo CÓDIGO INTERNO da etiqueta (ex.: "Cód: 681"), que é o mesmo do sistema da loja e vai na coluna `ref` da tabela `products` no Supabase.
---

# Localizar produto pelo código interno

## Regra
O identificador do produto é o **código interno** impresso na etiqueta amarela ("Cód: 681").
No sistema de gestão da loja, Código = Cód.Interno = Código Barra (ex.: 681 → MEIA BICHINHO).
No site, esse código fica em `public.products.ref` (texto). **Nunca** use o `id` (aleatório, ex.: `xmae5ece4`) nem o nome para localizar.

Supabase project: `wyfkfqeyrddxuzdftqsu`.

## Passos
1. Leia a etiqueta: código (`Cód`), descrição e preço (R$ … UN). Se algum estiver ilegível, pergunte antes de gravar.
2. Localize: `select id, name, ref, price, stock, cat, active from public.products where ref = '<código>';`
3. Se **existe**: atualize só o que foi pedido (`stock`, e `price` se a etiqueta divergir — avise a diferença).
4. Se **não existe**: cadastre com `id` = `'xm' || substr(md5(random()::text),1,7)`, `name` = descrição da etiqueta (MAIÚSCULAS), `ref` = código, `price` = preço da etiqueta, `stock` = quantidade informada, `active` = true e `cat` = a categoria mais próxima (consulte `public.categories`).
5. Confirme ao usuário em tabela: código, nome, preço, estoque, categoria.

## Exemplo
Etiqueta "Cód: 681 · MEIA BICHINHO · R$ 19,99", 48 unidades →
`ref='681'`, `name='MEIA BICHINHO'`, `price=19.99`, `stock=48`, categoria ENXOVAL.
