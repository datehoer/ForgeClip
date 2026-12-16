export function ForgeTypeBadge({label,accent=false}) {
  return <span className={`fc-type-badge${accent?" fc-type-badge--accent":""}`}>{label}</span>;
}
