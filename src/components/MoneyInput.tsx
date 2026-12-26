import { useEffect, useRef, useState } from 'react'

type Props = Omit<React.InputHTMLAttributes<HTMLInputElement>, 'value' | 'onChange' | 'type' | 'inputMode'> & {
  value: string
  /** Recebe o valor canônico (ex.: "30", "1500.5", ou "" vazio). parseFloat(v.replace(',','.')) funciona direto. */
  onChange: (v: string) => void
}

/** Converte texto digitado (30 / 1.500,00 / 30,5) em número. Retorna null se vazio/invalido. */
export function parseMoney(s: string | null | undefined): number | null {
  if (s == null) return null
  let t = String(s).trim().replace(/[^\d.,]/g, '')
  if (t === '') return null
  if (t.includes(',')) {
    t = t.replace(/\./g, '').replace(',', '.') // vírgula é decimal; ponto é milhar
  } else {
    const parts = t.split('.')
    if (parts.length > 2) t = parts.join('')                       // 1.234.567 => milhar
    else if (parts.length === 2 && parts[1].length === 3) t = parts.join('') // 1.500 => milhar
    // senão, ponto único é decimal (30.5)
  }
  const n = parseFloat(t)
  return isNaN(n) ? null : n
}

const fmtBRL = (n: number) => n.toLocaleString('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 2 })

/** Campo de valor em reais: formata para "X,XX" (com separador de milhar) ao sair do campo. */
export function MoneyInput({ value, onChange, className, ...props }: Props) {
  const parseInicial = () => { const n = parseMoney(value); return n == null ? '' : fmtBRL(n) }
  const [text, setText] = useState(parseInicial)
  const focado = useRef(false)

  // Sincroniza quando o valor muda por fora (reset de formulário, carregar config), sem atrapalhar a digitação.
  useEffect(() => { if (!focado.current) setText(parseInicial()) }, [value]) // eslint-disable-line react-hooks/exhaustive-deps

  const emitir = (raw: string) => {
    const n = parseMoney(raw)
    onChange(n == null ? '' : String(n))
  }

  return (
    <input
      {...props}
      type="text"
      inputMode="decimal"
      className={className ?? 'input'}
      value={text}
      onFocus={() => { focado.current = true }}
      onChange={(e) => { setText(e.target.value); emitir(e.target.value) }}
      onBlur={() => {
        focado.current = false
        const n = parseMoney(text)
        setText(n == null ? '' : fmtBRL(n))
        emitir(text)
      }}
    />
  )
}
