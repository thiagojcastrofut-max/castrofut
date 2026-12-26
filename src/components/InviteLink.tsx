import { useState } from 'react'
import { Copy, Check, Send } from 'lucide-react'

/** Link de convite do grupo: quem abrir cai no cadastro já com o grupo selecionado. */
export function InviteLink({ nome, slug }: { nome: string; slug: string }) {
  const [copiado, setCopiado] = useState(false)
  const link = `${window.location.origin}/cadastro?g=${encodeURIComponent(slug)}`
  const msg = `Olá! Entre no nosso grupo de futebol *${nome}* pelo link abaixo e faça seu cadastro:\n${link}`
  const wa = `https://wa.me/?text=${encodeURIComponent(msg)}`

  const copiar = async () => {
    try {
      await navigator.clipboard.writeText(link)
      setCopiado(true); setTimeout(() => setCopiado(false), 1800)
    } catch { /* clipboard pode falhar em http; o campo abaixo permite copiar manual */ }
  }

  return (
    <div className="card" style={{ padding: 16, marginBottom: 16 }}>
      <div style={{ fontWeight: 700, color: 'var(--text)', marginBottom: 4 }}>🔗 Link de convite do grupo</div>
      <div style={{ fontSize: 12, color: 'var(--text-hint)', marginBottom: 10 }}>
        Envie este link para os jogadores entrarem em <b>{nome}</b>. Vale a qualquer momento — serve também para quem chegar no decorrer do ano. O cadastro de cada um fica pendente até a comissão aprovar.
      </div>
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
        <input className="input" readOnly value={link} onFocus={(e) => e.currentTarget.select()} style={{ flex: 1, minWidth: 220 }} />
        <button className="btn btn-outline" onClick={copiar} style={{ whiteSpace: 'nowrap' }}>
          {copiado ? <><Check size={15} /> Copiado</> : <><Copy size={15} /> Copiar</>}
        </button>
        <a className="btn btn-primary" href={wa} target="_blank" rel="noreferrer" style={{ whiteSpace: 'nowrap' }}>
          <Send size={15} /> WhatsApp
        </a>
      </div>
    </div>
  )
}
