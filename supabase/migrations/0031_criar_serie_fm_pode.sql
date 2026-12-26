-- ============================================================
-- 0031_criar_serie_fm_pode.sql
-- Acerto: a versão de 10 argumentos de criar_serie (com inscrição/nomes,
-- a usada pelo app) ainda checava papel fixo (fm_has_role). Passa a usar
-- fm_pode('series_gerir') p/ respeitar a tela de Permissões. Corpo idêntico.
-- ============================================================

create or replace function public.criar_serie(
  p_org_id uuid, p_partida_id uuid, p_nome text, p_formato integer,
  p_capitao_a uuid, p_capitao_b uuid, p_jogadores uuid[],
  p_nome_a text, p_nome_b text, p_inscricao_ate timestamptz)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; j uuid;
begin
  if not public.fm_pode(p_org_id, 'series_gerir') then raise exception 'Sem permissão.'; end if;
  if p_capitao_a is null or p_capitao_b is null or p_capitao_a = p_capitao_b then raise exception 'Escolha dois capitães diferentes.'; end if;

  insert into public.series (org_id, partida_id, nome, formato, vitorias_necessarias, status, capitao_a, capitao_b, vez,
                             equipe_a_nome, equipe_b_nome, inscricao_ate, criado_por)
  values (p_org_id, p_partida_id, p_nome, coalesce(p_formato,3), (coalesce(p_formato,3)/2)+1, 'inscricao',
          p_capitao_a, p_capitao_b, 'a', p_nome_a, p_nome_b, p_inscricao_ate, auth.uid())
  returning id into v_id;

  insert into public.series_jogadores (serie_id, org_id, jogador_id, time, ordem_pick)
    values (v_id, p_org_id, p_capitao_a, 'a', 0) on conflict do nothing;
  insert into public.series_jogadores (serie_id, org_id, jogador_id, time, ordem_pick)
    values (v_id, p_org_id, p_capitao_b, 'b', 0) on conflict do nothing;

  if p_jogadores is not null then
    foreach j in array p_jogadores loop
      insert into public.series_jogadores (serie_id, org_id, jogador_id, time)
      values (v_id, p_org_id, j, null) on conflict (serie_id, jogador_id) do nothing;
    end loop;
  end if;
  return v_id;
end $$;
