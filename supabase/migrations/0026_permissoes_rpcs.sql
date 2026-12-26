-- ============================================================
-- 0026_permissoes_rpcs.sql  (FASE B — parte 1: RPCs via fm_pode)
--
-- Reescreve os RPCs que ainda checavam papel fixo (fm_has_role) para
-- consultarem fm_pode(org, cap). Corpo idêntico ao original; só a
-- verificação de permissão muda. Como o padrão de fm_pode reproduz a
-- matriz atual, o comportamento continua idêntico ATÉ que o admin mexa
-- nos toggles (tela da parte 2).
-- ============================================================

-- ---------------- MEMBROS ----------------
create or replace function public.membros_do_grupo(p_org_id uuid)
returns table (membro_id uuid, user_id uuid, nome text, email text, papel text, status text, criado_em timestamptz)
language plpgsql security definer set search_path = public as $$
begin
  if not public.fm_pode(p_org_id, 'membros_ver') then
    raise exception 'Sem permissão para ver os membros deste grupo.';
  end if;
  return query
    select m.id, m.user_id, u.nome, u.email, m.papel, m.status, m.criado_em
    from public.membros m
    join public.usuarios u on u.id = m.user_id
    where m.org_id = p_org_id
    order by (m.status = 'pendente') desc, u.nome;
end $$;

create or replace function public.cadastros_pendentes(p_org_id uuid)
returns table (membro_id uuid, nome text, email text, telefone text,
               posicao_principal text, pe_dominante text, criado_em timestamptz)
language plpgsql security definer set search_path = public as $$
begin
  if not public.fm_pode(p_org_id, 'aprovacoes') then
    raise exception 'Sem permissão para ver cadastros deste grupo.';
  end if;
  return query
    select m.id, u.nome, u.email, u.telefone, j.posicao_principal, j.pe_dominante, m.criado_em
    from public.membros m
    join public.usuarios u on u.id = m.user_id
    left join public.jogadores j on j.org_id = m.org_id and j.user_id = m.user_id
    where m.org_id = p_org_id and m.status = 'pendente'
    order by m.criado_em;
end $$;

-- aprovar com papel (versão 2 argumentos — a usada pelo app)
create or replace function public.aprovar_membro(p_membro_id uuid, p_papel text default 'jogador')
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  select org_id into v_org from public.membros where id = p_membro_id;
  if v_org is null then raise exception 'Vínculo não encontrado.'; end if;
  if not public.fm_pode(v_org, 'aprovacoes') then
    raise exception 'Sem permissão para aprovar neste grupo.';
  end if;

  update public.membros set status = 'ativo' where id = p_membro_id;

  if p_papel is not null and p_papel in ('admin_geral','tesoureiro','comissao','juiz','jogador') then
    if public.fm_pode(v_org, 'membros_gerir') then
      update public.membros set papel = p_papel where id = p_membro_id;
    elsif public.fm_pode(v_org, 'aprovacoes') and p_papel <> 'admin_geral' then
      update public.membros set papel = p_papel where id = p_membro_id;
    end if;
  end if;

  insert into public.auditoria (org_id, user_id, acao, entidade, registro_id, detalhe)
  values (v_org, auth.uid(), 'aprovar_membro', 'membros', p_membro_id, jsonb_build_object('papel', p_papel));
end $$;

-- aprovar (versão 1 argumento — legada)
create or replace function public.aprovar_membro(p_membro_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  select org_id into v_org from public.membros where id = p_membro_id;
  if v_org is null then raise exception 'Vínculo não encontrado.'; end if;
  if not public.fm_pode(v_org, 'aprovacoes') then
    raise exception 'Sem permissão para aprovar neste grupo.';
  end if;
  update public.membros set status = 'ativo' where id = p_membro_id;
  insert into public.auditoria (org_id, user_id, acao, entidade, registro_id)
  values (v_org, auth.uid(), 'aprovar_membro', 'membros', p_membro_id);
end $$;

create or replace function public.recusar_membro(p_membro_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  select org_id into v_org from public.membros where id = p_membro_id;
  if v_org is null then raise exception 'Vínculo não encontrado.'; end if;
  if not public.fm_pode(v_org, 'aprovacoes') then
    raise exception 'Sem permissão.';
  end if;
  update public.membros set status = 'recusado' where id = p_membro_id;
  insert into public.auditoria (org_id, user_id, acao, entidade, registro_id)
  values (v_org, auth.uid(), 'recusar_membro', 'membros', p_membro_id);
end $$;

create or replace function public.definir_papel(p_membro_id uuid, p_papel text)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_user uuid;
begin
  if p_papel not in ('admin_geral','tesoureiro','comissao','juiz','jogador') then
    raise exception 'Papel inválido.';
  end if;
  select org_id, user_id into v_org, v_user from public.membros where id = p_membro_id;
  if v_org is null then raise exception 'Vínculo não encontrado.'; end if;
  if not public.fm_pode(v_org, 'membros_gerir') then
    raise exception 'Sem permissão para definir papéis.';
  end if;
  if v_user = auth.uid() and not public.fm_is_super() then
    raise exception 'Você não pode alterar o seu próprio papel.';
  end if;
  update public.membros set papel = p_papel where id = p_membro_id;
  insert into public.auditoria (org_id, user_id, acao, entidade, registro_id, detalhe)
  values (v_org, auth.uid(), 'definir_papel', 'membros', p_membro_id, jsonb_build_object('papel', p_papel));
end $$;

create or replace function public.definir_status_membro(p_membro_id uuid, p_status text)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_user uuid;
begin
  if p_status not in ('ativo','bloqueado') then raise exception 'Status inválido.'; end if;
  select org_id, user_id into v_org, v_user from public.membros where id = p_membro_id;
  if v_org is null then raise exception 'Vínculo não encontrado.'; end if;
  if not public.fm_pode(v_org, 'membros_gerir') then
    raise exception 'Sem permissão para bloquear/reativar.';
  end if;
  if v_user = auth.uid() and not public.fm_is_super() then
    raise exception 'Você não pode bloquear a si mesmo.';
  end if;
  update public.membros set status = p_status where id = p_membro_id;
  insert into public.auditoria (org_id, user_id, acao, entidade, registro_id, detalhe)
  values (v_org, auth.uid(), 'definir_status_membro', 'membros', p_membro_id, jsonb_build_object('status', p_status));
end $$;

create or replace function public.excluir_membro(p_membro_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_user uuid;
begin
  select org_id, user_id into v_org, v_user from public.membros where id = p_membro_id;
  if v_org is null then raise exception 'Vínculo não encontrado.'; end if;
  if not public.fm_pode(v_org, 'membros_gerir') then
    raise exception 'Sem permissão para excluir membros.';
  end if;
  if v_user = auth.uid() and not public.fm_is_super() then
    raise exception 'Você não pode excluir a si mesmo.';
  end if;

  update public.jogadores set user_id = null where org_id = v_org and user_id = v_user;
  delete from public.membros where id = p_membro_id;

  insert into public.auditoria (org_id, user_id, acao, entidade, registro_id, detalhe)
  values (v_org, auth.uid(), 'excluir_membro', 'membros', p_membro_id, jsonb_build_object('user_removido', v_user));
end $$;

-- ---------------- JOGADORES ----------------
create or replace function public.jogador_excluir(p_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_user uuid; v_nome text;
begin
  select org_id, user_id, nome into v_org, v_user, v_nome from public.jogadores where id = p_id;
  if v_org is null then raise exception 'Jogador não encontrado.'; end if;
  if not public.fm_pode(v_org, 'jogadores_gerir') then
    raise exception 'Sem permissão para excluir jogadores deste grupo.';
  end if;

  delete from public.jogadores where id = p_id;
  if v_user is not null then
    delete from public.membros where org_id = v_org and user_id = v_user;
  end if;
end $$;

-- ---------------- FINANCEIRO: multas ----------------
create or replace function public.salvar_multas_cartao(p_org_id uuid, p_azul numeric, p_amarelo numeric, p_vermelho numeric)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.fm_pode(p_org_id, 'fin_multas') then raise exception 'Sem permissão.'; end if;
  update public.organizacoes set
    multa_cartao_azul = coalesce(p_azul,0), multa_cartao_amarelo = coalesce(p_amarelo,0), multa_cartao_vermelho = coalesce(p_vermelho,0)
  where id = p_org_id;
end $$;

-- ---------------- CHURRASCO ----------------
create or replace function public.criar_churrasco(p_serie_id uuid, p_valor numeric)
returns void language plpgsql security definer set search_path = public as $$
declare s record; v_perd text; v_n int; v_cota numeric; r record;
begin
  select * into s from public.series where id = p_serie_id;
  if s is null then raise exception 'Série não encontrada.'; end if;
  if s.status <> 'encerrada' or s.vencedor is null then raise exception 'A série ainda não foi decidida.'; end if;
  if not public.fm_pode(s.org_id, 'churrasco') then raise exception 'Sem permissão.'; end if;
  if coalesce(p_valor,0) <= 0 then raise exception 'Informe o valor do churrasco.'; end if;

  v_perd := case when s.vencedor = 'a' then 'b' else 'a' end;
  select count(*) into v_n from public.series_jogadores where serie_id = p_serie_id and time = v_perd;
  if v_n = 0 then raise exception 'Time perdedor sem jogadores.'; end if;
  v_cota := round(p_valor / v_n, 2);

  insert into public.churrascos (org_id, serie_id, valor_total, equipe_perdedora)
  values (s.org_id, p_serie_id, p_valor, v_perd)
  on conflict (serie_id) do update set valor_total = excluded.valor_total, equipe_perdedora = excluded.equipe_perdedora;

  delete from public.debitos d using public.churrascos c
    where c.serie_id = p_serie_id and d.tipo = 'churrasco' and d.descricao = ('Churrasco - série') and d.valor_pago = 0
      and d.org_id = s.org_id;
  for r in select jogador_id from public.series_jogadores where serie_id = p_serie_id and time = v_perd loop
    insert into public.debitos (org_id, jogador_id, tipo, descricao, valor)
    values (s.org_id, r.jogador_id, 'churrasco', 'Churrasco - série', v_cota);
  end loop;
end $$;

-- ---------------- PREMIAÇÕES ----------------
create or replace function public.homologar_premiacao(p_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare pr record;
begin
  select * into pr from public.premiacoes where id = p_id;
  if pr is null then raise exception 'Premiação não encontrada.'; end if;
  if not public.fm_pode(pr.org_id, 'premiacoes_gerir') then raise exception 'Sem permissão.'; end if;

  delete from public.premiacoes_itens where premiacao_id = p_id;

  insert into public.premiacoes_itens (premiacao_id, org_id, categoria, jogador_id, nome, apelido, foto_url, valor, posicao)
  select p_id, pr.org_id, 'artilheiro', e.jogador_id, e.nome, e.apelido, e.foto_url, e.gols, row_number() over (order by e.gols desc)
  from public.estatisticas_periodo(pr.org_id, pr.inicio, pr.fim) e where e.gols > 0 order by e.gols desc limit 3;

  insert into public.premiacoes_itens (premiacao_id, org_id, categoria, jogador_id, nome, apelido, foto_url, valor, posicao)
  select p_id, pr.org_id, 'assistencias', e.jogador_id, e.nome, e.apelido, e.foto_url, e.assistencias, row_number() over (order by e.assistencias desc)
  from public.estatisticas_periodo(pr.org_id, pr.inicio, pr.fim) e where e.assistencias > 0 order by e.assistencias desc limit 3;

  insert into public.premiacoes_itens (premiacao_id, org_id, categoria, jogador_id, nome, apelido, foto_url, valor, posicao)
  select p_id, pr.org_id, 'presenca', e.jogador_id, e.nome, e.apelido, e.foto_url, e.presencas, row_number() over (order by e.presencas desc)
  from public.estatisticas_periodo(pr.org_id, pr.inicio, pr.fim) e where e.presencas > 0 order by e.presencas desc limit 3;

  update public.premiacoes set status = 'homologado', homologado_em = now() where id = p_id;
end $$;

-- ---------------- SÉRIES / DRAFT ----------------
create or replace function public.criar_serie(
  p_org_id uuid, p_partida_id uuid, p_nome text, p_formato integer,
  p_capitao_a uuid, p_capitao_b uuid, p_jogadores uuid[])
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; j uuid;
begin
  if not public.fm_pode(p_org_id, 'series_gerir') then raise exception 'Sem permissão.'; end if;
  if p_capitao_a is null or p_capitao_b is null or p_capitao_a = p_capitao_b then raise exception 'Escolha dois capitães diferentes.'; end if;

  insert into public.series (org_id, partida_id, nome, formato, vitorias_necessarias, status, capitao_a, capitao_b, vez, criado_por)
  values (p_org_id, p_partida_id, p_nome, coalesce(p_formato,3), (coalesce(p_formato,3)/2)+1, 'draft', p_capitao_a, p_capitao_b, 'a', auth.uid())
  returning id into v_id;

  foreach j in array p_jogadores loop
    insert into public.series_jogadores (serie_id, org_id, jogador_id, time, ordem_pick)
    values (v_id, p_org_id, j,
            case when j = p_capitao_a then 'a' when j = p_capitao_b then 'b' else null end,
            case when j = p_capitao_a or j = p_capitao_b then 0 else null end)
    on conflict (serie_id, jogador_id) do nothing;
  end loop;
  insert into public.series_jogadores (serie_id, org_id, jogador_id, time, ordem_pick)
    values (v_id, p_org_id, p_capitao_a, 'a', 0) on conflict do nothing;
  insert into public.series_jogadores (serie_id, org_id, jogador_id, time, ordem_pick)
    values (v_id, p_org_id, p_capitao_b, 'b', 0) on conflict do nothing;
  return v_id;
end $$;

create or replace function public.escolher_jogador(p_serie_id uuid, p_jogador_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare s record; v_meu uuid; v_pode_admin boolean; v_ordem int;
begin
  select * into s from public.series where id = p_serie_id;
  if s is null then raise exception 'Série não encontrada.'; end if;
  if s.status <> 'draft' then raise exception 'O draft já foi encerrado.'; end if;

  v_pode_admin := public.fm_pode(s.org_id, 'series_gerir');
  v_meu := public.fm_meu_jogador(s.org_id);
  if not v_pode_admin then
    if (s.vez = 'a' and v_meu is distinct from s.capitao_a)
       or (s.vez = 'b' and v_meu is distinct from s.capitao_b) then
      raise exception 'Não é a sua vez.';
    end if;
  end if;

  update public.series_jogadores
    set time = s.vez, ordem_pick = (select coalesce(max(ordem_pick),0)+1 from public.series_jogadores where serie_id = p_serie_id)
  where serie_id = p_serie_id and jogador_id = p_jogador_id and time is null;
  if not found then raise exception 'Jogador indisponível (já escolhido).'; end if;

  update public.series set vez = case when vez = 'a' then 'b' else 'a' end where id = p_serie_id;
end $$;

create or replace function public.mover_jogador(p_serie_id uuid, p_jogador_id uuid, p_time text)
returns void language plpgsql security definer set search_path = public as $$
declare s record; v_meu uuid;
begin
  if p_time is not null and p_time not in ('a','b') then raise exception 'Time inválido.'; end if;
  select * into s from public.series where id = p_serie_id;
  if s is null then raise exception 'Série não encontrada.'; end if;
  if s.status = 'encerrada' then raise exception 'Série encerrada.'; end if;
  v_meu := public.fm_meu_jogador(s.org_id);
  if not (public.fm_pode(s.org_id, 'series_gerir') or v_meu = s.capitao_a or v_meu = s.capitao_b) then
    raise exception 'Apenas capitães ou a comissão ajustam os times.';
  end if;
  update public.series_jogadores set time = p_time where serie_id = p_serie_id and jogador_id = p_jogador_id;
end $$;

create or replace function public.fechar_times(p_serie_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare s record; v_meu uuid;
begin
  select * into s from public.series where id = p_serie_id;
  if s is null then raise exception 'Série não encontrada.'; end if;
  v_meu := public.fm_meu_jogador(s.org_id);
  if not (public.fm_pode(s.org_id, 'series_gerir') or v_meu = s.capitao_a or v_meu = s.capitao_b) then
    raise exception 'Sem permissão.';
  end if;
  update public.series set status = 'em_andamento' where id = p_serie_id;
end $$;

create or replace function public.abrir_draft(p_serie_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare s record;
begin
  select * into s from public.series where id = p_serie_id;
  if s is null then raise exception 'Série não encontrada.'; end if;
  if not public.fm_pode(s.org_id, 'series_gerir') then raise exception 'Sem permissão.'; end if;
  update public.series set status = 'draft' where id = p_serie_id;
end $$;

create or replace function public.definir_nomes_times(p_serie_id uuid, p_nome_a text, p_nome_b text)
returns void language plpgsql security definer set search_path = public as $$
declare s record; v_meu uuid;
begin
  select * into s from public.series where id = p_serie_id;
  if s is null then raise exception 'Série não encontrada.'; end if;
  v_meu := public.fm_meu_jogador(s.org_id);
  if not (public.fm_pode(s.org_id, 'series_gerir') or v_meu = s.capitao_a or v_meu = s.capitao_b) then
    raise exception 'Sem permissão.';
  end if;
  update public.series set equipe_a_nome = p_nome_a, equipe_b_nome = p_nome_b where id = p_serie_id;
end $$;

create or replace function public.inscrever_jogador_serie(p_serie_id uuid, p_jogador_id uuid, p_incluir boolean)
returns void language plpgsql security definer set search_path = public as $$
declare s record;
begin
  select * into s from public.series where id = p_serie_id;
  if s is null then raise exception 'Série não encontrada.'; end if;
  if not public.fm_pode(s.org_id, 'series_gerir') then raise exception 'Sem permissão.'; end if;
  if p_incluir then
    insert into public.series_jogadores (serie_id, org_id, jogador_id, time)
    values (p_serie_id, s.org_id, p_jogador_id, null) on conflict (serie_id, jogador_id) do nothing;
  else
    if p_jogador_id in (s.capitao_a, s.capitao_b) then raise exception 'Não é possível remover um capitão.'; end if;
    delete from public.series_jogadores where serie_id = p_serie_id and jogador_id = p_jogador_id;
  end if;
end $$;

-- ---------------- SORTEIO ----------------
create or replace function public.criar_sorteio(
  p_org_id uuid, p_partida_id uuid, p_nome text, p_jogadores uuid[], p_num_times integer, p_criterio text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; j uuid;
begin
  if not public.fm_pode(p_org_id, 'sorteio') then raise exception 'Sem permissão.'; end if;
  if array_length(p_jogadores,1) is null or array_length(p_jogadores,1) < 2 then raise exception 'Selecione ao menos 2 jogadores.'; end if;
  insert into public.sorteios (org_id, partida_id, nome, num_times, criterio, criado_por)
  values (p_org_id, p_partida_id, p_nome, greatest(coalesce(p_num_times,2),2), coalesce(p_criterio,'equilibrado'), auth.uid())
  returning id into v_id;
  foreach j in array p_jogadores loop
    insert into public.sorteio_jogadores (sorteio_id, org_id, jogador_id) values (v_id, p_org_id, j) on conflict do nothing;
  end loop;
  perform public.re_sortear(v_id, coalesce(p_criterio,'equilibrado'));
  return v_id;
end $$;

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

create or replace function public.mover_sorteio(p_sorteio_id uuid, p_jogador_id uuid, p_time text)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  select org_id into v_org from public.sorteios where id = p_sorteio_id;
  if v_org is null then raise exception 'Sorteio não encontrado.'; end if;
  if not public.fm_pode(v_org, 'sorteio') then raise exception 'Sem permissão.'; end if;
  update public.sorteio_jogadores set time = p_time where sorteio_id = p_sorteio_id and jogador_id = p_jogador_id;
end $$;
