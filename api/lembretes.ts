// Função serverless (Vercel) — envia os lembretes push de confirmação de presença.
// Disparada diariamente pelo Vercel Cron (ver vercel.json). Node runtime.
import webpush from 'web-push'
import { createClient } from '@supabase/supabase-js'

const VAPID_PUBLIC_FALLBACK = 'BN-ScDBYT7lRWbEEIEBOfVAuJCYWubUcx_5lv603NbiWsiey1p-qBKR-IFD95fQQ_PNTaLfXR8cxoQb36QbuBUA'

interface LembreteRow {
  partida_id: string
  org_nome: string | null
  data: string
  hora: string | null
  local: string | null
  user_id: string
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export default async function handler(req: any, res: any) {
  // Vercel Cron envia Authorization: Bearer <CRON_SECRET> quando a env existe.
  // Para teste manual aceita também ?secret=<CRON_SECRET> na URL.
  const secret = process.env.CRON_SECRET
  const auth = req.headers['authorization'] || req.headers['Authorization']
  const qsecret = typeof req.query?.secret === 'string' ? req.query.secret : undefined
  if (secret && auth !== `Bearer ${secret}` && qsecret !== secret) { res.status(401).json({ error: 'nao autorizado' }); return }

  const SUPABASE_URL = process.env.SUPABASE_URL
  const SERVICE = process.env.SUPABASE_SERVICE_ROLE_KEY
  const VAPID_PUBLIC = process.env.VAPID_PUBLIC || VAPID_PUBLIC_FALLBACK
  const VAPID_PRIVATE = process.env.VAPID_PRIVATE
  const VAPID_SUBJECT = process.env.VAPID_SUBJECT || 'mailto:contato@example.com'
  if (!SUPABASE_URL || !SERVICE || !VAPID_PRIVATE) {
    res.status(500).json({ error: 'Configuração ausente (SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY / VAPID_PRIVATE).' })
    return
  }

  webpush.setVapidDetails(VAPID_SUBJECT, VAPID_PUBLIC, VAPID_PRIVATE)
  const sb = createClient(SUPABASE_URL, SERVICE, { auth: { persistSession: false } })

  // data alvo = hoje (fuso BR) + N dias (padrão 4). ?dias=N e ?data=YYYY-MM-DD para teste.
  const dias = Number(req.query?.dias ?? 4) || 4
  let alvo = typeof req.query?.data === 'string' ? req.query.data : undefined
  if (!alvo) {
    const base = new Date(new Date().toLocaleString('en-US', { timeZone: 'America/Sao_Paulo' }))
    base.setDate(base.getDate() + dias)
    alvo = base.toLocaleDateString('en-CA') // YYYY-MM-DD
  }

  const { data: rows, error } = await sb.rpc('lembretes_partida', { p_data: alvo })
  if (error) { res.status(500).json({ error: error.message }); return }
  const lista = (rows || []) as LembreteRow[]
  if (lista.length === 0) { res.status(200).json({ alvo, lembrados: 0, enviados: 0 }); return }

  const userIds = Array.from(new Set(lista.map((r) => r.user_id)))
  const { data: subs } = await sb.from('push_subscriptions').select('*').in('user_id', userIds)
  const porUser: Record<string, { endpoint: string; p256dh: string; auth: string }[]> = {}
  for (const s of (subs || []) as { user_id: string; endpoint: string; p256dh: string; auth: string }[]) {
    (porUser[s.user_id] ||= []).push(s)
  }

  let enviados = 0
  let limpos = 0
  for (const r of lista) {
    const us = porUser[r.user_id]
    if (!us || us.length === 0) continue
    const dataFmt = new Date(r.data + 'T00:00:00').toLocaleDateString('pt-BR', { weekday: 'long', day: '2-digit', month: '2-digit' })
    const partes = [dataFmt]
    if (r.hora) partes.push('às ' + r.hora.slice(0, 5))
    if (r.local) partes.push('· ' + r.local)
    const payload = JSON.stringify({
      title: r.org_nome || 'Futebol',
      body: `Jogo ${partes.join(' ')}. Confirme sua presença!`,
      url: '/partidas',
      tag: 'jogo-' + r.partida_id,
    })
    for (const s of us) {
      try {
        await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload)
        enviados++
      } catch (e) {
        const code = (e as { statusCode?: number }).statusCode
        if (code === 404 || code === 410) {
          await sb.from('push_subscriptions').delete().eq('endpoint', s.endpoint)
          limpos++
        }
      }
    }
  }
  res.status(200).json({ alvo, lembrados: lista.length, enviados, limpos })
}
