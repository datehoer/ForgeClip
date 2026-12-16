export function ForgeSearchField({value="",onChange,placeholder="搜索历史记录"}) {
  return <label className="fc-search"><span aria-hidden="true">⌕</span><input type="search" value={value} onChange={event=>onChange?.(event.target.value)} placeholder={placeholder} aria-label={placeholder}/><span aria-hidden="true">⌘ F</span></label>;
}
