create function clima_private.baixas_relatorio() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
 if not exists (select 1 from clima_private.acessos where usuario_id=auth.uid() and ativo and perfil='gestor') then
   raise exception 'Relatório restrito ao gestor' using errcode='42501';
 end if;
 return (select coalesce(jsonb_agg(jsonb_build_object(
  'id',m.equipamento,'criado',m.criado,'motivo',m.motivo,
  'unidade_id',m.atual->>'unidade_id','patrimonio',m.atual->>'patrimonio',
  'ambiente',m.atual->>'ambiente','tipo',m.atual->>'tipo'
 ) order by m.criado desc,m.id desc),'[]'::jsonb)
 from clima_private.movimentos m
 where m.atual->>'situacao'='desativado' and m.anterior->>'situacao' in ('ativo','inoperante'));
end $$;
revoke all on function clima_private.baixas_relatorio() from public,anon;
grant execute on function clima_private.baixas_relatorio() to authenticated;
create function public.clima_baixas_relatorio() returns jsonb
language sql stable security invoker set search_path = '' as $$
 select clima_private.baixas_relatorio()
$$;
revoke all on function public.clima_baixas_relatorio() from public,anon;
grant execute on function public.clima_baixas_relatorio() to authenticated;