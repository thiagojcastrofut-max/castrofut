-- ============================================================
-- 0024_excluir_membro.sql
-- Excluir um membro em Membros & Funções: remove o vínculo/acesso
-- ao grupo. A ficha de jogador (histórico) é PRESERVADA, apenas
-- desvinculada (user_id = null) — pode ser apagada depois em Jogadores.
-- Só Administrador Geral / super. Não pode excluir a si mesmo.
-- ============================================================

create or replace function public.excluir_membro(p_membro_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_user uuid;
begin
  select org_id, user_id into v_org, v_user from public.membros where id = p_membro_id;
  if v_org is null then raise exception 'Vínculo não encontrado.'; end if;
  if not (public.fm_is_super() or public.fm_has_role(v_org, array['admin_geral'])) then
    raise exception 'Apenas o Administrador Geral pode excluir membros.';
  end if;
  if v_user = auth.uid() and not public.fm_is_super() then
    raise exception 'Você não pode excluir a si mesmo.';
  end if;

  -- preserva a ficha/histórico, só tira o vínculo com o login
  update public.jogadores set user_id = null where org_id = v_org and user_id = v_user;
  delete from public.membros where id = p_membro_id;

  insert into public.auditoria (org_id, user_id, acao, entidade, registro_id, detalhe)
  values (v_org, auth.uid(), 'excluir_membro', 'membros', p_membro_id, jsonb_build_object('user_removido', v_user));
end $$;

grant execute on function public.excluir_membro(uuid) to authenticated;
