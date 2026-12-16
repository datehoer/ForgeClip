export function ForgeStatus({active=true}) {
  return <span className={`fc-status${active?"":" fc-status--paused"}`}>{active?"剪贴板监听中":"监听已暂停"}</span>;
}
