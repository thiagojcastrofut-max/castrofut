-- ============================================================
-- 0032_serie_jogo_partida.sql
-- Jogo semanal da série = PARTIDA agendada (reusa presença + aviso push +
-- cancelar). O vencedor sai da SÚMULA (placar). Empate → pênaltis.
--   • agendar_jogo_serie  → cria a partida da semana (status agendada)
--   • encerrar_jogo_serie → juiz encerra: vencedor pelo placar (ou pênaltis),
--                           conta no placar da série e avança / define campeão
--   • reabrir_jogo_serie  → desfaz o encerramento de um jogo
-- ============================================================

alter table public.series_jogos add column if not exists partida_id uuid references public.partidas(id) on delete set null;
alter table public.series_jogos add column if not exists penaltis   boolean not null default false;
alter table public.series_jogos add column if not exists placar_a    integer;
alter table public.series_jogos add column if not exists placar_b    integer;

-- Agenda o jogo da semana (cria a partida ligada à série)
create or replace function public.agendar_jogo_serie(p_serie_id uuid, p_data date, p_hora time, p_local text)
returns uuid language plpgsql security definer set search_path = public as $$
declare s record; v_id uuid;
begin
  select * into s from public.series where id = p_serie_id;
  if s is null then raise exception 'Série não encontrada.'; end if;
  if s.status <> 'em_andamento' then raise exception 'A série não está em andamento.'; end if;
  if not public.fm_pode(s.org_id, 'series_gerir') then raise exception 'Sem permissão.'; end if;
  if exists (select 1 from public.partidas where serie_id = p_serie_id and status = 'agendada') then
    raise exception 'Já existe um jogo desta série agendado. Encerre ou cancele antes de agendar o próximo.';
  end if;
  insert into public.partidas (org_id, data, hora, local, status, serie_id, equipe_a_nome, equipe_b_nome, criado_por)
  values (s.org_id, p_data, p_hora, p_local, 'agendada', p_serie_id, s.equipe_a_nome, s.equipe_b_nome, auth.uid())
  returning id into v_id;
  return v_id;
end $$;

-- Encerra o jogo: vencedor pelo placar (empate exige pênaltis). Conta na série.
create or replace function public.encerrar_jogo_serie(p_partida_id uuid, p_penaltis_vencedor text default null)
returns void language plpgsql security definer set search_path = public as $$
declare p record; s record; v_venc text; v_pen boolean; v_num int; v_va int; v_vb int;
begin
  select * into p from public.partidas where id = p_partida_id;
  if p is null then raise exception 'Partida não encontrada.'; end if;
  if p.serie_id is null then raise exception 'Esta partida não pertence a uma série.'; end if;
  if not public.fm_juiz(p.org_id) then raise exception 'Apenas juiz/comissão/admin encerram o jogo.'; end if;
  if exists (select 1 from public.series_jogos where partida_id = p_partida_id) then raise exception 'Este jogo já foi encerrado.'; end if;
  select * into s from public.series where id = p.serie_id;
  if s.status <> 'em_andamento' then raise exception 'A série não está em andamento.'; end if;

  if coalesce(p.placar_a,0) > coalesce(p.placar_b,0) then v_venc := 'a'; v_pen := false;
  elsif coalesce(p.placar_b,0) > coalesce(p.placar_a,0) then v_venc := 'b'; v_pen := false;
  else
    if p_penaltis_vencedor not in ('a','b') then raise exception 'Empate no placar: informe o vencedor nos pênaltis.'; end if;
    v_venc := p_penaltis_vencedor; v_pen := true;
  end if;

  update public.partidas set status = 'encerrada' where id = p_partida_id;

  select coalesce(max(numero),0)+1 into v_num from public.series_jogos where serie_id = p.serie_id;
  insert into public.series_jogos (serie_id, org_id, numero, vencedor, partida_id, penaltis, placar_a, placar_b)
  values (p.serie_id, p.org_id, v_num, v_venc, p_partida_id, v_pen, coalesce(p.placar_a,0), coalesce(p.placar_b,0));

  select count(*) filter (where vencedor='a'), count(*) filter (where vencedor='b')
    into v_va, v_vb from public.series_jogos where serie_id = p.serie_id;
  update public.series set vitorias_a = v_va, vitorias_b = v_vb,
    status = case when v_va >= s.vitorias_necessarias or v_vb >= s.vitorias_necessarias then 'encerrada' else 'em_andamento' end,
    vencedor = case when v_va >= s.vitorias_necessarias then 'a' when v_vb >= s.vitorias_necessarias then 'b' else null end
  where id = p.serie_id;
end $$;

-- Reabre (desfaz) o encerramento de um jogo da série
create or replace function public.reabrir_jogo_serie(p_partida_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare p record; s record; v_va int; v_vb int;
begin
  select * into p from public.partidas where id = p_partida_id;
  if p is null or p.serie_id is null then raise exception 'Jogo da série não encontrado.'; end if;
  if not public.fm_juiz(p.org_id) then raise exception 'Apenas juiz/comissão/admin.'; end if;
  delete from public.series_jogos where partida_id = p_partida_id;
  update public.partidas set status = 'agendada' where id = p_partida_id;
  select * into s from public.series where id = p.serie_id;
  select count(*) filter (where vencedor='a'), count(*) filter (where vencedor='b')
    into v_va, v_vb from public.series_jogos where serie_id = p.serie_id;
  update public.series set vitorias_a = v_va, vitorias_b = v_vb,
    status = case when v_va >= s.vitorias_necessarias or v_vb >= s.vitorias_necessarias then 'encerrada' else 'em_andamento' end,
    vencedor = case when v_va >= s.vitorias_necessarias then 'a' when v_vb >= s.vitorias_necessarias then 'b' else null end
  where id = p.serie_id;
end $$;

-- Cancela o jogo agendado da semana (comissão/série)
create or replace function public.cancelar_jogo_serie(p_partida_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare p record;
begin
  select * into p from public.partidas where id = p_partida_id;
  if p is null or p.serie_id is null then raise exception 'Jogo da série não encontrado.'; end if;
  if not public.fm_pode(p.org_id, 'series_gerir') then raise exception 'Sem permissão.'; end if;
  if exists (select 1 from public.series_jogos where partida_id = p_partida_id) then raise exception 'Este jogo já foi encerrado; reabra antes de cancelar.'; end if;
  update public.partidas set status = 'cancelada' where id = p_partida_id;
end $$;

-- Refina os lembretes: em jogo de série, avisa só os jogadores daquela série.
create or replace function public.lembretes_partida(p_data date)
returns table(partida_id uuid, org_nome text, data date, hora time, local text, user_id uuid)
language sql stable security definer set search_path = public as $$
  select p.id, o.nome, p.data, p.hora, p.local, j.user_id
  from public.partidas p
  join public.organizacoes o on o.id = p.org_id
  join public.jogadores j on j.org_id = p.org_id and j.situacao = 'ativo' and j.user_id is not null
  where p.data = p_data
    and p.status = 'agendada'
    and o.ativo is not false
    and (p.serie_id is null or j.id in (select sj.jogador_id from public.series_jogadores sj where sj.serie_id = p.serie_id))
    and not exists (
      select 1 from public.presencas pr where pr.partida_id = p.id and pr.jogador_id = j.id
    );
$$;

grant execute on function public.agendar_jogo_serie(uuid, date, time, text) to authenticated;
grant execute on function public.encerrar_jogo_serie(uuid, text)           to authenticated;
grant execute on function public.reabrir_jogo_serie(uuid)                  to authenticated;
grant execute on function public.cancelar_jogo_serie(uuid)                 to authenticated;
