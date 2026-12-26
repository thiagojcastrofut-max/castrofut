import { useState } from 'react'

type Props = Omit<React.InputHTMLAttributes<HTMLInputElement>, 'type'>

/** Campo de senha com botão de mostrar/ocultar (olho). Regra: todo campo de senha tem o olho. */
export function PasswordInput(props: Props) {
  const [mostrar, setMostrar] = useState(false)
  return (
    <div style={{ position: 'relative' }}>
      <input
        {...props}
        type={mostrar ? 'text' : 'password'}
        className={props.className ?? 'input'}
        style={{ paddingRight: 44, ...props.style }}
      />
      <button
        type="button"
        onClick={() => setMostrar((v) => !v)}
        aria-label={mostrar ? 'Ocultar senha' : 'Mostrar senha'}
        title={mostrar ? 'Ocultar senha' : 'Mostrar senha'}
        style={{
          position: 'absolute', top: 0, right: 0, height: '100%', width: 44,
          display: 'flex', alignItems: 'center', justifyContent: 'center',
          background: 'none', border: 'none', cursor: 'pointer', padding: 0,
          color: 'var(--text-muted)', fontSize: 18, lineHeight: 1,
        }}
      >
        {mostrar ? '🙈' : '👁️'}
      </button>
    </div>
  )
}
