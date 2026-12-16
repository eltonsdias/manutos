# ManutOS 2.0 · Gestão de Climatização

A raiz da branch abre a interface 2.0. Para homologação sirva index.html por HTTPS ou localhost. A versão anterior permanece na main. O banco já recebeu database/manutos_climatizacao_isolada.sql. Não reaplique.

## Acesso pelo painel

O gestor abre Unidades de saúde, seleciona a unidade e confere endereço, aparelhos e prestadora. Para uma unidade nova, cadastre o nome e endereço e depois os aparelhos. Em Usuários e acessos, escolha a unidade e informe o e-mail autorizado. Para a prestadora, use Empresas e vínculos. Cada conta tem um único vínculo ativo. Não compartilhe senhas.

O código é mostrado uma vez. Copie as instruções e entregue por canal privado. Ele expira em sete dias. O usuário sem senha escolhe Primeiro acesso, confirma o e-mail se solicitado pelo Supabase, entra e informa o código. Quem já possui conta entra diretamente e usa o código. Para trocar o vínculo, suspenda a conta e gere novo código. O gestor inicial é provisionado administrativamente.

## Visita preventiva

A empresa abre Manutenção preventiva e usa Imprimir ficha na OS da unidade antes da visita. O relatório operacional da OS serve para consultar os resultados registrados. A unidade confere os itens e fotos e pode confirmar ou devolver com justificativa. A confirmação segue para o gestor concluir.

As fotos são privadas e podem ser anexadas na abertura da corretiva ou em Fotos nas OS em andamento. Confira eventuais avisos de falha. O mapa é uma busca por endereço e depende do Google Maps.

## Operação
1. Conferir a cópia independente dos nomes das unidades ativas. Cadastrar a empresa e vinculá-la à unidade. Alterar o vínculo afeta apenas futuras liberações e gerações.
2. Cadastrar os aparelhos por ambiente. Desativados ficam fora das novas OS. A cobertura do aparelho controla sua inclusão nas preventivas.
3. O agendamento diário às 06h05 UTC gera apenas a preventiva faltante do mês local para cada unidade coberta com equipamentos elegíveis. A lista de uma ordem já emitida permanece congelada.
4. A unidade abre a corretiva e pode anexar fotos. O gestor libera ou rejeita com justificativa. A empresa registra técnico e serviço por aparelho. A unidade confirma e o gestor valida.
5. Para fotos, usar apenas imagens do equipamento. Links temporários expiram em dez minutos.

## Teste
database/teste_clima.sql simula três identidades em transação revertida. Executar apenas em homologação com três contas de teste e sem dados reais. Sequências podem avançar mesmo após rollback.
