export function ForgeToggle({checked=false,onChange,label}) {
  return <button type="button" className="fc-toggle" role="switch" aria-label={label} aria-checked={checked} onClick={()=>onChange?.(!checked)}></button>;
}
