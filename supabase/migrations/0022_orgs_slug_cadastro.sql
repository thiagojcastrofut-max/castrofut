-- ============================================================
-- 0022_orgs_slug_cadastro.sql
-- orgs_para_cadastro passa a devolver o slug, para o link de
-- convite (/cadastro?g=<slug>) pré-selecionar o grupo.
-- ============================================================

drop function if exists public.orgs_para_cadastro();

create function public.orgs_para_cadastro()
returns table (id uuid, nome text, slug text)
language sql stable security definer set search_path = public as $$
  select id, nome, slug from public.organizacoes where ativo order by nome;
$$;

grant execute on function public.orgs_para_cadastro() to anon, authenticated;
