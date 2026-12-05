# Catálogo de cosméticos (Ateliê 2.0)

> Arquivo gerado por `lune run tools/gen_cosmetic_catalog`. Não edite à mão:
> mude `src/shared/Config/CosmeticCatalog.luau`, `CatalogSlime.luau` ou `CatalogOutfits.luau` e gere de novo.

- 155 acessórios de slime (cabeça, rosto, costas, corpo, rastro, efeito)
- 88 itens de traje do personagem e skins da Pistola de Vácuo
- 21 temas, 20 pacotes por tema, 52 produtos Robux
- Só visual: nenhum item muda Poder, renda, captura, sorte ou luta.
- Regra de ouro: todo item tem preço em moedas. Robux é só um atalho.

## Eventos sazonais

As janelas voltam todo ano (UTC). Itens de evento só ficam à venda durante o evento.

| Evento | Quando | Ligado |
|---|---|---|
| natal | Natal (15/12 a 06/01) | sim |
| ano_novo | Ano Novo (26/12 a 06/01) | sim |
| carnaval | Carnaval (Páscoa -57 a Páscoa -46 dias) | não (preparado) |
| pascoa | Páscoa (Páscoa -14 a Páscoa +1 dias) | não (preparado) |
| namorados | Dia dos Namorados (01/06 a 13/06) | não (preparado) |
| junina | Festa Junina (01/06 a 15/07) | não (preparado) |
| halloween | Halloween (18/10 a 02/11) | não (preparado) |

Para testar no Studio: atributo `ForcarEventoCosmetico` no Workspace (ex.: `halloween,pascoa`).

## Preços por raridade

| Raridade | Moedas | Robux |
|---|---|---|
| Comum | 500 | - |
| Incomum | 1.500 | - |
| Raro | 5.000 | - |
| Épico | 15.000 | - |
| Lendário | 40.000 | 149 |
| Mítico | 100.000 | 299 |

Loja do dia: 8 itens, troca à meia-noite UTC, 20% de desconto em moedas. Pacotes: 25% de desconto.

## Acessórios de slime

| id | Nome | Tema | Lugar | Raridade | Moedas | Robux | Temporada |
|---|---|---|---|---|---|---|---|
| orelhas_gatinho | Orelhas de Gatinho | Fofos | cabeca | Comum | 500 | - | o ano todo |
| orelhas_coelho | Orelhas de Coelho | Fofos | cabeca | Incomum | 1.500 | - | o ano todo |
| coracao_topo | Coraçãozinho | Fofos | cabeca | Comum | 500 | - | o ano todo |
| laco_lilas | Laço Lilás | Fofos | cabeca | Incomum | 1.500 | - | o ano todo |
| bochechas_rosadas | Bochechas Rosadas | Fofos | rosto | Comum | 500 | - | o ano todo |
| oculos_coracao | Óculos de Coração | Fofos | rosto | Incomum | 1.500 | - | o ano todo |
| asinhas_fada | Asinhas de Fada | Fofos | costas | Raro | 5.000 | - | o ano todo |
| corpo_bolinhas | Estampa de Bolinhas | Fofos | corpo | Raro | 5.000 | - | o ano todo |
| efeito_estrelinhas | Estrelinhas | Fofos | efeito | Epico | 15.000 | - | o ano todo |
| rastro_coracoes | Rastro de Corações | Fofos | rastro | Lendario | 40.000 | 149 | o ano todo |
| oculos_protecao | Óculos de Proteção | Laboratório | rosto | Comum | 500 | - | o ano todo |
| jaleco_mini | Jaleco Mini | Laboratório | corpo | Incomum | 1.500 | - | o ano todo |
| tubo_ensaio | Tubo de Ensaio | Laboratório | cabeca | Raro | 5.000 | - | o ano todo |
| mochila_tanque | Tanque de Gosma | Laboratório | costas | Epico | 15.000 | - | o ano todo |
| atomo_orbita | Átomo em Órbita | Laboratório | cabeca | Lendario | 40.000 | 149 | o ano todo |
| efeito_bolhas_quimicas | Bolhas Químicas | Laboratório | efeito | Raro | 5.000 | - | o ano todo |
| mochila_amostras | Mochila de Amostras | Laboratório | costas | Incomum | 1.500 | - | o ano todo |
| rastro_quimico | Rastro Químico | Laboratório | rastro | Incomum | 1.500 | - | o ano todo |
| capacete_astronauta | Capacete de Astronauta | Espaço | cabeca | Epico | 15.000 | - | o ano todo |
| antenas_alien | Antenas de Alien | Espaço | cabeca | Incomum | 1.500 | - | o ano todo |
| visor_espacial | Visor Espacial | Espaço | rosto | Incomum | 1.500 | - | o ano todo |
| jetpack | Mochila a Jato | Espaço | costas | Lendario | 40.000 | 149 | o ano todo |
| anel_saturno | Anel de Saturno | Espaço | corpo | Raro | 5.000 | - | o ano todo |
| corpo_galaxia | Galáxia | Espaço | corpo | Mitico | 100.000 | 299 | o ano todo |
| efeito_poeira_estelar | Poeira Estelar | Espaço | efeito | Epico | 15.000 | - | o ano todo |
| rastro_cometa | Rastro de Cometa | Espaço | rastro | Raro | 5.000 | - | o ano todo |
| donut_cabeca | Donut | Comida | cabeca | Comum | 500 | - | o ano todo |
| sorvete_cabeca | Sorvete | Comida | cabeca | Incomum | 1.500 | - | o ano todo |
| pizza_fatia | Fatia de Pizza | Comida | cabeca | Raro | 5.000 | - | o ano todo |
| oculos_limao | Óculos de Limão | Comida | rosto | Incomum | 1.500 | - | o ano todo |
| torrada_costas | Torrada | Comida | costas | Comum | 500 | - | o ano todo |
| corpo_morango | Morango | Comida | corpo | Epico | 15.000 | - | o ano todo |
| efeito_granulado | Granulado | Comida | efeito | Raro | 5.000 | - | o ano todo |
| rastro_calda | Rastro de Calda | Comida | rastro | Lendario | 40.000 | 149 | o ano todo |
| coroa_real | Coroa Real | Fantasia | cabeca | Lendario | 40.000 | 149 | o ano todo |
| elmo_cavaleiro | Elmo de Cavaleiro | Fantasia | cabeca | Epico | 15.000 | - | o ano todo |
| tiara_princesa | Tiara de Princesa | Fantasia | cabeca | Raro | 5.000 | - | o ano todo |
| capa_real | Capa Real | Fantasia | costas | Raro | 5.000 | - | o ano todo |
| escudo_costas | Escudo | Fantasia | costas | Incomum | 1.500 | - | o ano todo |
| efeito_magia | Faíscas Mágicas | Fantasia | efeito | Epico | 15.000 | - | o ano todo |
| rastro_encantado | Rastro Encantado | Fantasia | rastro | Mitico | 100.000 | 299 | o ano todo |
| chapeu_pirata | Chapéu Pirata | Pirata | cabeca | Raro | 5.000 | - | o ano todo |
| tapa_olho | Tapa-olho | Pirata | rosto | Comum | 500 | - | o ano todo |
| bandana_pirata | Bandana Pirata | Pirata | cabeca | Incomum | 1.500 | - | o ano todo |
| papagaio | Papagaio Amigo | Pirata | costas | Epico | 15.000 | - | o ano todo |
| mochila_bau | Baú do Tesouro | Pirata | costas | Raro | 5.000 | - | o ano todo |
| corpo_marinheiro | Listras de Marinheiro | Pirata | corpo | Incomum | 1.500 | - | o ano todo |
| rastro_mar | Rastro do Mar | Pirata | rastro | Raro | 5.000 | - | o ano todo |
| efeito_moedas | Chuva de Moedas | Pirata | efeito | Lendario | 40.000 | 149 | o ano todo |
| faixa_ninja | Faixa Ninja | Ninja | cabeca | Comum | 500 | - | o ano todo |
| mascara_ninja | Máscara Ninja | Ninja | rosto | Incomum | 1.500 | - | o ano todo |
| katana_costas | Katana de Treino | Ninja | costas | Raro | 5.000 | - | o ano todo |
| estrela_ninja | Estrela Ninja | Ninja | cabeca | Raro | 5.000 | - | o ano todo |
| corpo_ninja | Roupa Ninja | Ninja | corpo | Epico | 15.000 | - | o ano todo |
| efeito_fumaca | Fumaça Ninja | Ninja | efeito | Lendario | 40.000 | 149 | o ano todo |
| rastro_sombra | Rastro de Sombra | Ninja | rastro | Incomum | 1.500 | - | o ano todo |
| fones_ouvido | Fones de Ouvido | Música | cabeca | Incomum | 1.500 | - | o ano todo |
| nota_musical | Nota Musical | Música | cabeca | Comum | 500 | - | o ano todo |
| oculos_rock | Óculos de Rock | Música | rosto | Raro | 5.000 | - | o ano todo |
| violao_costas | Violão | Música | costas | Epico | 15.000 | - | o ano todo |
| corpo_teclado | Teclado de Piano | Música | corpo | Raro | 5.000 | - | o ano todo |
| efeito_notas | Notas no Ar | Música | efeito | Lendario | 40.000 | 149 | o ano todo |
| gorro_dj | Gorro de DJ | Música | cabeca | Comum | 500 | - | o ano todo |
| rastro_ritmo | Rastro do Ritmo | Música | rastro | Raro | 5.000 | - | o ano todo |
| visor_neon | Visor Neon | Neon | rosto | Raro | 5.000 | - | o ano todo |
| oculos_pixel | Óculos de Pixel | Neon | rosto | Comum | 500 | - | o ano todo |
| orelhas_neon | Orelhas Neon | Neon | cabeca | Incomum | 1.500 | - | o ano todo |
| moicano_neon | Moicano Neon | Neon | cabeca | Epico | 15.000 | - | o ano todo |
| asas_digitais | Asas Digitais | Neon | costas | Lendario | 40.000 | 149 | o ano todo |
| corpo_grade_neon | Grade Neon | Neon | corpo | Epico | 15.000 | - | o ano todo |
| efeito_pixels | Pixels | Neon | efeito | Raro | 5.000 | - | o ano todo |
| rastro_neon | Rastro Neon | Neon | rastro | Incomum | 1.500 | - | o ano todo |
| coroa_flores | Coroa de Flores | Natureza | cabeca | Incomum | 1.500 | - | o ano todo |
| broto | Broto | Natureza | cabeca | Comum | 500 | - | o ano todo |
| chapeu_cogumelo | Chapéu de Cogumelo | Natureza | cabeca | Raro | 5.000 | - | o ano todo |
| oculos_folha | Óculos de Folha | Natureza | rosto | Incomum | 1.500 | - | o ano todo |
| asas_borboleta | Asas de Borboleta | Natureza | costas | Epico | 15.000 | - | o ano todo |
| corpo_musgo | Musgo | Natureza | corpo | Raro | 5.000 | - | o ano todo |
| efeito_folhas | Folhas ao Vento | Natureza | efeito | Lendario | 40.000 | 149 | o ano todo |
| rastro_petalas | Rastro de Pétalas | Natureza | rastro | Raro | 5.000 | - | o ano todo |
| oculos_sol | Óculos de Sol | Praia | rosto | Comum | 500 | - | o ano todo |
| chapeu_praia | Chapéu de Praia | Praia | cabeca | Incomum | 1.500 | - | o ano todo |
| estrela_mar | Estrela-do-mar | Praia | cabeca | Comum | 500 | - | o ano todo |
| snorkel | Snorkel | Praia | rosto | Incomum | 1.500 | - | o ano todo |
| prancha_surf | Prancha de Surfe | Praia | costas | Raro | 5.000 | - | o ano todo |
| corpo_boia | Boia | Praia | corpo | Epico | 15.000 | - | o ano todo |
| efeito_bolhas | Bolhinhas | Praia | efeito | Raro | 5.000 | - | o ano todo |
| rastro_onda | Rastro de Onda | Praia | rastro | Epico | 15.000 | - | o ano todo |
| bola_topo | Bola | Esportes | cabeca | Comum | 500 | - | o ano todo |
| bone_esportivo | Boné Esportivo | Esportes | cabeca | Incomum | 1.500 | - | o ano todo |
| apito | Apito | Esportes | rosto | Comum | 500 | - | o ano todo |
| medalha_ouro | Medalha de Ouro | Esportes | rosto | Epico | 15.000 | - | o ano todo |
| chuteiras | Chuteiras | Esportes | corpo | Raro | 5.000 | - | o ano todo |
| trofeu_costas | Troféu | Esportes | costas | Lendario | 40.000 | 149 | o ano todo |
| corpo_uniforme | Uniforme Listrado | Esportes | corpo | Raro | 5.000 | - | o ano todo |
| rastro_esportivo | Rastro Veloz | Esportes | rastro | Incomum | 1.500 | - | o ano todo |
| chapeu_festa | Chapéu de Festa | Festa | cabeca | Comum | 500 | - | o ano todo |
| bolo_cabeca | Bolinho com Vela | Festa | cabeca | Raro | 5.000 | - | o ano todo |
| lingua_sogra | Língua de Sogra | Festa | rosto | Incomum | 1.500 | - | o ano todo |
| balao_costas | Balão | Festa | costas | Raro | 5.000 | - | o ano todo |
| presente_costas | Presente | Festa | costas | Incomum | 1.500 | - | o ano todo |
| corpo_confeitado | Cobertura de Bolo | Festa | corpo | Epico | 15.000 | - | o ano todo |
| efeito_confete | Confete | Festa | efeito | Lendario | 40.000 | 149 | o ano todo |
| rastro_festa | Rastro de Festa | Festa | rastro | Incomum | 1.500 | - | o ano todo |
| gorro_elfo | Gorro de Elfo | Natal | cabeca | Incomum | 1.500 | - | Natal |
| sino_dourado | Sino Dourado | Natal | cabeca | Comum | 500 | - | Natal |
| oculos_floco | Óculos Floco de Neve | Natal | rosto | Incomum | 1.500 | - | Natal |
| bengala_doce | Bengala Doce | Natal | costas | Raro | 5.000 | - | Natal |
| corpo_biscoito | Biscoito de Gengibre | Natal | corpo | Epico | 15.000 | - | Natal |
| efeito_neve | Flocos de Neve | Natal | efeito | Lendario | 40.000 | 149 | Natal |
| rastro_bengala | Rastro Doce | Natal | rastro | Raro | 5.000 | - | Natal |
| cartola_brilho | Cartola Brilhante | Ano Novo | cabeca | Raro | 5.000 | - | Ano Novo |
| tiara_estrela | Tiara de Estrela | Ano Novo | cabeca | Incomum | 1.500 | - | Ano Novo |
| oculos_festa | Óculos de Festa | Ano Novo | rosto | Incomum | 1.500 | - | Ano Novo |
| capa_lantejoula | Capa de Lantejoulas | Ano Novo | costas | Epico | 15.000 | - | Ano Novo |
| corpo_dourado | Banho de Ouro | Ano Novo | corpo | Lendario | 40.000 | 149 | Ano Novo |
| efeito_fogos | Fogos de Artifício | Ano Novo | efeito | Mitico | 100.000 | 299 | Ano Novo |
| rastro_confete_dourado | Rastro de Confete Dourado | Ano Novo | rastro | Raro | 5.000 | - | Ano Novo |
| abobora_cabeca | Aboborinha | Halloween | cabeca | Comum | 500 | - | Halloween |
| chapeu_bruxa | Chapéu de Bruxa | Halloween | cabeca | Incomum | 1.500 | - | Halloween |
| morcego_cabeca | Morceguinho | Halloween | cabeca | Raro | 5.000 | - | Halloween |
| mascara_fantasminha | Máscara de Fantasminha | Halloween | rosto | Incomum | 1.500 | - | Halloween |
| capa_vampiro | Capa de Vampiro | Halloween | costas | Epico | 15.000 | - | Halloween |
| corpo_abobora | Abóbora | Halloween | corpo | Raro | 5.000 | - | Halloween |
| efeito_morcegos | Revoada Sombria | Halloween | efeito | Lendario | 40.000 | 149 | Halloween |
| rastro_fantasma | Rastro Fantasma | Halloween | rastro | Incomum | 1.500 | - | Halloween |
| tiara_coracoes | Tiara de Corações | Namorados | cabeca | Raro | 5.000 | - | Dia dos Namorados |
| coroa_rosas | Coroa de Rosas | Namorados | cabeca | Epico | 15.000 | - | Dia dos Namorados |
| bochechas_coracao | Bochechas de Coração | Namorados | rosto | Comum | 500 | - | Dia dos Namorados |
| asas_cupido | Asas de Cupido | Namorados | costas | Epico | 15.000 | - | Dia dos Namorados |
| corpo_coracoes | Estampa de Corações | Namorados | corpo | Raro | 5.000 | - | Dia dos Namorados |
| efeito_coracoes | Corações no Ar | Namorados | efeito | Lendario | 40.000 | 149 | Dia dos Namorados |
| rastro_rosa | Rastro Rosa | Namorados | rastro | Incomum | 1.500 | - | Dia dos Namorados |
| orelhas_pascoa | Orelhas de Páscoa | Páscoa | cabeca | Incomum | 1.500 | - | Páscoa |
| casca_ovo | Casca de Ovo | Páscoa | cabeca | Comum | 500 | - | Páscoa |
| focinho_coelho | Focinho de Coelho | Páscoa | rosto | Comum | 500 | - | Páscoa |
| cesta_ovos | Cesta de Ovos | Páscoa | costas | Raro | 5.000 | - | Páscoa |
| corpo_ovo_pintado | Ovo Pintado | Páscoa | corpo | Epico | 15.000 | - | Páscoa |
| efeito_confete_pastel | Confete Pastel | Páscoa | efeito | Raro | 5.000 | - | Páscoa |
| rastro_pastel | Rastro Pastel | Páscoa | rastro | Lendario | 40.000 | 149 | Páscoa |
| mascara_carnaval | Máscara de Carnaval | Carnaval | rosto | Incomum | 1.500 | - | Carnaval |
| tiara_plumas | Tiara de Plumas | Carnaval | cabeca | Raro | 5.000 | - | Carnaval |
| confete_cabeca | Chuva de Confete | Carnaval | cabeca | Comum | 500 | - | Carnaval |
| sombrinha_frevo | Sombrinha Colorida | Carnaval | costas | Epico | 15.000 | - | Carnaval |
| corpo_lantejoulas | Lantejoulas | Carnaval | corpo | Epico | 15.000 | - | Carnaval |
| efeito_serpentina | Serpentina | Carnaval | efeito | Raro | 5.000 | - | Carnaval |
| rastro_carnaval | Rastro de Carnaval | Carnaval | rastro | Lendario | 40.000 | 149 | Carnaval |
| chapeu_palha | Chapéu de Palha | Festa Junina | cabeca | Comum | 500 | - | Festa Junina |
| milho_cabeca | Espiga de Milho | Festa Junina | cabeca | Incomum | 1.500 | - | Festa Junina |
| lenco_xadrez | Lenço Xadrez | Festa Junina | rosto | Incomum | 1.500 | - | Festa Junina |
| bigode_festa | Bigodinho Pintado | Festa Junina | rosto | Comum | 500 | - | Festa Junina |
| bandeirinhas | Bandeirinhas | Festa Junina | costas | Epico | 15.000 | - | Festa Junina |
| corpo_xadrez | Xadrez Caipira | Festa Junina | corpo | Raro | 5.000 | - | Festa Junina |
| efeito_fagulhas | Fagulhas de Fogueira | Festa Junina | efeito | Raro | 5.000 | - | Festa Junina |
| rastro_bandeirinhas | Rastro de Bandeirinhas | Festa Junina | rastro | Lendario | 40.000 | 149 | Festa Junina |

## Trajes do personagem e skins da pistola

| id | Nome | Tema | Lugar | Raridade | Moedas | Robux | Temporada |
|---|---|---|---|---|---|---|---|
| jaleco_classico | Jaleco Clássico | Laboratório | roupa | Comum | 500 | - | o ano todo |
| macacao_lab | Macacão do Laboratório | Laboratório | roupa | Incomum | 1.500 | - | o ano todo |
| mochila_captura | Mochila de Captura | Laboratório | mochila | Raro | 5.000 | - | o ano todo |
| luvas_lab | Luvas de Laboratório | Laboratório | luvas | Comum | 500 | - | o ano todo |
| oculos_lab | Óculos de Proteção | Laboratório | oculos | Comum | 500 | - | o ano todo |
| touca_lab | Touca de Cientista | Laboratório | chapeu | Incomum | 1.500 | - | o ano todo |
| skin_cromada | Pistola Cromada | Laboratório | pistola | Raro | 5.000 | - | o ano todo |
| tiara_gatinho | Tiara de Gatinho | Fofos | chapeu | Comum | 500 | - | o ano todo |
| oculos_coracao_traje | Óculos de Coração | Fofos | oculos | Incomum | 1.500 | - | o ano todo |
| mochila_ursinho | Mochila de Ursinho | Fofos | mochila | Raro | 5.000 | - | o ano todo |
| skin_fofa | Pistola Fofinha | Fofos | pistola | Epico | 15.000 | - | o ano todo |
| capacete_espacial | Capacete Espacial | Espaço | chapeu | Epico | 15.000 | - | o ano todo |
| jetpack_traje | Mochila a Jato | Espaço | mochila | Lendario | 40.000 | 149 | o ano todo |
| macacao_espacial | Traje Espacial | Espaço | roupa | Raro | 5.000 | - | o ano todo |
| luvas_espaciais | Luvas Espaciais | Espaço | luvas | Incomum | 1.500 | - | o ano todo |
| oculos_estelares | Óculos Estelares | Espaço | oculos | Raro | 5.000 | - | o ano todo |
| skin_cosmica | Pistola Cósmica | Espaço | pistola | Mitico | 100.000 | 299 | o ano todo |
| chapeu_chef | Chapéu de Chef | Comida | chapeu | Comum | 500 | - | o ano todo |
| mochila_donut | Mochila Donut | Comida | mochila | Incomum | 1.500 | - | o ano todo |
| avental_chef | Avental de Confeiteiro | Comida | roupa | Raro | 5.000 | - | o ano todo |
| skin_sorvete | Pistola Sorvete | Comida | pistola | Epico | 15.000 | - | o ano todo |
| coroa_traje | Coroa de Rei | Fantasia | chapeu | Lendario | 40.000 | 149 | o ano todo |
| armadura_traje | Armadura Brilhante | Fantasia | roupa | Epico | 15.000 | - | o ano todo |
| capa_traje | Capa Real | Fantasia | mochila | Raro | 5.000 | - | o ano todo |
| skin_encantada | Pistola Encantada | Fantasia | pistola | Lendario | 40.000 | 149 | o ano todo |
| tricornio | Tricórnio | Pirata | chapeu | Raro | 5.000 | - | o ano todo |
| tapa_olho_traje | Tapa-olho | Pirata | oculos | Comum | 500 | - | o ano todo |
| macacao_marujo | Macacão de Marujo | Pirata | roupa | Incomum | 1.500 | - | o ano todo |
| casaco_pirata | Casaco de Capitão | Pirata | roupa | Epico | 15.000 | - | o ano todo |
| skin_pirata | Pistola do Capitão | Pirata | pistola | Raro | 5.000 | - | o ano todo |
| faixa_ninja_traje | Faixa Ninja | Ninja | chapeu | Comum | 500 | - | o ano todo |
| mascara_ninja_traje | Máscara Ninja | Ninja | oculos | Incomum | 1.500 | - | o ano todo |
| roupa_ninja | Roupa Ninja | Ninja | roupa | Raro | 5.000 | - | o ano todo |
| skin_sombra | Pistola das Sombras | Ninja | pistola | Lendario | 40.000 | 149 | o ano todo |
| fones_traje | Fones de DJ | Música | chapeu | Incomum | 1.500 | - | o ano todo |
| oculos_rock_traje | Óculos de Rock | Música | oculos | Raro | 5.000 | - | o ano todo |
| mochila_violao | Violão nas Costas | Música | mochila | Epico | 15.000 | - | o ano todo |
| skin_rock | Pistola Rock | Música | pistola | Raro | 5.000 | - | o ano todo |
| visor_neon_traje | Visor Neon | Neon | oculos | Raro | 5.000 | - | o ano todo |
| jaqueta_neon | Jaqueta Neon | Neon | roupa | Epico | 15.000 | - | o ano todo |
| luvas_neon | Luvas Neon | Neon | luvas | Incomum | 1.500 | - | o ano todo |
| mochila_captura_neon | Mochila de Captura Neon | Neon | mochila | Epico | 15.000 | - | o ano todo |
| skin_neon | Pistola Neon | Neon | pistola | Lendario | 40.000 | 149 | o ano todo |
| coroa_flores_traje | Coroa de Flores | Natureza | chapeu | Incomum | 1.500 | - | o ano todo |
| mochila_folhas | Mochila de Folhas | Natureza | mochila | Raro | 5.000 | - | o ano todo |
| luvas_jardim | Luvas de Jardineiro | Natureza | luvas | Comum | 500 | - | o ano todo |
| skin_vinha | Pistola de Vinha | Natureza | pistola | Epico | 15.000 | - | o ano todo |
| chapeu_praia_traje | Chapéu de Praia | Praia | chapeu | Comum | 500 | - | o ano todo |
| oculos_sol_traje | Óculos de Sol | Praia | oculos | Comum | 500 | - | o ano todo |
| mochila_prancha | Prancha nas Costas | Praia | mochila | Raro | 5.000 | - | o ano todo |
| skin_surfe | Pistola Surfe | Praia | pistola | Raro | 5.000 | - | o ano todo |
| bone_traje | Boné Esportivo | Esportes | chapeu | Comum | 500 | - | o ano todo |
| luvas_esporte | Luvas Esportivas | Esportes | luvas | Incomum | 1.500 | - | o ano todo |
| uniforme_traje | Uniforme Esportivo | Esportes | roupa | Raro | 5.000 | - | o ano todo |
| skin_esportiva | Pistola Esportiva | Esportes | pistola | Epico | 15.000 | - | o ano todo |
| chapeu_festa_traje | Chapéu de Festa | Festa | chapeu | Comum | 500 | - | o ano todo |
| oculos_festa_traje | Óculos de Festa | Festa | oculos | Incomum | 1.500 | - | o ano todo |
| mochila_presente | Mochila Presente | Festa | mochila | Raro | 5.000 | - | o ano todo |
| skin_confete | Pistola de Confete | Festa | pistola | Epico | 15.000 | - | o ano todo |
| gorro_natal_traje | Gorro de Natal | Natal | chapeu | Comum | 500 | - | Natal |
| sueter_natal_traje | Suéter de Natal | Natal | roupa | Raro | 5.000 | - | Natal |
| luvas_natal | Luvas Vermelhas | Natal | luvas | Incomum | 1.500 | - | Natal |
| mochila_captura_natal | Saco de Captura do Noel | Natal | mochila | Epico | 15.000 | - | Natal |
| skin_bengala | Pistola Bengala | Natal | pistola | Lendario | 40.000 | 149 | Natal |
| cartola_dourada_traje | Cartola Dourada | Ano Novo | chapeu | Raro | 5.000 | - | Ano Novo |
| oculos_estrela_traje | Óculos de Estrela | Ano Novo | oculos | Incomum | 1.500 | - | Ano Novo |
| jaleco_lantejoula | Jaleco de Lantejoulas | Ano Novo | roupa | Epico | 15.000 | - | Ano Novo |
| skin_dourada | Pistola Dourada | Ano Novo | pistola | Mitico | 100.000 | 299 | Ano Novo |
| chapeu_bruxa_traje | Chapéu de Bruxa | Halloween | chapeu | Incomum | 1.500 | - | Halloween |
| mochila_abobora | Mochila Abóbora | Halloween | mochila | Raro | 5.000 | - | Halloween |
| luvas_esqueleto | Luvas de Esqueleto | Halloween | luvas | Incomum | 1.500 | - | Halloween |
| skin_abobora | Pistola Abóbora | Halloween | pistola | Lendario | 40.000 | 149 | Halloween |
| oculos_amor | Óculos do Amor | Namorados | oculos | Comum | 500 | - | Dia dos Namorados |
| mochila_coracao | Mochila Coração | Namorados | mochila | Raro | 5.000 | - | Dia dos Namorados |
| jaleco_rosa | Jaleco Rosa | Namorados | roupa | Incomum | 1.500 | - | Dia dos Namorados |
| skin_cupido | Pistola Cupido | Namorados | pistola | Epico | 15.000 | - | Dia dos Namorados |
| orelhas_coelho_traje | Orelhas de Coelho | Páscoa | chapeu | Comum | 500 | - | Páscoa |
| mochila_cesta | Mochila Cesta | Páscoa | mochila | Raro | 5.000 | - | Páscoa |
| luvas_pastel | Luvas Pastel | Páscoa | luvas | Incomum | 1.500 | - | Páscoa |
| skin_ovo | Pistola Ovo Pintado | Páscoa | pistola | Epico | 15.000 | - | Páscoa |
| mascara_carnaval_traje | Máscara de Carnaval | Carnaval | oculos | Incomum | 1.500 | - | Carnaval |
| tiara_plumas_traje | Tiara de Plumas | Carnaval | chapeu | Raro | 5.000 | - | Carnaval |
| macacao_carnaval | Macacão de Lantejoulas | Carnaval | roupa | Epico | 15.000 | - | Carnaval |
| skin_carnaval | Pistola de Carnaval | Carnaval | pistola | Lendario | 40.000 | 149 | Carnaval |
| chapeu_palha_traje | Chapéu de Palha | Festa Junina | chapeu | Comum | 500 | - | Festa Junina |
| roupa_xadrez | Camisa Xadrez | Festa Junina | roupa | Incomum | 1.500 | - | Festa Junina |
| mochila_balaio | Balaio | Festa Junina | mochila | Raro | 5.000 | - | Festa Junina |
| skin_junina | Pistola Caipira | Festa Junina | pistola | Epico | 15.000 | - | Festa Junina |

## Pacotes por tema

| Pacote | Tema | Itens | Valor cheio (moedas) | Robux | Produto |
|---|---|---|---|---|---|
| Pacote Fofos | fofos | 14 | 93.000 | 199 | pacote_tema_fofos |
| Pacote Laboratório | laboratorio | 15 | 84.500 | 199 | pacote_tema_laboratorio |
| Pacote Espaço | espaco | 14 | 349.500 | 499 | pacote_tema_espaco |
| Pacote Comida | comida | 12 | 91.000 | 199 | pacote_tema_comida |
| Pacote Fantasia | fantasia | 11 | 281.500 | 499 | pacote_tema_fantasia |
| Pacote Pirata | pirata | 13 | 100.500 | 199 | pacote_tema_pirata |
| Pacote Ninja | ninja | 11 | 115.500 | 249 | pacote_tema_ninja |
| Pacote Música | musica | 12 | 99.000 | 199 | pacote_tema_musica |
| Pacote Neon | neon | 13 | 160.000 | 399 | pacote_tema_neon |
| Pacote Natureza | natureza | 12 | 95.500 | 199 | pacote_tema_natureza |
| Pacote Praia | praia | 12 | 55.000 | 149 | pacote_tema_praia |
| Pacote Esportes | esportes | 12 | 91.000 | 199 | pacote_tema_esportes |
| Pacote Festa | aniversario | 12 | 92.000 | 199 | pacote_tema_aniversario |
| Pacote Natal | natal | 12 | 130.500 | 249 | pacote_tema_natal |
| Pacote Ano Novo | ano_novo | 11 | 289.500 | 499 | pacote_tema_ano_novo |
| Pacote Carnaval | carnaval | 11 | 143.500 | 299 | pacote_tema_carnaval |
| Pacote Páscoa | pascoa | 11 | 89.500 | 199 | pacote_tema_pascoa |
| Pacote Namorados | namorados | 11 | 104.000 | 199 | pacote_tema_namorados |
| Pacote Festa Junina | junina | 12 | 91.000 | 199 | pacote_tema_junina |
| Pacote Halloween | halloween | 12 | 118.000 | 249 | pacote_tema_halloween |

## Produtos de desenvolvedor para criar

Crie cada produto no Creator Hub (Monetização > Produtos de desenvolvedor) com o nome e o
preço sugeridos e cole o id em `src/shared/Config/CosmeticProductIds.luau`
(ex.: `cosm_coroa_real = 123456789,`). Enquanto o id for 0 o botão de Robux avisa que o
produto ainda não foi criado. A entrega passa pelo ProcessReceipt (idempotente).

| Chave | Nome sugerido | Robux | Itens |
|---|---|---|---|
| cosm_rastro_coracoes | Rastro de Corações | 149 | rastro_coracoes |
| cosm_atomo_orbita | Átomo em Órbita | 149 | atomo_orbita |
| cosm_jetpack | Mochila a Jato | 149 | jetpack |
| cosm_corpo_galaxia | Galáxia | 299 | corpo_galaxia |
| cosm_rastro_calda | Rastro de Calda | 149 | rastro_calda |
| cosm_coroa_real | Coroa Real | 149 | coroa_real |
| cosm_rastro_encantado | Rastro Encantado | 299 | rastro_encantado |
| cosm_efeito_moedas | Chuva de Moedas | 149 | efeito_moedas |
| cosm_efeito_fumaca | Fumaça Ninja | 149 | efeito_fumaca |
| cosm_efeito_notas | Notas no Ar | 149 | efeito_notas |
| cosm_asas_digitais | Asas Digitais | 149 | asas_digitais |
| cosm_efeito_folhas | Folhas ao Vento | 149 | efeito_folhas |
| cosm_trofeu_costas | Troféu | 149 | trofeu_costas |
| cosm_efeito_confete | Confete | 149 | efeito_confete |
| cosm_efeito_neve | Flocos de Neve | 149 | efeito_neve |
| cosm_corpo_dourado | Banho de Ouro | 149 | corpo_dourado |
| cosm_efeito_fogos | Fogos de Artifício | 299 | efeito_fogos |
| cosm_efeito_morcegos | Revoada Sombria | 149 | efeito_morcegos |
| cosm_efeito_coracoes | Corações no Ar | 149 | efeito_coracoes |
| cosm_rastro_pastel | Rastro Pastel | 149 | rastro_pastel |
| cosm_rastro_carnaval | Rastro de Carnaval | 149 | rastro_carnaval |
| cosm_rastro_bandeirinhas | Rastro de Bandeirinhas | 149 | rastro_bandeirinhas |
| cosm_jetpack_traje | Mochila a Jato | 149 | jetpack_traje |
| cosm_skin_cosmica | Pistola Cósmica | 299 | skin_cosmica |
| cosm_coroa_traje | Coroa de Rei | 149 | coroa_traje |
| cosm_skin_encantada | Pistola Encantada | 149 | skin_encantada |
| cosm_skin_sombra | Pistola das Sombras | 149 | skin_sombra |
| cosm_skin_neon | Pistola Neon | 149 | skin_neon |
| cosm_skin_bengala | Pistola Bengala | 149 | skin_bengala |
| cosm_skin_dourada | Pistola Dourada | 299 | skin_dourada |
| cosm_skin_abobora | Pistola Abóbora | 149 | skin_abobora |
| cosm_skin_carnaval | Pistola de Carnaval | 149 | skin_carnaval |
| pacote_tema_fofos | Pacote Fofos | 199 | orelhas_gatinho, orelhas_coelho, coracao_topo, … (+11) |
| pacote_tema_laboratorio | Pacote Laboratório | 199 | oculos_protecao, jaleco_mini, tubo_ensaio, … (+12) |
| pacote_tema_espaco | Pacote Espaço | 499 | capacete_astronauta, antenas_alien, visor_espacial, … (+11) |
| pacote_tema_comida | Pacote Comida | 199 | donut_cabeca, sorvete_cabeca, pizza_fatia, … (+9) |
| pacote_tema_fantasia | Pacote Fantasia | 499 | coroa_real, elmo_cavaleiro, tiara_princesa, … (+8) |
| pacote_tema_pirata | Pacote Pirata | 199 | chapeu_pirata, tapa_olho, bandana_pirata, … (+10) |
| pacote_tema_ninja | Pacote Ninja | 249 | faixa_ninja, mascara_ninja, katana_costas, … (+8) |
| pacote_tema_musica | Pacote Música | 199 | fones_ouvido, nota_musical, oculos_rock, … (+9) |
| pacote_tema_neon | Pacote Neon | 399 | visor_neon, oculos_pixel, orelhas_neon, … (+10) |
| pacote_tema_natureza | Pacote Natureza | 199 | coroa_flores, broto, chapeu_cogumelo, … (+9) |
| pacote_tema_praia | Pacote Praia | 149 | oculos_sol, chapeu_praia, estrela_mar, … (+9) |
| pacote_tema_esportes | Pacote Esportes | 199 | bola_topo, bone_esportivo, apito, … (+9) |
| pacote_tema_aniversario | Pacote Festa | 199 | chapeu_festa, bolo_cabeca, lingua_sogra, … (+9) |
| pacote_tema_natal | Pacote Natal | 249 | gorro_elfo, sino_dourado, oculos_floco, … (+9) |
| pacote_tema_ano_novo | Pacote Ano Novo | 499 | cartola_brilho, tiara_estrela, oculos_festa, … (+8) |
| pacote_tema_carnaval | Pacote Carnaval | 299 | mascara_carnaval, tiara_plumas, confete_cabeca, … (+8) |
| pacote_tema_pascoa | Pacote Páscoa | 199 | orelhas_pascoa, casca_ovo, focinho_coelho, … (+8) |
| pacote_tema_namorados | Pacote Namorados | 199 | tiara_coracoes, coroa_rosas, bochechas_coracao, … (+8) |
| pacote_tema_junina | Pacote Festa Junina | 199 | chapeu_palha, milho_cabeca, lenco_xadrez, … (+9) |
| pacote_tema_halloween | Pacote Halloween | 249 | abobora_cabeca, chapeu_bruxa, morcego_cabeca, … (+9) |

## Itens antigos (Config/Cosmetics)

| id | Nome | Lugar | Moedas | Robux | Descrição |
|---|---|---|---|---|---|
| cartola | Cartola | cabeca | 300 | - | Elegância de cientista-chefe. |
| laco_rosa | Laço Rosa | cabeca | 150 | - | Um laço fofo no topo. |
| aureola | Auréola | cabeca | 600 | - | Brilha em cima da cabeça. |
| coroa_dourada | Coroa Dourada | cabeca | 40.000 | 99 | Coroa de ouro com joias. |
| chapeu_mago | Chapéu de Mago | cabeca | 25.000 | 79 | Chapéu pontudo com estrela. |
| folhinha | Folhinha | cabeca | - | - | Cai dos selvagens da Clareira. |
| oculos_redondos | Óculos Redondos | rosto | 200 | - | Para ler relatórios de mutação. |
| bigode | Bigode Chique | rosto | 120 | - | Um bigode que impõe respeito. |
| oculos_estrela | Óculos Estrela | rosto | 15.000 | 49 | Óculos de estrela que brilham. |
| capa_heroi | Capa de Herói | costas | 400 | - | Capa vermelha esvoaçante. |
| asas_morcego | Asas de Morcego | costas | 500 | - | Asas pontudas e sombrias. |
| asas_anjo | Asas de Anjo | costas | 40.000 | 99 | Asas brancas e macias. |
| rastro_brilho | Rastro de Brilho | rastro | 350 | - | Deixa um rastro azul cintilante. |
| rastro_arcoiris | Rastro Arco-íris | rastro | 50.000 | 129 | Um arco-íris por onde passa. |
| coroa_magma | Coroa de Magma | cabeca | - | - | Cai do Rei Magma, no Vulcão. |
| chifres_magma | Chifres de Magma | rosto | - | - | Cai do Rei Magma, no Vulcão. |
| chapeu_vitoria_regia | Chapéu Vitória-régia | cabeca | - | - | Cai da Matriarca do Lodo, no Pântano. |
| elmo_cristal | Elmo de Cristal | cabeca | - | - | Cai do Guardião da Caverna. |
| armadura_pedra | Armadura de Pedra | costas | - | - | Cai do Guardião da Caverna. |
| rastro_dex_normal | Rastro Normal | rastro | - | - | Prêmio por completar o elemento Normal na Slimedex. |
| rastro_dex_fogo | Rastro Fogo | rastro | - | - | Prêmio por completar o elemento Fogo na Slimedex. |
| rastro_dex_agua | Rastro Água | rastro | - | - | Prêmio por completar o elemento Água na Slimedex. |
| rastro_dex_planta | Rastro Planta | rastro | - | - | Prêmio por completar o elemento Planta na Slimedex. |
| rastro_dex_eletrico | Rastro Elétrico | rastro | - | - | Prêmio por completar o elemento Elétrico na Slimedex. |
| rastro_dex_gelo | Rastro Gelo | rastro | - | - | Prêmio por completar o elemento Gelo na Slimedex. |
| rastro_dex_lutador | Rastro Lutador | rastro | - | - | Prêmio por completar o elemento Lutador na Slimedex. |
| rastro_dex_veneno | Rastro Veneno | rastro | - | - | Prêmio por completar o elemento Veneno na Slimedex. |
| rastro_dex_terra | Rastro Terra | rastro | - | - | Prêmio por completar o elemento Terra na Slimedex. |
| rastro_dex_voador | Rastro Voador | rastro | - | - | Prêmio por completar o elemento Voador na Slimedex. |
| rastro_dex_psiquico | Rastro Psíquico | rastro | - | - | Prêmio por completar o elemento Psíquico na Slimedex. |
| rastro_dex_inseto | Rastro Inseto | rastro | - | - | Prêmio por completar o elemento Inseto na Slimedex. |
| rastro_dex_pedra | Rastro Pedra | rastro | - | - | Prêmio por completar o elemento Pedra na Slimedex. |
| rastro_dex_fantasma | Rastro Fantasma | rastro | - | - | Prêmio por completar o elemento Fantasma na Slimedex. |
| rastro_dex_dragao | Rastro Dragão | rastro | - | - | Prêmio por completar o elemento Dragão na Slimedex. |
| rastro_dex_sombrio | Rastro Sombrio | rastro | - | - | Prêmio por completar o elemento Sombrio na Slimedex. |
| rastro_dex_metal | Rastro Metal | rastro | - | - | Prêmio por completar o elemento Metal na Slimedex. |
| rastro_dex_fada | Rastro Fada | rastro | - | - | Prêmio por completar o elemento Fada na Slimedex. |
| coroa_slimedex | Coroa da Slimedex | cabeca | - | - | Só para quem completou a Slimedex inteira. |
| capa_constancia | Capa da Constância | costas | - | - | Prêmio do 7º dia seguido de login. |
| faixa_vip | Faixa VIP | cabeca | 30.000 | - | Passe VIP ou 30.000 moedas no Ateliê. |
| gorro_natal | Gorro de Natal | cabeca | - | - | Loja de Natal (Flocos). |
| cachecol_natal | Cachecol Listrado | rosto | - | - | Loja de Natal (Flocos). |
| chifre_rena | Chifres de Rena | cabeca | - | - | Loja de Natal (Flocos). |
| sueter_natal | Suéter de Natal | costas | - | - | Loja de Natal (Flocos). |
| laco_natal | Laço de Presente | cabeca | - | - | Calendário do Advento. |
| pisca_pisca | Pisca-pisca | costas | - | - | Calendário do Advento. |
| estrela_natal | Estrela da Árvore | cabeca | - | - | Calendário do Advento. |
| coroa_natalina | Coroa Natalina | cabeca | - | - | Cai do Monarca Natalino, na Vila Nevada (só no Natal). |
| manto_noel | Manto Natalino | costas | - | - | Passe de Natal ou Loja de Natal (Flocos). |
| rastro_neve | Rastro de Neve | rastro | - | - | Presente do dia 25 do calendário. |
