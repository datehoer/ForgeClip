export function ForgeDialog({title,description,confirmLabel="确认",onConfirm,onCancel,danger=false}) {
  return <section className="fc-dialog" role="dialog" aria-modal="true" aria-label={title}><h3>{title}</h3><p>{description}</p><div className="fc-dialog__actions"><button className="fc-button" type="button" onClick={onCancel}>取消</button><button className={`fc-button fc-button--${danger?"danger":"primary"}`} type="button" onClick={onConfirm}>{confirmLabel}</button></div></section>;
}
