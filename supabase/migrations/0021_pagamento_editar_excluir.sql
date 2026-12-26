-- ============================================================
-- 0021_pagamento_editar_excluir.sql
-- Editar / excluir um pagamento de mensalidade, recalculando a
-- mensalidade (valor_pago = soma real dos pagamentos + status).
-- Corrige pagamento lançado errado. admin_geral / tesoureiro.
-- ============================================================

-- Recalcula valor_pago e status de uma mensalidade a partir dos pagamentos.
create or replace function public.fm_recalc_mensalidade(p_mens uuid)
returns void language plpgsql security definer set search_path = public as $$
declare m record; v_pago numeric;
begin
  select * into m from public.mensalidades where id = p_mens;
  if m is null then return; end if;
  select coalesce(sum(valor), 0) into v_pago from public.pagamentos where mensalidade_id = p_mens;
  if m.status in ('isenta', 'cancelada') then
    -- mantém o status especial; só acerta o valor pago
    update public.mensalidades set valor_pago = v_pago where id = p_mens;
    return;
  end if;
  update public.mensalidades set
    valor_pago = v_pago,
    status = case when v_pago + desconto >= valor and v_pago > 0 then 'paga'
                  when v_pago > 0 then 'parcial'
                  else 'aberta' end
  where id = p_mens;
end $$;

-- Exclui um pagamento e recalcula a mensalidade.
create or replace function public.excluir_pagamento(p_pagamento_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare p record;
begin
  select * into p from public.pagamentos where id = p_pagamento_id;
  if p is null then raise exception 'Pagamento não encontrado.'; end if;
  if not public.fm_fin_gere(p.org_id) then raise exception 'Sem permissão.'; end if;
  delete from public.pagamentos where id = p_pagamento_id;
  if p.mensalidade_id is not null then perform public.fm_recalc_mensalidade(p.mensalidade_id); end if;
end $$;

-- Edita um pagamento (valor/data/forma/obs) e recalcula a mensalidade.
create or replace function public.editar_pagamento(
  p_pagamento_id uuid, p_valor numeric, p_data date, p_forma text, p_obs text)
returns void language plpgsql security definer set search_path = public as $$
declare p record;
begin
  select * into p from public.pagamentos where id = p_pagamento_id;
  if p is null then raise exception 'Pagamento não encontrado.'; end if;
  if not public.fm_fin_gere(p.org_id) then raise exception 'Sem permissão.'; end if;
  if p_valor is not null and p_valor <= 0 then raise exception 'Valor inválido.'; end if;
  update public.pagamentos set
    valor            = coalesce(p_valor, valor),
    data_recebimento = coalesce(p_data, data_recebimento),
    forma            = coalesce(p_forma, forma),
    obs              = p_obs
  where id = p_pagamento_id;
  if p.mensalidade_id is not null then perform public.fm_recalc_mensalidade(p.mensalidade_id); end if;
end $$;

grant execute on function public.fm_recalc_mensalidade(uuid)                      to authenticated;
grant execute on function public.excluir_pagamento(uuid)                          to authenticated;
grant execute on function public.editar_pagamento(uuid, numeric, date, text, text) to authenticated;
