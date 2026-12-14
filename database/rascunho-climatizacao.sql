-- ManutOS 2.0 | Rascunho de schema para ambiente de testes.
-- NÃO EXECUTAR EM PRODUÇÃO: requer revisão, proteção das tabelas legadas,
-- backup, provisionamento seguro de usuários e testes de isolamento.
begin;
create schema clima_private;
revoke all on schema clima_private from public, anon, authenticated;

create table clima_private.empresas (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  ativa boolean not null default true
);
create table clima_private.acessos (
  usuario_id uuid primary key references auth.users(id) on delete cascade,
  perfil text not null check (perfil in ('gestor','unidade','empresa')),
  unidade_id bigint references public.unidades(id),
  empresa_id uuid references clima_private.empresas(id),
  ativo boolean not null default true,
  check ((perfil='gestor' and unidade_id is null and empresa_id is null)
      or (perfil='unidade' and unidade_id is not null and empresa_id is null)
      or (perfil='empresa' and unidade_id is null and empresa_id is not null))
);
create table clima_private.cobertura (
  unidade_id bigint primary key references public.unidades(id),
  empresa_id uuid not null references clima_private.empresas(id),
  ativa boolean not null default true
);
revoke all on all tables in schema clima_private from public, anon, authenticated;

create table public.clima_equipamentos (
  id bigint generated always as identity primary key,
  unidade_id bigint not null references public.unidades(id),
  patrimonio text,
  ambiente text not null,
  marca text,
  modelo text,
  serie text,
  capacidade_btu integer check (capacidade_btu > 0),
  tipo text,
  tecnologia text,
  situacao text not null default 'ativo' check (situacao in ('ativo','inoperante','desativado')),
  coberto boolean not null default true,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create unique index clima_equip_patrimonio_uq on public.clima_equipamentos(unidade_id, lower(btrim(patrimonio))) where patrimonio is not null and btrim(patrimonio) <> '';
create table public.clima_ordens (
  id bigint generated always as identity primary key,
  unidade_id bigint not null references public.unidades(id),
  unidade_nome text not null,
  empresa_id uuid references clima_private.empresas(id),
  tipo text not null check (tipo in ('corretiva','preventiva')),
  competencia date not null check (extract(day from competencia)=1),
  descricao text,
  prioridade text not null default 'normal' check (prioridade in ('baixa','normal','alta','urgente')),
  status text not null check (status in ('aguardando_autorizacao','complementacao','autorizada','agendada','em_execucao','aguardando_pecas','aguardando_confirmacao','aguardando_validacao','concluida','rejeitada','cancelada')),
  solicitante uuid references auth.users(id),
  autorizado_por uuid references auth.users(id),
  autorizado_em timestamptz,
  prazo date,
  criado_em timestamptz not null default now(),
  check (empresa_id is null or autorizado_em is not null),
  check (tipo <> 'preventiva' or (empresa_id is not null and autorizado_em is not null))
);
create unique index clima_preventiva_mensal_uq on public.clima_ordens(unidade_id,competencia) where tipo='preventiva';
create index clima_ordens_empresa_idx on public.clima_ordens(empresa_id);
create index clima_ordens_unidade_idx on public.clima_ordens(unidade_id);
create table public.clima_ordem_itens (
  id bigint generated always as identity primary key,
  ordem_id bigint not null references public.clima_ordens(id),
  equipamento_id bigint not null references public.clima_equipamentos(id),
  equipamento_snapshot jsonb not null check (jsonb_typeof(equipamento_snapshot)='object'),
  status text not null default 'pendente' check (status in ('pendente','executado','impedido')),
  checklist jsonb not null default '{}'::jsonb,
  tecnico text,
  diagnostico text,
  executado_em timestamptz,
  unique (ordem_id,equipamento_id)
);
create table public.clima_eventos (
  id bigint generated always as identity primary key,
  ordem_id bigint not null references public.clima_ordens(id),
  usuario_id uuid references auth.users(id),
  evento text not null,
  detalhes jsonb not null default '{}'::jsonb,
  criado_em timestamptz not null default now()
);
create index clima_eventos_ordem_idx on public.clima_eventos(ordem_id);

-- Helpers privados: autorização nunca deriva de metadados editáveis pelo usuário.
create function clima_private.pode_ver_ordem(p_id bigint)
returns boolean language sql stable security definer set search_path=''
as $$
  select exists (
    select 1 from clima_private.acessos a
    join public.clima_ordens o on o.id=p_id
    where a.usuario_id=auth.uid() and a.ativo
      and (a.perfil='gestor'
        or (a.perfil='unidade' and a.unidade_id=o.unidade_id)
        or (a.perfil='empresa' and a.empresa_id=o.empresa_id
            and o.autorizado_em is not null
            and exists(select 1 from clima_private.empresas e where e.id=a.empresa_id and e.ativa)))
  );
$$;
create function clima_private.pode_ver_equipamento(p_id bigint,p_unidade bigint)
returns boolean language sql stable security definer set search_path=''
as $$
  select exists (
    select 1 from clima_private.acessos a
    where a.usuario_id=auth.uid() and a.ativo
      and (a.perfil='gestor' or (a.perfil='unidade' and a.unidade_id=p_unidade)
        or (a.perfil='empresa' and exists (
          select 1 from public.clima_ordem_itens i join public.clima_ordens o on o.id=i.ordem_id
          join clima_private.empresas e on e.id=a.empresa_id and e.ativa
          where i.equipamento_id=p_id and o.empresa_id=a.empresa_id and o.autorizado_em is not null)))
  );
$$;
revoke all on function clima_private.pode_ver_ordem(bigint), clima_private.pode_ver_equipamento(bigint,bigint) from public, anon, authenticated;
grant usage on schema clima_private to authenticated;
grant execute on function clima_private.pode_ver_ordem(bigint), clima_private.pode_ver_equipamento(bigint,bigint) to authenticated;

alter table public.clima_equipamentos enable row level security;
alter table public.clima_ordens enable row level security;
alter table public.clima_ordem_itens enable row level security;
alter table public.clima_eventos enable row level security;
revoke all on public.clima_equipamentos,public.clima_ordens,public.clima_ordem_itens,public.clima_eventos from public,anon,authenticated;
grant select on public.clima_equipamentos,public.clima_ordens,public.clima_ordem_itens,public.clima_eventos to authenticated;
create policy clima_equip_leitura on public.clima_equipamentos for select to authenticated using (clima_private.pode_ver_equipamento(id,unidade_id));
create policy clima_ordens_leitura on public.clima_ordens for select to authenticated using (clima_private.pode_ver_ordem(id));
create policy clima_itens_leitura on public.clima_ordem_itens for select to authenticated using (clima_private.pode_ver_ordem(ordem_id));
create policy clima_eventos_leitura on public.clima_eventos for select to authenticated using (clima_private.pode_ver_ordem(ordem_id));

-- Geração idempotente, uma OS por unidade e competência, com fotografia
-- lógica do cadastro de cada aparelho. Somente execução administrativa.
-- O agendamento Cron NÃO é criado por este rascunho.
create function clima_private.gerar_preventivas(p_competencia date)
returns integer language plpgsql security invoker set search_path=''
as $$
declare r record; v_ordem bigint; v_total integer:=0;
begin
  if p_competencia is null or extract(day from p_competencia)<>1 then
    raise exception 'Competência deve ser o primeiro dia do mês';
  end if;
  for r in
    select u.id,u.nome,c.empresa_id
    from public.unidades u join clima_private.cobertura c on c.unidade_id=u.id
    join clima_private.empresas e on e.id=c.empresa_id
    where u.ativa is true and c.ativa and e.ativa
    and exists(select 1 from public.clima_equipamentos q where q.unidade_id=u.id and q.coberto and q.situacao<>'desativado')
    order by u.id
  loop
    insert into public.clima_ordens(unidade_id,unidade_nome,empresa_id,tipo,competencia,status,autorizado_em,prazo)
    values(r.id,r.nome,r.empresa_id,'preventiva',p_competencia,'autorizada',now(),(p_competencia+interval '1 month - 1 day')::date)
    on conflict(unidade_id,competencia) where tipo='preventiva' do nothing
    returning id into v_ordem;
    if found then
      insert into public.clima_ordem_itens(ordem_id,equipamento_id,equipamento_snapshot)
      select v_ordem,q.id,jsonb_build_object('patrimonio',q.patrimonio,'ambiente',q.ambiente,'marca',q.marca,'modelo',q.modelo,'serie',q.serie,'capacidade_btu',q.capacidade_btu,'tipo',q.tipo,'situacao',q.situacao)
      from public.clima_equipamentos q where q.unidade_id=r.id and q.coberto and q.situacao<>'desativado';
      insert into public.clima_eventos(ordem_id,evento,detalhes) values(v_ordem,'preventiva_gerada',jsonb_build_object('competencia',p_competencia));
      v_total:=v_total+1;
    end if;
  end loop;
  return v_total;
end;
$$;
revoke all on function clima_private.gerar_preventivas(date) from public,anon,authenticated;
commit;
