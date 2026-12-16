# Medição e inventário

Aplique database/clima_medicao_movimentos_checklist.sql após a migração inicial. Já aplicada no projeto Ordem de Serviços. O teste database/teste_medicao.sql requer três contas de homologação e usa rollback.

## Rotina

1. Vincule as unidades em Unidades quando quiser iniciar a emissão pelo sistema. O agendamento pode emitir a competência corrente. Não duplique preventivas já controladas externamente.
2. Em Aparelhos, use Editar ou transferir. Registre o motivo das alterações de situação, unidade ou patrimônio. Desativar preserva as OS já emitidas. O histórico começa com a implantação desta versão.
3. Na preventiva, a empresa registra o técnico, o resultado e a descrição por item. As três verificações são sugestões operacionais. Um impedimento exige descrição. Todos os itens precisam de resultado antes do envio à unidade.
4. Após a confirmação da unidade, o gestor pode glosar ou reverter uma glosa com justificativa. A OS permite imprimir o relatório operacional.
5. Em Medição, escolha prestadora, mês e preço. O preço inicial de R$ 46,80 corresponde à planilha LSA e deve ser conferido para cada competência. Informe recurso e empenho por unidade e mês. A impressão discrimina os itens. O valor total inclui elegíveis ainda sem empenho, destacados separadamente.
6. A prévia consulta itens das preventivas emitidas. Equipamentos sem OS não entram na base. Exige item executado e OS concluída. A autorização de uma corretiva suspende o faturamento do aparelho independentemente da prestadora. A execução pela empresa e o aceite da unidade mantêm o bloqueio. A validação final do gestor libera a competência da validação por inteiro, desde que não haja outra corretiva autorizada pendente ou glosa. A data de corte é o início do mês seguinte em São Paulo, exclusivo. OS rejeitadas e canceladas não bloqueiam. No mês corrente o resultado é provisório. Mais de uma causa exclui o aparelho uma única vez. A posição importada de dezembro permanece em Prévia LSA.
7. A consulta não fecha a competência nem registra liquidação ou pagamento. Alterações de validação ou glosa atualizam a prévia. O rateio admite um empenho por unidade, empresa e competência. Não se transportam automaticamente empenhos entre exercícios.
