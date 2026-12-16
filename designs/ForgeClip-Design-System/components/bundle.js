/* @ds-bundle: {"format":4,"namespace":"ForgeClip","components":[{"name":"Button"},{"name":"PopUpButton"},{"name":"SearchField"},{"name":"Toggle"},{"name":"SegmentedControl"},{"name":"KeyCap"},{"name":"ShortcutRecorder"},{"name":"KindIcon"},{"name":"KindBadge"},{"name":"ClipRow"},{"name":"PreviewPane"},{"name":"EmptyState"},{"name":"Sidebar"},{"name":"ContextMenu"},{"name":"SettingsToolbar"},{"name":"FormRow"},{"name":"CodeField"},{"name":"ExclusionList"},{"name":"StatusBar"},{"name":"ProgressBar"},{"name":"Hud"},{"name":"ConfirmDialog"},{"name":"RemoteUpload"},{"name":"AiActions"},{"name":"DeviceRow"},{"name":"PluginRow"},{"name":"HistoryPanel"},{"name":"MenuBarWindow"},{"name":"SettingsWindow"},{"name":"AboutWindow"}]} */
(function () {
  var React = window.React;
  var h = React.createElement;
  function cx() { return Array.prototype.filter.call(arguments, Boolean).join(' '); }

  /* ---------- assets (uploads in this design system) ---------- */
  var ASSETS = {
    appIcon: '/_blob/b527e832cf2a7a369e893acfca5cde00',
    menubarIcon: '/_blob/bfcc1a702a2b63699bcdfb42a9daa8c2',
    menubarIconWhite: '/_blob/1251e871b2433abd0e91a4b7e6e54760'
  };

  /* ---------- locale: zh (简体中文) / en ---------- */
  var LocaleCtx = React.createContext('zh');
  function Locale(props) { return h(LocaleCtx.Provider, { value: props.lang === 'en' ? 'en' : 'zh' }, props.children); }
  function useL() {
    var lang = React.useContext(LocaleCtx);
    var L = function (zh, en) { return lang === 'en' ? en : zh; };
    L.lang = lang;
    return L;
  }

  /* ---------- icons (SF Symbols substitutes, 16px grid, stroke = currentColor) ---------- */
  var P = {
    text: 'M3 4h10M3 7h10M3 10h7M3 13h5',
    rich: 'M2.5 12.5L5 4l2.5 8.5M3.3 10h3.4M9.5 7h4M9.5 10h4M9.5 13h3',
    code: 'M6 4L2 8l4 4M10 4l4 4-4 4',
    json: 'M6 2.5C4.5 2.5 4.5 3.5 4.5 5v1.2C4.5 7.4 3.8 8 2.5 8c1.3 0 2 .6 2 1.8V11c0 1.5 0 2.5 1.5 2.5M10 2.5c1.5 0 1.5 1 1.5 2.5v1.2c0 1.2.7 1.8 2 1.8-1.3 0-2 .6-2 1.8V11c0 1.5 0 2.5-1.5 2.5',
    url: 'M7 9a3 3 0 0 0 4.2 0l2-2a3 3 0 0 0-4.2-4.2l-.7.7M9 7a3 3 0 0 0-4.2 0l-2 2A3 3 0 0 0 7 13.2l.7-.7',
    shell: 'M2.5 3.5h11v9h-11zM4.5 6l2 2-2 2M8 10.5h3.5',
    log: 'M3 4h.01M3 8h.01M3 12h.01M6 4h7M6 8h7M6 12h5',
    prompt: 'M2.5 3.5h11v7.5H7l-3 2.5V11H2.5zM5 6.5h6M5 8.5h4',
    image: 'M2.5 3h11v10h-11zM2.5 11l3.5-3.5 3 3 2-2 2.5 2.5M10.5 6h.01',
    all: 'M3 3h4v4H3zM9 3h4v4H9zM3 9h4v4H3zM9 9h4v4H9z',
    pin: 'M10 2l4 4-2 1-2.5 2.5L9 13l-2.5-2.5L3 14l3.5-3.5L4 8l3.5-.5L10 5z',
    search: 'M7 12A5 5 0 1 0 7 2a5 5 0 0 0 0 10zM10.6 10.6L14 14',
    gear: 'M8 10.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5zM8 1.5v2M8 12.5v2M1.5 8h2M12.5 8h2M3.4 3.4l1.4 1.4M11.2 11.2l1.4 1.4M3.4 12.6l1.4-1.4M11.2 4.8l1.4-1.4',
    help: 'M8 14.5a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13zM6.2 6.2a1.9 1.9 0 1 1 2.6 1.8c-.5.2-.8.6-.8 1.1v.4M8 11.5h.01',
    copy: 'M5.5 5.5h8v8h-8zM10.5 5.5v-3h-8v8h3',
    paste: 'M5 3H3.5v11h9V3H11M5.5 2h5v2.5h-5z',
    check: 'M3 8.5l3 3 7-7',
    trash: 'M2.5 4h11M6 4V2.5h4V4M4 4l.7 9.5h6.6L12 4',
    pause: 'M5.5 3v10M10.5 3v10',
    play: 'M5 3l8 5-8 5z',
    refresh: 'M13 8a5 5 0 1 1-1.5-3.5M13 2.5V5h-2.5',
    x: 'M4.5 4.5l7 7M11.5 4.5l-7 7',
    warn: 'M8 1.8l6.8 12H1.2zM8 6.5v3.2M8 11.8h.01',
    power: 'M8 2v6M4.6 4.2a5 5 0 1 0 6.8 0',
    lock: 'M3.5 7h9v7h-9zM5.5 7V5a2.5 2.5 0 0 1 5 0v2',
    hand: 'M8 14.5a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13zM3.4 3.4l9.2 9.2',
    sync: 'M3 7a5 5 0 0 1 9-2.5M13 2.5v2.5h-2.5M13 9a5 5 0 0 1-9 2.5M3 13.5V11h2.5',
    cloud: 'M4.5 12.5a3 3 0 0 1-.4-6A4 4 0 0 1 11.8 6a3.2 3.2 0 0 1 .2 6.5z',
    wand: 'M2.5 13.5l7-7M8 5l1.5-1.5 3 3L11 8M12 1.5v2M11 2.5h2M14 5.5v1.5M13.25 6.25h1.5',
    server: 'M2.5 2.5h11v4.5h-11zM2.5 9h11v4.5h-11zM5 4.75h.01M5 11.25h.01',
    puzzle: 'M3 5h2.5a1.5 1.5 0 1 1 3 0H11v2.5a1.5 1.5 0 1 1 0 3V13H8.5a1.5 1.5 0 1 0-3 0H3v-2.5a1.5 1.5 0 1 0 0-3z',
    terminal: 'M2.5 3.5h11v9h-11zM4.5 6l2 2-2 2M8 10.5h3.5',
    laptop: 'M3.5 3.5h9v7h-9zM1.5 12.5h13',
    desktop: 'M2 2.5h12v8.5H2zM6 14h4M8 11v3',
    folder: 'M1.5 4V13h13V5.5H7.5L6 4z',
    upload: 'M8 11V2.5M4.5 6L8 2.5 11.5 6M2.5 11v2.5h11V11',
    download: 'M8 2.5V11M4.5 7.5L8 11l3.5-3.5M2.5 11v2.5h11V11',
    share: 'M8 10V1.5M5 4.5l3-3 3 3M5 6.5H3.5v8h9v-8H11',
    globe: 'M8 14.5a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13zM1.5 8h13M8 1.5c1.8 1.8 2.5 4 2.5 6.5S9.8 12.7 8 14.5C6.2 12.7 5.5 10.5 5.5 8S6.2 3.3 8 1.5z',
    key: 'M5.5 10.5a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM8.5 7.5h6M12.5 7.5v2.5M14.5 7.5v2',
    eye: 'M1.5 8S4 3.5 8 3.5 14.5 8 14.5 8 12 12.5 8 12.5 1.5 8 1.5 8zM8 10a2 2 0 1 0 0-4 2 2 0 0 0 0 4z',
    plus: 'M8 3v10M3 8h10',
    minus: 'M3 8h10',
    chevronRight: 'M6 3.5L10.5 8 6 12.5',
    chevronUpDown: 'M5 6l3-3 3 3M5 10l3 3 3-3',
    info: 'M8 14.5a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13zM8 7.5v4M8 5h.01',
    doc: 'M4 1.5h5.5L12 4v10.5H4zM9.5 1.5V4H12',
    clip: 'M5.5 2.5h5v2h-5zM4 3.5H3v10.5h10V3.5h-1'
  };
  function Icon(props) {
    return h('svg', { viewBox: '0 0 16 16', fill: 'none', stroke: 'currentColor', strokeWidth: props.weight || 1.4,
      strokeLinecap: 'round', strokeLinejoin: 'round', 'aria-hidden': 'true', className: props.className }, h('path', { d: P[props.name] || P.text }));
  }

  var KIND_NAMES = {
    text: ['文本', 'Text'], rich: ['富文本', 'Rich Text'], code: ['代码', 'Code'], json: ['JSON', 'JSON'], url: ['链接', 'Link'],
    shell: ['Shell', 'Shell'], log: ['日志', 'Log'], prompt: ['提示词', 'Prompt'], image: ['图片', 'Image']
  };
  var MONO = { code: 1, json: 1, shell: 1, log: 1 };
  function kindOf(k) { return KIND_NAMES[k] ? k : 'text'; }

  /* ================= Controls ================= */
  function Button(props) {
    var variant = props.variant || 'default', size = props.size || 'md';
    return h('button', {
      type: 'button', disabled: props.disabled, onClick: props.onClick, title: props.title, 'aria-label': props.title,
      className: cx('fc-btn', variant !== 'default' && 'fc-btn-' + variant, size === 'sm' && 'fc-btn-sm', !props.children && 'fc-btn-icon', props.className)
    }, props.icon ? h(Icon, { name: props.icon }) : null, props.children);
  }

  function PopUpButton(props) {
    var opts = props.options || [];
    return h('label', { className: cx('fc-popup', props.size === 'sm' && 'fc-popup-sm') },
      h('select', { value: props.value, defaultValue: props.value === undefined ? props.defaultValue : undefined, 'aria-label': props.label,
        onChange: function (e) { props.onChange && props.onChange(e.target.value); } },
        opts.map(function (o) { var opt = typeof o === 'string' ? { value: o, label: o } : o; return h('option', { key: opt.value, value: opt.value }, opt.label); })),
      h(Icon, { name: 'chevronUpDown', weight: 1.6 }));
  }

  function SearchField(props) {
    var L = useL();
    return h('label', { className: 'fc-search' },
      h(Icon, { name: 'search' }),
      h('input', { type: 'search', value: props.value, defaultValue: props.value === undefined ? props.defaultValue : undefined,
        placeholder: props.placeholder || L('搜索内容、类型或来源应用', 'Search content, type, or app'), autoFocus: props.autoFocus,
        onChange: props.onChange ? function (e) { props.onChange(e.target.value); } : undefined, readOnly: props.value !== undefined && !props.onChange }),
      props.shortcut === false ? null : h(KeyCap, { keys: props.shortcut || '⌘F' }));
  }

  function Toggle(props) {
    return h('button', { type: 'button', role: 'switch', 'aria-checked': !!props.checked, 'aria-label': props.label, disabled: props.disabled,
      className: 'fc-toggle', onClick: function () { props.onChange && props.onChange(!props.checked); } });
  }
  function StatefulToggle(props) {
    var s = React.useState(!!props.defaultChecked);
    return h(Toggle, { checked: s[0], onChange: s[1], label: props.label, disabled: props.disabled });
  }

  function SegmentedControl(props) {
    return h('div', { className: 'fc-seg', role: 'tablist', 'aria-label': props.label },
      props.options.map(function (o) {
        var opt = typeof o === 'string' ? { value: o, label: o } : o, active = opt.value === props.value;
        return h('button', { key: opt.value, type: 'button', role: 'tab', 'aria-selected': active, className: cx('fc-seg-item', active && 'is-active'),
          onClick: function () { props.onChange && props.onChange(opt.value); } }, opt.icon ? h(Icon, { name: opt.icon }) : null, opt.label);
      }));
  }

  function KeyCap(props) {
    var keys = Array.isArray(props.keys) ? props.keys : (String(props.keys || '').match(/[A-Za-z]{2,}|[\s\S]/gu) || []);
    return h('span', { className: 'fc-keys' },
      keys.map(function (k, i) { return h('kbd', { key: i, className: 'fc-key' }, k); }),
      props.label ? h('span', { className: 'fc-keys-label' }, props.label) : null);
  }

  function ShortcutRecorder(props) {
    var L = useL(), rec = props.recording;
    return h('div', { className: cx('fc-recorder', rec && 'is-recording'), tabIndex: 0, role: 'button', 'aria-label': L('录制快捷键', 'Record Shortcut'), onClick: props.onRecord },
      rec ? L('按下新的快捷键…', 'Type shortcut…') : (props.value ? h(KeyCap, { keys: props.value }) : h('span', { style: { color: 'var(--ink-secondary)' } }, L('点按以录制', 'Click to Record'))),
      props.value && !rec ? h('button', { type: 'button', className: 'fc-recorder-clear', 'aria-label': L('清除', 'Clear'), onClick: function (e) { e.stopPropagation(); props.onClear && props.onClear(); } }, h(Icon, { name: 'x' })) : null);
  }

  /* ================= Content ================= */
  function KindIcon(props) {
    var L = useL(), kind = kindOf(props.kind), name = L.apply(null, KIND_NAMES[kind]);
    return h('span', { className: cx('fc-kind', 'k-' + kind, props.bare && 'fc-kind-sm'), title: name, role: 'img', 'aria-label': name }, h(Icon, { name: kind }));
  }
  function KindBadge(props) {
    var L = useL(), kind = kindOf(props.kind);
    return h('span', { className: 'fc-badge' }, h('span', { className: 'k-' + kind, style: { display: 'inline-flex' } }, h(Icon, { name: kind, weight: 1.6 })), props.label || L.apply(null, KIND_NAMES[kind]));
  }

  function ClipRow(props) {
    var L = useL();
    var state = props.selected ? (props.listFocused === false ? 'inactive' : 'selected') : null;
    var meta = [props.showSource === false ? null : props.source, props.time].filter(Boolean).join(' · ');
    return h('div', {
      role: 'option', 'aria-selected': !!props.selected, tabIndex: props.selected ? 0 : -1, onClick: props.onClick, onContextMenu: props.onContextMenu,
      className: cx('fc-clip', props.pinned && 'fc-clip-pinned', state && 'fc-clip-' + state)
    },
      props.thumbnail ? h('img', { className: 'fc-thumb', src: props.thumbnail, alt: '' }) : h(KindIcon, { kind: props.kind }),
      h('div', { className: 'fc-clip-main' },
        h('div', { className: cx('fc-clip-title', MONO[props.kind] && 'fc-mono', props.kind === 'rich' && 'fc-rich-line') }, props.preview),
        meta ? h('div', { className: 'fc-clip-meta' }, meta) : null),
      h('div', { className: 'fc-clip-side' },
        props.pinned ? h('span', { className: 'fc-pin', title: L('已置顶', 'Pinned') }, h(Icon, { name: 'pin', weight: 1.6 })) : null,
        props.copies > 1 ? h('span', null, '×' + props.copies) : null));
  }

  function PreviewPane(props) {
    var L = useL(), c = props.clip || {};
    var body;
    if (c.kind === 'image') body = h('img', { className: 'fc-preview-img', src: c.imageSrc, alt: c.alt || L('剪贴板图片', 'Clipboard image') });
    else if (MONO[c.kind]) body = h('pre', { className: 'fc-preview-code' }, c.content);
    else if (c.kind === 'rich') body = h('div', { className: 'fc-preview-rich', dangerouslySetInnerHTML: { __html: c.html || '' } });
    else body = h('p', { className: 'fc-preview-text' }, c.content);
    var times = function (n) { return n == null ? null : L(n + ' 次', n === 1 ? '1 time' : n + ' times'); };
    var rows = [[L('来源', 'Source'), c.source], ['Bundle ID', c.bundleId], [c.kind === 'image' ? L('尺寸', 'Dimensions') : L('大小', 'Size'), c.size],
      [L('复制', 'Copied'), times(c.copies)], [L('粘贴', 'Pasted'), times(c.pastes)], [L('最近复制', 'Last Copied'), c.time]].filter(function (r) { return r[1] != null; });
    return h('section', { className: 'fc-preview', 'aria-label': L('预览', 'Preview') },
      h('div', { className: 'fc-preview-head' }, h(KindBadge, { kind: c.kind }),
        c.pinned ? h('span', { className: 'fc-badge fc-badge-accent' }, h(Icon, { name: 'pin', weight: 1.6 }), L('已置顶', 'Pinned')) : null,
        h('span', { style: { flex: 1 } }),
        props.onAi !== false && c.kind !== 'image' ? h(Button, { size: 'sm', variant: 'plain', icon: 'wand', title: L('AI 处理', 'AI Actions'), onClick: props.onAi }) : null,
        h(Button, { size: 'sm', variant: 'plain', icon: 'trash', title: L('删除', 'Delete'), onClick: props.onDelete })),
      h('div', { className: 'fc-preview-body' }, body, props.children),
      h('dl', { className: 'fc-meta' }, rows.map(function (r) {
        return [h('dt', { key: r[0] + 't' }, r[0]), h('dd', { key: r[0] + 'd', className: r[0] === 'Bundle ID' ? 'fc-mono' : undefined }, r[1])];
      })),
      props.actions === false ? null : h('div', { className: 'fc-preview-actions' },
        h(Button, { variant: 'primary', size: 'sm', icon: 'paste', onClick: props.onPaste }, L('粘贴', 'Paste')),
        c.kind === 'image' ? h(Button, { size: 'sm', icon: 'upload', onClick: props.onUpload }, L('上传并粘贴路径', 'Upload & Paste Path'))
          : h(Button, { size: 'sm', onClick: props.onPastePlain }, L('纯文本粘贴', 'Paste as Plain Text')),
        h('span', { style: { flex: 1 } }),
        h(Button, { size: 'sm', variant: 'plain', icon: 'copy', onClick: props.onCopy, title: L('复制', 'Copy') }),
        h(Button, { size: 'sm', variant: 'plain', icon: 'pin', onClick: props.onPin, title: c.pinned ? L('取消置顶', 'Unpin') : L('置顶', 'Pin') })));
  }

  function EmptyState(props) {
    var L = useL(), v = props.variant || 'search';
    var d = {
      search: ['search', L('没有匹配的记录', 'No Matches'), L('试试更短的关键词，或在“全部”中搜索。', 'Try a shorter keyword, or search in All.')],
      first: ['clip', L('还没有剪贴板历史', 'No Clipboard History Yet'), L('复制任意文本或图片，ForgeClip 会自动记录。', 'Copy any text or image and ForgeClip will keep it here.')],
      paused: ['pause', L('监听已暂停', 'Monitoring Paused'), L('恢复监听后，新的复制内容会继续记录。', 'Resume to keep recording new copies.')]
    }[v];
    return h('div', { className: 'fc-empty' },
      h('div', { className: 'fc-empty-icon' }, h(Icon, { name: d[0], weight: 1.2 })),
      h('div', { className: 'fc-empty-title' }, props.title || d[1]),
      h('div', { className: 'fc-empty-desc' }, props.description || d[2]),
      v === 'first' ? h('div', { style: { marginTop: 'var(--space-3)' } }, h(KeyCap, { keys: '⌘⇧V', label: L('随时打开历史', 'Open history anytime') })) : null,
      props.action || null);
  }

  /* ================= Navigation ================= */
  function Sidebar(props) {
    var L = useL(), counts = props.counts || {};
    var items = props.items || [
      { id: 'all', label: L('全部', 'All'), icon: 'all' }, { id: 'pinned', label: L('置顶', 'Pinned'), icon: 'pin' },
      { id: 'code', label: L('代码', 'Code'), icon: 'code' }, { id: 'url', label: L('链接', 'Links'), icon: 'url' },
      { id: 'image', label: L('图片', 'Images'), icon: 'image' }, { id: 'text', label: L('文本', 'Text'), icon: 'text' },
      { id: 'rich', label: L('富文本', 'Rich Text'), icon: 'rich' }
    ];
    function item(it, active) {
      return h('button', { key: it.id, type: 'button', className: cx('fc-side-item', active && 'is-active'), 'aria-current': active ? 'true' : undefined,
        onClick: function () { props.onSelect && props.onSelect(it.id); } },
        h(Icon, { name: it.icon || it.id }), h('span', { className: 'fc-side-label' }, it.label),
        counts[it.id] != null ? h('span', { className: 'fc-count' }, counts[it.id]) : null);
    }
    return h('nav', { className: 'fc-side', 'aria-label': L('筛选', 'Filters') },
      h('div', { className: 'fc-side-head' }, props.heading || L('历史', 'History')),
      items.map(function (it) { return item(it, it.id === (props.selected || 'all')); }),
      h('div', { className: 'fc-side-spacer' }),
      props.footer === false ? null : [
        item({ id: 'settings', label: L('设置…', 'Settings…'), icon: 'gear' }, false),
        item({ id: 'help', label: L('帮助', 'Help'), icon: 'help' }, false)
      ]);
  }

  function ContextMenu(props) {
    var L = useL();
    var items = props.items || [
      { label: L('粘贴', 'Paste'), shortcut: '↩' },
      { label: L('纯文本粘贴', 'Paste as Plain Text'), shortcut: '⌘↩' },
      { label: L('复制', 'Copy'), shortcut: '⌘C' },
      { label: L('置顶', 'Pin'), shortcut: '⌘P' },
      '-',
      { label: L('AI 处理', 'AI Actions'), submenu: true, highlighted: true },
      { label: L('上传到远端并粘贴路径', 'Upload & Paste Remote Path'), disabled: props.kind !== 'image' },
      { label: L('导出图片…', 'Export Image…'), disabled: props.kind !== 'image' },
      '-',
      { label: L('删除', 'Delete'), shortcut: '⌘⌫', destructive: true }
    ];
    return h('div', { className: 'fc-menu', role: 'menu' }, items.map(function (it, i) {
      if (it === '-') return h('div', { key: i, className: 'fc-menu-sep', role: 'separator' });
      return h('div', { key: i, role: 'menuitem', 'aria-disabled': it.disabled || undefined, onClick: it.onClick,
        className: cx('fc-menu-item', it.highlighted && 'is-hl', it.disabled && 'is-disabled', it.destructive && 'is-danger') },
        h('span', { className: 'fc-menu-label' }, it.label),
        it.submenu ? h(Icon, { name: 'chevronRight', weight: 1.6 }) : (it.shortcut ? h('span', { className: 'fc-menu-key' }, it.shortcut) : null));
    }));
  }

  var SETTINGS_TABS = [
    ['general', 'gear', '通用', 'General'], ['privacy', 'hand', '隐私', 'Privacy'], ['sync', 'sync', '同步', 'Sync'],
    ['ai', 'wand', 'AI', 'AI'], ['ssh', 'terminal', 'SSH', 'SSH'], ['plugins', 'puzzle', '插件', 'Plugins'], ['developer', 'code', '开发者', 'Developer']
  ];
  function SettingsToolbar(props) {
    var L = useL();
    return h('div', { className: 'fc-tb', role: 'tablist' }, SETTINGS_TABS.map(function (t) {
      var active = t[0] === (props.value || 'general');
      return h('button', { key: t[0], type: 'button', role: 'tab', 'aria-selected': active, className: cx('fc-tb-item', active && 'is-active'),
        onClick: function () { props.onChange && props.onChange(t[0]); } }, h(Icon, { name: t[1], weight: 1.3 }), h('span', null, L(t[2], t[3])));
    }));
  }

  /* ================= Forms ================= */
  function FormRow(props) {
    return h('div', { className: cx('fc-form-row', props.stacked && 'fc-form-row-stacked') },
      h('div', { className: 'fc-form-label' },
        h('div', { className: 'fc-form-title' }, props.label),
        props.description ? h('div', { className: 'fc-form-desc' }, props.description) : null,
        props.warning ? h('div', { className: 'fc-form-warn' }, props.warning) : null),
      props.children ? h('div', { className: 'fc-form-control' }, props.children) : null);
  }
  function FormGroup(props) {
    return h('div', { className: 'fc-group-wrap' },
      props.title ? h('div', { className: 'fc-group-title' }, props.title) : null,
      h('div', { className: 'fc-group' }, props.children),
      props.footnote ? h('div', { className: 'fc-group-foot' }, props.footnote) : null);
  }

  function CodeField(props) {
    var L = useL(), s = React.useState(false), shown = s[0], setShown = s[1];
    var val = props.masked && !shown ? '•'.repeat(Math.min(24, String(props.value).length)) : props.value;
    return h('div', { className: 'fc-codefield' },
      props.icon ? h(Icon, { name: props.icon }) : null,
      h('code', { title: props.masked ? undefined : props.value }, val),
      props.masked ? h(Button, { size: 'sm', variant: 'plain', icon: 'eye', title: shown ? L('隐藏', 'Hide') : L('显示', 'Show'), onClick: function () { setShown(!shown); } }) : null,
      props.reveal ? h(Button, { size: 'sm', variant: 'plain', icon: 'folder', title: L('在 Finder 中显示', 'Show in Finder') }) : null,
      props.copy === false ? null : h(Button, { size: 'sm', variant: 'plain', icon: 'copy', title: L('复制', 'Copy') }),
      props.extra || null);
  }

  function ExclusionList(props) {
    var L = useL(), s = React.useState(props.selectedIndex == null ? -1 : props.selectedIndex), sel = s[0], setSel = s[1];
    return h('div', { className: 'fc-table' },
      h('div', { className: 'fc-table-body', role: 'listbox', 'aria-label': props.label },
        (props.apps || []).map(function (a, i) {
          return h('div', { key: a.bundleId, role: 'option', 'aria-selected': i === sel, className: cx('fc-table-row', i === sel && 'is-selected'), onClick: function () { setSel(i); } },
            h('span', { className: 'fc-table-name' }, a.name), h('code', null, a.bundleId));
        })),
      h('div', { className: 'fc-table-foot' },
        h(Button, { size: 'sm', variant: 'plain', icon: 'plus', title: L('添加应用…', 'Add App…') }),
        h(Button, { size: 'sm', variant: 'plain', icon: 'minus', title: L('移除', 'Remove'), disabled: sel < 0 })));
  }

  /* ================= Feedback ================= */
  function StatusBar(props) {
    var L = useL(), st = props.state || 'listening';
    var label = { listening: L('监听中', 'Listening'), paused: L('已暂停', 'Paused'), error: L('出错', 'Error') }[st];
    return h('div', { className: 'fc-status', role: 'status' },
      h('span', { className: cx('fc-status-state', 'fc-status-' + st) }, h('span', { className: 'fc-dot' }), props.stateLabel || label),
      h('span', { className: 'fc-status-nums' },
        props.polled != null ? h('span', null, L('轮询 ', 'Polled ') + props.polled) : null,
        props.recorded != null ? h('span', null, L('已记录 ', 'Saved ') + props.recorded) : null,
        props.skipped != null ? h('span', null, L('跳过 ', 'Skipped ') + props.skipped) : null),
      props.children ? h('span', { className: 'fc-status-end' }, props.children) : null);
  }

  function ProgressBar(props) {
    var ind = props.value == null;
    return h('div', { className: cx('fc-progress', ind && 'is-indeterminate'), role: 'progressbar', 'aria-valuemin': 0, 'aria-valuemax': 100,
      'aria-valuenow': ind ? undefined : Math.round(props.value * 100), 'aria-label': props.label },
      h('div', { className: 'fc-progress-fill', style: ind ? null : { width: Math.max(0, Math.min(1, props.value)) * 100 + '%' } }));
  }

  function Hud(props) {
    return h('div', { className: 'fc-hud', role: 'status' }, h(Icon, { name: props.icon || 'check', weight: 1.6 }), props.label,
      props.detail ? h('small', null, props.detail) : null);
  }

  function ConfirmDialog(props) {
    var L = useL();
    return h('div', { className: 'fc-scrim' },
      h('div', { className: 'fc-dialog', role: 'alertdialog', 'aria-modal': 'true', 'aria-labelledby': 'fc-dlg-t' },
        h('img', { className: 'fc-dialog-app', src: ASSETS.appIcon, alt: '' }),
        h('h2', { id: 'fc-dlg-t' }, props.title),
        props.message ? h('p', null, props.message) : null,
        h('div', { className: 'fc-dialog-actions' },
          h(Button, { variant: props.destructive === false ? 'primary' : 'destructive', onClick: props.onConfirm }, props.confirmLabel || L('好', 'OK')),
          h(Button, { onClick: props.onCancel }, props.cancelLabel || L('取消', 'Cancel')))));
  }

  function RemoteUpload(props) {
    var L = useL(), st = props.state || 'uploading';
    var title = {
      uploading: L('正在上传到 ', 'Uploading to ') + props.host,
      done: L('已粘贴远端路径', 'Remote path pasted'),
      error: L('上传失败', 'Upload failed')
    }[st];
    return h('div', { className: cx('fc-remote', 'is-' + st), role: 'status' },
      h('div', { className: 'fc-remote-head' },
        props.thumbnail ? h('img', { className: 'fc-thumb', src: props.thumbnail, alt: '' }) : h(KindIcon, { kind: 'image' }),
        h('div', { className: 'fc-remote-main' },
          h('div', { className: 'fc-remote-title' }, st === 'error' ? h(Icon, { name: 'warn', weight: 1.6 }) : st === 'done' ? h(Icon, { name: 'check', weight: 1.8 }) : null, title),
          h('div', { className: 'fc-remote-sub' }, st === 'error' ? props.error : [props.app, props.size].filter(Boolean).join(' · '))),
        st === 'uploading' ? h(Button, { size: 'sm', variant: 'plain', icon: 'x', title: L('取消上传', 'Cancel Upload') }) : null),
      st === 'uploading' ? h(ProgressBar, { value: props.progress, label: title }) : null,
      st === 'done' ? h(CodeField, { value: props.path, icon: 'server' }) : null,
      st === 'error' ? h('div', { className: 'fc-row' }, h(Button, { size: 'sm', variant: 'primary', icon: 'refresh' }, L('重试', 'Retry')), h(Button, { size: 'sm' }, L('改为粘贴图片', 'Paste Image Instead'))) : null);
  }

  /* ================= Features ================= */
  function AiActions(props) {
    var L = useL(), st = props.state || 'idle';
    var actions = props.actions || [
      { id: 'summarize', label: L('总结', 'Summarize') }, { id: 'translate', label: L('翻译', 'Translate') },
      { id: 'format', label: L('格式化', 'Format') }, { id: 'explain', label: L('解释命令', 'Explain Command') }
    ];
    return h('div', { className: 'fc-ai' },
      h('div', { className: 'fc-ai-head' }, h(Icon, { name: 'wand' }), h('span', null, L('AI 处理', 'AI Actions')),
        h('span', { className: 'fc-badge' }, h(Icon, { name: 'lock', weight: 1.6 }), props.model || L('本地模型', 'Local Model'))),
      h('div', { className: 'fc-ai-chips' }, actions.map(function (a) {
        return h('button', { key: a.id, type: 'button', className: cx('fc-chip', a.id === props.active && 'is-active') }, a.label);
      })),
      st === 'running' ? h('div', { className: 'fc-ai-result' }, h(ProgressBar, { label: L('处理中', 'Processing') }), h('div', { className: 'fc-ai-note' }, L('正在本机处理…', 'Processing on this Mac…'))) : null,
      st === 'done' ? h('div', { className: 'fc-ai-result' },
        h('div', { className: cx('fc-ai-output', props.mono && 'fc-mono') }, props.result),
        h('div', { className: 'fc-row' },
          h(Button, { size: 'sm', variant: 'primary', icon: 'paste' }, L('粘贴结果', 'Paste Result')),
          h(Button, { size: 'sm' }, L('存为新记录', 'Save as New Clip')),
          h(Button, { size: 'sm', variant: 'plain', icon: 'copy', title: L('复制结果', 'Copy Result') }))) : null,
      st === 'idle' ? h('div', { className: 'fc-ai-note' }, L('内容只在本机处理，不会上传。', 'Content is processed on this Mac and never uploaded.')) : null);
  }

  function DeviceRow(props) {
    var L = useL(), st = props.status || 'online';
    var label = { online: L('在线', 'Online'), offline: L('离线', 'Offline'), syncing: L('同步中', 'Syncing'), current: L('本机', 'This Mac') }[st];
    return h('div', { className: 'fc-device' },
      h('span', { className: 'fc-device-icon' }, h(Icon, { name: props.icon || 'laptop', weight: 1.3 })),
      h('div', { className: 'fc-device-main' }, h('div', { className: 'fc-form-title' }, props.name), props.detail ? h('div', { className: 'fc-form-desc' }, props.detail) : null),
      h('span', { className: cx('fc-device-status', 'is-' + st) }, st === 'syncing' ? h(Icon, { name: 'sync', weight: 1.6 }) : h('span', { className: 'fc-dot' }), label),
      props.children || null);
  }

  function PluginRow(props) {
    var L = useL();
    return h('div', { className: 'fc-device' },
      h('span', { className: 'fc-device-icon' }, h(Icon, { name: props.icon || 'puzzle', weight: 1.3 })),
      h('div', { className: 'fc-device-main' },
        h('div', { className: 'fc-form-title' }, props.name, h('span', { className: 'fc-plugin-ver' }, props.version)),
        h('div', { className: 'fc-form-desc' }, props.description)),
      h(Button, { size: 'sm', variant: 'plain', icon: 'gear', title: L('插件设置', 'Plugin Settings') }),
      h(StatefulToggle, { defaultChecked: props.enabled, label: props.name }));
  }

  /* ================= Pages ================= */
  function HistoryPanel(props) {
    var L = useL(), clips = props.clips || [];
    var st = React.useState(props.selectedIndex || 0), sel = st[0], setSel = st[1];
    var fs = React.useState(props.filter || 'all'), filter = fs[0], setFilter = fs[1];
    var shown = clips.filter(function (c) {
      if (filter === 'all') return true;
      if (filter === 'pinned') return c.pinned;
      if (filter === 'text') return c.kind === 'text' || c.kind === 'prompt' || c.kind === 'log';
      if (filter === 'code') return MONO[c.kind];
      return c.kind === filter;
    });
    var current = shown[sel] || shown[0];
    return h('div', { className: 'fc-panel fc-root' },
      h('div', { className: 'fc-panel-body' },
        h(Sidebar, { selected: filter, counts: props.counts, onSelect: function (id) { if (id !== 'settings' && id !== 'help') { setFilter(id); setSel(0); } } }),
        h('div', { className: 'fc-panel-center' },
          h('div', { className: 'fc-panel-search' }, h(SearchField, { defaultValue: props.query })),
          shown.length ? h('div', { className: 'fc-panel-list fc-list', role: 'listbox', 'aria-label': L('剪贴板历史', 'Clipboard history') },
            shown.map(function (c, i) { return h(ClipRow, Object.assign({ key: i }, c, { selected: i === sel, onClick: function () { setSel(i); } })); }),
            props.hasMore ? h('button', { type: 'button', className: 'fc-more' }, L('加载更多', 'Load More')) : null)
            : h('div', { className: 'fc-panel-list' }, h(EmptyState, { variant: 'search' }))),
        current ? h('div', { className: 'fc-panel-right' }, h(PreviewPane, { clip: current })) : null),
      h('div', { className: 'fc-hints' },
        h(KeyCap, { keys: ['↑', '↓'], label: L('选择', 'Select') }), h(KeyCap, { keys: '↩', label: L('粘贴', 'Paste') }), h(KeyCap, { keys: ['⌘', '↩'], label: L('纯文本', 'Plain Text') }),
        h(KeyCap, { keys: ['⌘', 'P'], label: L('置顶', 'Pin') }), h(KeyCap, { keys: ['⌘', '⌫'], label: L('删除', 'Delete') }), h(KeyCap, { keys: 'esc', label: L('关闭', 'Close') })));
  }

  function MenuBarIcon(props) {
    return h('span', { className: 'fc-mbicon' + (props.active ? ' is-active' : '') },
      h('img', { className: 'fc-mbicon-dark', src: ASSETS.menubarIcon, alt: 'ForgeClip' }),
      h('img', { className: 'fc-mbicon-light', src: ASSETS.menubarIconWhite, alt: '' }));
  }

  function MenuBarWindow(props) {
    var L = useL(), clips = props.clips || [];
    var ps = React.useState(props.state === 'paused'), paused = ps[0], setPaused = ps[1];
    return h('div', { className: 'fc-mb-wrap fc-root' },
      h('div', { className: 'fc-menubar' }, h('span', { className: 'fc-menubar-spacer' }), h(MenuBarIcon, { active: true }), h('span', { className: 'fc-menubar-clock' }, L('周六 12:30', 'Sat 12:30'))),
      h('div', { className: 'fc-mb' },
        h('div', { className: 'fc-mb-head' }, h('img', { src: ASSETS.appIcon, alt: '', width: 20, height: 20 }),
          h('strong', null, 'ForgeClip'), h(Button, { size: 'sm', variant: 'plain', icon: 'refresh', title: L('刷新', 'Refresh') })),
        h('div', { style: { padding: 'var(--space-3)' } }, h(SearchField, { shortcut: false })),
        h('div', { className: 'fc-list', role: 'listbox' }, clips.map(function (c, i) { return h(ClipRow, Object.assign({ key: i }, c, { selected: i === 0 })); }),
          h('button', { type: 'button', className: 'fc-more' }, L('加载更多', 'Load More'))),
        h(StatusBar, { state: paused ? 'paused' : 'listening', polled: props.polled, recorded: props.recorded, skipped: props.skipped }),
        h('div', { className: 'fc-mb-foot' },
          h(Button, { size: 'sm', variant: 'plain', icon: paused ? 'play' : 'pause', onClick: function () { setPaused(!paused); } }, paused ? L('恢复监听', 'Resume') : L('暂停监听', 'Pause')),
          h(Button, { size: 'sm', variant: 'plain', icon: 'gear' }, L('设置…', 'Settings…')),
          h('span', { style: { flex: 1 } }),
          h(Button, { size: 'sm', variant: 'plain', icon: 'power' }, L('退出', 'Quit')))));
  }

  function SettingsWindow(props) {
    var L = useL();
    var ts = React.useState(props.tab || 'general'), tab = ts[0], setTab = ts[1];
    var title = SETTINGS_TABS.filter(function (t) { return t[0] === tab; })[0];
    var T = function (label, desc, on) { return h(FormRow, { label: label, description: desc }, h(StatefulToggle, { defaultChecked: on, label: label })); };
    var pages = {
      general: function () {
        return [
          h(FormGroup, { key: 'a' },
            h(FormRow, { label: L('语言', 'Language') }, h(PopUpButton, { size: 'sm', defaultValue: 'system', label: L('语言', 'Language'), options: [{ value: 'system', label: L('跟随系统', 'System Default') }, { value: 'zh', label: '简体中文' }, { value: 'en', label: 'English' }] })),
            T(L('登录时启动', 'Launch at Login'), null, true),
            h(FormRow, { label: L('打开历史面板', 'Open History Panel') }, h(ShortcutRecorder, { value: '⌘⇧V' }))),
          h(FormGroup, { key: 'b', title: L('历史记录', 'History') },
            T(L('选择后自动粘贴', 'Paste on Selection'), L('在面板中按 ↩ 或点按记录时，直接粘贴到前台应用。', 'Pressing ↩ or clicking a clip pastes it into the frontmost app.'), true),
            T(L('显示来源应用', 'Show Source App'), null, true),
            h(FormRow, { label: L('保留记录数', 'History Limit'), description: L('不含置顶记录', 'Pinned clips are not counted') }, h('input', { className: 'fc-number', defaultValue: '1000', 'aria-label': L('保留记录数', 'History Limit') })),
            h(FormRow, { label: L('最大文本长度', 'Max Text Length'), description: L('超过此长度的文本不记录', 'Longer text is skipped') }, h('input', { className: 'fc-number', defaultValue: '100000', 'aria-label': L('最大文本长度', 'Max Text Length') })))
        ];
      },
      privacy: function () {
        return [
          h(FormGroup, { key: 'a' },
            T(L('敏感内容检测', 'Detect Sensitive Content'), L('命中关键词（如 password、token）的内容不写入历史。', 'Clips matching keywords such as password or token are not saved.'), true),
            T(L('仍保存命中内容', 'Save Matches Anyway'), L('保存但在列表中遮挡显示。', 'Saved, but masked in the list.'), false)),
          h(FormGroup, { key: 'b', title: L('排除的应用', 'Excluded Apps'), footnote: L('从这些应用复制的内容不会被记录。', 'Nothing copied from these apps is recorded.') },
            h(ExclusionList, { apps: [{ name: '1Password', bundleId: 'com.1password.1password' }, { name: L('钥匙串访问', 'Keychain Access'), bundleId: 'com.apple.keychainaccess' }], label: L('排除的应用', 'Excluded Apps') })),
          h(FormGroup, { key: 'c' }, h(FormRow, { label: L('清空全部历史', 'Clear All History'), description: L('包括置顶记录，无法撤销。', 'Includes pinned clips. Cannot be undone.') }, h(Button, { size: 'sm', variant: 'destructive' }, L('清空全部…', 'Clear All…'))))
        ];
      },
      sync: function () {
        return [
          h(FormGroup, { key: 'a', footnote: L('同步内容端到端加密，服务器无法读取。', 'Synced content is end-to-end encrypted.') },
            h(FormRow, { label: L('iCloud 同步', 'iCloud Sync'), description: L('上次同步：2 分钟前', 'Last synced 2 minutes ago') }, h(StatefulToggle, { defaultChecked: true, label: 'iCloud' })),
            T(L('局域网同步', 'Local Network Sync'), L('与同一网络中的 Mac 直接同步，不经过云端。', 'Sync directly with Macs on the same network.'), true),
            h(FormRow, { label: L('同步范围', 'Sync Scope') }, h(SegmentedControl, { value: 'pinned', options: [{ value: 'pinned', label: L('仅置顶', 'Pinned Only') }, { value: 'all', label: L('全部', 'All') }] })),
            T(L('同步图片', 'Include Images'), null, false)),
          h(FormGroup, { key: 'b', title: L('设备', 'Devices') },
            h(DeviceRow, { name: 'MacBook Pro', detail: L('本机 · macOS 14.6', 'macOS 14.6'), status: 'current', icon: 'laptop' }),
            h(DeviceRow, { name: 'Mac mini', detail: L('局域网 · 192.168.1.20', 'LAN · 192.168.1.20'), status: 'syncing', icon: 'desktop' }),
            h(DeviceRow, { name: 'iMac', detail: L('iCloud · 3 天前', 'iCloud · 3 days ago'), status: 'offline', icon: 'desktop' }))
        ];
      },
      ai: function () {
        return [
          h(FormGroup, { key: 'a', footnote: L('默认使用本地模型，内容不离开这台 Mac。', 'Uses a local model by default; content never leaves this Mac.') },
            T(L('启用 AI 处理', 'Enable AI Actions'), null, true),
            h(FormRow, { label: L('模型', 'Model') }, h(PopUpButton, { size: 'sm', defaultValue: 'local', label: L('模型', 'Model'), options: [{ value: 'local', label: L('本地模型', 'Local Model') }, { value: 'custom', label: L('自定义 API…', 'Custom API…') }] })),
            h(FormRow, { label: L('模型文件', 'Model File'), stacked: true }, h(CodeField, { value: '~/Library/Application Support/ForgeClip/Models/default.gguf', reveal: true, copy: false }))),
          h(FormGroup, { key: 'b', title: L('快捷操作', 'Quick Actions') },
            T(L('总结', 'Summarize'), null, true), T(L('翻译（中 ⇄ 英）', 'Translate (ZH ⇄ EN)'), null, true), T(L('格式化 JSON / 代码', 'Format JSON / Code'), null, true), T(L('解释 Shell 命令', 'Explain Shell Command'), null, false))
        ];
      },
      ssh: function () {
        return [
          h(FormGroup, { key: 'a', footnote: L('在这些终端里粘贴图片时，ForgeClip 先把图片上传到远端主机，再粘贴远端文件路径。', 'When you paste an image into these terminals, ForgeClip uploads it to the remote host and pastes the remote path.') },
            T(L('SSH 图片智能粘贴', 'Smart Image Paste over SSH'), null, true),
            h(FormRow, { label: L('适用终端', 'Terminals') }, h('span', { className: 'fc-form-desc' }, 'Termius, iTerm2, ' + L('终端', 'Terminal'))),
            h(FormRow, { label: L('粘贴格式', 'Paste As') }, h(SegmentedControl, { value: 'path', options: [{ value: 'path', label: L('路径', 'Path') }, { value: 'md', label: 'Markdown' }] }))),
          h(FormGroup, { key: 'b', title: L('主机', 'Hosts') },
            h(DeviceRow, { name: 'dev@10.0.1.12', detail: L('上传到 ', 'Upload to ') + '/tmp/forgeclip/', status: 'online', icon: 'server' }),
            h(DeviceRow, { name: 'deploy@build-01', detail: L('上传到 ', 'Upload to ') + '~/uploads/', status: 'offline', icon: 'server' }),
            h('div', { className: 'fc-table-foot' }, h(Button, { size: 'sm', variant: 'plain', icon: 'plus', title: L('添加主机…', 'Add Host…') }), h(Button, { size: 'sm', variant: 'plain', icon: 'minus', title: L('移除', 'Remove'), disabled: true })))
        ];
      },
      plugins: function () {
        return [
          h(FormGroup, { key: 'a', title: L('已安装', 'Installed') },
            h(PluginRow, { name: L('JSON 工具', 'JSON Tools'), version: '1.2.0', description: L('格式化、压缩、校验 JSON', 'Format, minify and validate JSON'), enabled: true, icon: 'json' }),
            h(PluginRow, { name: L('时间戳转换', 'Timestamp Converter'), version: '0.4.1', description: L('识别 Unix 时间戳并显示本地时间', 'Shows Unix timestamps as local time'), enabled: true, icon: 'log' }),
            h(PluginRow, { name: 'Base64', version: '0.9.0', description: L('编码与解码', 'Encode and decode'), enabled: false, icon: 'code' })),
          h('div', { key: 'b', className: 'fc-row' }, h(Button, { size: 'sm', icon: 'plus' }, L('安装插件…', 'Install Plugin…')), h(Button, { size: 'sm', variant: 'plain', icon: 'folder' }, L('打开插件文件夹', 'Open Plugins Folder')))
        ];
      },
      developer: function () {
        return [
          h(FormGroup, { key: 'a', title: L('命令行工具', 'Command-Line Tool') },
            h(FormRow, { label: 'forgeclip', description: L('与 App 共用同一个数据库。', 'Shares the same database as the app.') }, h(Button, { size: 'sm' }, L('安装到 /usr/local/bin', 'Install to /usr/local/bin'))),
            h(FormRow, { label: L('示例', 'Example'), stacked: true }, h(CodeField, { value: 'forgeclip search --json "deploy token"' }))),
          h(FormGroup, { key: 'b', title: L('Agent API', 'Agent API') },
            T(L('本地 HTTP 接口', 'Local HTTP API'), null, true),
            h(FormRow, { label: L('地址', 'Endpoint'), stacked: true }, h(CodeField, { value: 'http://127.0.0.1:47811/v1' })),
            h(FormRow, { label: 'Unix Socket', stacked: true }, h(CodeField, { value: '~/Library/Application Support/ForgeClip/agent.sock' })),
            h(FormRow, { label: L('访问令牌', 'Access Token'), stacked: true }, h(CodeField, { value: 'fc_live_8d3f2a91c7e44b0d9a1e', masked: true, extra: h(Button, { size: 'sm', variant: 'plain', icon: 'refresh', title: L('重新生成', 'Regenerate') }) }))),
          h(FormGroup, { key: 'c', title: L('数据', 'Data') },
            h(FormRow, { label: L('数据库', 'Database'), stacked: true }, h(CodeField, { value: '~/Library/Application Support/ForgeClip/history.sqlite', reveal: true })),
            h(FormRow, { label: L('导入与导出', 'Import & Export'), description: L('JSON 格式，包含图片。', 'JSON, images included.') }, h('div', { className: 'fc-row' }, h(Button, { size: 'sm', icon: 'download' }, L('导入…', 'Import…')), h(Button, { size: 'sm', icon: 'share' }, L('导出…', 'Export…')))))
        ];
      }
    };
    return h('div', { className: 'fc-settings fc-root' },
      h('div', { className: 'fc-settings-title' }, h('span', { className: 'fc-traffic' }, h('i'), h('i'), h('i')), h('span', null, L(title[2], title[3]))),
      h(SettingsToolbar, { value: tab, onChange: setTab }),
      h('div', { key: tab, className: 'fc-settings-body' }, pages[tab]()));
  }

  function AboutWindow(props) {
    var L = useL();
    return h('div', { className: 'fc-about fc-root' },
      h('span', { className: 'fc-traffic' }, h('i'), h('i'), h('i')),
      h('img', { src: ASSETS.appIcon, alt: 'ForgeClip', width: 96, height: 96 }),
      h('div', { className: 'fc-about-name' }, 'ForgeClip'),
      h('div', { className: 'fc-about-ver' }, L('版本 ', 'Version ') + (props.version || '1.0.0 (100)')),
      h('div', { className: 'fc-about-desc' }, L('本地剪贴板历史，键盘优先。', 'Local clipboard history, keyboard first.')),
      h('div', { className: 'fc-row', style: { justifyContent: 'center' } }, h(Button, { size: 'sm' }, L('检查更新…', 'Check for Updates…')), h(Button, { size: 'sm', variant: 'plain' }, L('致谢', 'Acknowledgements'))));
  }

  var api = {
    Locale: Locale, useL: useL, ASSETS: ASSETS, Icon: Icon, KINDS: KIND_NAMES,
    Button: Button, PopUpButton: PopUpButton, SearchField: SearchField, Toggle: Toggle, SegmentedControl: SegmentedControl, KeyCap: KeyCap, ShortcutRecorder: ShortcutRecorder,
    KindIcon: KindIcon, KindBadge: KindBadge, ClipRow: ClipRow, PreviewPane: PreviewPane, EmptyState: EmptyState,
    Sidebar: Sidebar, ContextMenu: ContextMenu, SettingsToolbar: SettingsToolbar,
    FormRow: FormRow, FormGroup: FormGroup, CodeField: CodeField, ExclusionList: ExclusionList,
    StatusBar: StatusBar, ProgressBar: ProgressBar, Hud: Hud, ConfirmDialog: ConfirmDialog, RemoteUpload: RemoteUpload,
    AiActions: AiActions, DeviceRow: DeviceRow, PluginRow: PluginRow, MenuBarIcon: MenuBarIcon,
    HistoryPanel: HistoryPanel, MenuBarWindow: MenuBarWindow, SettingsWindow: SettingsWindow, AboutWindow: AboutWindow
  };
  window.ForgeClip = Object.assign(window.ForgeClip || {}, api);
})();
