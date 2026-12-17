create table clima_private.limite_convite (
 resumo bytea primary key, inicio timestamptz not null, falhas integer not null
);
alter table clima_private.limite_convite enable row level security;
revoke all on clima_private.limite_convite from public,anon,authenticated;
create function clima_private.validar_primeiro_acesso(correio text, hash_codigo text)
returns text language plpgsql security definer set search_path='' as $$
declare
 c clima_private.convites;
 l clima_private.limite_convite;
begin
 select * into c from clima_private.convites where email=lower(trim(correio)) and expira>now() for update;
 if not found then return 'invalido'; end if;
 select * into l from clima_private.limite_convite where resumo=c.resumo;
 if l.inicio>now()-interval '10 minutes' and l.falhas>=10 then return 'invalido'; end if;
 if encode(c.resumo,'hex') is distinct from hash_codigo then
   delete from clima_private.limite_convite where inicio<=now()-interval '10 minutes';
   insert into clima_private.limite_convite values(c.resumo,now(),1)
   on conflict(resumo) do update set falhas=clima_private.limite_convite.falhas+1;
   return 'invalido';
 end if;
 if exists(select from auth.users where lower(email)=c.email) then return 'existente'; end if;
 return 'novo';
end $$;
revoke all on function clima_private.validar_primeiro_acesso(text,text) from public,anon,authenticated;
grant usage on schema clima_private to service_role;
grant execute on function clima_private.validar_primeiro_acesso(text,text) to service_role;
create function public.clima_validar_primeiro_acesso(correio text,hash_codigo text)
returns text language sql security invoker set search_path='' as $$
 select clima_private.validar_primeiro_acesso(correio,hash_codigo)
$$;
revoke all on function public.clima_validar_primeiro_acesso(text,text) from public,anon,authenticated;
grant execute on function public.clima_validar_primeiro_acesso(text,text) to service_role;