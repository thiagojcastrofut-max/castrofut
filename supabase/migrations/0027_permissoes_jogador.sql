-- ============================================================
-- 0027_permissoes_jogador.sql
-- Torna o papel "jogador" (sem função) também configurável na tela de
-- Permissões. Por padrão o jogador PODE criar/ajustar sorteios de times;
-- o resto continua restrito (admin pode liberar mais pela tela).
--
-- OBS: marcar a PRÓPRIA presença (confirmar_presenca) continua liberado
-- para todos com ficha, independente de função — não é um toggle.
-- ============================================================

-- 1. Permite guardar overrides também para 'jogador'
alter table public.org_permissoes drop constraint if exists org_permissoes_papel_check;
alter table public.org_permissoes
  add constraint org_permissoes_papel_check check (papel in ('comissao','tesoureiro','juiz','jogador'));

-- 2. Matriz padrão: jogador ganha 'sorteio' por padrão
create or replace function public.fm_cap_default(p_papel text, p_cap text)
returns boolean language sql immutable as $$
  select case p_cap
    when 'mural_gerir'      then p_papel in ('admin_geral','comissao')
    when 'aprovacoes'       then p_papel in ('admin_geral','comissao')
    when 'membros_ver'      then p_papel in ('admin_geral','comissao')
    when 'membros_gerir'    then p_papel in ('admin_geral')
    when 'jogadores_gerir'  then p_papel in ('admin_geral','comissao')
    when 'ficha_financeiro' then p_papel in ('admin_geral','comissao','tesoureiro')
    when 'fin_ver'          then p_papel in ('admin_geral','tesoureiro','comissao')
    when 'fin_mov'          then p_papel in ('admin_geral','tesoureiro')
    when 'fin_multas'       then p_papel in ('admin_geral','comissao')
    when 'partidas_gerir'   then p_papel in ('admin_geral','comissao')
    when 'sumula'           then p_papel in ('admin_geral','comissao','juiz')
    when 'series_gerir'     then p_papel in ('admin_geral','comissao')
    when 'churrasco'        then p_papel in ('admin_geral','comissao','tesoureiro')
    when 'sorteio'          then p_papel in ('admin_geral','comissao','jogador')
    when 'premiacoes_gerir' then p_papel in ('admin_geral','comissao')
    else false end;
$$;

-- 3. salvar_permissao aceita 'jogador'
create or replace function public.salvar_permissao(p_org uuid, p_papel text, p_cap text, p_permitido boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not (public.fm_is_super() or public.fm_has_role(p_org, array['admin_geral'])) then
    raise exception 'Apenas o Administrador Geral altera permissões.';
  end if;
  if p_papel not in ('comissao','tesoureiro','juiz','jogador') then raise exception 'Papel não configurável.'; end if;
  insert into public.org_permissoes (org_id, papel, cap, permitido)
  values (p_org, p_papel, p_cap, p_permitido)
  on conflict (org_id, papel, cap) do update set permitido = excluded.permitido;
end $$;

-- 4. permissoes_do_grupo inclui a linha do jogador
create or replace function public.permissoes_do_grupo(p_org uuid)
returns table(papel text, cap text, permitido boolean)
language sql stable security definer set search_path = public as $$
  select p.papel, c.cap,
    coalesce(
      (select o.permitido from public.org_permissoes o where o.org_id = p_org and o.papel = p.papel and o.cap = c.cap),
      public.fm_cap_default(p.papel, c.cap))
  from (values ('comissao'),('tesoureiro'),('juiz'),('jogador')) as p(papel)
  cross join (values ('mural_gerir'),('aprovacoes'),('membros_ver'),('membros_gerir'),('jogadores_gerir'),
                     ('ficha_financeiro'),('fin_ver'),('fin_mov'),('fin_multas'),('partidas_gerir'),
                     ('sumula'),('series_gerir'),('churrasco'),('sorteio'),('premiacoes_gerir')) as c(cap);
$$;
