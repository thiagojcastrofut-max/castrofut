-- ============================================================
-- 0033_ranking_ano.sql
-- Estatísticas por ANO (ou geral se p_ano for null), visíveis a todos do grupo:
-- gols, assistências, presenças, cartões (amarelo/azul/vermelho),
-- séries vencidas e estatísticas de goleiro (jogos, vitórias, gols sofridos).
-- ============================================================

create or replace function public.ranking_ano(p_org uuid, p_ano int default null)
returns table (
  jogador_id uuid, nome text, apelido text, foto_url text, posicao_principal text,
  presencas bigint, gols bigint, assistencias bigint,
  amarelos bigint, azuis bigint, vermelhos bigint,
  series_vencidas bigint,
  gk_jogos bigint, gk_vitorias bigint, gk_sofridos bigint, gk_sem_sofrer bigint
)
language sql stable security definer set search_path = public as $$
  with ev as (
    select e.jogador_id,
      count(*) filter (where e.tipo = 'gol')            as gols,
      count(*) filter (where e.tipo = 'assistencia')    as assistencias,
      count(*) filter (where e.tipo = 'cartao_amarelo') as amarelos,
      count(*) filter (where e.tipo = 'cartao_azul')    as azuis,
      count(*) filter (where e.tipo = 'cartao_vermelho')as vermelhos
    from public.eventos_partida e
    join public.partidas p on p.id = e.partida_id
    where e.jogador_id is not null
      and (p_ano is null or extract(year from p.data) = p_ano)
    group by e.jogador_id
  ),
  pres as (
    select pr.jogador_id, count(distinct pr.partida_id) as presencas
    from public.presencas pr
    join public.partidas p on p.id = pr.partida_id
    where pr.status = 'confirmado'
      and (p_ano is null or extract(year from p.data) = p_ano)
    group by pr.jogador_id
  ),
  sv as (
    select sj.jogador_id, count(*) as venc
    from public.series_jogadores sj
    join public.series s on s.id = sj.serie_id
    where s.status = 'encerrada' and s.vencedor is not null and sj.time = s.vencedor
      and (p_ano is null or extract(year from s.criado_em) = p_ano)
    group by sj.jogador_id
  ),
  gkbase as (
    select distinct e.jogador_id, e.partida_id, e.equipe,
      coalesce(p.placar_a,0) as pa, coalesce(p.placar_b,0) as pb
    from public.eventos_partida e
    join public.partidas p on p.id = e.partida_id
    where e.tipo = 'goleiro' and e.jogador_id is not null and e.equipe in ('a','b')
      and (p_ano is null or extract(year from p.data) = p_ano)
  ),
  gk as (
    select jogador_id,
      count(*) as jogos,
      count(*) filter (where (equipe='a' and pa>pb) or (equipe='b' and pb>pa)) as vitorias,
      sum(case when equipe='a' then pb else pa end) as sofridos,
      count(*) filter (where (case when equipe='a' then pb else pa end) = 0) as sem_sofrer
    from gkbase group by jogador_id
  )
  select j.id, j.nome, j.apelido, j.foto_url, j.posicao_principal,
    coalesce(pres.presencas,0), coalesce(ev.gols,0), coalesce(ev.assistencias,0),
    coalesce(ev.amarelos,0), coalesce(ev.azuis,0), coalesce(ev.vermelhos,0),
    coalesce(sv.venc,0),
    coalesce(gk.jogos,0), coalesce(gk.vitorias,0), coalesce(gk.sofridos,0), coalesce(gk.sem_sofrer,0)
  from public.jogadores j
  left join ev   on ev.jogador_id = j.id
  left join pres on pres.jogador_id = j.id
  left join sv   on sv.jogador_id = j.id
  left join gk   on gk.jogador_id = j.id
  where j.org_id = p_org and public.fm_is_member(p_org);
$$;

grant execute on function public.ranking_ano(uuid, int) to authenticated;
