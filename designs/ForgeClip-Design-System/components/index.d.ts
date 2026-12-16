// ForgeClip design system — component props (documentation only).
type ClipKind = 'text' | 'rich' | 'code' | 'json' | 'url' | 'shell' | 'log' | 'prompt' | 'image';
type IconName = ClipKind | 'all' | 'pin' | 'search' | 'gear' | 'help' | 'copy' | 'paste' | 'check' | 'trash' | 'pause' | 'play' | 'refresh' | 'x' | 'warn' | 'power'
  | 'lock' | 'hand' | 'sync' | 'cloud' | 'wand' | 'server' | 'puzzle' | 'terminal' | 'laptop' | 'desktop' | 'folder' | 'upload' | 'download' | 'share'
  | 'globe' | 'key' | 'eye' | 'plus' | 'minus' | 'chevronRight' | 'chevronUpDown' | 'info' | 'doc' | 'clip';
type Option = string | { value: string; label: string; icon?: IconName };

/** Wrap any subtree to switch its copy language. Default 'zh'. */
export declare function Locale(p: { lang: 'zh' | 'en'; children?: React.ReactNode }): JSX.Element;
/** Hook: L(zh, en) returns the string for the current Locale. */
export declare function useL(): ((zh: string, en: string) => string) & { lang: 'zh' | 'en' };
export declare const ASSETS: { appIcon: string; menubarIcon: string; menubarIconWhite: string };

export interface ButtonProps { variant?: 'default' | 'primary' | 'destructive' | 'plain'; size?: 'md' | 'sm'; icon?: IconName; disabled?: boolean; title?: string; onClick?: () => void; children?: React.ReactNode; }
export interface PopUpButtonProps { options: Option[]; value?: string; defaultValue?: string; onChange?: (v: string) => void; label?: string; size?: 'md' | 'sm'; }
export interface SearchFieldProps { value?: string; defaultValue?: string; onChange?: (text: string) => void; placeholder?: string; shortcut?: string | false; autoFocus?: boolean; }
export interface ToggleProps { checked: boolean; onChange?: (next: boolean) => void; label: string; disabled?: boolean; }
export interface SegmentedControlProps { options: Option[]; value: string; onChange?: (value: string) => void; label?: string; }
export interface KeyCapProps { keys: string | string[]; label?: string; }
export interface ShortcutRecorderProps { value?: string; recording?: boolean; onRecord?: () => void; onClear?: () => void; }
export interface KindIconProps { kind: ClipKind; bare?: boolean; }
export interface KindBadgeProps { kind: ClipKind; label?: string; }
export interface ClipRowProps { kind: ClipKind; preview: string; source?: string; time?: string; copies?: number; pinned?: boolean; thumbnail?: string; selected?: boolean; listFocused?: boolean; showSource?: boolean; onClick?: () => void; onContextMenu?: (e: MouseEvent) => void; }
export interface Clip { kind: ClipKind; content?: string; html?: string; imageSrc?: string; source?: string; bundleId?: string; size?: string; copies?: number; pastes?: number; time?: string; pinned?: boolean; }
export interface PreviewPaneProps { clip: Clip; onPaste?: () => void; onPastePlain?: () => void; onUpload?: () => void; onCopy?: () => void; onPin?: () => void; onDelete?: () => void; onAi?: (() => void) | false; actions?: boolean; children?: React.ReactNode; }
export interface EmptyStateProps { variant?: 'first' | 'search' | 'paused'; title?: string; description?: string; action?: React.ReactNode; }
export interface SidebarItem { id: string; label: string; icon?: IconName; }
export interface SidebarProps { selected?: string; counts?: Record<string, number>; onSelect?: (id: string) => void; items?: SidebarItem[]; heading?: string; footer?: boolean; }
export interface MenuItem { label: string; shortcut?: string; submenu?: boolean; disabled?: boolean; destructive?: boolean; highlighted?: boolean; onClick?: () => void; }
export interface ContextMenuProps { kind?: ClipKind; items?: (MenuItem | '-')[]; }
export interface SettingsToolbarProps { value?: 'general' | 'privacy' | 'sync' | 'ai' | 'ssh' | 'plugins' | 'developer'; onChange?: (id: string) => void; }
export interface FormRowProps { label: string; description?: string; warning?: string; stacked?: boolean; children?: React.ReactNode; }
export interface FormGroupProps { title?: string; footnote?: string; children?: React.ReactNode; }
export interface CodeFieldProps { value: string; icon?: IconName; copy?: boolean; reveal?: boolean; masked?: boolean; extra?: React.ReactNode; }
export interface ExclusionListProps { apps: { name: string; bundleId: string }[]; selectedIndex?: number; label?: string; }
export interface StatusBarProps { state?: 'listening' | 'paused' | 'error'; stateLabel?: string; polled?: number; recorded?: number; skipped?: number; children?: React.ReactNode; }
export interface ProgressBarProps { value?: number; label?: string; }
export interface HudProps { icon?: IconName; label: string; detail?: string; }
export interface ConfirmDialogProps { title: string; message?: string; confirmLabel?: string; cancelLabel?: string; destructive?: boolean; onConfirm?: () => void; onCancel?: () => void; }
export interface RemoteUploadProps { state?: 'uploading' | 'done' | 'error'; host: string; app?: string; size?: string; progress?: number; path?: string; error?: string; thumbnail?: string; }
export interface AiActionsProps { state?: 'idle' | 'running' | 'done'; actions?: { id: string; label: string }[]; active?: string; result?: string; mono?: boolean; model?: string; }
export interface DeviceRowProps { name: string; detail?: string; status?: 'current' | 'online' | 'syncing' | 'offline'; icon?: 'laptop' | 'desktop' | 'server'; children?: React.ReactNode; }
export interface PluginRowProps { name: string; version?: string; description?: string; enabled?: boolean; icon?: IconName; }
export interface HistoryPanelProps { clips: (ClipRowProps & Clip)[]; filter?: string; counts?: Record<string, number>; query?: string; selectedIndex?: number; hasMore?: boolean; }
export interface MenuBarWindowProps { clips: ClipRowProps[]; state?: 'listening' | 'paused'; polled?: number; recorded?: number; skipped?: number; }
export interface SettingsWindowProps { tab?: SettingsToolbarProps['value']; }
export interface AboutWindowProps { version?: string; }

export declare function Button(p: ButtonProps): JSX.Element;
export declare function PopUpButton(p: PopUpButtonProps): JSX.Element;
export declare function SearchField(p: SearchFieldProps): JSX.Element;
export declare function Toggle(p: ToggleProps): JSX.Element;
export declare function SegmentedControl(p: SegmentedControlProps): JSX.Element;
export declare function KeyCap(p: KeyCapProps): JSX.Element;
export declare function ShortcutRecorder(p: ShortcutRecorderProps): JSX.Element;
export declare function KindIcon(p: KindIconProps): JSX.Element;
export declare function KindBadge(p: KindBadgeProps): JSX.Element;
export declare function ClipRow(p: ClipRowProps): JSX.Element;
export declare function PreviewPane(p: PreviewPaneProps): JSX.Element;
export declare function EmptyState(p: EmptyStateProps): JSX.Element;
export declare function Sidebar(p: SidebarProps): JSX.Element;
export declare function ContextMenu(p: ContextMenuProps): JSX.Element;
export declare function SettingsToolbar(p: SettingsToolbarProps): JSX.Element;
export declare function FormRow(p: FormRowProps): JSX.Element;
export declare function FormGroup(p: FormGroupProps): JSX.Element;
export declare function CodeField(p: CodeFieldProps): JSX.Element;
export declare function ExclusionList(p: ExclusionListProps): JSX.Element;
export declare function StatusBar(p: StatusBarProps): JSX.Element;
export declare function ProgressBar(p: ProgressBarProps): JSX.Element;
export declare function Hud(p: HudProps): JSX.Element;
export declare function ConfirmDialog(p: ConfirmDialogProps): JSX.Element;
export declare function RemoteUpload(p: RemoteUploadProps): JSX.Element;
export declare function AiActions(p: AiActionsProps): JSX.Element;
export declare function DeviceRow(p: DeviceRowProps): JSX.Element;
export declare function PluginRow(p: PluginRowProps): JSX.Element;
export declare function MenuBarIcon(p: { active?: boolean }): JSX.Element;
export declare function HistoryPanel(p: HistoryPanelProps): JSX.Element;
export declare function MenuBarWindow(p: MenuBarWindowProps): JSX.Element;
export declare function SettingsWindow(p: SettingsWindowProps): JSX.Element;
export declare function AboutWindow(p: AboutWindowProps): JSX.Element;
export declare function Icon(p: { name: IconName; weight?: number; className?: string }): JSX.Element;
