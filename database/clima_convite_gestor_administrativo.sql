-- Convites de gestor somente por administração do banco.
alter table clima_private.convites drop constraint convites_perfil_check, drop constraint convites_check,
add constraint convites_perfil_check check (perfil in ('empresa','unidade','gestor')),
add constraint convites_check check (
 (perfil='empresa' and empresa is not null and unidade is null)
 or (perfil='unidade' and unidade is not null and empresa is null)
 or (perfil='gestor' and unidade is null and empresa is null));