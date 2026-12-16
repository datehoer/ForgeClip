export function ForgeClipRow({title,preview,type,source,time,pinned=false,selected=false,onClick}) {
  return <button type="button" className="fc-clip-row" aria-selected={selected} onClick={onClick}><div className="fc-clip-row__title">{title}{pinned?"  ·  已置顶":""}</div><div className="fc-clip-row__preview">{preview}</div><div className="fc-clip-row__meta"><span className="fc-type-badge">{type}</span><span>{source}</span><span style={{marginLeft:"auto"}}>{time}</span></div></button>;
}
