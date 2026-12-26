import { useEffect, useMemo, useState } from 'react'
import { Navigate } from 'react-router-dom'
import { RotateCcw, SlidersHorizontal, ShieldCheck } from 'lucide-react'
import { useAuth } from '../lib/auth'
import { supabase } from '../lib/supabase'
import { CAPS, GRUPOS, PAPEIS_CONFIG, capPadrao, type Cap, type PapelConfig } from '../lib/permissoes'

type EfetivaMap = Record<PapelConfig, Partial<Record<Cap, boolean>>>

function vazia(): EfetivaMap {
  return { comissao: {}, tesoureiro: {}, juiz: {}, jogador: {} }
}

export default function Permissoes() {
  const { orgId, usuario, temPapel, recarregar } = useAuth()
  const admin = !!usuario?.super_admin || temPapel('admin_geral')

  const [overrides, setOverrides] = useState<EfetivaMap>(vazia())
  const [carregando, setCarregando] = useState(true)
  const [salvando, setSalvando] = useState<string | null>(null)
  const [erro, setErro] = useState('')

  async function carregar() {
    if (!orgId) return
    setCarregando(true)
    const { data } = await supabase.from('org_permissoes').select('papel, cap, permitido').eq('org_id', orgId)
    const m = vazia()
    for (const r of (data || []) as { papel: PapelConfig; cap: Cap; permitido: boolean }[]) {
      if (m[r.papel]) m[r.papel][r.cap] = r.permitido
    }
    setOverrides(m)
    setCarregando(false)
  }

  useEffect(() => { carregar() /* eslint-disable-next-line */ }, [orgId])

  const efetiva = useMemo(() => {
    const e: EfetivaMap = vazia()
    for (const { papel } of PAPEIS_CONFIG) {
      for (const { cap } of CAPS) {
        const ov = overrides[papel]?.[cap]
        e[papel][cap] = ov !== undefined ? ov : capPadrao(papel, cap)
      }
    }
    return e
  }, [overrides])

  async function alternar(papel: PapelConfig, cap: Cap) {
    if (!orgId) return
    const novo = !efetiva[papel][cap]
    setSalvando(`${papel}:${cap}`)
    setErro('')
    const { error } = await supabase.rpc('salvar_permissao', {
      p_org: orgId, p_papel: papel, p_cap: cap, p_permitido: novo,
    })
    setSalvando(null)
    if (error) { setErro(error.message || 'Erro ao salvar.'); return }
    setOverrides((m) => ({ ...m, [papel]: { ...m[papel], [cap]: novo } }))
    recarregar()
  }

  async function restaurar() {
    if (!orgId) return
    if (!confirm('Restaurar todas as permissões para o padrão de fábrica?')) return
    setSalvando('reset')
    setErro('')
    const { error } = await supabase.rpc('restaurar_permissoes', { p_org: orgId, p_papel: null })
    setSalvando(null)
    if (error) { setErro(error.message || 'Erro ao restaurar.'); return }
    setOverrides(vazia())
    recarregar()
  }

  if (!admin) return <Navigate to="/" replace />

  return (
    <div>
      <div style={{ display: 'flex', alignItems: 'center', gap: 10, marginBottom: 6 }}>
        <SlidersHorizontal size={22} />
        <h1 style={{ fontSize: 22, fontWeight: 800, color: 'var(--text)' }}>Permissões por função</h1>
      </div>
      <p style={{ fontSize: 14, color: 'var(--text-muted)', lineHeight: 1.6, marginBottom: 16, maxWidth: 760 }}>
        Defina o que cada função pode fazer neste grupo. O <b>Administrador Geral</b> sempre tem acesso total.
        As alterações valem na hora para todos os membros com a função.
        <br />
        <span style={{ fontSize: 13, color: 'var(--text-hint)' }}>
          Marcar a própria presença nas partidas é sempre liberado para todos, independente da função.
        </span>
      </p>

      {erro && (
        <div className="card" style={{ padding: 12, marginBottom: 14, borderColor: 'var(--danger)', color: 'var(--danger)' }}>
          {erro}
        </div>
      )}

      <div style={{ display: 'flex', justifyContent: 'flex-end', marginBottom: 12 }}>
        <button className="btn btn-outline" onClick={restaurar} disabled={!!salvando}>
          <RotateCcw size={16} /> Restaurar padrão
        </button>
      </div>

      {carregando ? (
        <div className="card" style={{ padding: 24, textAlign: 'center', color: 'var(--text-hint)' }}>Carregando…</div>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          {GRUPOS.map((grupo) => {
            const caps = CAPS.filter((c) => c.grupo === grupo)
            if (caps.length === 0) return null
            return (
              <div key={grupo} className="card" style={{ padding: 0, overflow: 'hidden' }}>
                <div style={{ padding: '12px 16px', borderBottom: '1px solid var(--border)', fontWeight: 800, fontSize: 14, color: 'var(--text)' }}>
                  {grupo}
                </div>
                <div style={{ overflowX: 'auto' }}>
                  <table style={{ width: '100%', borderCollapse: 'collapse', minWidth: 640 }}>
                    <thead>
                      <tr style={{ fontSize: 12, color: 'var(--text-hint)', textAlign: 'center' }}>
                        <th style={{ textAlign: 'left', padding: '8px 16px', fontWeight: 600 }}>Capacidade</th>
                        <th style={{ padding: '8px 10px', fontWeight: 700, color: '#60a5fa' }}>
                          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}><ShieldCheck size={13} /> Admin</span>
                        </th>
                        {PAPEIS_CONFIG.map((p) => (
                          <th key={p.papel} style={{ padding: '8px 10px', fontWeight: 700 }}>{p.label}</th>
                        ))}
                      </tr>
                    </thead>
                    <tbody>
                      {caps.map((c) => (
                        <tr key={c.cap} style={{ borderTop: '1px solid var(--border)' }}>
                          <td style={{ padding: '10px 16px' }}>
                            <div style={{ fontSize: 14, fontWeight: 600, color: 'var(--text)' }}>{c.label}</div>
                            <div style={{ fontSize: 12, color: 'var(--text-hint)' }}>{c.desc}</div>
                          </td>
                          <td style={{ textAlign: 'center' }}>
                            <span title="Administrador Geral sempre tem acesso" style={{ color: '#60a5fa', fontWeight: 700 }}>✓</span>
                          </td>
                          {PAPEIS_CONFIG.map((p) => {
                            const on = efetiva[p.papel][c.cap]
                            const saving = salvando === `${p.papel}:${c.cap}`
                            return (
                              <td key={p.papel} style={{ textAlign: 'center' }}>
                                <button
                                  onClick={() => alternar(p.papel, c.cap)}
                                  disabled={!!salvando}
                                  aria-pressed={on}
                                  title={on ? 'Permitido — clique para bloquear' : 'Bloqueado — clique para permitir'}
                                  style={{
                                    width: 44, height: 24, borderRadius: 999, border: 'none', cursor: 'pointer',
                                    background: on ? 'var(--primary, #16a34a)' : 'var(--bg-elev, #3f3f46)',
                                    position: 'relative', opacity: saving ? 0.5 : 1, transition: 'background .15s',
                                    verticalAlign: 'middle',
                                  }}
                                >
                                  <span style={{
                                    position: 'absolute', top: 3, left: on ? 23 : 3, width: 18, height: 18,
                                    borderRadius: '50%', background: '#fff', transition: 'left .15s',
                                  }} />
                                </button>
                              </td>
                            )
                          })}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}
