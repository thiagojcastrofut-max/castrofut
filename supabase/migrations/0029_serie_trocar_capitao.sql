-- ============================================================
-- 0029_serie_trocar_capitao.sql
-- Permite trocar o capitão de um time da série depois de criada
-- (enquanto não encerrada). Gated por fm_pode('series_gerir') OU
-- ser um dos capitães atuais (mesma regra de ajuste de times).
-- O jogador escolhido é garantido no time correspondente.
-- ============================================================

create or replace function public.definir_capitao_serie(p_serie_id uuid, p_time text, p_jogador_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_status text; v_ca uuid; v_cb uuid; v_meu uuid;
begin
  if p_time not in ('a','b') then raise exception 'Time inválido.'; end if;
  select org_id, status, capitao_a, capitao_b into v_org, v_status, v_ca, v_cb
    from public.series where id = p_serie_id;
  if v_org is null then raise exception 'Série não encontrada.'; end if;
  if v_status = 'encerrada' then raise exception 'Série encerrada.'; end if;
  v_meu := public.fm_meu_jogador(v_org);
  if not (public.fm_pode(v_org, 'series_gerir') or v_meu = v_ca or v_meu = v_cb) then
    raise exception 'Apenas capitães ou a comissão trocam o capitão.';
  end if;
  if not exists (select 1 from public.series_jogadores where serie_id = p_serie_id and jogador_id = p_jogador_id) then
    raise exception 'Jogador não está na série.';
  end if;
  -- garante o novo capitão no time escolhido
  update public.series_jogadores set time = p_time where serie_id = p_serie_id and jogador_id = p_jogador_id;
  if p_time = 'a' then
    update public.series set capitao_a = p_jogador_id where id = p_serie_id;
  else
    update public.series set capitao_b = p_jogador_id where id = p_serie_id;
  end if;
end $$;

grant execute on function public.definir_capitao_serie(uuid, text, uuid) to authenticated;
