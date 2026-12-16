-- Migração única do ambiente existente. Já aplicada.
-- Preserva as contas antigas já existentes na transição. Novos cadastros não entram nessa lista.
create table clima_private.legado_gestores(usuario_id uuid primary key references auth.users(id) on delete cascade);
revoke all on clima_private.legado_gestores from public,anon,authenticated;
insert into clima_private.legado_gestores select p.id from public.perfis p join auth.users u on p.id=u.id where p.ativo and p.perfil='gestor' and u.email_confirmed_at is not null and u.deleted_at is null;
do $$ begin if (select count(*) from clima_private.legado_gestores)<>3 then raise exception 'Conferir contas legadas';end if;end $$;
create function clima_private.gestor_legado() returns boolean language sql stable security definer set search_path='' as $$
select exists(select from clima_private.legado_gestores l join public.perfis p on p.id=l.usuario_id where l.usuario_id=auth.uid() and p.ativo and p.perfil='gestor') $$;
revoke all on function clima_private.gestor_legado() from public,anon;
grant execute on function clima_private.gestor_legado() to authenticated;
alter table public.unidades enable row level security;
create policy gestores_anteriores on public.unidades for all to authenticated using ((select clima_private.gestor_legado())) with check ((select clima_private.gestor_legado()));
alter table public.tecnicos enable row level security;
create policy gestores_anteriores on public.tecnicos for all to authenticated using ((select clima_private.gestor_legado())) with check ((select clima_private.gestor_legado()));
alter table public.materiais enable row level security;
create policy gestores_anteriores on public.materiais for all to authenticated using ((select clima_private.gestor_legado())) with check ((select clima_private.gestor_legado()));
alter table public.ordens_servico enable row level security;
create policy gestores_anteriores on public.ordens_servico for all to authenticated using ((select clima_private.gestor_legado())) with check ((select clima_private.gestor_legado()));
alter table public.perfis enable row level security;
create policy gestores_anteriores on public.perfis for all to authenticated using ((select clima_private.gestor_legado())) with check ((select clima_private.gestor_legado()));
alter table public.os_fotos enable row level security;
create policy gestores_anteriores on public.os_fotos for all to authenticated using ((select clima_private.gestor_legado())) with check ((select clima_private.gestor_legado()));
create policy fotos_legado_restritas on storage.objects as restrictive for all to authenticated using (bucket_id<>'os-fotos' or (select clima_private.gestor_legado())) with check (bucket_id<>'os-fotos' or (select clima_private.gestor_legado()));
do $$ declare g text; begin
 select usuario_id::text into g from clima_private.legado_gestores limit 1;
 perform set_config('request.jwt.claim.sub',g,true);
 set local role authenticated;
 if not exists(select from public.unidades) then raise exception 'gestor bloqueado';end if;
 perform set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
 if exists(select from public.perfis) or exists(select from public.ordens_servico) or exists(select from public.unidades) then raise exception 'leitura indevida';end if;
 reset role;set local role anon;
 if exists(select from public.perfis) or exists(select from public.ordens_servico) or exists(select from public.unidades) then raise exception 'leitura anônima';end if;
 reset role;end $$;