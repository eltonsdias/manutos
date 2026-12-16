-- Executar após carregar leitura_lsa com a posição de 16/12/2026. Dados restritos fora do Git.
begin;
insert into clima_private.unidades(nome)
select distinct unidade from clima_private.leitura_lsa l where competencia='2026-12-01' and not exists(select from clima_private.unidades u where lower(u.nome)=lower(l.unidade));
insert into public.clima_equipamentos(unidade_id,patrimonio,ambiente,marca,capacidade_btu,tipo,situacao,coberto)
select u.id,l.patrimonio,l.ambiente,l.marca,l.btu,l.especificacao,case when operante then 'ativo' else 'desativado' end,operante
from clima_private.leitura_lsa l join clima_private.unidades u on lower(u.nome)=lower(l.unidade)
where competencia='2026-12-01' and not exists(select from public.clima_equipamentos e where e.patrimonio=l.patrimonio);
do $$ begin
if (select count(*) from clima_private.leitura_lsa where competencia='2026-12-01')<>291 or
(select count(*) from clima_private.leitura_lsa where operante and preventiva and not manutencao and competencia='2026-12-01')<>194 or
(select count(*) from public.clima_equipamentos e join clima_private.leitura_lsa l on l.patrimonio=e.patrimonio join clima_private.unidades u on u.id=e.unidade_id where l.competencia='2026-12-01' and lower(u.nome)=lower(l.unidade) and e.coberto=l.operante)<>291 then raise exception 'Divergência no lote'; end if;
end $$;
commit;