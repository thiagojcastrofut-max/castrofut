-- ============================================================
-- 0023_goleiro_juiz_pix.sql
-- Goleiro/Juiz avulsos: tipo na ficha + Pix próprio (eles RECEBEM,
-- não pagam mensalidade). Admin cadastra (inclusive os esporádicos).
-- ============================================================

alter table public.jogadores add column if not exists tipo text not null default 'mensalista'
  check (tipo in ('mensalista', 'goleiro', 'juiz'));
alter table public.jogadores add column if not exists pix_chave   text;
alter table public.jogadores add column if not exists pix_titular text;

-- Proteção: tipo e Pix só admin/comissão/tesoureiro alteram (jogador não se marca juiz/goleiro).
create or replace function public.fm_jogador_protege()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not public.fm_has_role(old.org_id, array['admin_geral','comissao']) then
    new.nivel_tecnico := old.nivel_tecnico;
    new.situacao      := old.situacao;
  end if;
  if not public.fm_has_role(old.org_id, array['admin_geral','comissao','tesoureiro']) then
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

-- Geração de mensalidades: só MENSALISTAS entram (goleiro/juiz recebem, não pagam).
create or replace function public.gerar_mensalidades(p_org_id uuid, p_competencia date, p_vencimento date)
returns integer language plpgsql security definer set search_path = public as $$
declare v_padrao numeric; v_count int := 0; r record;
begin
  if not public.fm_fin_gere(p_org_id) then raise exception 'Sem permissão.'; end if;
  select mensalidade_padrao into v_padrao from public.organizacoes where id = p_org_id;
  for r in select * from public.jogadores
           where org_id = p_org_id and situacao = 'ativo' and coalesce(tipo, 'mensalista') = 'mensalista' loop
    insert into public.mensalidades (org_id, jogador_id, competencia, valor, vencimento, status, isencao_motivo)
    values (
      p_org_id, r.id, date_trunc('month', p_competencia)::date,
      case when r.isento then 0 else coalesce(r.mensalidade_valor, v_padrao, 0) end,
      p_vencimento,
      case when r.isento then 'isenta' else 'aberta' end,
      case when r.isento then 'Jogador isento' else null end
    )
    on conflict (org_id, jogador_id, competencia) do nothing;
    if found then v_count := v_count + 1; end if;
  end loop;
  insert into public.auditoria (org_id, user_id, acao, entidade, detalhe)
  values (p_org_id, auth.uid(), 'gerar_mensalidades', 'mensalidades',
          jsonb_build_object('competencia', date_trunc('month', p_competencia)::date, 'geradas', v_count));
  return v_count;
end $$;
