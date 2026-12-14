# ManutOS 2.0 · Gestão de Climatização

A raiz da branch abre a interface 2.0. Para homologação sirva index.html por HTTPS ou localhost. A versão anterior permanece na main. O banco já recebeu database/manutos_climatizacao_isolada.sql. Não reaplique.

## Acesso
O login usa Supabase Auth. Antes de admitir novos usuários externos, revisar os privilégios das tabelas e fotos do sistema antigo no mesmo projeto. Os perfis antigos não concedem acesso à versão 2.0. O administrador deve confirmar a identidade e o UUID da conta em Authentication e vincular o usuário via SQL administrativo. Não publicar UUIDs reais nem credenciais.

```sql
select id,nome from clima_private.unidades;
select id,nome from clima_private.empresas;
-- Escolher apenas a linha adequada, substituindo os identificadores.
insert into clima_private.acessos(usuario_id,perfil) values ('<uuid>','gestor');
insert into clima_private.acessos(usuario_id,perfil,unidade_id) values ('<uuid>','unidade',<id>);
insert into clima_private.acessos(usuario_id,perfil,empresa_id) values ('<uuid>','empresa','<uuid_empresa>');
-- Suspender
update clima_private.acessos set ativo=false where usuario_id='<uuid>';
```

## Operação
1. Conferir a cópia independente dos nomes das unidades ativas. Cadastrar a empresa e vinculá-la à unidade. Alterar o vínculo afeta apenas futuras liberações e gerações.
2. Cadastrar os aparelhos por ambiente. Desativados ficam fora das novas OS. A cobertura do aparelho controla sua inclusão nas preventivas.
3. O agendamento diário às 06h05 UTC gera apenas a preventiva faltante do mês local para cada unidade coberta com equipamentos elegíveis. A lista de uma ordem já emitida permanece congelada.
4. A unidade abre a corretiva e pode anexar fotos. O gestor libera ou rejeita com justificativa. A empresa registra técnico e serviço por aparelho. A unidade confirma e o gestor valida.
5. Para fotos, usar apenas imagens do equipamento. Links temporários expiram em dez minutos.

## Teste
database/teste_clima.sql simula três identidades em transação revertida. Executar apenas em homologação com três contas de teste e sem dados reais. Sequências podem avançar mesmo após rollback.
