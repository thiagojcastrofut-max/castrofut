import { useEffect, useState } from 'react'
import { Bell, BellOff, BellRing } from 'lucide-react'
import { ativarPush, desativarPush, jaInscrito, pushSuportado } from '../lib/push'

type Estado = 'carregando' | 'ativo' | 'inativo' | 'negado' | 'indisponivel'

function ehIOS(): boolean {
  return /iphone|ipad|ipod/i.test(navigator.userAgent)
}
function instaladoPWA(): boolean {
  return window.matchMedia?.('(display-mode: standalone)').matches ||
    (navigator as unknown as { standalone?: boolean }).standalone === true
}

/** Card/botão para ligar os avisos de jogo (push). */
export function AtivarNotificacoes({ compacto }: { compacto?: boolean }) {
  const [estado, setEstado] = useState<Estado>('carregando')
  const [ocupado, setOcupado] = useState(false)

  async function atualizar() {
    if (!pushSuportado()) { setEstado('indisponivel'); return }
    if (Notification.permission === 'denied') { setEstado('negado'); return }
    setEstado((await jaInscrito()) ? 'ativo' : 'inativo')
  }
  useEffect(() => { atualizar() }, [])

  async function ligar() {
    setOcupado(true)
    const r = await ativarPush()
    setOcupado(false)
    if (r === 'ok') setEstado('ativo')
    else if (r === 'negado') setEstado('negado')
    else if (r === 'indisponivel') setEstado('indisponivel')
    else alert('Não foi possível ativar os avisos agora. Tente novamente.')
  }
  async function desligar() {
    setOcupado(true)
    await desativarPush()
    setOcupado(false)
    setEstado('inativo')
  }

  if (estado === 'carregando') return null
  if (estado === 'ativo') {
    return (
      <div style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, color: 'var(--text-muted)' }}>
        <BellRing size={15} color="var(--grass-light)" />
        <span style={{ flex: 1 }}>Avisos de jogo ativados</span>
        <button className="btn btn-ghost" style={{ padding: '4px 8px', fontSize: 12.5 }} disabled={ocupado} onClick={desligar}>
          <BellOff size={14} /> Desativar
        </button>
      </div>
    )
  }

  // iOS sem instalar: push não funciona até adicionar à tela de início
  if (estado === 'indisponivel') {
    if (ehIOS() && !instaladoPWA()) {
      return (
        <div style={{ fontSize: 12.5, color: 'var(--text-hint)', display: 'flex', alignItems: 'center', gap: 8 }}>
          <Bell size={15} /> Para receber avisos no iPhone, instale o app na tela de início primeiro.
        </div>
      )
    }
    return null
  }
  if (estado === 'negado') {
    return (
      <div style={{ fontSize: 12.5, color: 'var(--text-hint)', display: 'flex', alignItems: 'center', gap: 8 }}>
        <BellOff size={15} /> Avisos bloqueados — libere as notificações nas configurações do navegador.
      </div>
    )
  }

  // inativo
  if (compacto) {
    return (
      <button className="btn btn-outline" style={{ width: '100%' }} disabled={ocupado} onClick={ligar}>
        <Bell size={16} /> {ocupado ? 'Ativando…' : 'Ativar avisos de jogo'}
      </button>
    )
  }
  return (
    <div className="card" style={{ padding: 14, borderColor: 'var(--grass)' }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
        <div style={{ width: 42, height: 42, borderRadius: '50%', background: 'var(--bg-elev)', display: 'grid', placeItems: 'center', flexShrink: 0 }}>
          <Bell size={20} color="var(--grass-light)" />
        </div>
        <div style={{ flex: 1, minWidth: 0 }}>
          <div style={{ fontWeight: 700, color: 'var(--text)' }}>Receba avisos dos jogos 🔔</div>
          <div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>Lembramos você de confirmar presença alguns dias antes de cada partida.</div>
        </div>
      </div>
      <button className="btn btn-primary" style={{ width: '100%', marginTop: 12 }} disabled={ocupado} onClick={ligar}>
        <Bell size={16} /> {ocupado ? 'Ativando…' : 'Ativar avisos'}
      </button>
    </div>
  )
}
