-- ============================================================
-- 0025_permissoes_fase_a.sql  (FASE A — infra, sem mudança de comportamento)
--
-- Introduz permissões configuráveis POR FUNÇÃO. O padrão de fábrica
-- reproduz EXATAMENTE a matriz atual, então nada muda de comportamento.
-- Fase B (depois) adiciona a tela de toggles + converte as RPCs restantes.
--
-- Papéis configuráveis: comissao, tesoureiro, juiz.
-- admin_geral = sempre tudo (travado). super-admin = acima de tudo.
-- ============================================================

-- ---------- 1. Tabela de overrides por grupo ----------
create table if not exists public.org_permissoes (
  org_id    uuid not null references public.organizacoes(id) on delete cascade,
  papel     text not null check (papel in ('comissao','tesoureiro','juiz')),
  cap       text not null,
  permitido boolean not null,
  primary key (org_id, papel, cap)
);
alter table public.org_permissoes enable row level security;
drop policy if exists orgperm_sel on public.org_permissoes;
create policy orgperm_sel on public.org_permissoes for select using (public.fm_is_member(org_id));
grant select on public.org_permissoes to authenticated;

-- ---------- 2. Matriz PADRÃO (igual à atual) ----------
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
    when 'sorteio'          then p_papel in ('admin_geral','comissao')
    when 'premiacoes_gerir' then p_papel in ('admin_geral','comissao')
    else false end;
$$;

-- ---------- 3. Verificação efetiva de capacidade ----------
create or replace function public.fm_pode(p_org uuid, p_cap text)
returns boolean language plpgsql stable security definer set search_path = public as $$
declare v_papel text; v_over boolean;
begin
  if public.fm_is_super() then return true; end if;
  select papel into v_papel from public.membros
    where org_id = p_org and user_id = auth.uid() and status = 'ativo';
  if v_papel is null then return false; end if;
  if v_papel = 'admin_geral' then return true; end if;
  select permitido into v_over from public.org_permissoes
    where org_id = p_org and papel = v_papel and cap = p_cap;
  if v_over is not null then return v_over; end if;
  return public.fm_cap_default(v_papel, p_cap);
end $$;

create or replace function public.fm_exige(p_org uuid, p_cap text)
returns void language plpgsql stable set search_path = public as $$
begin
  if not public.fm_pode(p_org, p_cap) then raise exception 'Sem permissão.'; end if;
end $$;

grant execute on function public.fm_pode(uuid, text)        to authenticated;
grant execute on function public.fm_cap_default(text, text) to authenticated;
grant execute on function public.fm_exige(uuid, text)       to authenticated;

-- ---------- 4. Leitura e escrita da configuração (tela da Fase B) ----------
create or replace function public.permissoes_do_grupo(p_org uuid)
returns table(papel text, cap text, permitido boolean)
language sql stable security definer set search_path = public as $$
  select p.papel, c.cap,
    coalesce(
      (select o.permitido from public.org_permissoes o where o.org_id = p_org and o.papel = p.papel and o.cap = c.cap),
      public.fm_cap_default(p.papel, c.cap))
  from (values ('comissao'),('tesoureiro'),('juiz')) as p(papel)
  cross join (values ('mural_gerir'),('aprovacoes'),('membros_ver'),('membros_gerir'),('jogadores_gerir'),
                     ('ficha_financeiro'),('fin_ver'),('fin_mov'),('fin_multas'),('partidas_gerir'),
                     ('sumula'),('series_gerir'),('churrasco'),('sorteio'),('premiacoes_gerir')) as c(cap);
$$;

create or replace function public.salvar_permissao(p_org uuid, p_papel text, p_cap text, p_permitido boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not (public.fm_is_super() or public.fm_has_role(p_org, array['admin_geral'])) then
    raise exception 'Apenas o Administrador Geral altera permissões.';
  end if;
  if p_papel not in ('comissao','tesoureiro','juiz') then raise exception 'Papel não configurável.'; end if;
  insert into public.org_permissoes (org_id, papel, cap, permitido)
  values (p_org, p_papel, p_cap, p_permitido)
  on conflict (org_id, papel, cap) do update set permitido = excluded.permitido;
end $$;

create or replace function public.restaurar_permissoes(p_org uuid, p_papel text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not (public.fm_is_super() or public.fm_has_role(p_org, array['admin_geral'])) then
    raise exception 'Apenas o Administrador Geral altera permissões.';
  end if;
  delete from public.org_permissoes where org_id = p_org and (p_papel is null or papel = p_papel);
end $$;

grant execute on function public.permissoes_do_grupo(uuid)              to authenticated;
grant execute on function public.salvar_permissao(uuid, text, text, boolean) to authenticated;
grant execute on function public.restaurar_permissoes(uuid, text)       to authenticated;

-- ---------- 5. Helpers existentes passam a consultar fm_pode ----------
create or replace function public.fm_fin_gere(p_org uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.fm_pode(p_org, 'fin_mov');
$$;
create or replace function public.fm_fin_ver(p_org uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.fm_pode(p_org, 'fin_ver');
$$;
create or replace function public.fm_juiz(p_org uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.fm_pode(p_org, 'sumula');
$$;

-- ---------- 6. Políticas RLS passam a usar fm_pode ----------
-- membros
drop policy if exists membros_sel on public.membros;
create policy membros_sel on public.membros for select
  using (user_id = auth.uid() or public.fm_pode(org_id, 'membros_ver'));
drop policy if exists membros_upd on public.membros;
create policy membros_upd on public.membros for update
  using (public.fm_pode(org_id, 'membros_gerir')) with check (public.fm_pode(org_id, 'membros_gerir'));

-- jogadores (mantém auto-edição do próprio jogador)
drop policy if exists jog_upd on public.jogadores;
create policy jog_upd on public.jogadores for update
  using (user_id = auth.uid() or public.fm_pode(org_id, 'jogadores_gerir'))
  with check (user_id = auth.uid() or public.fm_pode(org_id, 'jogadores_gerir'));
drop policy if exists jog_ins on public.jogadores;
create policy jog_ins on public.jogadores for insert to authenticated
  with check (public.fm_pode(org_id, 'jogadores_gerir'));

-- partidas / presenças
drop policy if exists part_wr on public.partidas;
create policy part_wr on public.partidas for all
  using (public.fm_pode(org_id, 'partidas_gerir')) with check (public.fm_pode(org_id, 'partidas_gerir'));
drop policy if exists pres_wr on public.presencas;
create policy pres_wr on public.presencas for all
  using (public.fm_pode(org_id, 'partidas_gerir')) with check (public.fm_pode(org_id, 'partidas_gerir'));

-- séries
drop policy if exists serie_wr on public.series;
create policy serie_wr on public.series for all
  using (public.fm_pode(org_id, 'series_gerir')) with check (public.fm_pode(org_id, 'series_gerir'));
drop policy if exists sj_wr on public.series_jogadores;
create policy sj_wr on public.series_jogadores for all
  using (public.fm_pode(org_id, 'series_gerir')) with check (public.fm_pode(org_id, 'series_gerir'));

-- churrasco (inclui tesoureiro no padrão)
drop policy if exists chur_wr on public.churrascos;
create policy chur_wr on public.churrascos for all
  using (public.fm_pode(org_id, 'churrasco')) with check (public.fm_pode(org_id, 'churrasco'));

-- sorteio
drop policy if exists sort_wr on public.sorteios;
create policy sort_wr on public.sorteios for all
  using (public.fm_pode(org_id, 'sorteio')) with check (public.fm_pode(org_id, 'sorteio'));
drop policy if exists sortj_wr on public.sorteio_jogadores;
create policy sortj_wr on public.sorteio_jogadores for all
  using (public.fm_pode(org_id, 'sorteio')) with check (public.fm_pode(org_id, 'sorteio'));

-- avisos (mural)
drop policy if exists avisos_wr on public.avisos;
create policy avisos_wr on public.avisos for all
  using (public.fm_pode(org_id, 'mural_gerir')) with check (public.fm_pode(org_id, 'mural_gerir'));

-- premiações
drop policy if exists prem_wr on public.premiacoes;
create policy prem_wr on public.premiacoes for all
  using (public.fm_pode(org_id, 'premiacoes_gerir')) with check (public.fm_pode(org_id, 'premiacoes_gerir'));
drop policy if exists premi_wr on public.premiacoes_itens;
create policy premi_wr on public.premiacoes_itens for all
  using (public.fm_pode(org_id, 'premiacoes_gerir')) with check (public.fm_pode(org_id, 'premiacoes_gerir'));

-- ---------- 7. Trigger de proteção da ficha via fm_pode ----------
create or replace function public.fm_jogador_protege()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not public.fm_pode(old.org_id, 'jogadores_gerir') then
    new.nivel_tecnico := old.nivel_tecnico;
    new.situacao      := old.situacao;
  end if;
  if not public.fm_pode(old.org_id, 'ficha_financeiro') then
    new.isento            := old.isento;
    new.mensalidade_valor := old.mensalidade_valor;
    new.tipo              := old.tipo;
    new.pix_chave         := old.pix_chave;
    new.pix_titular       := old.pix_titular;
  end if;
  new.org_id  := old.org_id;
  new.user_id := old.user_id;
  return new;
end $$;
