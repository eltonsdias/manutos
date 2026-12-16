begin;
do $$
declare u bigint; e uuid; q bigint; p bigint; c bigint; c2 bigint; g uuid; f jsonb; m date; r jsonb;
begin
 select usuario_id into strict g from clima_private.acessos where perfil='gestor' and ativo limit 1;
 perform set_config('request.jwt.claim.sub',g::text,true);
 insert into clima_private.unidades(nome) values('Simulação') returning id into u;
 insert into clima_private.empresas(nome) values('Simulação') returning id into e;
 insert into public.clima_equipamentos(unidade_id,ambiente) values(u,'Teste') returning id into q;
 foreach m in array array[date '2026-12-01',date '2027-01-01'] loop
 insert into public.clima_ordens(unidade_id,unidade_nome,empresa_id,tipo,competencia,status,autorizado_em) values(u,'Teste',e,'preventiva',m,'concluida',m) returning id into p;
 insert into public.clima_ordem_itens(ordem_id,equipamento_id,equipamento_snapshot,status) values(p,q,'{}','executado');
 end loop;
 f:=jsonb_build_object('empresa',e,'mes','2026-12-01');
 insert into public.clima_ordens(unidade_id,unidade_nome,tipo,competencia,status,criado_em) values(u,'Teste','corretiva','2026-12-01','aguardando_autorizacao','2026-12-05 09:00-03') returning id into c;
 insert into public.clima_ordem_itens(ordem_id,equipamento_id,equipamento_snapshot) values(c,q,'{}');
 if public.clima_operar('medir',f)->0->>'corretiva' is distinct from 'false' then raise exception 'solicitação';end if;
 update public.clima_ordens set status='autorizada',empresa_id=e,autorizado_em='2026-12-07 10:00-03' where id=c;
 if public.clima_operar('medir',f)->0->>'corretiva' is distinct from 'true' then raise exception 'liberação';end if;
 update public.clima_ordem_itens set status='executado',executado_em='2026-12-20 10:00-03' where ordem_id=c;
 update public.clima_ordens set status='aguardando_validacao' where id=c;
 if public.clima_operar('medir',f)->0->>'corretiva' is distinct from 'true' then raise exception 'empresa';end if;
 update public.clima_ordens set status='concluida' where id=c;
 insert into public.clima_eventos(ordem_id,usuario_id,evento,detalhes,criado_em) values(c,g,'validar','{"status":"concluida"}','2026-12-23 11:00-03');
 if public.clima_operar('medir',f)->0->>'corretiva' is distinct from 'false' then raise exception 'dia 23';end if;
 update public.clima_eventos set criado_em='2027-01-01 00:00-03' where ordem_id=c;
 if public.clima_operar('medir',f)->0->>'corretiva' is distinct from 'true' or public.clima_operar('medir',jsonb_build_object('empresa',e,'mes','2027-01-01'))->0->>'corretiva' is distinct from 'false' then raise exception 'virada';end if;
 insert into public.clima_ordens(unidade_id,unidade_nome,empresa_id,tipo,competencia,status,autorizado_em) values(u,'Teste',e,'corretiva','2026-12-01','autorizada','2026-12-10 08:00-03') returning id into c2;
 insert into public.clima_ordem_itens(ordem_id,equipamento_id,equipamento_snapshot) values(c2,q,'{}');
 r:=public.clima_operar('medir',f);
 if jsonb_array_length(r)<>1 or jsonb_array_length(r->0->'os_bloqueio')<>2 then raise exception 'duplicidade';end if;
end $$;
rollback;