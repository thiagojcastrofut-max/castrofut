import { supabase } from './supabase'

// Chave pública VAPID (pode ser pública). A privada fica só na Vercel.
const VAPID_PUBLIC = 'BN-ScDBYT7lRWbEEIEBOfVAuJCYWubUcx_5lv603NbiWsiey1p-qBKR-IFD95fQQ_PNTaLfXR8cxoQb36QbuBUA'

export function pushSuportado(): boolean {
  return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window
}

export function permissaoPush(): NotificationPermission | 'indisponivel' {
  if (!pushSuportado()) return 'indisponivel'
  return Notification.permission
}

export async function jaInscrito(): Promise<boolean> {
  if (!pushSuportado()) return false
  try {
    const reg = await navigator.serviceWorker.ready
    const sub = await reg.pushManager.getSubscription()
    return !!sub
  } catch {
    return false
  }
}

function urlBase64ToUint8Array(base64: string): Uint8Array {
  const padding = '='.repeat((4 - (base64.length % 4)) % 4)
  const b64 = (base64 + padding).replace(/-/g, '+').replace(/_/g, '/')
  const raw = atob(b64)
  const arr = new Uint8Array(raw.length)
  for (let i = 0; i < raw.length; i++) arr[i] = raw.charCodeAt(i)
  return arr
}

export type ResultadoPush = 'ok' | 'negado' | 'indisponivel' | 'erro'

export async function ativarPush(): Promise<ResultadoPush> {
  if (!pushSuportado()) return 'indisponivel'
  try {
    const perm = await Notification.requestPermission()
    if (perm !== 'granted') return 'negado'
    const reg = await navigator.serviceWorker.ready
    let sub = await reg.pushManager.getSubscription()
    if (!sub) {
      sub = await reg.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: urlBase64ToUint8Array(VAPID_PUBLIC) as BufferSource,
      })
    }
    const json = sub.toJSON() as { endpoint?: string; keys?: { p256dh?: string; auth?: string } }
    const { data: u } = await supabase.auth.getUser()
    const uid = u.user?.id
    if (!uid || !json.endpoint || !json.keys?.p256dh || !json.keys?.auth) return 'erro'
    const { error } = await supabase.from('push_subscriptions').upsert(
      {
        user_id: uid,
        endpoint: json.endpoint,
        p256dh: json.keys.p256dh,
        auth: json.keys.auth,
        user_agent: navigator.userAgent,
      },
      { onConflict: 'endpoint' },
    )
    if (error) return 'erro'
    return 'ok'
  } catch {
    return 'erro'
  }
}

export async function desativarPush(): Promise<void> {
  if (!pushSuportado()) return
  try {
    const reg = await navigator.serviceWorker.ready
    const sub = await reg.pushManager.getSubscription()
    if (sub) {
      const endpoint = sub.endpoint
      await sub.unsubscribe()
      await supabase.from('push_subscriptions').delete().eq('endpoint', endpoint)
    }
  } catch {
    // ignora
  }
}
