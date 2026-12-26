-- ============================================================
-- 0030_push_lembretes.sql
-- Notificações push: inscrições por dispositivo + função que lista
-- quem deve ser lembrado de confirmar presença (partidas a 4 dias).
-- O envio em si é feito pela função serverless /api/lembretes (Vercel Cron).
-- ============================================================

create table if not exists public.push_subscriptions (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users(id) on delete cascade,
  endpoint   text not null unique,
  p256dh     text not null,
  auth       text not null,
  user_agent text,
  criado_em  timestamptz not null default now()
);
alter table public.push_subscriptions enable row level security;

drop policy if exists push_sel on public.push_subscriptions;
create policy push_sel on public.push_subscriptions for select using (user_id = auth.uid());
drop policy if exists push_ins on public.push_subscriptions;
create policy push_ins on public.push_subscriptions for insert to authenticated with check (user_id = auth.uid());
drop policy if exists push_upd on public.push_subscriptions;
create policy push_upd on public.push_subscriptions for update using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists push_del on public.push_subscriptions;
create policy push_del on public.push_subscriptions for delete using (user_id = auth.uid());

grant select, insert, update, delete on public.push_subscriptions to authenticated;

-- Quem lembrar numa data: jogadores ativos (com login) de partidas agendadas
-- naquele dia que ainda NÃO responderam presença.
create or replace function public.lembretes_partida(p_data date)
returns table(partida_id uuid, org_nome text, data date, hora time, local text, user_id uuid)
language sql stable security definer set search_path = public as $$
  select p.id, o.nome, p.data, p.hora, p.local, j.user_id
  from public.partidas p
  join public.organizacoes o on o.id = p.org_id
  join public.jogadores j on j.org_id = p.org_id and j.situacao = 'ativo' and j.user_id is not null
  where p.data = p_data
    and p.status = 'agendada'
    and o.ativo is not false
    and not exists (
      select 1 from public.presencas pr where pr.partida_id = p.id and pr.jogador_id = j.id
    );
$$;

grant execute on function public.lembretes_partida(date) to service_role;
