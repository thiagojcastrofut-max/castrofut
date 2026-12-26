-- ============================================================
-- 0020_saldo_inicial.sql
-- Saldo inicial de caixa (abertura): grupo que já tinha dinheiro
-- em caixa antes de usar o app pode lançar esse valor de partida.
-- Entra no "Saldo em caixa" do Resumo e no Extrato.
-- ============================================================

alter table public.organizacoes add column if not exists saldo_inicial      numeric not null default 0;
alter table public.organizacoes add column if not exists saldo_inicial_data date;
alter table public.organizacoes add column if not exists saldo_inicial_obs  text;

-- Definir/ajustar o saldo inicial (admin_geral ou tesoureiro)
create or replace function public.definir_saldo_inicial(
  p_org_id uuid, p_valor numeric, p_data date, p_obs text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.fm_fin_gere(p_org_id) then raise exception 'Sem permissão.'; end if;
  update public.organizacoes set
    saldo_inicial      = coalesce(p_valor, 0),
    saldo_inicial_data = p_data,
    saldo_inicial_obs  = p_obs
  where id = p_org_id;
end $$;

grant execute on function public.definir_saldo_inicial(uuid, numeric, date, text) to authenticated;
