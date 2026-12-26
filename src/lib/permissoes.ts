// Espelho EXATO de fm_cap_default (migração 0025). Mantidos em sincronia:
// se mudar aqui, mudar na migração e vice-versa.

export type Cap =
  | 'mural_gerir' | 'aprovacoes' | 'membros_ver' | 'membros_gerir' | 'jogadores_gerir'
  | 'ficha_financeiro' | 'fin_ver' | 'fin_mov' | 'fin_multas' | 'partidas_gerir'
  | 'sumula' | 'series_gerir' | 'churrasco' | 'sorteio' | 'premiacoes_gerir'

export type PapelConfig = 'comissao' | 'tesoureiro' | 'juiz' | 'jogador'

/** papéis que podem ter permissões ajustadas na tela (admin_geral é sempre tudo) */
export const PAPEIS_CONFIG: { papel: PapelConfig; label: string }[] = [
  { papel: 'comissao', label: 'Comissão' },
  { papel: 'tesoureiro', label: 'Tesoureiro' },
  { papel: 'juiz', label: 'Juiz' },
  { papel: 'jogador', label: 'Jogador' },
]

export interface CapInfo { cap: Cap; grupo: string; label: string; desc: string }

/** catálogo de capacidades, agrupadas para a tela */
export const CAPS: CapInfo[] = [
  { cap: 'aprovacoes',       grupo: 'Membros', label: 'Aprovar cadastros', desc: 'Aprovar/recusar quem entra pelo link' },
  { cap: 'membros_ver',      grupo: 'Membros', label: 'Ver membros', desc: 'Abrir a lista de Membros & Funções' },
  { cap: 'membros_gerir',    grupo: 'Membros', label: 'Gerir membros', desc: 'Definir papéis, bloquear e excluir membros' },
  { cap: 'jogadores_gerir',  grupo: 'Jogadores', label: 'Gerir jogadores', desc: 'Criar, editar e excluir fichas de jogadores' },
  { cap: 'ficha_financeiro', grupo: 'Jogadores', label: 'Editar financeiro da ficha', desc: 'Mensalidade, isenção, tipo e Pix do jogador' },
  { cap: 'fin_ver',          grupo: 'Financeiro', label: 'Ver financeiro', desc: 'Abrir o módulo financeiro (relatórios, caixa)' },
  { cap: 'fin_mov',          grupo: 'Financeiro', label: 'Movimentar caixa', desc: 'Lançar pagamentos, despesas, configurar mensalidade' },
  { cap: 'fin_multas',       grupo: 'Financeiro', label: 'Configurar multas', desc: 'Definir valores de multa por cartão' },
  { cap: 'partidas_gerir',   grupo: 'Jogo', label: 'Gerir partidas', desc: 'Agendar partidas e marcar presença' },
  { cap: 'sumula',           grupo: 'Jogo', label: 'Súmula', desc: 'Registrar gols, cartões e resultados' },
  { cap: 'series_gerir',     grupo: 'Jogo', label: 'Gerir séries/draft', desc: 'Criar séries, abrir draft, montar times' },
  { cap: 'sorteio',          grupo: 'Jogo', label: 'Sorteio de times', desc: 'Criar e ajustar sorteios de times' },
  { cap: 'churrasco',        grupo: 'Jogo', label: 'Churrasco', desc: 'Lançar o churrasco do time perdedor' },
  { cap: 'premiacoes_gerir', grupo: 'Jogo', label: 'Premiações', desc: 'Criar e homologar premiações' },
  { cap: 'mural_gerir',      grupo: 'Comunicação', label: 'Mural/avisos', desc: 'Publicar e remover avisos' },
]

export const GRUPOS = ['Membros', 'Jogadores', 'Financeiro', 'Jogo', 'Comunicação']

type Matriz = Record<string, Partial<Record<Cap, boolean>>>

export const CAP_DEFAULT: Matriz = {
  admin_geral: Object.fromEntries(CAPS.map((c) => [c.cap, true])) as Record<Cap, boolean>,
  comissao: {
    mural_gerir: true, aprovacoes: true, membros_ver: true, membros_gerir: false, jogadores_gerir: true,
    ficha_financeiro: true, fin_ver: true, fin_mov: false, fin_multas: true, partidas_gerir: true,
    sumula: true, series_gerir: true, churrasco: true, sorteio: true, premiacoes_gerir: true,
  },
  tesoureiro: {
    mural_gerir: false, aprovacoes: false, membros_ver: false, membros_gerir: false, jogadores_gerir: false,
    ficha_financeiro: true, fin_ver: true, fin_mov: true, fin_multas: false, partidas_gerir: false,
    sumula: false, series_gerir: false, churrasco: true, sorteio: false, premiacoes_gerir: false,
  },
  juiz: {
    mural_gerir: false, aprovacoes: false, membros_ver: false, membros_gerir: false, jogadores_gerir: false,
    ficha_financeiro: false, fin_ver: false, fin_mov: false, fin_multas: false, partidas_gerir: false,
    sumula: true, series_gerir: false, churrasco: false, sorteio: false, premiacoes_gerir: false,
  },
  jogador: {
    mural_gerir: false, aprovacoes: false, membros_ver: false, membros_gerir: false, jogadores_gerir: false,
    ficha_financeiro: false, fin_ver: false, fin_mov: false, fin_multas: false, partidas_gerir: false,
    sumula: false, series_gerir: false, churrasco: false, sorteio: true, premiacoes_gerir: false,
  },
}

export function capPadrao(papel: string, cap: Cap): boolean {
  return CAP_DEFAULT[papel]?.[cap] ?? false
}
