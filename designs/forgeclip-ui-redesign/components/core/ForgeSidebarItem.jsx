export function ForgeSidebarItem({label,count,selected=false,onClick}) {
  return <button type="button" className="fc-sidebar-item" aria-current={selected?"page":undefined} onClick={onClick}><span>{label}</span>{count!=null&&<span className="fc-sidebar-item__count">{count}</span>}</button>;
}
