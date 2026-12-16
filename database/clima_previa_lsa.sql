create table clima_private.leitura_lsa(
 competencia date not null, patrimonio text not null, unidade text not null, ambiente text not null,
 especificacao text, marca text, btu int, operante boolean not null, preventiva boolean not null,
 manutencao boolean not null, empenho_sugerido int, endereco text, garantia text, responsavel text,
 primary key(competencia,patrimonio)
);
revoke all on clima_private.leitura_lsa from public,anon,authenticated;
create function clima_private.previa_lsa() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select from clima_private.acessos where usuario_id=auth.uid() and ativo and perfil='gestor') then raise exception 'Somente gestor'; end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('p',patrimonio,'u',unidade,'a',ambiente,'ne',empenho_sugerido,'prev',preventiva,'man',manutencao) order by unidade,patrimonio),'[]'::jsonb) from clima_private.leitura_lsa where competencia=date '2026-12-01' and operante);
end $$;
create function public.clima_previa_lsa() returns jsonb language sql stable security invoker set search_path='' as $$ select clima_private.previa_lsa() $$;
revoke all on function public.clima_previa_lsa(),clima_private.previa_lsa() from public,anon;
grant execute on function public.clima_previa_lsa(),clima_private.previa_lsa() to authenticated;