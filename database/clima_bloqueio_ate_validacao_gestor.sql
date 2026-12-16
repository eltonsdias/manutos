-- A data de corte pertence à competência da preventiva. A validação do gestor é registrada em clima_eventos.
do $migration$
declare
 src text:=pg_get_functiondef('clima_private.operar(text,jsonb)'::regprocedure);
 anterior text:=$old$'corretiva',exists(select from public.clima_ordem_itens ci join public.clima_ordens co on co.id=ci.ordem_id
         where ci.equipamento_id=i.equipamento_id and co.tipo='corretiva' and co.empresa_id=p.empresa_id
         and co.autorizado_em < ((mes+interval '1 month') at time zone 'America/Sao_Paulo')
         and co.status not in ('cancelada','rejeitada')
         and (ci.executado_em is null or ci.executado_em>=((mes+interval '1 month') at time zone 'America/Sao_Paulo')))$old$;
 ponto text:='left join clima_private.rateios r on r.empresa=p.empresa_id';
begin
 if strpos(src,anterior)=0 or strpos(src,ponto)=0 then raise exception 'Revisar versão de medir'; end if;
 src:=replace(src,anterior,$new$'corretiva',cardinality(bloqueios.ids)>0,'os_bloqueio',bloqueios.ids$new$);
 src:=replace(src,ponto,$join$cross join lateral (
       select array(
         select co.id from public.clima_ordem_itens ci join public.clima_ordens co on co.id=ci.ordem_id
         where ci.equipamento_id=i.equipamento_id and co.tipo='corretiva'
           and co.autorizado_em < ((mes+interval '1 month') at time zone 'America/Sao_Paulo')
           and co.status not in ('cancelada','rejeitada')
           and not exists (
             select from public.clima_eventos ev where ev.ordem_id=co.id and ev.evento='validar'
             and ev.detalhes->>'status'='concluida' and ev.criado_em>=co.autorizado_em
             and ev.criado_em < ((mes+interval '1 month') at time zone 'America/Sao_Paulo')
           )
         order by co.id
       ) ids
     ) bloqueios
     $join$||ponto);
 execute src;
end $migration$;