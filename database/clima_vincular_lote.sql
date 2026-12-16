create function clima_private.vincular_lote(prestadora uuid, locais bigint[]) returns int
language plpgsql security definer set search_path='' as $$
declare n int;
begin
 if not exists(select from clima_private.acessos where usuario_id=auth.uid() and ativo and perfil='gestor') then raise exception 'Somente o gestor pode vincular prestadoras'; end if;
 if coalesce(cardinality(locais),0)=0 then raise exception 'Selecione ao menos uma unidade'; end if;
 perform 1 from clima_private.empresas where id=prestadora and ativa for share;
 if not found then raise exception 'Prestadora indisponível';end if;
 insert into clima_private.cobertura(unidade_id,empresa_id,ativa)
 select id,prestadora,true from clima_private.unidades where ativa and id=any(locais) order by id
 on conflict(unidade_id) do update set empresa_id=excluded.empresa_id,ativa=true where not cobertura.ativa;
 get diagnostics n=row_count;
 if n<>cardinality(locais) then raise exception 'O cadastro mudou ou já há vínculo ativo. Nenhuma alteração feita. Atualize a tela.';end if;
 return n;
end $$;
create function public.clima_vincular_lote(prestadora uuid, locais bigint[]) returns int
language sql security invoker set search_path='' as $$select clima_private.vincular_lote(prestadora,locais)$$;
revoke all on function public.clima_vincular_lote(uuid,bigint[]),clima_private.vincular_lote(uuid,bigint[]) from public,anon;
grant execute on function public.clima_vincular_lote(uuid,bigint[]),clima_private.vincular_lote(uuid,bigint[]) to authenticated;