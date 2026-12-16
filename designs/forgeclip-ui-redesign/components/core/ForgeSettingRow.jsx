export function ForgeSettingRow({title,description,children}) {
  return <div className="fc-setting-row"><div className="fc-setting-row__copy"><strong>{title}</strong><small>{description}</small></div>{children}</div>;
}
