begin;
do $$
declare u bigint[]; e uuid; n int;
begin
 select array_agg(id) into u from (select id from clima_private.unidades where ativa and not exists(select from clima_private.cobertura where unidade_id=id and ativa) limit 3)t;
 select id into e from clima_private.empresas where ativa limit 1;
 perform set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
 set local role authenticated;
 begin perform public.clima_vincular_lote(e,u);raise exception 'Acesso inválido' using errcode='22000';exception when raise_exception then null;end;
 reset role;
 perform set_config('request.jwt.claim.sub',(select usuario_id::text from clima_private.acessos where perfil='gestor' and ativo limit 1),true);
 set local role authenticated;
 n:=public.clima_vincular_lote(e,u[1:2]);
 if n<>2 then raise exception 'Falha de lote';end if;
 begin perform public.clima_vincular_lote(e,u[2:3]);raise exception 'Falha de conflito' using errcode='22000';exception when raise_exception then null;end;
 reset role;
 if (select count(*) from clima_private.cobertura where unidade_id=any(u) and ativa)<>2 then raise exception 'Falha de atomicidade';end if;
end $$;
rollback;