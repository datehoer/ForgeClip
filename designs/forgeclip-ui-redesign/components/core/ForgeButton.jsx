export function ForgeButton({children,variant="secondary",disabled=false,onClick,type="button"}) {
  return <button type={type} className={`fc-button fc-button--${variant}`} disabled={disabled} onClick={onClick}>{children}</button>;
}
