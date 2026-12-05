--!strict

-- Rodada 8: ids dos Developer Products dos cosméticos (catálogo e pacotes por tema).
-- Chave = productKey (lista completa em docs/catalogo-cosmeticos.md, seção
-- "Developer Products"). Crie cada produto no Creator Hub → Monetização →
-- Developer Products e coloque o id aqui. Sem id (ou 0) = placeholder: o botão
-- de Robux avisa "produto ainda não criado" e o recibo nunca casa.
--
-- Exemplo:
--   cosm_coroa_real = 1234567890,
--   pacote_tema_fofos = 1234567891,

local CosmeticProductIds: { [string]: number } = {}

return CosmeticProductIds
