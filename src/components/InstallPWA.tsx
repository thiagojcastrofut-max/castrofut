import { useEffect, useState } from 'react'
import { Download, Share } from 'lucide-react'

interface BIPEvent extends Event {
  prompt: () => Promise<void>
  userChoice: Promise<{ outcome: string }>
}

function instaladoAgora(): boolean {
  return (
    window.matchMedia?.('(display-mode: standalone)').matches ||
    // iOS Safari
    (navigator as unknown as { standalone?: boolean }).standalone === true
  )
}

function ehIOS(): boolean {
  return /iphone|ipad|ipod/i.test(navigator.userAgent) &&
    !(window as unknown as { MSStream?: unknown }).MSStream
}

/**
 * Botão de instalação do PWA.
 * - Android/Chrome/Edge/desktop: usa o prompt nativo (beforeinstallprompt).
 * - iPhone/iPad: mostra as instruções de "Adicionar à Tela de Início".
 * - Já instalado ou sem suporte: não renderiza nada.
 */
export function InstallPWA() {
  const [deferred, setDeferred] = useState<BIPEvent | null>(null)
  const [instalado, setInstalado] = useState(instaladoAgora())
  const [iosHint, setIosHint] = useState(false)

  useEffect(() => {
    const onBIP = (e: Event) => { e.preventDefault(); setDeferred(e as BIPEvent) }
    const onInstalled = () => { setInstalado(true); setDeferred(null) }
    window.addEventListener('beforeinstallprompt', onBIP)
    window.addEventListener('appinstalled', onInstalled)
    return () => {
      window.removeEventListener('beforeinstallprompt', onBIP)
      window.removeEventListener('appinstalled', onInstalled)
    }
  }, [])

  if (instalado) return null

  const ios = ehIOS()
  // Navegador não oferece instalação e não é iOS → nada a mostrar
  if (!deferred && !ios) return null

  async function instalar() {
    if (deferred) {
      await deferred.prompt()
      setDeferred(null)
      return
    }
    setIosHint((v) => !v)
  }

  return (
    <div style={{ marginTop: 14 }}>
      <button type="button" className="btn btn-outline" style={{ width: '100%' }} onClick={instalar}>
        <Download size={16} /> Instalar aplicativo
      </button>
      {ios && iosHint && (
        <div className="card" style={{ marginTop: 8, padding: 10, fontSize: 12.5, color: 'var(--text-muted)', lineHeight: 1.55 }}>
          No iPhone/iPad, abra no <b>Safari</b>, toque em{' '}
          <Share size={13} style={{ verticalAlign: 'middle' }} /> <b>Compartilhar</b> e depois em{' '}
          <b>Adicionar à Tela de Início</b>.
        </div>
      )}
    </div>
  )
}
