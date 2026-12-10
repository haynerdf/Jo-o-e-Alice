-- 003 · Dados iniciais (configurações, categorias e produtos já cadastrados).
-- As fotos ficam em imagens/<id>.jpg dentro do site.

insert into public.settings (id, name, whats, notice, banner_title, banner_text, hours, address, instagram, maps_url) values
(1, 'João e Alice Kids', '5563999341818', 'Frete grátis em compras acima de R$ 200,00',
 'A Maior e Melhor Loja de Enxoval de Bebê, Roupa Infantil e Móveis do Tocantins',
 'Conjuntos, vestidos, bermudas e calças para os pequenos. Escolha o tamanho e faça o pedido pelo WhatsApp.',
 'Seg a Sáb, 8h às 18h', '104 Norte, Rua NE 1, LT 11, Palmas – Tocantins', '@joaoealicekids',
 'https://www.google.com/maps/search/?api=1&query=Jo%C3%A3o%20e%20Alice%20Kids%20104%20Norte%2C%20Rua%20NE%201%2C%20LT%2011%2C%20Palmas%20%E2%80%93%20Tocantins')
on conflict (id) do nothing;

insert into public.categories (id, name, emoji, "order") values
('xmxg4406h','VESTIDO','',1), ('xmxg4544h','CONJUNTO','',2), ('xmxg5fbd6','ENXOVAL','',3),
('xmxhfo0iw','BOLSA MATERNIDADE','',4), ('xmxhfpjcs','KIT BERÇO','',5), ('xmxho7nkp','MOVEIS','',6)
on conflict (id) do nothing;

insert into public.products (id, name, ref, price, old_price, cat, sizes, emoji, "desc", featured, active, sold_out, img, weight_kg, height_cm, width_cm, length_cm) values
('xmxg45oi1','VESTIDO BLOGUEIRA','1',99.99,0,'xmxg4406h','2,4,6,8','','LINDO VESTIDO BLOGUEIRA',true,true,false,'imagens/xmxg45oi1.jpg',0.5,6,22,28),
('xmxg47bk0','VESTIDO NATAL','2',89.99,0,'xmxg4406h','2,4,6,8','🧸','VESTIDO LINDO PARA SEU NATAL',true,true,false,'imagens/xmxg47bk0.jpg',0.5,6,22,28),
('xmxg48mjz','CONJUNTO BLOGUEIRA','3',89.99,0,'xmxg4544h','2,4,6,8','','',true,true,false,'imagens/xmxg48mjz.jpg',0.4,5,20,26),
('xmxg48qgf','SAIDA MATERNIDADE','4',149.99,0,'xmxg5fbd6','UNICO','','',true,true,false,'imagens/xmxg48qgf.jpg',0.4,5,20,26),
('xmxg7whsh','CONJUNTO MAURICINHO','5',99.99,0,'xmxg4544h','2,4,6,8','🧸','CONJUNTO MAURICINHO EM LINHO',true,true,false,'imagens/xmxg7whsh.jpg',0.4,5,20,26),
('xmxg84qzb','MACACAO BEBÊ','6',89.99,0,'xmxg5fbd6','P,M,G','🧸','MACACAO LISO LOOKDAY 100% ALGODÃO',true,true,false,'imagens/xmxg84qzb.jpg',0.4,5,20,26),
('xmxg87cl1','BODY VESTIDO','7',59.99,0,'xmxg5fbd6','P,M,G','🧸','MARCA BOMBOOLÊ MALHA MARISOL',true,true,false,'imagens/xmxg87cl1.jpg',0.4,5,20,26),
('xmxho8ech','ROUPEIRO FLIP','',0,0,'xmxho7nkp','3 PORTAS','🧸','ROUPEIRO FLIP 3 PORTAS 2 GAVETAS 100%MDF MARCA:RELLER',true,true,false,'imagens/xmxho8ech.jpg',45,180,100,50)
on conflict (id) do nothing;
