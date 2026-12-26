import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Goal, Footprints, CalendarCheck, Trophy } from 'lucide-react'
import { supabase } from '../lib/supabase'
import { useAuth } from '../lib/auth'

interface Estat {
  jogador_id: string; nome: string; apelido: string | null; foto_url: string | null; posicao_principal: string | null
  presencas: number; gols: number; assistencias: number
  amarelos: number; azuis: number; vermelhos: number
  series_vencidas: number
  gk_jogos: number; gk_vitorias: number; gk_sofridos: number; gk_sem_sofrer: number
}
const apel = (e: Estat) => e.apelido || e.nome
const inic = (e: Estat) => e.nome.split(' ').filter(Boolean).slice(0, 2).map((p) => p[0]?.toUpperCase()).join('')
const medal = (i: number) => i === 0 ? '🥇' : i === 1 ? '🥈' : i === 2 ? '🥉' : `${i + 1}º`

const ANO_ATUAL = new Date().getFullYear()
const ANOS = [ANO_ATUAL, ANO_ATUAL - 1, ANO_ATUAL - 2]

export default function Rankings() {
  const { orgId, usuario } = useAuth()
  const [ano, setAno] = useState<number | null>(ANO_ATUAL)
  const { data } = useQuery({
    queryKey: ['ranking', orgId, ano], enabled: !!orgId,
    queryFn: async (): Promise<Estat[]> => (await supabase.rpc('ranking_ano', { p_org: orgId, p_ano: ano })).data as Estat[] || [],
  })
  const { data: meu } = useQuery({
    queryKey: ['meu-jogador', orgId], enabled: !!orgId && !!usuario,
    queryFn: async () => (await supabase.from('jogadores').select('id').eq('org_id', orgId).eq('user_id', usuario!.id).maybeSingle()).data as { id: string } | null,
  })
  const lista = data || []
  const minha = lista.find((e) => e.jogador_id === meu?.id)
  const cartoes = (e: Estat) => e.amarelos + e.azuis + e.vermelhos
  const temDado = lista.some((e) => e.presencas || e.gols || cartoes(e) || e.series_vencidas || e.gk_jogos)

  const goleiros = [...lista].filter((e) => e.gk_jogos > 0)
  const gksPorVitoria = [...goleiros].sort((a, b) => b.gk_vitorias - a.gk_vitorias || a.gk_sofridos - b.gk_sofridos)
  const gksPorVazado = [...goleiros].sort((a, b) => (a.gk_sofridos / Math.max(a.gk_jogos, 1)) - (b.gk_sofridos / Math.max(b.gk_jogos, 1)))
  const disc = [...lista].filter((e) => cartoes(e) > 0).sort((a, b) => cartoes(b) - cartoes(a))

  return (
    <div>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 10, flexWrap: 'wrap', margin: '0 0 14px' }}>
        <h1 style={{ fontSize: 22, fontWeight: 800, color: 'var(--text)', margin: 0 }}>Rankings & Estatísticas</h1>
        <select className="input" style={{ width: 'auto' }} value={ano === null ? 'geral' : ano} onChange={(e) => setAno(e.target.value === 'geral' ? null : Number(e.target.value))}>
          {ANOS.map((a) => <option key={a} value={a}>{a}</option>)}
          <option value="geral">Geral (todos)</option>
        </select>
      </div>

      {minha && (
        <div className="card" style={{ padding: 16, marginBottom: 18 }}>
          <div style={{ fontSize: 12, fontWeight: 700, color: 'var(--text-hint)', textTransform: 'uppercase', marginBottom: 10 }}>Minha ficha {ano ? `· ${ano}` : ''}</div>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(74px,1fr))', gap: 10 }}>
            <Mini l="Jogos" v={minha.presencas} />
            <Mini l="Gols" v={minha.gols} c="var(--grass-light)" />
            <Mini l="Assist." v={minha.assistencias} c="#42a5f5" />
            <Mini l="🏆 Séries" v={minha.series_vencidas} c="#f5c518" />
            <Mini l="🟨" v={minha.amarelos} />
            <Mini l="🟦" v={minha.azuis} />
            <Mini l="🟥" v={minha.vermelhos} />
          </div>
        </div>
      )}

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(280px,1fr))', gap: 14 }}>
        <Quadro titulo="Séries vencidas" icon={Trophy} dados={[...lista].filter((e) => e.series_vencidas > 0).sort((a, b) => b.series_vencidas - a.series_vencidas)} valor={(e) => e.series_vencidas} sufixo="séries" cor="#f5c518" />
        <Quadro titulo="Artilheiros" icon={Goal} dados={[...lista].filter((e) => e.gols > 0).sort((a, b) => b.gols - a.gols)} valor={(e) => e.gols} sufixo="gols" />
        <Quadro titulo="Assistências" icon={Footprints} dados={[...lista].filter((e) => e.assistencias > 0).sort((a, b) => b.assistencias - a.assistencias)} valor={(e) => e.assistencias} sufixo="assist." />
        <Quadro titulo="Presença" icon={CalendarCheck} dados={[...lista].filter((e) => e.presencas > 0).sort((a, b) => b.presencas - a.presencas)} valor={(e) => e.presencas} sufixo="jogos" />
      </div>

      {/* Goleiros */}
      {goleiros.length > 0 && (
        <div className="card" style={{ padding: 16, marginTop: 14 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 4 }}><span style={{ fontSize: 18 }}>🧤</span><b style={{ color: 'var(--text)' }}>Goleiros</b></div>
          <div style={{ fontSize: 12, color: 'var(--text-muted)', marginBottom: 10 }}>
            Mais vitorioso: <b style={{ color: 'var(--grass-light)' }}>{apel(gksPorVitoria[0])}</b> ({gksPorVitoria[0].gk_vitorias} vit.) ·
            {' '}Menos vazado: <b style={{ color: 'var(--grass-light)' }}>{apel(gksPorVazado[0])}</b> ·
            {' '}Mais vazado: <b style={{ color: 'var(--danger)' }}>{apel(gksPorVazado[gksPorVazado.length - 1])}</b>
          </div>
          <div style={{ overflowX: 'auto' }}>
            <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
              <thead><tr style={{ color: 'var(--text-hint)', fontSize: 11, textAlign: 'right' }}>
                <th style={{ textAlign: 'left', padding: '4px 6px' }}>Goleiro</th><th style={{ padding: '4px 6px' }}>Jogos</th><th style={{ padding: '4px 6px' }}>Vitórias</th><th style={{ padding: '4px 6px' }}>Sofridos</th><th style={{ padding: '4px 6px' }}>Média</th><th style={{ padding: '4px 6px' }}>S/ sofrer</th>
              </tr></thead>
              <tbody>
                {gksPorVitoria.map((g, i) => (
                  <tr key={g.jogador_id} style={{ borderTop: '1px solid var(--border)' }}>
                    <td style={{ padding: '7px 6px', color: 'var(--text)', fontWeight: i === 0 ? 700 : 500 }}>{i === 0 ? '🥇 ' : ''}{apel(g)}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right' }}>{g.gk_jogos}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right', color: 'var(--grass-light)', fontWeight: 700 }}>{g.gk_vitorias}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right' }}>{g.gk_sofridos}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right' }}>{(g.gk_sofridos / Math.max(g.gk_jogos, 1)).toFixed(1)}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right' }}>{g.gk_sem_sofrer}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <div style={{ fontSize: 11, color: 'var(--text-hint)', marginTop: 8 }}>Marque o goleiro de cada time na súmula da partida para alimentar estes números.</div>
        </div>
      )}

      {/* Cartões por cor */}
      {disc.length > 0 && (
        <div className="card" style={{ padding: 16, marginTop: 14 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 12 }}><span style={{ fontSize: 18 }}>🟨</span><b style={{ color: 'var(--text)' }}>Cartões</b></div>
          <div style={{ overflowX: 'auto' }}>
            <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
              <thead><tr style={{ color: 'var(--text-hint)', fontSize: 11, textAlign: 'right' }}>
                <th style={{ textAlign: 'left', padding: '4px 6px' }}>Jogador</th><th style={{ padding: '4px 6px' }}>🟨</th><th style={{ padding: '4px 6px' }}>🟦</th><th style={{ padding: '4px 6px' }}>🟥</th><th style={{ padding: '4px 6px' }}>Total</th>
              </tr></thead>
              <tbody>
                {disc.map((e, i) => (
                  <tr key={e.jogador_id} style={{ borderTop: '1px solid var(--border)' }}>
                    <td style={{ padding: '7px 6px', color: 'var(--text)', fontWeight: i === 0 ? 700 : 500 }}>{i === 0 ? '🥇 ' : ''}{apel(e)}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right' }}>{e.amarelos}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right' }}>{e.azuis}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right' }}>{e.vermelhos}</td>
                    <td style={{ padding: '7px 6px', textAlign: 'right', color: 'var(--danger)', fontWeight: 700 }}>{cartoes(e)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {!temDado && <div className="card" style={{ padding: 16, color: 'var(--text-muted)', marginTop: 14 }}>Ainda sem dados {ano ? `em ${ano}` : ''}. As estatísticas aparecem conforme as partidas e séries são registradas.</div>}
    </div>
  )
}

function Mini({ l, v, c }: { l: string; v: number; c?: string }) {
  return (
    <div style={{ textAlign: 'center', background: 'var(--bg-elev)', borderRadius: 9, padding: '10px 6px' }}>
      <div style={{ fontSize: 22, fontWeight: 800, color: c || 'var(--text)' }}>{v}</div>
      <div style={{ fontSize: 10.5, color: 'var(--text-hint)' }}>{l}</div>
    </div>
  )
}

function Quadro({ titulo, icon: Icon, dados, valor, sufixo, cor }: { titulo: string; icon: typeof Goal; dados: Estat[]; valor: (e: Estat) => number; sufixo: string; cor?: string }) {
  return (
    <div className="card" style={{ padding: 16 }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 12 }}>
        <Icon size={18} color={cor || 'var(--grass-light)'} />
        <b style={{ color: 'var(--text)' }}>{titulo}</b>
      </div>
      {dados.length === 0 ? <div style={{ fontSize: 13, color: 'var(--text-hint)' }}>Sem registros.</div> : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
          {dados.slice(0, 10).map((e, i) => (
            <div key={e.jogador_id} style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
              <span style={{ width: 24, textAlign: 'center', fontSize: i < 3 ? 15 : 12, color: 'var(--text-muted)', fontWeight: 700 }}>{medal(i)}</span>
              {e.foto_url ? <img src={e.foto_url} width={28} height={28} style={{ borderRadius: '50%', objectFit: 'cover' }} /> : <div style={{ width: 28, height: 28, borderRadius: '50%', background: 'var(--bg-elev)', color: 'var(--grass-light)', display: 'grid', placeItems: 'center', fontSize: 11, fontWeight: 800 }}>{inic(e)}</div>}
              <span style={{ flex: 1, color: 'var(--text)', fontSize: 14, whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>{apel(e)}</span>
              <b style={{ color: cor || 'var(--grass-light)' }}>{valor(e)}</b>
              <span style={{ fontSize: 11, color: 'var(--text-hint)' }}>{sufixo}</span>
            </div>
          ))}
        </div>
      )}
    </div>
  )
}
