import { useEffect, useRef, useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Search, X, Camera, Star, Plus, Trash2 } from 'lucide-react'
import { supabase } from '../lib/supabase'
import { useAuth } from '../lib/auth'
import { MoneyInput } from '../components/MoneyInput'
import type { Jogador, Posicao, Pe } from '../lib/types'

const POS: { v: Posicao; l: string }[] = [
  { v: 'goleiro', l: 'Goleiro' }, { v: 'zagueiro', l: 'Zagueiro' }, { v: 'lateral', l: 'Lateral' },
  { v: 'volante', l: 'Volante' }, { v: 'meia', l: 'Meia' }, { v: 'atacante', l: 'Atacante' },
]
const PES: { v: Pe; l: string }[] = [
  { v: 'direito', l: 'Direito' }, { v: 'esquerdo', l: 'Esquerdo' }, { v: 'ambidestro', l: 'Ambidestro' },
]
const posLabel = (v?: string | null) => POS.find((p) => p.v === v)?.l || '—'

function blankJogador(orgId: string): Jogador {
  return {
    id: '', org_id: orgId, user_id: null, nome: '', apelido: null, foto_url: null, telefone: null,
    nascimento: null, posicao_principal: null, posicao_secundaria: null, pe_dominante: null,
    nivel_tecnico: null, situacao: 'ativo', data_entrada: null, obs: null, isento: false, mensalidade_valor: null,
    tipo: 'mensalista', pix_chave: null, pix_titular: null,
  }
}

function iniciais(nome: string) {
  return nome.split(' ').filter(Boolean).slice(0, 2).map((p) => p[0]?.toUpperCase()).join('')
}

function Estrelas({ n, editavel, onChange }: { n: number | null; editavel?: boolean; onChange?: (v: number) => void }) {
  return (
    <div style={{ display: 'flex', gap: 2 }}>
      {[1, 2, 3, 4, 5].map((i) => (
        <Star
          key={i} size={17}
          onClick={() => editavel && onChange?.(i)}
          style={{ cursor: editavel ? 'pointer' : 'default', fill: i <= (n || 0) ? '#f5c518' : 'transparent', color: i <= (n || 0) ? '#f5c518' : 'var(--border-strong)' }}
        />
      ))}
    </div>
  )
}

export default function Jogadores() {
  const { orgId, usuario, temPapel } = useAuth()
  const podeGerir = temPapel('admin_geral', 'comissao')
  const [busca, setBusca] = useState('')
  const [sel, setSel] = useState<Jogador | null>(null)

  const { data, isLoading } = useQuery({
    queryKey: ['jogadores', orgId],
    enabled: !!orgId,
    queryFn: async (): Promise<Jogador[]> => {
      const { data, error } = await supabase.from('jogadores').select('*').eq('org_id', orgId).order('nome')
      if (error) throw error
      return (data || []) as Jogador[]
    },
  })

  const termo = busca.toLowerCase().trim()
  const lista = (data || []).filter((j) =>
    !termo || [j.nome, j.apelido, posLabel(j.posicao_principal)].some((t) => (t || '').toLowerCase().includes(termo)),
  )
  const ativos = (data || []).filter((j) => j.situacao === 'ativo').length

  return (
    <div>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 10, marginBottom: 16 }}>
        <div>
          <h1 style={{ fontSize: 22, fontWeight: 800, color: 'var(--text)', margin: '0 0 2px' }}>Jogadores</h1>
          <p style={{ color: 'var(--text-muted)', fontSize: 14, margin: 0 }}>{data?.length || 0} no total · {ativos} ativos</p>
        </div>
        <div style={{ display: 'flex', gap: 10, alignItems: 'center', flexWrap: 'wrap' }}>
          <div style={{ position: 'relative' }}>
            <Search size={16} style={{ position: 'absolute', left: 11, top: 11, color: 'var(--text-hint)' }} />
            <input className="input" style={{ paddingLeft: 34, width: 220 }} placeholder="Buscar nome, apelido, posição…" value={busca} onChange={(e) => setBusca(e.target.value)} />
          </div>
          {podeGerir && (
            <button className="btn btn-primary" onClick={() => setSel(blankJogador(orgId!))}>
              <Plus size={16} /> Jogador
            </button>
          )}
        </div>
      </div>

      {isLoading ? (
        <div className="card" style={{ padding: 16, color: 'var(--text-muted)' }}>Carregando…</div>
      ) : lista.length === 0 ? (
        <div className="card" style={{ padding: 16, color: 'var(--text-muted)' }}>
          {data?.length ? 'Nenhum jogador encontrado para a busca.' : 'Nenhum jogador aprovado ainda. Os jogadores aparecem aqui após o cadastro + aprovação na Comissão.'}
        </div>
      ) : (
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill,minmax(230px,1fr))', gap: 12 }}>
          {lista.map((j) => (
            <button key={j.id} className="card" onClick={() => setSel(j)}
              style={{ padding: 14, textAlign: 'left', cursor: 'pointer', display: 'flex', gap: 12, alignItems: 'center', border: '1px solid var(--border)', opacity: j.situacao === 'inativo' ? 0.55 : 1 }}>
              <Avatar j={j} size={46} />
              <div style={{ minWidth: 0, flex: 1 }}>
                <div style={{ fontWeight: 700, color: 'var(--text)', whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                  {j.apelido || j.nome}
                </div>
                <div style={{ fontSize: 11, color: 'var(--text-hint)', marginBottom: 4 }}>{j.tipo === 'juiz' ? '🧑‍⚖️ Juiz' : j.tipo === 'goleiro' ? '🧤 Goleiro' : posLabel(j.posicao_principal)}{j.situacao === 'inativo' ? ' · inativo' : ''}{j.tipo && j.tipo !== 'mensalista' ? ' · 💰 recebe' : j.isento ? ' · 🆓 isento' : ''}</div>
                <Estrelas n={j.nivel_tecnico} />
              </div>
            </button>
          ))}
        </div>
      )}

      {sel && (
        <JogadorDrawer
          jogador={sel}
          podeGerir={podeGerir}
          souEu={sel.user_id === usuario?.id}
          onClose={() => setSel(null)}
        />
      )}
    </div>
  )
}

function Avatar({ j, size }: { j: Jogador; size: number }) {
  if (j.foto_url) return <img src={j.foto_url} width={size} height={size} style={{ borderRadius: '50%', objectFit: 'cover', flexShrink: 0 }} />
  return (
    <div style={{ width: size, height: size, borderRadius: '50%', background: 'var(--bg-elev)', color: 'var(--grass-light)', display: 'grid', placeItems: 'center', fontWeight: 800, fontSize: size * 0.34, flexShrink: 0 }}>
      {iniciais(j.nome) || '⚽'}
    </div>
  )
}

function JogadorDrawer({ jogador, podeGerir, souEu, onClose }: { jogador: Jogador; podeGerir: boolean; souEu: boolean; onClose: () => void }) {
  const qc = useQueryClient()
  const fileRef = useRef<HTMLInputElement>(null)
  const { temPapel } = useAuth()
  const podeFin = temPapel('admin_geral', 'comissao', 'tesoureiro')
  const podeEditar = podeGerir || souEu
  const novo = !jogador.id
  const [f, setF] = useState<Jogador>(jogador)
  const [erro, setErro] = useState('')
  const [enviandoFoto, setEnviandoFoto] = useState(false)
  useEffect(() => setF(jogador), [jogador])

  const set = <K extends keyof Jogador>(k: K, v: Jogador[K]) => setF((p) => ({ ...p, [k]: v }))

  const salvar = useMutation({
    mutationFn: async () => {
      const base = {
        nome: f.nome, apelido: f.apelido || null, telefone: f.telefone || null, nascimento: f.nascimento || null,
        posicao_principal: f.posicao_principal || null, posicao_secundaria: f.posicao_secundaria || null,
        pe_dominante: f.pe_dominante || null, obs: f.obs || null,
      }
      if (novo) {
        const { error } = await supabase.from('jogadores').insert({
          ...base, org_id: jogador.org_id, nivel_tecnico: f.nivel_tecnico, situacao: f.situacao,
          ...(podeFin ? { isento: f.isento, mensalidade_valor: f.mensalidade_valor, tipo: f.tipo || 'mensalista', pix_chave: f.pix_chave || null, pix_titular: f.pix_titular || null } : {}),
        })
        if (error) throw error
      } else {
        const payload: Partial<Jogador> = { ...base, foto_url: f.foto_url }
        if (podeGerir) { payload.nivel_tecnico = f.nivel_tecnico; payload.situacao = f.situacao }
        if (podeFin) { payload.isento = f.isento; payload.mensalidade_valor = f.mensalidade_valor; payload.tipo = f.tipo || 'mensalista'; payload.pix_chave = f.pix_chave || null; payload.pix_titular = f.pix_titular || null }
        const { error } = await supabase.from('jogadores').update(payload).eq('id', f.id)
        if (error) throw error
      }
    },
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['jogadores', jogador.org_id] }); onClose() },
    onError: (e) => setErro((e as Error).message),
  })

  const excluir = useMutation({
    mutationFn: async () => {
      const { error } = await supabase.rpc('jogador_excluir', { p_id: jogador.id })
      if (error) throw error
    },
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['jogadores', jogador.org_id] }); onClose() },
    onError: (e) => setErro((e as Error).message),
  })
  function onExcluir() {
    if (confirm(`Excluir "${jogador.apelido || jogador.nome}" do grupo?\n\nA ficha e o vínculo com o grupo serão removidos. Esta ação não pode ser desfeita.`)) excluir.mutate()
  }

  async function escolherFoto(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0]
    if (!file) return
    setErro(''); setEnviandoFoto(true)
    try {
      const ext = (file.name.split('.').pop() || 'jpg').toLowerCase()
      const path = `${jogador.org_id}/${jogador.id}.${ext}`
      const { error } = await supabase.storage.from('fotos').upload(path, file, { upsert: true, cacheControl: '3600' })
      if (error) throw error
      const { data } = supabase.storage.from('fotos').getPublicUrl(path)
      set('foto_url', data.publicUrl + '?t=' + Date.now())
    } catch (err) {
      setErro('Falha no upload da foto: ' + (err as Error).message)
    } finally {
      setEnviandoFoto(false)
    }
  }

  return (
    <>
      <div onClick={onClose} style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,.55)', zIndex: 60 }} />
      <aside style={{ position: 'fixed', top: 0, right: 0, bottom: 0, width: 'min(440px,100%)', background: 'var(--bg-card)', borderLeft: '1px solid var(--border)', zIndex: 61, overflowY: 'auto', padding: 20 }}>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: 16 }}>
          <h2 style={{ fontSize: 17, fontWeight: 800, color: 'var(--text)', margin: 0 }}>{novo ? 'Novo jogador' : 'Ficha do jogador'}</h2>
          <button className="btn btn-ghost" style={{ padding: 6 }} onClick={onClose}><X size={18} /></button>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 14, marginBottom: 18 }}>
          <div style={{ position: 'relative' }}>
            <Avatar j={f} size={72} />
            {podeEditar && !novo && (
              <button className="btn btn-outline" style={{ position: 'absolute', right: -6, bottom: -6, padding: 6, borderRadius: '50%' }}
                onClick={() => fileRef.current?.click()} title="Trocar foto" disabled={enviandoFoto}>
                <Camera size={14} />
              </button>
            )}
            <input ref={fileRef} type="file" accept="image/*" hidden onChange={escolherFoto} />
          </div>
          <div>
            <div style={{ fontWeight: 800, fontSize: 16, color: 'var(--text)' }}>{f.apelido || f.nome}</div>
            <div style={{ marginTop: 4 }}><Estrelas n={f.nivel_tecnico} editavel={podeGerir} onChange={(v) => set('nivel_tecnico', v)} /></div>
            {enviandoFoto && <div style={{ fontSize: 11, color: 'var(--text-hint)' }}>enviando foto…</div>}
          </div>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
          <L label="Nome completo"><input className="input" value={f.nome || ''} disabled={!podeEditar} onChange={(e) => set('nome', e.target.value)} /></L>
          <L label="Apelido"><input className="input" value={f.apelido || ''} disabled={!podeEditar} onChange={(e) => set('apelido', e.target.value)} /></L>
          <L label="Telefone (WhatsApp)"><input className="input" value={f.telefone || ''} disabled={!podeEditar} onChange={(e) => set('telefone', e.target.value)} /></L>
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
            <L label="Posição principal">
              <select className="input" value={f.posicao_principal || ''} disabled={!podeEditar} onChange={(e) => set('posicao_principal', e.target.value as Posicao)}>
                <option value="">—</option>{POS.map((p) => <option key={p.v} value={p.v}>{p.l}</option>)}
              </select>
            </L>
            <L label="Posição secundária">
              <select className="input" value={f.posicao_secundaria || ''} disabled={!podeEditar} onChange={(e) => set('posicao_secundaria', e.target.value as Posicao)}>
                <option value="">—</option>{POS.map((p) => <option key={p.v} value={p.v}>{p.l}</option>)}
              </select>
            </L>
            <L label="Pé dominante">
              <select className="input" value={f.pe_dominante || ''} disabled={!podeEditar} onChange={(e) => set('pe_dominante', e.target.value as Pe)}>
                <option value="">—</option>{PES.map((p) => <option key={p.v} value={p.v}>{p.l}</option>)}
              </select>
            </L>
            <L label="Nascimento"><input className="input" type="date" value={f.nascimento || ''} disabled={!podeEditar} onChange={(e) => set('nascimento', e.target.value)} /></L>
          </div>
          <L label="Observações"><textarea className="input" rows={3} value={f.obs || ''} disabled={!podeEditar} onChange={(e) => set('obs', e.target.value)} /></L>

          {podeGerir && (
            <div className="card" style={{ padding: 12, background: 'var(--bg-elev)' }}>
              <div className="label" style={{ marginBottom: 8 }}>Gestão (comissão)</div>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 10 }}>
                <span style={{ fontSize: 13, color: 'var(--text-muted)' }}>Situação</span>
                <div style={{ display: 'flex', gap: 6 }}>
                  <button className={'btn ' + (f.situacao === 'ativo' ? 'btn-primary' : 'btn-outline')} onClick={() => set('situacao', 'ativo')} style={{ padding: '6px 12px' }}>Ativo</button>
                  <button className={'btn ' + (f.situacao === 'inativo' ? 'btn-primary' : 'btn-outline')} onClick={() => set('situacao', 'inativo')} style={{ padding: '6px 12px' }}>Inativo</button>
                </div>
              </div>
              <div style={{ fontSize: 11, color: 'var(--text-hint)', marginTop: 8 }}>O nível técnico (estrelas, acima) só a comissão ajusta.</div>
            </div>
          )}

          {podeFin && (
            <div className="card" style={{ padding: 12, background: 'var(--bg-elev)' }}>
              <div className="label" style={{ marginBottom: 8 }}>Financeiro</div>

              <label className="label">Tipo</label>
              <div style={{ display: 'flex', gap: 6, marginBottom: 10, flexWrap: 'wrap' }}>
                {([['mensalista', 'Mensalista'], ['goleiro', 'Goleiro'], ['juiz', 'Juiz']] as const).map(([v, l]) => (
                  <button key={v} className={'btn ' + ((f.tipo || 'mensalista') === v ? 'btn-primary' : 'btn-outline')} style={{ padding: '6px 12px' }} onClick={() => set('tipo', v)}>{l}</button>
                ))}
              </div>

              {(f.tipo || 'mensalista') === 'mensalista' ? (
                <>
                  <label style={{ display: 'flex', alignItems: 'center', gap: 8, cursor: 'pointer', fontWeight: 600, color: 'var(--text)', fontSize: 14 }}>
                    <input type="checkbox" checked={!!f.isento} onChange={(e) => set('isento', e.target.checked)} /> Isento de mensalidade
                  </label>
                  <div style={{ marginTop: 10 }}>
                    <label className="label">Mensalidade individual (R$) — opcional</label>
                    <MoneyInput value={f.mensalidade_valor != null ? String(f.mensalidade_valor) : ''} disabled={!!f.isento}
                      onChange={(v) => set('mensalidade_valor', v ? Number(v) : null)}
                      placeholder="em branco = valor padrão do grupo" />
                  </div>
                  <div style={{ fontSize: 11, color: 'var(--text-hint)', marginTop: 8 }}>Isento <b>não gera cobrança</b>. O valor individual sobrepõe o padrão.</div>
                </>
              ) : (
                <>
                  <div style={{ fontSize: 12, color: 'var(--grass-light)', marginBottom: 10 }}>💰 {(f.tipo === 'juiz') ? 'Juiz' : 'Goleiro'} <b>recebe</b> — não gera mensalidade. Cadastre o Pix para pagamento.</div>
                  <div style={{ marginBottom: 10 }}>
                    <label className="label">Chave Pix (para pagar o {(f.tipo === 'juiz') ? 'juiz' : 'goleiro'})</label>
                    <input className="input" value={f.pix_chave || ''} onChange={(e) => set('pix_chave', e.target.value)} placeholder="CPF, telefone, e-mail ou aleatória" />
                  </div>
                  <div>
                    <label className="label">Titular do Pix</label>
                    <input className="input" value={f.pix_titular || ''} onChange={(e) => set('pix_titular', e.target.value)} placeholder="Nome de quem recebe" />
                  </div>
                </>
              )}
            </div>
          )}

          {novo && <div style={{ fontSize: 11.5, color: 'var(--text-hint)' }}>Jogador adicionado pela comissão (sem login). Ele poderá ganhar acesso depois.</div>}
          {erro && <div style={{ color: 'var(--danger)', fontSize: 13 }}>{erro}</div>}
          {podeEditar ? (
            <div style={{ display: 'flex', gap: 10 }}>
              <button className="btn btn-primary" style={{ flex: 1 }} disabled={salvar.isPending || enviandoFoto} onClick={() => salvar.mutate()}>
                {salvar.isPending ? 'Salvando…' : novo ? 'Adicionar jogador' : 'Salvar'}
              </button>
              {!novo && podeGerir && (
                <button className="btn btn-outline" style={{ color: 'var(--danger)', borderColor: 'var(--danger)' }} disabled={excluir.isPending} onClick={onExcluir} title="Excluir jogador">
                  <Trash2 size={16} />
                </button>
              )}
            </div>
          ) : (
            <div style={{ fontSize: 12.5, color: 'var(--text-hint)', textAlign: 'center' }}>Somente a comissão ou o próprio jogador podem editar.</div>
          )}
        </div>
      </aside>
    </>
  )
}

function L({ label, children }: { label: string; children: React.ReactNode }) {
  return <div><label className="label">{label}</label>{children}</div>
}
