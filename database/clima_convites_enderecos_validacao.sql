alter table clima_private.unidades add column endereco text;
with locais as (select distinct on (lower(unidade)) lower(unidade) nome,trim(endereco) endereco from clima_private.leitura_lsa where nullif(trim(endereco),'') is not null group by lower(unidade),trim(endereco) order by lower(unidade),count(*) desc,trim(endereco))
update clima_private.unidades x set endereco=l.endereco from locais l where lower(x.nome)=l.nome;
create table clima_private.convites(
 email text primary key, perfil text not null check(perfil in ('empresa','unidade')),
 unidade bigint references clima_private.unidades, empresa uuid references clima_private.empresas,
 resumo bytea not null, expira timestamptz not null, gestor uuid not null,
 check ((perfil='empresa' and empresa is not null and unidade is null) or (perfil='unidade' and unidade is not null and empresa is null)));
revoke all on clima_private.convites from public,anon,authenticated;
create or replace function clima_private.operar(acao text,d jsonb)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare
 a clima_private.acessos;
 o public.clima_ordens;
 q public.clima_equipamentos;
 u bigint;
 e uuid;
 destino text;
 convite clima_private.convites;
 correio text:=lower(trim(d->>'email'));
 codigo text;
 nota text:=nullif(trim(d->>'nota'),'');
 mes date:=date_trunc('month',now() at time zone 'America/Sao_Paulo')::date;
begin
 if acao='ativar' then
   select * into convite from clima_private.convites c where c.email=(select lower(email) from auth.users where id=auth.uid() and email_confirmed_at is not null)
    and c.expira>now() and c.resumo=sha256(convert_to(trim(d->>'codigo'),'UTF8')) for update;
   if not found then raise exception 'Confira o e-mail confirmado, o código e a validade do acesso.'; end if;
   if exists(select from clima_private.acessos where usuario_id=auth.uid() and (ativo or perfil='gestor')) then raise exception 'Conta já vinculada'; end if;
   insert into clima_private.acessos values(auth.uid(),convite.perfil,convite.unidade,convite.empresa,true)
   on conflict(usuario_id) do update set unidade_id=excluded.unidade_id,empresa_id=excluded.empresa_id,perfil=excluded.perfil,ativo=true where not acessos.ativo and acessos.perfil<>'gestor';
   delete from clima_private.convites where email=convite.email;
   return 'true';
 end if;
 select * into a from clima_private.acessos where usuario_id=auth.uid() and ativo;
 if not found or (a.perfil='empresa' and not exists(select from clima_private.empresas where id=a.empresa_id and ativa))
 then raise exception 'Acesso à climatização não liberado'; end if;
 if acao='perfil' then
   return jsonb_build_object('perfil',a.perfil,'unidade',a.unidade_id,'prestadora',(select nome from clima_private.empresas where id=a.empresa_id),
   'unidades', (select jsonb_agg(jsonb_build_object('id',x.id,'nome',x.nome,'endereco',x.endereco,'empresa',c.empresa_id) order by x.nome)
   from clima_private.unidades x left join clima_private.cobertura c on c.unidade_id=x.id and c.ativa
   where x.ativa and (a.perfil='gestor' or x.id=a.unidade_id or (a.perfil='empresa' and exists(select from public.clima_ordens p where p.unidade_id=x.id and p.empresa_id=a.empresa_id and p.autorizado_em is not null)))),
   'empresas',(select jsonb_agg(t order by t.nome) from clima_private.empresas t where t.ativa and a.perfil='gestor'));
 end if;
 if a.perfil='gestor' then
   u:=(d->>'unidade')::bigint;
   e:=nullif(d->>'empresa','')::uuid;
   case acao
   when 'usuarios' then
     return (select coalesce(jsonb_agg(l order by l.email),'[]') from (
       select au.email::text email,ac.perfil,ac.unidade_id unidade,ac.empresa_id empresa,ac.usuario_id uid,ac.ativo,null::timestamptz expira
       from clima_private.acessos ac join auth.users au on au.id=ac.usuario_id
       union all select c.email,c.perfil,c.unidade,c.empresa,null,false,c.expira from clima_private.convites c) l);
   when 'convidar' then
     if correio is null or correio !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' or (u is null)=(e is null) then raise exception 'Informe e-mail e um único vínculo'; end if;
     if exists(select from clima_private.acessos ac join auth.users au on au.id=ac.usuario_id where lower(au.email)=correio and (ac.ativo or ac.perfil='gestor')) then raise exception 'O e-mail já possui acesso ativo'; end if;
     codigo:=replace(gen_random_uuid()::text,'-','');
     insert into clima_private.convites values(correio,case when u is null then 'empresa' else 'unidade' end,u,e,sha256(convert_to(codigo,'UTF8')),now()+interval '7 days',auth.uid())
     on conflict(email) do update set resumo=excluded.resumo,expira=excluded.expira,gestor=excluded.gestor,perfil=excluded.perfil,unidade=excluded.unidade,empresa=excluded.empresa;
     return to_jsonb(codigo);
   when 'cancelar_convite' then delete from clima_private.convites where email=correio;return 'true';
   when 'suspender' then update clima_private.acessos set ativo=false where usuario_id=(d->>'id')::uuid and perfil<>'gestor';return 'true';
   when 'endereco' then update clima_private.unidades set endereco=nota where id=u;return 'true';
   when 'historico' then
     return (select coalesce(jsonb_agg(m order by id desc),'[]') from clima_private.movimentos m where equipamento=(d->>'id')::bigint);
   when 'rateio' then
     insert into clima_private.rateios(empresa,unidade,competencia,empenho,recurso,autor)
     values(e,u,(d->>'mes')::date,trim(d->>'empenho'),trim(d->>'recurso'),a.usuario_id)
     on conflict(empresa,unidade,competencia) do update set empenho=excluded.empenho,recurso=excluded.recurso,autor=excluded.autor,atualizado=now();
     return 'true';
   when 'medir' then
     mes:=(d->>'mes')::date;
     if mes is null or extract(day from mes)<>1 or e is null then raise exception 'Selecione empresa e competência'; end if;
     return (select coalesce(jsonb_agg(jsonb_build_object(
       'os',p.id,'item',i.id,'unidade',p.unidade_id,'nome',p.unidade_nome,'pat',i.equipamento_snapshot->>'patrimonio',
       'amb',i.equipamento_snapshot->>'ambiente','status',p.status,'execucao',i.status,'glosa',i.glosa,
       'empenho',r.empenho,'recurso',r.recurso,
       'corretiva',exists(select from public.clima_ordem_itens ci join public.clima_ordens co on co.id=ci.ordem_id
         where ci.equipamento_id=i.equipamento_id and co.tipo='corretiva' and co.empresa_id=p.empresa_id
         and co.autorizado_em < ((mes+interval '1 month') at time zone 'America/Sao_Paulo')
         and co.status not in ('cancelada','rejeitada')
         and (ci.executado_em is null or ci.executado_em>=((mes+interval '1 month') at time zone 'America/Sao_Paulo')))
       ) order by p.unidade_nome,i.id),'[]')
     from public.clima_ordens p join public.clima_ordem_itens i on i.ordem_id=p.id
     left join clima_private.rateios r on r.empresa=p.empresa_id and r.unidade=p.unidade_id and r.competencia=p.competencia
     where p.empresa_id=e and p.tipo='preventiva' and p.competencia=mes);
   when 'empresa' then insert into clima_private.empresas(nome) values(nota); return 'true';
   when 'unidade' then insert into clima_private.unidades(nome,endereco) values(nota,nullif(trim(d->>'endereco'),'')) returning id into u; return to_jsonb(u);
   when 'cobertura' then
     if e is null then update clima_private.cobertura set ativa=false where unidade_id=u;
     else insert into clima_private.cobertura values(u,e,true) on conflict(unidade_id) do update set empresa_id=e,ativa=true; end if;
     return 'true';
   when 'gerar' then return to_jsonb(clima_private.gerar_preventivas(mes));
   when 'equipamento' then
     if d->>'id' is null then
       insert into public.clima_equipamentos(unidade_id,ambiente) values(u,nota) returning * into q;
     else select * into strict q from public.clima_equipamentos where id=(d->>'id')::bigint for update; end if;
     if d->>'id' is not null and (q.unidade_id<>coalesce(u,q.unidade_id) or q.situacao<>d->>'situacao' or q.patrimonio is distinct from trim(d->>'patrimonio')) and nullif(trim(d->>'motivo'),'') is null then
       raise exception 'Justifique a alteração de unidade, patrimônio ou situação';
     end if;
     update public.clima_equipamentos set unidade_id=coalesce(u,q.unidade_id),ambiente=nota,patrimonio=trim(d->>'patrimonio'),marca=d->>'marca',modelo=d->>'modelo',serie=d->>'serie',
       capacidade_btu=nullif(d->>'btu','')::integer,tipo=d->>'tipo',situacao=d->>'situacao',coberto=(d->>'coberto')::boolean,atualizado_em=now()
       where id=q.id;
     insert into clima_private.movimentos(equipamento,anterior,atual,autor,motivo)
       select q.id,case when d->>'id' is null then '{}'::jsonb else to_jsonb(q) end,to_jsonb(t),a.usuario_id,d->>'motivo' from public.clima_equipamentos t where id=q.id;
     return to_jsonb(q.id);
   else null; end case;
 end if;
 if acao='abrir' and a.perfil in ('gestor','unidade') and nota is not null then
   select * into strict q from public.clima_equipamentos where id=(d->>'id')::bigint and situacao<>'desativado'
    and (a.perfil='gestor' or unidade_id=a.unidade_id) for share;
   insert into public.clima_ordens(unidade_id,unidade_nome,tipo,competencia,descricao,prioridade,status,solicitante)
   select id,nome,'corretiva',mes,nota,d->>'prioridade','aguardando_autorizacao',a.usuario_id from clima_private.unidades where id=q.unidade_id and ativa returning * into strict o;
   insert into public.clima_ordem_itens(ordem_id,equipamento_id,equipamento_snapshot) values(o.id,q.id,to_jsonb(q));
   destino:=o.status;
 else
   select * into o from public.clima_ordens where id=(d->>'id')::bigint and clima_private.pode_ver_ordem(id) for update;
   if not found then raise exception 'OS indisponível'; end if;
   if a.perfil='gestor' and acao in ('glosar','reverter') and o.tipo='preventiva' and o.status in ('aguardando_validacao','concluida') and nota is not null then
     update public.clima_ordem_itens set glosa=case when acao='glosar' then nota end where ordem_id=o.id and id=(d->>'item')::bigint and status='executado' and ((acao='glosar')=(glosa is null));
     if found then destino:=o.status; end if;
   elsif a.perfil='gestor' and o.status='aguardando_autorizacao' then
     if acao='autorizar' then
       select c.empresa_id into e from clima_private.cobertura c join clima_private.empresas t on t.id=c.empresa_id where c.unidade_id=o.unidade_id and c.ativa and t.ativa;
       if e is null then raise exception 'Vincule uma empresa à unidade'; end if;
       update public.clima_ordens set empresa_id=e,autorizado_por=a.usuario_id,autorizado_em=now() where id=o.id;
       destino:='autorizada';
     elsif acao='rejeitar' and nota is not null then destino:='rejeitada';
     end if;
   elsif a.perfil='empresa' then
     if acao='iniciar' and o.status='autorizada' then destino:='em_execucao';
     elsif acao='registrar' and o.status='em_execucao' and nota is not null and nullif(trim(d->>'tecnico'),'') is not null then
       if o.tipo='preventiva' and coalesce(d->>'resultado','') not in ('executado','impedido') then raise exception 'Indique o resultado por aparelho'; end if;
       update public.clima_ordem_itens set checklist=case when o.tipo='preventiva' then jsonb_build_object('filtros',d->>'filtros'='on','dreno',d->>'dreno'='on','teste',d->>'teste'='on') else '{}'::jsonb end,diagnostico=nota,tecnico=d->>'tecnico',status=case when o.tipo='preventiva' then d->>'resultado' else 'executado' end,executado_em=case when o.tipo='corretiva' or d->>'resultado'='executado' then now() end
        where ordem_id=o.id and id=(d->>'item')::bigint;
       if found then destino:='em_execucao'; end if;
     elsif acao='finalizar' and o.status='em_execucao' and not exists(select from public.clima_ordem_itens where ordem_id=o.id and status='pendente') then destino:='aguardando_confirmacao';
     end if;
   elsif a.perfil='unidade' and o.status='aguardando_confirmacao' and acao='devolver' and nota is not null then destino:='em_execucao';
   elsif a.perfil='unidade' and o.status='aguardando_confirmacao' and acao='confirmar' then destino:='aguardando_validacao';
   elsif a.perfil='gestor' and o.status='aguardando_validacao' and acao='validar' then destino:='concluida';
   end if;
   if destino is null then raise exception 'Ação indisponível. Confira a etapa e os itens da OS.'; end if;
   update public.clima_ordens set status=destino where id=o.id;
 end if;
 insert into public.clima_eventos(ordem_id,usuario_id,evento,detalhes) values(o.id,a.usuario_id,acao,jsonb_build_object('status',destino,'nota',nota,'item',d->>'item'));
 return to_jsonb(o.id);
end;
$$;
