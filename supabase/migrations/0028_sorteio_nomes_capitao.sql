-- ============================================================
-- 0028_sorteio_nomes_capitao.sql
-- Sorteio de times: nome livre por time + capitão por time.
-- Tudo gated por fm_pode(org,'sorteio').
-- ============================================================

alter table public.sorteios           add column if not exists times_nomes jsonb not null default '{}'::jsonb;
alter table public.sorteio_jogadores  add column if not exists capitao boolean not null default false;

-- Renomear (ou limpar) o nome de um time
create or replace function public.definir_nome_time_sorteio(p_sorteio_id uuid, p_time text, p_nome text)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  select org_id into v_org from public.sorteios where id = p_sorteio_id;
  if v_org is null then raise exception 'Sorteio não encontrado.'; end if;
  if not public.fm_pode(v_org, 'sorteio') then raise exception 'Sem permissão.'; end if;
  if coalesce(btrim(p_nome), '') = '' then
    update public.sorteios set times_nomes = times_nomes - p_time where id = p_sorteio_id;
  else
    update public.sorteios
      set times_nomes = jsonb_set(coalesce(times_nomes, '{}'::jsonb), array[p_time], to_jsonb(btrim(p_nome)), true)
      where id = p_sorteio_id;
  end if;
end $$;

-- Define/alterna o capitão de um time (um por time)
create or replace function public.definir_capitao_sorteio(p_sorteio_id uuid, p_jogador_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_time text; v_cap boolean;
begin
  select org_id into v_org from public.sorteios where id = p_sorteio_id;
  if v_org is null then raise exception 'Sorteio não encontrado.'; end if;
  if not public.fm_pode(v_org, 'sorteio') then raise exception 'Sem permissão.'; end if;
  select time, capitao into v_time, v_cap
    from public.sorteio_jogadores where sorteio_id = p_sorteio_id and jogador_id = p_jogador_id;
  if not found then raise exception 'Jogador não está neste sorteio.'; end if;
  if v_time is null then raise exception 'Defina o time do jogador antes de torná-lo capitão.'; end if;
  -- limpa o capitão atual do time
  update public.sorteio_jogadores set capitao = false where sorteio_id = p_sorteio_id and time = v_time;
  -- se não era capitão, passa a ser (se já era, fica sem capitão = alterna)
  if not v_cap then
    update public.sorteio_jogadores set capitao = true where sorteio_id = p_sorteio_id and jogador_id = p_jogador_id;
  end if;
end $$;

grant execute on function public.definir_nome_time_sorteio(uuid, text, text) to authenticated;
grant execute on function public.definir_capitao_sorteio(uuid, uuid)         to authenticated;

-- re_sortear: ao reembaralhar os times, zera os capitães (composição muda)
create or replace function public.re_sortear(p_sorteio_id uuid, p_criterio text)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_org uuid; v_n int; v_crit text;
  tot numeric[]; cnt int[]; i int; best int; j record;
begin
  select org_id, num_times, criterio into v_org, v_n, v_crit from public.sorteios where id = p_sorteio_id;
  if v_org is null then raise exception 'Sorteio não encontrado.'; end if;
  if not public.fm_pode(v_org, 'sorteio') then raise exception 'Sem permissão.'; end if;
  if p_criterio in ('equilibrado','aleatorio') then v_crit := p_criterio; update public.sorteios set criterio = v_crit where id = p_sorteio_id; end if;
  if v_n < 2 then v_n := 2; end if;

  update public.sorteio_jogadores set capitao = false where sorteio_id = p_sorteio_id;

  tot := array_fill(0::numeric, array[v_n]);
  cnt := array_fill(0, array[v_n]);

  for j in
    select sj.jogador_id, coalesce(jg.nivel_tecnico, 3) as nivel, (jg.posicao_principal = 'goleiro') as gk
    from public.sorteio_jogadores sj join public.jogadores jg on jg.id = sj.jogador_id
    where sj.sorteio_id = p_sorteio_id
    order by (case when v_crit = 'aleatorio' then random() else 0 end),
             (jg.posicao_principal = 'goleiro') desc,
             coalesce(jg.nivel_tecnico, 3) desc
  loop
    best := 1;
    for i in 2..v_n loop
      if v_crit = 'aleatorio' then
        if cnt[i] < cnt[best] then best := i; end if;
      else
        if tot[i] < tot[best] or (tot[i] = tot[best] and cnt[i] < cnt[best]) then best := i; end if;
      end if;
    end loop;
    update public.sorteio_jogadores set time = chr(96 + best) where sorteio_id = p_sorteio_id and jogador_id = j.jogador_id;
    tot[best] := tot[best] + j.nivel; cnt[best] := cnt[best] + 1;
  end loop;
end $$;

-- mover_sorteio: mover um jogador de time também tira o capitão dele
create or replace function public.mover_sorteio(p_sorteio_id uuid, p_jogador_id uuid, p_time text)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  select org_id into v_org from public.sorteios where id = p_sorteio_id;
  if v_org is null then raise exception 'Sorteio não encontrado.'; end if;
  if not public.fm_pode(v_org, 'sorteio') then raise exception 'Sem permissão.'; end if;
  update public.sorteio_jogadores set time = p_time, capitao = false where sorteio_id = p_sorteio_id and jogador_id = p_jogador_id;
end $$;
