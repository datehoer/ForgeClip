/* @ds-bundle: {"format":3,"namespace":"ForgeclipUiRedesign_459af0","components":[{"name":"ForgeButton","sourcePath":"components/core/ForgeButton.jsx"},{"name":"ForgeClipRow","sourcePath":"components/core/ForgeClipRow.jsx"},{"name":"ForgeDialog","sourcePath":"components/core/ForgeDialog.jsx"},{"name":"ForgeSearchField","sourcePath":"components/core/ForgeSearchField.jsx"},{"name":"ForgeSettingRow","sourcePath":"components/core/ForgeSettingRow.jsx"},{"name":"ForgeSidebarItem","sourcePath":"components/core/ForgeSidebarItem.jsx"},{"name":"ForgeStatus","sourcePath":"components/core/ForgeStatus.jsx"},{"name":"ForgeToggle","sourcePath":"components/core/ForgeToggle.jsx"},{"name":"ForgeTypeBadge","sourcePath":"components/core/ForgeTypeBadge.jsx"}],"sourceHashes":{"app-v1.jsx":"440f1ddbb628","app.jsx":"a7d70fd849e3","components/core/ForgeButton.jsx":"ad1459ed256e","components/core/ForgeClipRow.jsx":"1c781d694759","components/core/ForgeDialog.jsx":"f4e3c181456f","components/core/ForgeSearchField.jsx":"205485c23d93","components/core/ForgeSettingRow.jsx":"193b5a0e634e","components/core/ForgeSidebarItem.jsx":"666575918741","components/core/ForgeStatus.jsx":"c4e5eedc02f5","components/core/ForgeToggle.jsx":"e17cb06ca184","components/core/ForgeTypeBadge.jsx":"92267ad58b08"},"inlinedExternals":[],"unexposedExports":[]} */

(() => {

const __ds_ns = (window.ForgeclipUiRedesign_459af0 = window.ForgeclipUiRedesign_459af0 || {});

const __ds_scope = {};

(__ds_ns.__errors = __ds_ns.__errors || []);

// app-v1.jsx
try { (() => {
const {
  useEffect,
  useMemo,
  useRef,
  useState
} = React;
const sampleClips = [{
  id: 1,
  type: 'code',
  title: '构建命令',
  preview: 'swift build --product forgeclip',
  content: 'swift build --product forgeclip\nswift test --filter ClipServiceTests',
  source: '终端',
  time: '刚刚',
  copies: 3,
  pastes: 1,
  pinned: false
}, {
  id: 2,
  type: 'image',
  title: '界面截图',
  preview: 'PNG 图片 · 1440 × 900 · 1.8 MB',
  content: '',
  source: '预览',
  time: '3 分钟前',
  copies: 1,
  pastes: 0,
  pinned: false
}, {
  id: 3,
  type: 'json',
  title: '构建配置',
  preview: '{"configuration":"debug","platform":"macOS"}',
  content: '{\n  "configuration": "debug",\n  "platform": "macOS",\n  "target": "ForgeClipApp"\n}',
  source: 'VS Code',
  time: '12 分钟前',
  copies: 2,
  pastes: 3,
  pinned: true
}, {
  id: 4,
  type: 'url',
  title: 'Swift 官方文档',
  preview: 'https://www.swift.org/documentation/',
  content: 'https://www.swift.org/documentation/',
  source: 'Safari',
  time: '25 分钟前',
  copies: 1,
  pastes: 1,
  pinned: false
}, {
  id: 5,
  type: 'text',
  title: '本周待办',
  preview: '完成历史面板的键盘操作与图片预览。',
  content: '完成历史面板的键盘操作与图片预览。\n核对搜索与筛选的结果数量。\n整理 CLI 使用说明。',
  source: '备忘录',
  time: '1 小时前',
  copies: 1,
  pastes: 0,
  pinned: false
}, {
  id: 6,
  type: 'shell',
  title: '查看最近记录',
  preview: 'forgeclip recent --limit 10 --json',
  content: 'forgeclip recent --limit 10 --json',
  source: '终端',
  time: '昨天',
  copies: 4,
  pastes: 2,
  pinned: true
}, {
  id: 7,
  type: 'prompt',
  title: '代码审查提示词',
  preview: '请根据变更说明检查边界条件和可维护性。',
  content: '请根据变更说明检查边界条件和可维护性。\n列出具体文件与行号，并说明影响。',
  source: '编辑器',
  time: '昨天',
  copies: 5,
  pastes: 6,
  pinned: false
}, {
  id: 8,
  type: 'log',
  title: '测试摘要',
  preview: 'Test Suite passed · 18 tests executed',
  content: 'Test Suite passed\n18 tests executed\n0 failures',
  source: '终端',
  time: '2 天前',
  copies: 1,
  pastes: 0,
  pinned: false
}];
const typeNames = {
  code: '代码',
  image: '图片',
  json: 'JSON',
  url: '链接',
  text: '文本',
  shell: '命令',
  prompt: '提示词',
  log: '日志'
};
const categoryData = [['all', '全部记录', 'stack'], ['pinned', '已置顶', 'pin'], ['code', '代码与命令', 'code'], ['url', '链接', 'link'], ['image', '图片', 'image'], ['text', '文字', 'text']];
const initialSettings = {
  maxHistory: 1000,
  maxLength: 20000,
  autoPaste: true,
  showSource: true,
  detectSensitive: true,
  recordSensitive: false
};
const initialExclusions = ['com.1password.1password', 'com.agilebits.onepassword7', 'com.bitwarden.desktop', 'org.keepassxc.keepassxc', 'com.apple.Passwords', 'com.apple.keychainaccess', 'com.apple.loginwindow'];
function Icon({
  name,
  size = 16,
  stroke = 1.8
}) {
  const paths = {
    stack: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("rect", {
      x: "5",
      y: "3",
      width: "14",
      height: "15",
      rx: "2"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M3 7v13a2 2 0 0 0 2 2h12"
    })),
    pin: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "m9 3 6 0-.7 6 2.7 3v1H7v-1l2.7-3L9 3Z"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M12 13v8"
    })),
    code: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "m8 6-5 6 5 6M16 6l5 6-5 6M14 4l-4 16"
    })),
    link: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M10 13a5 5 0 0 0 7.1 0l2.1-2.1a5 5 0 0 0-7.1-7.1L10.7 5"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M14 11a5 5 0 0 0-7.1 0l-2.1 2.1a5 5 0 0 0 7.1 7.1l1.4-1.4"
    })),
    image: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("rect", {
      x: "3",
      y: "3",
      width: "18",
      height: "18",
      rx: "3"
    }), /*#__PURE__*/React.createElement("circle", {
      cx: "8.5",
      cy: "8.5",
      r: "1.5"
    }), /*#__PURE__*/React.createElement("path", {
      d: "m3 17 5-5 4 4 3-3 6 6"
    })),
    text: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M4 6h16M4 11h16M4 16h11"
    })),
    search: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("circle", {
      cx: "10.5",
      cy: "10.5",
      r: "6.5"
    }), /*#__PURE__*/React.createElement("path", {
      d: "m16 16 5 5"
    })),
    settings: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("circle", {
      cx: "12",
      cy: "12",
      r: "3"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M19.4 15a1.7 1.7 0 0 0 .34 1.88l.05.05-2.85 2.85-.05-.05A1.7 1.7 0 0 0 15 19.4a1.7 1.7 0 0 0-1.5 1.7V22h-4v-.9A1.7 1.7 0 0 0 8 19.4a1.7 1.7 0 0 0-1.89.34l-.05.05-2.85-2.85.05-.05A1.7 1.7 0 0 0 3.6 15a1.7 1.7 0 0 0-1.7-1.5H1v-4h.9A1.7 1.7 0 0 0 3.6 8a1.7 1.7 0 0 0-.34-1.89l-.05-.05 2.85-2.85.05.05A1.7 1.7 0 0 0 8 3.6 1.7 1.7 0 0 0 9.5 1.9V1h4v.9A1.7 1.7 0 0 0 15 3.6a1.7 1.7 0 0 0 1.89-.34l.05-.05 2.85 2.85-.05.05A1.7 1.7 0 0 0 19.4 8a1.7 1.7 0 0 0 1.7 1.5h.9v4h-.9a1.7 1.7 0 0 0-1.7 1.5Z",
      transform: "translate(1 1) scale(.91)"
    })),
    shield: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M12 2 20 5v6c0 5-3.3 8.6-8 11-4.7-2.4-8-6-8-11V5l8-3Z"
    }), /*#__PURE__*/React.createElement("path", {
      d: "m9 12 2 2 4-4"
    })),
    terminal: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("rect", {
      x: "2",
      y: "3",
      width: "20",
      height: "18",
      rx: "2"
    }), /*#__PURE__*/React.createElement("path", {
      d: "m6 8 3 3-3 3M11 15h6"
    })),
    copy: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("rect", {
      x: "8",
      y: "8",
      width: "12",
      height: "13",
      rx: "2"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M16 8V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v10a2 2 0 0 0 2 2h3"
    })),
    paste: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M9 4h6l1 2h3v15H5V6h3l1-2Z"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M9 4a2 2 0 0 1 2-2h2a2 2 0 0 1 2 2M8 12h8M8 16h5"
    })),
    pause: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M7 4v16M17 4v16"
    })),
    play: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "m8 4 11 8-11 8V4Z"
    })),
    chevron: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "m9 18 6-6-6-6"
    })),
    sun: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("circle", {
      cx: "12",
      cy: "12",
      r: "4"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"
    })),
    moon: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M20 15.4A8.5 8.5 0 0 1 8.6 4 8.5 8.5 0 1 0 20 15.4Z"
    })),
    close: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M5 5 19 19M19 5 5 19"
    })),
    trash: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14M10 11v6M14 11v6"
    })),
    more: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("circle", {
      cx: "5",
      cy: "12",
      r: "1"
    }), /*#__PURE__*/React.createElement("circle", {
      cx: "12",
      cy: "12",
      r: "1"
    }), /*#__PURE__*/React.createElement("circle", {
      cx: "19",
      cy: "12",
      r: "1"
    })),
    refresh: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M20 11a8 8 0 0 0-14-5L4 8M4 3v5h5M4 13a8 8 0 0 0 14 5l2-2M20 21v-5h-5"
    })),
    arrow: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M12 3v15M6 12l6 6 6-6M4 21h16"
    }))
  };
  return /*#__PURE__*/React.createElement("svg", {
    width: size,
    height: size,
    viewBox: "0 0 24 24",
    fill: "none",
    stroke: "currentColor",
    strokeWidth: stroke,
    strokeLinecap: "round",
    strokeLinejoin: "round",
    "aria-hidden": "true"
  }, paths[name] || paths.text);
}
function WindowBar({
  title,
  right
}) {
  return /*#__PURE__*/React.createElement("div", {
    className: "titlebar"
  }, /*#__PURE__*/React.createElement("div", {
    className: "lights"
  }, /*#__PURE__*/React.createElement("i", {
    className: "light red"
  }), /*#__PURE__*/React.createElement("i", {
    className: "light yellow"
  }), /*#__PURE__*/React.createElement("i", {
    className: "light green"
  })), /*#__PURE__*/React.createElement("div", {
    className: "window-title"
  }, title), /*#__PURE__*/React.createElement("div", {
    className: "titlebar-right"
  }, right));
}
function countCategory(clips, key) {
  if (key === 'all') return clips.length;
  if (key === 'pinned') return clips.filter(x => x.pinned).length;
  if (key === 'code') return clips.filter(x => ['code', 'json', 'shell', 'log'].includes(x.type)).length;
  if (key === 'text') return clips.filter(x => ['text', 'prompt'].includes(x.type)).length;
  return clips.filter(x => x.type === key).length;
}
function matchesCategory(clip, key) {
  if (key === 'all') return true;
  if (key === 'pinned') return clip.pinned;
  if (key === 'code') return ['code', 'json', 'shell', 'log'].includes(clip.type);
  if (key === 'text') return ['text', 'prompt'].includes(clip.type);
  return clip.type === key;
}
function ClipRow({
  clip,
  active,
  onSelect
}) {
  let icon = clip.type === 'image' ? 'image' : clip.type === 'url' ? 'link' : ['code', 'json', 'shell', 'log'].includes(clip.type) ? 'code' : 'text';
  return /*#__PURE__*/React.createElement("button", {
    className: 'clip-row' + (active ? ' active' : ''),
    onClick: onSelect
  }, /*#__PURE__*/React.createElement("div", {
    className: "clip-row-top"
  }, /*#__PURE__*/React.createElement("span", {
    className: 'type-icon ' + clip.type
  }, /*#__PURE__*/React.createElement(Icon, {
    name: icon,
    size: 13
  })), /*#__PURE__*/React.createElement("span", {
    className: "clip-row-title"
  }, clip.title), clip.pinned && /*#__PURE__*/React.createElement("span", {
    className: "pin"
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "pin",
    size: 13
  }))), /*#__PURE__*/React.createElement("div", {
    className: "clip-row-preview"
  }, clip.preview), /*#__PURE__*/React.createElement("div", {
    className: "clip-row-meta"
  }, /*#__PURE__*/React.createElement("span", {
    className: 'type-label ' + clip.type
  }, typeNames[clip.type]), /*#__PURE__*/React.createElement("span", null, clip.source), /*#__PURE__*/React.createElement("span", {
    className: "spacer"
  }), /*#__PURE__*/React.createElement("span", null, clip.time)));
}
function SampleImage() {
  return /*#__PURE__*/React.createElement("svg", {
    viewBox: "0 0 640 270",
    preserveAspectRatio: "xMidYMid slice",
    role: "img",
    "aria-label": "\u793A\u610F\u56FE\u7247\u9884\u89C8"
  }, /*#__PURE__*/React.createElement("defs", null, /*#__PURE__*/React.createElement("linearGradient", {
    id: "sampleSky",
    x1: "0",
    y1: "0",
    x2: "1",
    y2: "1"
  }, /*#__PURE__*/React.createElement("stop", {
    stopColor: "#c7dcf3"
  }), /*#__PURE__*/React.createElement("stop", {
    offset: "1",
    stopColor: "#e8eff7"
  })), /*#__PURE__*/React.createElement("linearGradient", {
    id: "sampleHill",
    x1: "0",
    y1: "0",
    x2: "1",
    y2: "0"
  }, /*#__PURE__*/React.createElement("stop", {
    stopColor: "#688cb2"
  }), /*#__PURE__*/React.createElement("stop", {
    offset: "1",
    stopColor: "#abc2d5"
  }))), /*#__PURE__*/React.createElement("rect", {
    width: "640",
    height: "270",
    fill: "url(#sampleSky)"
  }), /*#__PURE__*/React.createElement("circle", {
    cx: "478",
    cy: "70",
    r: "34",
    fill: "#fff8e7",
    opacity: ".85"
  }), /*#__PURE__*/React.createElement("path", {
    d: "M0 203 106 110 189 178 318 55 449 184 527 115 640 207V270H0Z",
    fill: "#adc3d8"
  }), /*#__PURE__*/React.createElement("path", {
    d: "M0 241 141 171 234 230 360 130 480 225 554 174 640 231V270H0Z",
    fill: "url(#sampleHill)"
  }), /*#__PURE__*/React.createElement("path", {
    d: "M0 249c110-20 208-17 305 0 118 19 230 3 335-15v36H0Z",
    fill: "#476d91",
    opacity: ".65"
  }));
}
function SearchField({
  value,
  onChange,
  inputRef,
  placeholder = '搜索内容、类型或来源应用'
}) {
  return /*#__PURE__*/React.createElement("div", {
    className: "search"
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "search",
    size: 15
  }), /*#__PURE__*/React.createElement("input", {
    ref: inputRef,
    value: value,
    onChange: e => onChange(e.target.value),
    placeholder: placeholder
  }), value ? /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    style: {
      width: 17,
      height: 17
    },
    onClick: () => onChange(''),
    "aria-label": "\u6E05\u9664\u641C\u7D22"
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "close",
    size: 12
  })) : /*#__PURE__*/React.createElement("span", {
    className: "key"
  }, "\u2318 F"));
}
function App() {
  const [screen, setScreen] = useState('panel'),
    [dark, setDark] = useState(false),
    [clips, setClips] = useState(sampleClips),
    [category, setCategory] = useState('all'),
    [query, setQuery] = useState(''),
    [selectedId, setSelectedId] = useState(1),
    [monitoring, setMonitoring] = useState(true),
    [settingsTab, setSettingsTab] = useState('general'),
    [settings, setSettings] = useState(initialSettings),
    [exclusions, setExclusions] = useState(initialExclusions),
    [newBundle, setNewBundle] = useState(''),
    [confirmClear, setConfirmClear] = useState(false),
    [toast, setToast] = useState('');
  const searchRef = useRef(null);
  const toastTimer = useRef(null);
  const sorted = useMemo(() => [...clips].sort((a, b) => Number(b.pinned) - Number(a.pinned)), [clips]);
  const filtered = useMemo(() => sorted.filter(c => matchesCategory(c, category) && (!query.trim() || `${c.title} ${c.preview} ${c.content} ${c.source} ${typeNames[c.type]}`.toLowerCase().includes(query.trim().toLowerCase()))), [sorted, category, query]);
  const selected = filtered.find(c => c.id === selectedId) || filtered[0] || null;
  function showToast(message) {
    setToast(message);
    clearTimeout(toastTimer.current);
    toastTimer.current = setTimeout(() => setToast(''), 2600);
  }
  function togglePin(id) {
    setClips(current => current.map(c => c.id === id ? {
      ...c,
      pinned: !c.pinned
    } : c));
    showToast('置顶状态已更新（演示）');
  }
  function copy(clip) {
    if (!clip) return;
    if (clip.type !== 'image' && navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(clip.content).catch(() => {});
    }
    showToast(clip.type === 'image' ? '图片复制为交互演示' : '已复制到剪贴板');
  }
  function paste(clip, plain = false) {
    if (!clip) return;
    showToast(plain ? '纯文本粘贴为交互演示' : '粘贴为交互演示');
  }
  function updateSetting(key, value) {
    setSettings(s => ({
      ...s,
      [key]: value
    }));
  }
  function addExcluded() {
    const id = newBundle.trim().toLowerCase();
    if (!id) {
      showToast('请输入 Bundle ID');
      return;
    }
    if (exclusions.includes(id)) {
      showToast('该应用已在排除列表');
      return;
    }
    setExclusions(xs => [...xs, id]);
    setNewBundle('');
    showToast('已添加到演示排除列表');
  }
  useEffect(() => {
    function key(e) {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'f') {
        e.preventDefault();
        if (screen === 'settings') setScreen('panel');
        setTimeout(() => searchRef.current?.focus(), 0);
      }
      if (screen !== 'settings' && e.key === 'ArrowDown') {
        e.preventDefault();
        let i = filtered.findIndex(c => c.id === selected?.id);
        setSelectedId(filtered[Math.min(i + 1, filtered.length - 1)]?.id);
      }
      if (screen !== 'settings' && e.key === 'ArrowUp') {
        e.preventDefault();
        let i = filtered.findIndex(c => c.id === selected?.id);
        setSelectedId(filtered[Math.max(i - 1, 0)]?.id);
      }
      if (screen !== 'settings' && e.key === 'Enter' && e.target.tagName !== 'INPUT') {
        e.preventDefault();
        paste(selected, e.metaKey);
      }
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'p' && selected) {
        e.preventDefault();
        togglePin(selected.id);
      }
      if (e.key === 'Escape' && screen === 'settings') setScreen('panel');
    }
    window.addEventListener('keydown', key);
    return () => window.removeEventListener('keydown', key);
  }, [screen, filtered, selected]);
  const demoReset = /*#__PURE__*/React.createElement("button", {
    className: "theme-button",
    onClick: () => {
      setClips(sampleClips);
      setQuery('');
      setCategory('all');
      setSelectedId(1);
      showToast('演示数据已恢复');
    }
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "refresh",
    size: 14
  }), "\u91CD\u7F6E\u6F14\u793A");
  return /*#__PURE__*/React.createElement("div", {
    className: 'page' + (dark ? ' dark' : '')
  }, /*#__PURE__*/React.createElement("div", {
    className: "intro"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("div", {
    className: "eyebrow"
  }, "ForgeClip / \u89C6\u89C9\u4E0E\u4EA4\u4E92\u63D0\u6848"), /*#__PURE__*/React.createElement("h1", null, "\u8BA9\u6BCF\u6B21\u590D\u5236\u90FD\u627E\u5F97\u56DE\u3001\u7528\u5F97\u4E0A"), /*#__PURE__*/React.createElement("p", null, "\u57FA\u4E8E\u73B0\u6709\u6E90\u7801\u529F\u80FD\u91CD\u7EC4\u4FE1\u606F\u5C42\u7EA7\u3002\u4E0B\u65B9\u662F\u53EF\u70B9\u51FB\u7684\u754C\u9762\u8BBE\u8BA1\u7A3F\uFF0C\u5185\u5BB9\u5747\u4E3A\u6F14\u793A\u6570\u636E\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "intro-actions"
  }, /*#__PURE__*/React.createElement("div", {
    className: "page-tabs"
  }, /*#__PURE__*/React.createElement("button", {
    className: 'page-tab' + (screen === 'panel' ? ' active' : ''),
    onClick: () => setScreen('panel')
  }, "\u5386\u53F2\u9762\u677F"), /*#__PURE__*/React.createElement("button", {
    className: 'page-tab' + (screen === 'menu' ? ' active' : ''),
    onClick: () => setScreen('menu')
  }, "\u83DC\u5355\u680F"), /*#__PURE__*/React.createElement("button", {
    className: 'page-tab' + (screen === 'settings' ? ' active' : ''),
    onClick: () => setScreen('settings')
  }, "\u8BBE\u7F6E")), /*#__PURE__*/React.createElement("button", {
    className: "theme-button",
    onClick: () => setDark(!dark)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: dark ? 'sun' : 'moon',
    size: 14
  }), dark ? '浅色' : '深色'), demoReset)), /*#__PURE__*/React.createElement("div", {
    className: "stage"
  }, screen === 'panel' ? /*#__PURE__*/React.createElement("div", {
    className: "window panel",
    "data-screen-label": "\u5386\u53F2\u9762\u677F"
  }, /*#__PURE__*/React.createElement(WindowBar, {
    title: "ForgeClip \xB7 \u5386\u53F2\u8BB0\u5F55",
    right: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("span", {
      className: 'dot' + (monitoring ? '' : ' off')
    }), monitoring ? '正在监听' : '已暂停')
  }), /*#__PURE__*/React.createElement("div", {
    className: "main-grid"
  }, /*#__PURE__*/React.createElement("aside", {
    className: "sidebar"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand-mark"
  }, "F"), /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "ForgeClip"), /*#__PURE__*/React.createElement("small", null, "\u672C\u5730\u526A\u8D34\u677F"))), /*#__PURE__*/React.createElement("div", {
    className: "side-caption"
  }, "\u8D44\u6599\u5E93"), categoryData.map(([id, label, icon]) => /*#__PURE__*/React.createElement("button", {
    key: id,
    className: 'nav-item' + (category === id ? ' active' : ''),
    onClick: () => setCategory(id)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: icon,
    size: 15
  }), label, /*#__PURE__*/React.createElement("span", {
    className: "nav-count"
  }, countCategory(clips, id)))), /*#__PURE__*/React.createElement("div", {
    className: "sidebar-bottom"
  }, /*#__PURE__*/React.createElement("div", {
    className: "separator"
  }), /*#__PURE__*/React.createElement("button", {
    className: "nav-item",
    onClick: () => {
      setScreen('settings');
      setSettingsTab('general');
    }
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "settings",
    size: 15
  }), "\u8BBE\u7F6E"), /*#__PURE__*/React.createElement("div", {
    className: "monitor-chip"
  }, /*#__PURE__*/React.createElement("span", {
    className: 'dot' + (monitoring ? '' : ' off')
  }), monitoring ? '剪贴板监听中' : '监听已暂停'))), /*#__PURE__*/React.createElement("div", {
    className: "list-column"
  }, /*#__PURE__*/React.createElement("div", {
    className: "list-head"
  }, /*#__PURE__*/React.createElement("div", {
    className: "list-title"
  }, /*#__PURE__*/React.createElement("h2", null, categoryData.find(x => x[0] === category)?.[1]), /*#__PURE__*/React.createElement("span", null, filtered.length, " \u6761\u8BB0\u5F55")), /*#__PURE__*/React.createElement(SearchField, {
    value: query,
    onChange: setQuery,
    inputRef: searchRef
  })), /*#__PURE__*/React.createElement("div", {
    className: "list-scroll"
  }, filtered.length ? /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "group-label"
  }, "\u6700\u8FD1\u8BB0\u5F55"), filtered.map(clip => /*#__PURE__*/React.createElement(ClipRow, {
    key: clip.id,
    clip: clip,
    active: selected?.id === clip.id,
    onSelect: () => setSelectedId(clip.id)
  }))) : /*#__PURE__*/React.createElement("div", {
    className: "empty"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "\u6CA1\u6709\u627E\u5230\u8BB0\u5F55"), /*#__PURE__*/React.createElement("br", null), "\u6362\u4E00\u4E2A\u5173\u952E\u8BCD\u6216\u5206\u7C7B\u8BD5\u8BD5"))), /*#__PURE__*/React.createElement("div", {
    className: "list-foot"
  }, /*#__PURE__*/React.createElement("span", null, "\u672C\u5730\u4FDD\u5B58 \xB7 \u5F53\u524D\u5C55\u793A ", filtered.length, " \u6761"), /*#__PURE__*/React.createElement("button", {
    onClick: () => showToast('此设计稿使用演示数据')
  }, "\u5173\u4E8E\u8BB0\u5F55"))), /*#__PURE__*/React.createElement("section", {
    className: "detail"
  }, selected ? /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "detail-head"
  }, /*#__PURE__*/React.createElement("div", {
    className: "detail-overline"
  }, /*#__PURE__*/React.createElement(Icon, {
    name: selected.type === 'image' ? 'image' : selected.type === 'url' ? 'link' : 'stack',
    size: 13
  }), typeNames[selected.type], " \xB7 \u8BE6\u7EC6\u5185\u5BB9"), /*#__PURE__*/React.createElement("h2", {
    className: "detail-title"
  }, selected.title), /*#__PURE__*/React.createElement("div", {
    className: "detail-meta"
  }, /*#__PURE__*/React.createElement("span", null, selected.source), /*#__PURE__*/React.createElement("span", null, "\xB7"), /*#__PURE__*/React.createElement("span", null, selected.time, "\u590D\u5236"), selected.pinned && /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("span", null, "\xB7"), /*#__PURE__*/React.createElement("span", {
    className: "pin"
  }, "\u5DF2\u7F6E\u9876")))), /*#__PURE__*/React.createElement("div", {
    className: "detail-body"
  }, /*#__PURE__*/React.createElement("div", {
    className: "preview-toolbar"
  }, /*#__PURE__*/React.createElement("span", null, "\u5185\u5BB9\u9884\u89C8"), /*#__PURE__*/React.createElement("span", null, selected.type === 'image' ? 'PNG / 1440 × 900' : `${selected.content.length} 个字符`)), /*#__PURE__*/React.createElement("div", {
    className: 'preview-box ' + (selected.type === 'image' ? 'image' : selected.type === 'text' || selected.type === 'prompt' ? 'text' : '')
  }, selected.type === 'image' ? /*#__PURE__*/React.createElement(SampleImage, null) : selected.content), /*#__PURE__*/React.createElement("div", {
    className: "info-grid"
  }, /*#__PURE__*/React.createElement("div", {
    className: "info"
  }, /*#__PURE__*/React.createElement("span", null, "\u590D\u5236\u6B21\u6570"), /*#__PURE__*/React.createElement("strong", null, selected.copies)), /*#__PURE__*/React.createElement("div", {
    className: "info"
  }, /*#__PURE__*/React.createElement("span", null, "\u7C98\u8D34\u6B21\u6570"), /*#__PURE__*/React.createElement("strong", null, selected.pastes)), /*#__PURE__*/React.createElement("div", {
    className: "info"
  }, /*#__PURE__*/React.createElement("span", null, "\u6765\u6E90\u5E94\u7528"), /*#__PURE__*/React.createElement("strong", null, selected.source)))), /*#__PURE__*/React.createElement("div", {
    className: "detail-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "btn ghost",
    onClick: () => togglePin(selected.id)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "pin",
    size: 14
  }), selected.pinned ? '取消置顶' : '置顶'), /*#__PURE__*/React.createElement("span", {
    className: "grow"
  }), selected.type !== 'image' && /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => paste(selected, true)
  }, "\u7EAF\u6587\u672C\u7C98\u8D34"), /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => copy(selected)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "copy",
    size: 14
  }), "\u590D\u5236"), /*#__PURE__*/React.createElement("button", {
    className: "btn primary",
    onClick: () => paste(selected)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "paste",
    size: 14
  }), "\u7C98\u8D34"))) : /*#__PURE__*/React.createElement("div", {
    className: "empty"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "\u9009\u62E9\u4E00\u6761\u8BB0\u5F55"), /*#__PURE__*/React.createElement("br", null), "\u67E5\u770B\u5B8C\u6574\u5185\u5BB9\u5E76\u6267\u884C\u64CD\u4F5C")))), /*#__PURE__*/React.createElement("div", {
    className: "kbd-row"
  }, /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u2191"), /*#__PURE__*/React.createElement("kbd", null, "\u2193"), "\u9009\u62E9\u8BB0\u5F55"), /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u21B5"), "\u7C98\u8D34"), /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u2318"), /*#__PURE__*/React.createElement("kbd", null, "\u21B5"), "\u7EAF\u6587\u672C"), /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u2318"), /*#__PURE__*/React.createElement("kbd", null, "P"), "\u7F6E\u9876"), /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u2318"), /*#__PURE__*/React.createElement("kbd", null, "F"), "\u641C\u7D22"))) : null, screen === 'menu' ? /*#__PURE__*/React.createElement("div", {
    className: "menu-stage",
    "data-screen-label": "\u83DC\u5355\u680F"
  }, /*#__PURE__*/React.createElement("div", {
    className: "menubar"
  }, /*#__PURE__*/React.createElement("div", {
    className: "menu-header"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand-mark"
  }, "F"), /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "ForgeClip"), /*#__PURE__*/React.createElement("small", null, "\u5FEB\u901F\u53D6\u7528\u6700\u8FD1\u5185\u5BB9"))), /*#__PURE__*/React.createElement("div", {
    className: "menu-footer-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: "\u6253\u5F00\u5386\u53F2\u9762\u677F",
    onClick: () => setScreen('panel')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "stack",
    size: 17
  })), /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: "\u8BBE\u7F6E",
    onClick: () => setScreen('settings')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "settings",
    size: 17
  })))), /*#__PURE__*/React.createElement("div", {
    style: {
      padding: '12px 16px',
      borderBottom: '1px solid var(--line)'
    }
  }, /*#__PURE__*/React.createElement(SearchField, {
    value: query,
    onChange: setQuery,
    inputRef: searchRef,
    placeholder: "\u5FEB\u901F\u641C\u7D22\u5386\u53F2\u8BB0\u5F55"
  })), /*#__PURE__*/React.createElement("div", {
    className: "menu-scroll"
  }, filtered.slice(0, 5).map(clip => /*#__PURE__*/React.createElement(ClipRow, {
    key: clip.id,
    clip: clip,
    active: selected?.id === clip.id,
    onSelect: () => {
      setSelectedId(clip.id);
      showToast('已选择：' + clip.title);
    }
  })), !filtered.length && /*#__PURE__*/React.createElement("div", {
    className: "empty"
  }, /*#__PURE__*/React.createElement("strong", null, "\u6CA1\u6709\u5339\u914D\u7684\u5185\u5BB9"))), /*#__PURE__*/React.createElement("div", {
    className: "menu-footer"
  }, /*#__PURE__*/React.createElement("div", {
    className: "menu-footer-line"
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 7
    }
  }, /*#__PURE__*/React.createElement("span", {
    className: 'dot' + (monitoring ? '' : ' off')
  }), monitoring ? '剪贴板监听中' : '剪贴板监听已暂停'), /*#__PURE__*/React.createElement("div", {
    className: "menu-footer-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: monitoring ? '暂停监听' : '开始监听',
    onClick: () => setMonitoring(!monitoring)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: monitoring ? 'pause' : 'play',
    size: 16
  })), /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: "\u6253\u5F00\u5386\u53F2\u9762\u677F",
    onClick: () => setScreen('panel')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "arrow",
    size: 16
  })))), /*#__PURE__*/React.createElement("div", {
    className: "menu-footer-note"
  }, "\u2318\u21E7V \u6253\u5F00\u5B8C\u6574\u9762\u677F \xB7 \u8BB0\u5F55\u4EC5\u4FDD\u5B58\u5728\u672C\u673A")))) : null, screen === 'settings' ? /*#__PURE__*/React.createElement("div", {
    className: "window settings",
    "data-screen-label": "\u8BBE\u7F6E"
  }, /*#__PURE__*/React.createElement(WindowBar, {
    title: "ForgeClip \xB7 \u8BBE\u7F6E"
  }), /*#__PURE__*/React.createElement("div", {
    className: "settings-grid"
  }, /*#__PURE__*/React.createElement("aside", {
    className: "settings-nav"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand-mark"
  }, "F"), /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "ForgeClip"), /*#__PURE__*/React.createElement("small", null, "\u504F\u597D\u8BBE\u7F6E"))), /*#__PURE__*/React.createElement("div", {
    className: "side-caption"
  }, "\u8BBE\u7F6E\u5206\u7C7B"), [['general', '通用', 'settings'], ['privacy', '隐私保护', 'shield'], ['developer', '开发者', 'terminal']].map(([id, label, icon]) => /*#__PURE__*/React.createElement("button", {
    className: 'nav-item' + (settingsTab === id ? ' active' : ''),
    key: id,
    onClick: () => setSettingsTab(id)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: icon,
    size: 15
  }), label)), /*#__PURE__*/React.createElement("div", {
    className: "sidebar-bottom"
  }, /*#__PURE__*/React.createElement("div", {
    className: "separator"
  }), /*#__PURE__*/React.createElement("button", {
    className: "nav-item",
    onClick: () => setScreen('panel')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "chevron",
    size: 15
  }), "\u8FD4\u56DE\u5386\u53F2\u9762\u677F"))), /*#__PURE__*/React.createElement("div", {
    className: "settings-main"
  }, /*#__PURE__*/React.createElement("div", {
    className: "settings-head"
  }, /*#__PURE__*/React.createElement("h2", null, settingsTab === 'general' ? '通用' : settingsTab === 'privacy' ? '隐私保护' : '开发者'), /*#__PURE__*/React.createElement("p", null, settingsTab === 'general' ? '调整记录范围和日常操作习惯。' : settingsTab === 'privacy' ? '决定哪些内容可以进入本地历史记录。' : '通过同一份本地历史数据使用命令行。')), /*#__PURE__*/React.createElement("div", {
    className: "settings-content"
  }, settingsTab === 'general' ? /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u5386\u53F2\u8BB0\u5F55"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u5386\u53F2\u8BB0\u5F55\u4E0A\u9650"), /*#__PURE__*/React.createElement("span", null, "\u8D85\u51FA\u4E0A\u9650\u65F6\u81EA\u52A8\u6E05\u7406\u6700\u65E9\u7684\u975E\u7F6E\u9876\u8BB0\u5F55\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "setting-control"
  }, /*#__PURE__*/React.createElement("input", {
    type: "number",
    min: "1",
    value: settings.maxHistory,
    onChange: e => updateSetting('maxHistory', e.target.value)
  }), /*#__PURE__*/React.createElement("label", null, "\u6761"))), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u5355\u6761\u6587\u672C\u6700\u5927\u957F\u5EA6"), /*#__PURE__*/React.createElement("span", null, "\u8D85\u8FC7\u6B64\u957F\u5EA6\u7684\u6587\u672C\u4E0D\u4F1A\u8FDB\u5165\u5386\u53F2\u8BB0\u5F55\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "setting-control"
  }, /*#__PURE__*/React.createElement("input", {
    type: "number",
    min: "1",
    value: settings.maxLength,
    onChange: e => updateSetting('maxLength', e.target.value)
  }), /*#__PURE__*/React.createElement("label", null, "\u5B57\u7B26")))), /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u64CD\u4F5C"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u6253\u5F00\u5386\u53F2\u9762\u677F\u7684\u5FEB\u6377\u952E"), /*#__PURE__*/React.createElement("span", null, "\u5F53\u524D\u901A\u8FC7\u7CFB\u7EDF\u5FEB\u6377\u952E\u5F55\u5236\u5668\u8BBE\u7F6E\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "setting-control"
  }, /*#__PURE__*/React.createElement("span", {
    className: "key",
    style: {
      fontSize: 12,
      padding: '6px 10px'
    }
  }, "\u2318 \u21E7 V"))), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u9009\u62E9\u540E\u81EA\u52A8\u7C98\u8D34"), /*#__PURE__*/React.createElement("span", null, "\u5F53\u524D\u7248\u672C\u4FDD\u5B58\u6B64\u504F\u597D\uFF0C\u4F46\u7C98\u8D34\u6309\u94AE\u4ECD\u6309\u663E\u5F0F\u64CD\u4F5C\u6267\u884C\u3002")), /*#__PURE__*/React.createElement("button", {
    className: 'toggle' + (settings.autoPaste ? ' on' : ''),
    onClick: () => updateSetting('autoPaste', !settings.autoPaste),
    "aria-label": "\u9009\u62E9\u540E\u81EA\u52A8\u7C98\u8D34"
  })), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u663E\u793A\u6765\u6E90\u5E94\u7528"), /*#__PURE__*/React.createElement("span", null, "\u5F53\u524D\u7248\u672C\u4FDD\u5B58\u6B64\u504F\u597D\uFF1B\u8BB0\u5F55\u5217\u8868\u4ECD\u663E\u793A\u6765\u6E90\u3002")), /*#__PURE__*/React.createElement("button", {
    className: 'toggle' + (settings.showSource ? ' on' : ''),
    onClick: () => updateSetting('showSource', !settings.showSource),
    "aria-label": "\u663E\u793A\u6765\u6E90\u5E94\u7528"
  })))) : settingsTab === 'privacy' ? /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u654F\u611F\u5185\u5BB9"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u542F\u7528\u654F\u611F\u5173\u952E\u8BCD\u68C0\u6D4B"), /*#__PURE__*/React.createElement("span", null, "\u5BF9\u5BC6\u7801\u3001\u4EE4\u724C\u548C\u79C1\u94A5\u76F8\u5173\u6587\u672C\u6267\u884C\u672C\u5730\u68C0\u6D4B\u3002")), /*#__PURE__*/React.createElement("button", {
    className: 'toggle' + (settings.detectSensitive ? ' on' : ''),
    onClick: () => updateSetting('detectSensitive', !settings.detectSensitive),
    "aria-label": "\u542F\u7528\u654F\u611F\u5173\u952E\u8BCD\u68C0\u6D4B"
  })), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u4ECD\u7136\u4FDD\u5B58\u547D\u4E2D\u7684\u5185\u5BB9"), /*#__PURE__*/React.createElement("span", null, "\u9ED8\u8BA4\u5173\u95ED\uFF1B\u5F00\u542F\u540E\u5339\u914D\u5185\u5BB9\u4F1A\u8FDB\u5165\u672C\u5730\u5386\u53F2\u3002")), /*#__PURE__*/React.createElement("button", {
    className: 'toggle' + (settings.recordSensitive ? ' on' : ''),
    onClick: () => updateSetting('recordSensitive', !settings.recordSensitive),
    "aria-label": "\u4FDD\u5B58\u654F\u611F\u5185\u5BB9"
  }))), /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u6392\u9664\u5E94\u7528"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "excluded-list"
  }, exclusions.map(id => /*#__PURE__*/React.createElement("span", {
    className: "exclude-pill",
    key: id
  }, id, /*#__PURE__*/React.createElement("button", {
    title: "\u79FB\u9664",
    onClick: () => setExclusions(xs => xs.filter(x => x !== id))
  }, "\xD7")))), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u6DFB\u52A0\u5E94\u7528 Bundle ID"), /*#__PURE__*/React.createElement("span", null, "\u6765\u81EA\u8BE5\u5E94\u7528\u7684\u590D\u5236\u5185\u5BB9\u5C06\u88AB\u5FFD\u7565\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "setting-control"
  }, /*#__PURE__*/React.createElement("input", {
    className: "bundle",
    type: "text",
    value: newBundle,
    onChange: e => setNewBundle(e.target.value),
    placeholder: "com.example.app"
  }), /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: addExcluded
  }, "\u6DFB\u52A0")))), /*#__PURE__*/React.createElement("p", {
    className: "help-note"
  }, "\u9ED8\u8BA4\u6392\u9664\u5E38\u89C1\u5BC6\u7801\u7BA1\u7406\u5668\u4E0E\u7CFB\u7EDF\u94A5\u5319\u4E32\u76F8\u5173\u5E94\u7528\u3002\u66F4\u6539\u8BBE\u7F6E\u540E\uFF0C\u5F53\u524D\u5B9E\u73B0\u4E2D\u7684\u90E8\u5206\u76D1\u542C\u53C2\u6570\u9700\u91CD\u542F\u5E94\u7528\u624D\u751F\u6548\u3002"), /*#__PURE__*/React.createElement("button", {
    className: "btn danger",
    onClick: () => setConfirmClear(true)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "trash",
    size: 14
  }), "\u6E05\u7A7A\u5168\u90E8\u5386\u53F2\u8BB0\u5F55")) : /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u547D\u4EE4\u884C"), /*#__PURE__*/React.createElement("p", {
    className: "help-note"
  }, "CLI \u4E0E macOS \u5E94\u7528\u5171\u7528\u672C\u5730 SQLite \u5386\u53F2\u5E93\u3002\u4EE5\u4E0B\u547D\u4EE4\u662F\u5F53\u524D\u5DF2\u5B9E\u73B0\u80FD\u529B\u3002"), /*#__PURE__*/React.createElement("div", {
    className: "cli-code"
  }, /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip recent --limit 10 --json", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip search \"swift\" --json", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip get <id> --raw", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip pin <id>", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip unpin <id>", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip delete <id>", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip clear --older-than 30d"), /*#__PURE__*/React.createElement("div", {
    className: "section-title",
    style: {
      marginTop: 25
    }
  }, "\u6570\u636E\u4F4D\u7F6E"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u672C\u5730\u5386\u53F2\u5E93"), /*#__PURE__*/React.createElement("span", null, "\u4F4D\u4E8E\u7528\u6237\u7684 Application Support / ForgeClip \u76EE\u5F55\u3002")), /*#__PURE__*/React.createElement(Icon, {
    name: "stack",
    size: 16
  })), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u56FE\u7247\u8D44\u6E90"), /*#__PURE__*/React.createElement("span", null, "\u56FE\u7247\u6587\u4EF6\u4FDD\u5B58\u5728\u540C\u4E00\u5E94\u7528\u6570\u636E\u76EE\u5F55\u4E2D\u3002")), /*#__PURE__*/React.createElement(Icon, {
    name: "image",
    size: 16
  }))))), /*#__PURE__*/React.createElement("div", {
    className: "settings-foot"
  }, /*#__PURE__*/React.createElement("span", null, "\u6F14\u793A\u8BBE\u7F6E\u4E0D\u4F1A\u5199\u5165\u5B9E\u9645\u5E94\u7528"), /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      gap: 8
    }
  }, /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => {
      setSettings(initialSettings);
      setExclusions(initialExclusions);
      showToast('已恢复演示设置');
    }
  }, "\u6062\u590D\u6F14\u793A"), /*#__PURE__*/React.createElement("button", {
    className: "btn primary",
    onClick: () => showToast('设置保存为交互演示')
  }, "\u4FDD\u5B58\u8BBE\u7F6E")))))) : null), /*#__PURE__*/React.createElement("div", {
    className: "design-note"
  }, /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("strong", null, "\u4EA4\u4E92\uFF1A"), "\u53EF\u5207\u6362\u9875\u9762\u4E0E\u660E\u6697\u4E3B\u9898\u3001\u641C\u7D22\u7B5B\u9009\u3001\u7F6E\u9876\u3001\u6682\u505C\u76D1\u542C\u3001\u8BBE\u7F6E\u548C\u6E05\u7A7A\u786E\u8BA4\u3002"), /*#__PURE__*/React.createElement("span", null, "\u6837\u4F8B\u5185\u5BB9\u5DF2\u8131\u654F \xB7 \u8BBE\u8BA1\u7A3F\u4E0D\u8FDE\u63A5\u771F\u5B9E\u526A\u8D34\u677F\u6570\u636E\u5E93")), toast && /*#__PURE__*/React.createElement("div", {
    className: "toast",
    role: "status"
  }, toast), confirmClear && /*#__PURE__*/React.createElement("div", {
    className: "confirm-backdrop"
  }, /*#__PURE__*/React.createElement("div", {
    className: "confirm",
    role: "dialog",
    "aria-modal": "true"
  }, /*#__PURE__*/React.createElement("h3", null, "\u6E05\u7A7A\u5168\u90E8\u5386\u53F2\u8BB0\u5F55\uFF1F"), /*#__PURE__*/React.createElement("p", null, "\u5728\u5B9E\u9645\u5E94\u7528\u4E2D\uFF0C\u6B64\u64CD\u4F5C\u4F1A\u5220\u9664\u6240\u6709\u5386\u53F2\u8BB0\u5F55\uFF0C\u5305\u62EC\u7F6E\u9876\u5185\u5BB9\uFF1B\u4E0D\u4F1A\u4FEE\u6539\u5F53\u524D\u7CFB\u7EDF\u526A\u8D34\u677F\u3002\u6B64\u5904\u53EA\u6E05\u7A7A\u6F14\u793A\u6570\u636E\u3002"), /*#__PURE__*/React.createElement("div", {
    className: "confirm-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => setConfirmClear(false)
  }, "\u53D6\u6D88"), /*#__PURE__*/React.createElement("button", {
    className: "btn primary",
    style: {
      background: 'var(--red)',
      borderColor: 'var(--red)'
    },
    onClick: () => {
      setClips([]);
      setConfirmClear(false);
      showToast('演示记录已清空');
    }
  }, "\u786E\u8BA4\u6E05\u7A7A")))));
}
ReactDOM.createRoot(document.getElementById('root')).render(/*#__PURE__*/React.createElement(App, null));
})(); } catch (e) { __ds_ns.__errors.push({ path: "app-v1.jsx", error: String((e && e.message) || e) }); }

// app.jsx
try { (() => {
const {
  useEffect,
  useMemo,
  useRef,
  useState
} = React;
const sampleClips = [{
  id: 1,
  type: 'code',
  title: '构建命令',
  preview: 'swift build --product forgeclip',
  content: 'swift build --product forgeclip\nswift test --filter ClipServiceTests',
  source: '终端',
  time: '刚刚',
  copies: 3,
  pastes: 1,
  pinned: false
}, {
  id: 2,
  type: 'image',
  title: '界面截图',
  preview: 'PNG 图片 · 1440 × 900 · 1.8 MB',
  content: '',
  source: '预览',
  time: '3 分钟前',
  copies: 1,
  pastes: 0,
  pinned: false
}, {
  id: 3,
  type: 'json',
  title: '构建配置',
  preview: '{"configuration":"debug","platform":"macOS"}',
  content: '{\n  "configuration": "debug",\n  "platform": "macOS",\n  "target": "ForgeClipApp"\n}',
  source: 'VS Code',
  time: '12 分钟前',
  copies: 2,
  pastes: 3,
  pinned: true
}, {
  id: 4,
  type: 'url',
  title: 'Swift 官方文档',
  preview: 'https://www.swift.org/documentation/',
  content: 'https://www.swift.org/documentation/',
  source: 'Safari',
  time: '25 分钟前',
  copies: 1,
  pastes: 1,
  pinned: false
}, {
  id: 5,
  type: 'text',
  title: '本周待办',
  preview: '完成历史面板的键盘操作与图片预览。',
  content: '完成历史面板的键盘操作与图片预览。\n核对搜索与筛选的结果数量。\n整理 CLI 使用说明。',
  source: '备忘录',
  time: '1 小时前',
  copies: 1,
  pastes: 0,
  pinned: false
}, {
  id: 6,
  type: 'shell',
  title: '查看最近记录',
  preview: 'forgeclip recent --limit 10 --json',
  content: 'forgeclip recent --limit 10 --json',
  source: '终端',
  time: '昨天',
  copies: 4,
  pastes: 2,
  pinned: true
}, {
  id: 7,
  type: 'prompt',
  title: '代码审查提示词',
  preview: '请根据变更说明检查边界条件和可维护性。',
  content: '请根据变更说明检查边界条件和可维护性。\n列出具体文件与行号，并说明影响。',
  source: '编辑器',
  time: '昨天',
  copies: 5,
  pastes: 6,
  pinned: false
}, {
  id: 8,
  type: 'log',
  title: '测试摘要',
  preview: 'Test Suite passed · 18 tests executed',
  content: 'Test Suite passed\n18 tests executed\n0 failures',
  source: '终端',
  time: '2 天前',
  copies: 1,
  pastes: 0,
  pinned: false
}];
const typeNames = {
  code: '代码',
  image: '图片',
  json: 'JSON',
  url: '链接',
  text: '文本',
  shell: '命令',
  prompt: '提示词',
  log: '日志'
};
const categoryData = [['all', '全部记录', 'stack'], ['pinned', '已置顶', 'pin'], ['code', '代码与命令', 'code'], ['url', '链接', 'link'], ['image', '图片', 'image'], ['text', '文字', 'text']];
const initialSettings = {
  maxHistory: 1000,
  maxLength: 20000,
  autoPaste: true,
  showSource: true,
  detectSensitive: true,
  recordSensitive: false
};
const initialExclusions = ['com.1password.1password', 'com.agilebits.onepassword7', 'com.bitwarden.desktop', 'org.keepassxc.keepassxc', 'com.apple.Passwords', 'com.apple.keychainaccess', 'com.apple.loginwindow'];
function Icon({
  name,
  size = 16,
  stroke = 1.8
}) {
  const paths = {
    stack: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("rect", {
      x: "5",
      y: "3",
      width: "14",
      height: "15",
      rx: "2"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M3 7v13a2 2 0 0 0 2 2h12"
    })),
    pin: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "m9 3 6 0-.7 6 2.7 3v1H7v-1l2.7-3L9 3Z"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M12 13v8"
    })),
    code: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "m8 6-5 6 5 6M16 6l5 6-5 6M14 4l-4 16"
    })),
    link: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M10 13a5 5 0 0 0 7.1 0l2.1-2.1a5 5 0 0 0-7.1-7.1L10.7 5"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M14 11a5 5 0 0 0-7.1 0l-2.1 2.1a5 5 0 0 0 7.1 7.1l1.4-1.4"
    })),
    image: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("rect", {
      x: "3",
      y: "3",
      width: "18",
      height: "18",
      rx: "3"
    }), /*#__PURE__*/React.createElement("circle", {
      cx: "8.5",
      cy: "8.5",
      r: "1.5"
    }), /*#__PURE__*/React.createElement("path", {
      d: "m3 17 5-5 4 4 3-3 6 6"
    })),
    text: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M4 6h16M4 11h16M4 16h11"
    })),
    search: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("circle", {
      cx: "10.5",
      cy: "10.5",
      r: "6.5"
    }), /*#__PURE__*/React.createElement("path", {
      d: "m16 16 5 5"
    })),
    settings: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("circle", {
      cx: "12",
      cy: "12",
      r: "3"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M19.4 15a1.7 1.7 0 0 0 .34 1.88l.05.05-2.85 2.85-.05-.05A1.7 1.7 0 0 0 15 19.4a1.7 1.7 0 0 0-1.5 1.7V22h-4v-.9A1.7 1.7 0 0 0 8 19.4a1.7 1.7 0 0 0-1.89.34l-.05.05-2.85-2.85.05-.05A1.7 1.7 0 0 0 3.6 15a1.7 1.7 0 0 0-1.7-1.5H1v-4h.9A1.7 1.7 0 0 0 3.6 8a1.7 1.7 0 0 0-.34-1.89l-.05-.05 2.85-2.85.05.05A1.7 1.7 0 0 0 8 3.6 1.7 1.7 0 0 0 9.5 1.9V1h4v.9A1.7 1.7 0 0 0 15 3.6a1.7 1.7 0 0 0 1.89-.34l.05-.05 2.85 2.85-.05.05A1.7 1.7 0 0 0 19.4 8a1.7 1.7 0 0 0 1.7 1.5h.9v4h-.9a1.7 1.7 0 0 0-1.7 1.5Z",
      transform: "translate(1 1) scale(.91)"
    })),
    shield: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M12 2 20 5v6c0 5-3.3 8.6-8 11-4.7-2.4-8-6-8-11V5l8-3Z"
    }), /*#__PURE__*/React.createElement("path", {
      d: "m9 12 2 2 4-4"
    })),
    terminal: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("rect", {
      x: "2",
      y: "3",
      width: "20",
      height: "18",
      rx: "2"
    }), /*#__PURE__*/React.createElement("path", {
      d: "m6 8 3 3-3 3M11 15h6"
    })),
    copy: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("rect", {
      x: "8",
      y: "8",
      width: "12",
      height: "13",
      rx: "2"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M16 8V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v10a2 2 0 0 0 2 2h3"
    })),
    paste: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M9 4h6l1 2h3v15H5V6h3l1-2Z"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M9 4a2 2 0 0 1 2-2h2a2 2 0 0 1 2 2M8 12h8M8 16h5"
    })),
    pause: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M7 4v16M17 4v16"
    })),
    play: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "m8 4 11 8-11 8V4Z"
    })),
    chevron: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "m9 18 6-6-6-6"
    })),
    sun: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("circle", {
      cx: "12",
      cy: "12",
      r: "4"
    }), /*#__PURE__*/React.createElement("path", {
      d: "M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"
    })),
    moon: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M20 15.4A8.5 8.5 0 0 1 8.6 4 8.5 8.5 0 1 0 20 15.4Z"
    })),
    close: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M5 5 19 19M19 5 5 19"
    })),
    trash: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14M10 11v6M14 11v6"
    })),
    more: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("circle", {
      cx: "5",
      cy: "12",
      r: "1"
    }), /*#__PURE__*/React.createElement("circle", {
      cx: "12",
      cy: "12",
      r: "1"
    }), /*#__PURE__*/React.createElement("circle", {
      cx: "19",
      cy: "12",
      r: "1"
    })),
    refresh: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M20 11a8 8 0 0 0-14-5L4 8M4 3v5h5M4 13a8 8 0 0 0 14 5l2-2M20 21v-5h-5"
    })),
    arrow: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M12 3v15M6 12l6 6 6-6M4 21h16"
    })),
    power: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("path", {
      d: "M12 2v10M5.6 5.6a9 9 0 1 0 12.8 0"
    }))
  };
  return /*#__PURE__*/React.createElement("svg", {
    width: size,
    height: size,
    viewBox: "0 0 24 24",
    fill: "none",
    stroke: "currentColor",
    strokeWidth: stroke,
    strokeLinecap: "round",
    strokeLinejoin: "round",
    "aria-hidden": "true"
  }, paths[name] || paths.text);
}
function WindowBar({
  title,
  right
}) {
  return /*#__PURE__*/React.createElement("div", {
    className: "titlebar"
  }, /*#__PURE__*/React.createElement("div", {
    className: "lights"
  }, /*#__PURE__*/React.createElement("i", {
    className: "light red"
  }), /*#__PURE__*/React.createElement("i", {
    className: "light yellow"
  }), /*#__PURE__*/React.createElement("i", {
    className: "light green"
  })), /*#__PURE__*/React.createElement("div", {
    className: "window-title"
  }, title), /*#__PURE__*/React.createElement("div", {
    className: "titlebar-right"
  }, right));
}
function countCategory(clips, key) {
  if (key === 'all') return clips.length;
  if (key === 'pinned') return clips.filter(x => x.pinned).length;
  if (key === 'code') return clips.filter(x => ['code', 'json', 'shell', 'log'].includes(x.type)).length;
  if (key === 'text') return clips.filter(x => ['text', 'prompt'].includes(x.type)).length;
  return clips.filter(x => x.type === key).length;
}
function matchesCategory(clip, key) {
  if (key === 'all') return true;
  if (key === 'pinned') return clip.pinned;
  if (key === 'code') return ['code', 'json', 'shell', 'log'].includes(clip.type);
  if (key === 'text') return ['text', 'prompt'].includes(clip.type);
  return clip.type === key;
}
function ClipRow({
  clip,
  active,
  onSelect
}) {
  let icon = clip.type === 'image' ? 'image' : clip.type === 'url' ? 'link' : ['code', 'json', 'shell', 'log'].includes(clip.type) ? 'code' : 'text';
  return /*#__PURE__*/React.createElement("button", {
    className: 'clip-row' + (active ? ' active' : ''),
    onClick: onSelect
  }, /*#__PURE__*/React.createElement("div", {
    className: "clip-row-top"
  }, /*#__PURE__*/React.createElement("span", {
    className: 'type-icon ' + clip.type
  }, /*#__PURE__*/React.createElement(Icon, {
    name: icon,
    size: 13
  })), /*#__PURE__*/React.createElement("span", {
    className: "clip-row-title"
  }, clip.title), clip.pinned && /*#__PURE__*/React.createElement("span", {
    className: "pin"
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "pin",
    size: 13
  }))), /*#__PURE__*/React.createElement("div", {
    className: "clip-row-preview"
  }, clip.preview), /*#__PURE__*/React.createElement("div", {
    className: "clip-row-meta"
  }, /*#__PURE__*/React.createElement("span", {
    className: 'type-label ' + clip.type
  }, typeNames[clip.type]), /*#__PURE__*/React.createElement("span", null, clip.source), /*#__PURE__*/React.createElement("span", {
    className: "spacer"
  }), /*#__PURE__*/React.createElement("span", null, clip.time)));
}
function SampleImage() {
  return /*#__PURE__*/React.createElement("svg", {
    viewBox: "0 0 640 270",
    preserveAspectRatio: "xMidYMid slice",
    role: "img",
    "aria-label": "\u793A\u610F\u56FE\u7247\u9884\u89C8"
  }, /*#__PURE__*/React.createElement("defs", null, /*#__PURE__*/React.createElement("linearGradient", {
    id: "sampleSky",
    x1: "0",
    y1: "0",
    x2: "1",
    y2: "1"
  }, /*#__PURE__*/React.createElement("stop", {
    stopColor: "#c7dcf3"
  }), /*#__PURE__*/React.createElement("stop", {
    offset: "1",
    stopColor: "#e8eff7"
  })), /*#__PURE__*/React.createElement("linearGradient", {
    id: "sampleHill",
    x1: "0",
    y1: "0",
    x2: "1",
    y2: "0"
  }, /*#__PURE__*/React.createElement("stop", {
    stopColor: "#688cb2"
  }), /*#__PURE__*/React.createElement("stop", {
    offset: "1",
    stopColor: "#abc2d5"
  }))), /*#__PURE__*/React.createElement("rect", {
    width: "640",
    height: "270",
    fill: "url(#sampleSky)"
  }), /*#__PURE__*/React.createElement("circle", {
    cx: "478",
    cy: "70",
    r: "34",
    fill: "#fff8e7",
    opacity: ".85"
  }), /*#__PURE__*/React.createElement("path", {
    d: "M0 203 106 110 189 178 318 55 449 184 527 115 640 207V270H0Z",
    fill: "#adc3d8"
  }), /*#__PURE__*/React.createElement("path", {
    d: "M0 241 141 171 234 230 360 130 480 225 554 174 640 231V270H0Z",
    fill: "url(#sampleHill)"
  }), /*#__PURE__*/React.createElement("path", {
    d: "M0 249c110-20 208-17 305 0 118 19 230 3 335-15v36H0Z",
    fill: "#476d91",
    opacity: ".65"
  }));
}
function SearchField({
  value,
  onChange,
  inputRef,
  placeholder = '搜索内容、类型或来源应用'
}) {
  return /*#__PURE__*/React.createElement("div", {
    className: "search"
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "search",
    size: 15
  }), /*#__PURE__*/React.createElement("input", {
    ref: inputRef,
    value: value,
    onChange: e => onChange(e.target.value),
    placeholder: placeholder
  }), value ? /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    style: {
      width: 17,
      height: 17
    },
    onClick: () => onChange(''),
    "aria-label": "\u6E05\u9664\u641C\u7D22"
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "close",
    size: 12
  })) : /*#__PURE__*/React.createElement("span", {
    className: "key"
  }, "\u2318 F"));
}
function App() {
  const [screen, setScreen] = useState('panel'),
    [dark, setDark] = useState(false),
    [clips, setClips] = useState(sampleClips),
    [category, setCategory] = useState('all'),
    [query, setQuery] = useState(''),
    [selectedId, setSelectedId] = useState(1),
    [monitoring, setMonitoring] = useState(true),
    [settingsTab, setSettingsTab] = useState('general'),
    [settings, setSettings] = useState(initialSettings),
    [exclusions, setExclusions] = useState(initialExclusions),
    [newBundle, setNewBundle] = useState(''),
    [confirmClear, setConfirmClear] = useState(false),
    [confirmDeleteId, setConfirmDeleteId] = useState(null),
    [toast, setToast] = useState('');
  const searchRef = useRef(null);
  const toastTimer = useRef(null);
  const sorted = useMemo(() => [...clips].sort((a, b) => Number(b.pinned) - Number(a.pinned)), [clips]);
  const filtered = useMemo(() => sorted.filter(c => matchesCategory(c, category) && (!query.trim() || `${c.title} ${c.preview} ${c.content} ${c.source} ${typeNames[c.type]}`.toLowerCase().includes(query.trim().toLowerCase()))), [sorted, category, query]);
  const selected = filtered.find(c => c.id === selectedId) || filtered[0] || null;
  function showToast(message) {
    setToast(message);
    clearTimeout(toastTimer.current);
    toastTimer.current = setTimeout(() => setToast(''), 2600);
  }
  function togglePin(id) {
    setClips(current => current.map(c => c.id === id ? {
      ...c,
      pinned: !c.pinned
    } : c));
    showToast('置顶状态已更新（演示）');
  }
  function copy(clip) {
    if (!clip) return;
    if (clip.type !== 'image' && navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(clip.content).catch(() => {});
    }
    showToast(clip.type === 'image' ? '图片复制为交互演示' : '已复制到剪贴板');
  }
  function paste(clip, plain = false) {
    if (!clip) return;
    showToast(plain ? '纯文本粘贴为交互演示' : '粘贴为交互演示');
  }
  function updateSetting(key, value) {
    setSettings(s => ({
      ...s,
      [key]: value
    }));
  }
  function addExcluded() {
    const id = newBundle.trim().toLowerCase();
    if (!id) {
      showToast('请输入 Bundle ID');
      return;
    }
    if (exclusions.includes(id)) {
      showToast('该应用已在排除列表');
      return;
    }
    setExclusions(xs => [...xs, id]);
    setNewBundle('');
    showToast('已添加到演示排除列表');
  }
  useEffect(() => {
    function key(e) {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'f') {
        e.preventDefault();
        if (screen === 'settings') setScreen('panel');
        setTimeout(() => searchRef.current?.focus(), 0);
      }
      if (screen !== 'settings' && e.key === 'ArrowDown') {
        e.preventDefault();
        let i = filtered.findIndex(c => c.id === selected?.id);
        setSelectedId(filtered[Math.min(i + 1, filtered.length - 1)]?.id);
      }
      if (screen !== 'settings' && e.key === 'ArrowUp') {
        e.preventDefault();
        let i = filtered.findIndex(c => c.id === selected?.id);
        setSelectedId(filtered[Math.max(i - 1, 0)]?.id);
      }
      if (screen !== 'settings' && e.key === 'Enter' && e.target.tagName !== 'INPUT') {
        e.preventDefault();
        paste(selected, e.metaKey);
      }
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'p' && selected) {
        e.preventDefault();
        togglePin(selected.id);
      }
      if (e.key === 'Escape' && screen === 'settings') setScreen('panel');
    }
    window.addEventListener('keydown', key);
    return () => window.removeEventListener('keydown', key);
  }, [screen, filtered, selected]);
  const demoReset = /*#__PURE__*/React.createElement("button", {
    className: "theme-button",
    onClick: () => {
      setClips(sampleClips);
      setQuery('');
      setCategory('all');
      setSelectedId(1);
      showToast('演示数据已恢复');
    }
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "refresh",
    size: 14
  }), "\u91CD\u7F6E\u6F14\u793A");
  return /*#__PURE__*/React.createElement("div", {
    className: 'page' + (dark ? ' dark' : '')
  }, /*#__PURE__*/React.createElement("div", {
    className: "intro"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("div", {
    className: "eyebrow"
  }, "ForgeClip / \u89C6\u89C9\u4E0E\u4EA4\u4E92\u63D0\u6848"), /*#__PURE__*/React.createElement("h1", null, "\u8BA9\u6BCF\u6B21\u590D\u5236\u90FD\u627E\u5F97\u56DE\u3001\u7528\u5F97\u4E0A"), /*#__PURE__*/React.createElement("p", null, "\u57FA\u4E8E\u73B0\u6709\u6E90\u7801\u529F\u80FD\u91CD\u7EC4\u4FE1\u606F\u5C42\u7EA7\u3002\u4E0B\u65B9\u662F\u53EF\u70B9\u51FB\u7684\u754C\u9762\u8BBE\u8BA1\u7A3F\uFF0C\u5185\u5BB9\u5747\u4E3A\u6F14\u793A\u6570\u636E\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "intro-actions"
  }, /*#__PURE__*/React.createElement("div", {
    className: "page-tabs"
  }, /*#__PURE__*/React.createElement("button", {
    className: 'page-tab' + (screen === 'panel' ? ' active' : ''),
    onClick: () => setScreen('panel')
  }, "\u5386\u53F2\u9762\u677F"), /*#__PURE__*/React.createElement("button", {
    className: 'page-tab' + (screen === 'menu' ? ' active' : ''),
    onClick: () => setScreen('menu')
  }, "\u83DC\u5355\u680F"), /*#__PURE__*/React.createElement("button", {
    className: 'page-tab' + (screen === 'settings' ? ' active' : ''),
    onClick: () => setScreen('settings')
  }, "\u8BBE\u7F6E")), /*#__PURE__*/React.createElement("button", {
    className: "theme-button",
    onClick: () => setDark(!dark)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: dark ? 'sun' : 'moon',
    size: 14
  }), dark ? '浅色' : '深色'), demoReset)), /*#__PURE__*/React.createElement("div", {
    className: "stage"
  }, screen === 'panel' ? /*#__PURE__*/React.createElement("div", {
    className: "window panel",
    "data-screen-label": "\u5386\u53F2\u9762\u677F"
  }, /*#__PURE__*/React.createElement(WindowBar, {
    title: "ForgeClip \xB7 \u5386\u53F2\u8BB0\u5F55",
    right: /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("span", {
      className: 'dot' + (monitoring ? '' : ' off')
    }), monitoring ? '正在监听' : '已暂停')
  }), /*#__PURE__*/React.createElement("div", {
    className: "main-grid"
  }, /*#__PURE__*/React.createElement("aside", {
    className: "sidebar"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "ForgeClip"), /*#__PURE__*/React.createElement("small", null, "\u672C\u5730\u526A\u8D34\u677F"))), /*#__PURE__*/React.createElement("div", {
    className: "side-caption"
  }, "\u8D44\u6599\u5E93"), categoryData.map(([id, label, icon]) => /*#__PURE__*/React.createElement("button", {
    key: id,
    className: 'nav-item' + (category === id ? ' active' : ''),
    onClick: () => setCategory(id)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: icon,
    size: 15
  }), label, /*#__PURE__*/React.createElement("span", {
    className: "nav-count"
  }, countCategory(clips, id)))), /*#__PURE__*/React.createElement("div", {
    className: "sidebar-bottom"
  }, /*#__PURE__*/React.createElement("div", {
    className: "separator"
  }), /*#__PURE__*/React.createElement("button", {
    className: "nav-item",
    onClick: () => {
      setScreen('settings');
      setSettingsTab('general');
    }
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "settings",
    size: 15
  }), "\u8BBE\u7F6E"), /*#__PURE__*/React.createElement("div", {
    className: "monitor-chip"
  }, /*#__PURE__*/React.createElement("span", {
    className: 'dot' + (monitoring ? '' : ' off')
  }), monitoring ? '剪贴板监听中' : '监听已暂停'))), /*#__PURE__*/React.createElement("div", {
    className: "list-column"
  }, /*#__PURE__*/React.createElement("div", {
    className: "list-head"
  }, /*#__PURE__*/React.createElement("div", {
    className: "list-title"
  }, /*#__PURE__*/React.createElement("h2", null, categoryData.find(x => x[0] === category)?.[1]), /*#__PURE__*/React.createElement("span", null, filtered.length, " \u6761\u8BB0\u5F55")), /*#__PURE__*/React.createElement(SearchField, {
    value: query,
    onChange: setQuery,
    inputRef: searchRef
  })), /*#__PURE__*/React.createElement("div", {
    className: "list-scroll"
  }, filtered.length ? /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "group-label"
  }, "\u6700\u8FD1\u8BB0\u5F55"), filtered.map(clip => /*#__PURE__*/React.createElement(ClipRow, {
    key: clip.id,
    clip: clip,
    active: selected?.id === clip.id,
    onSelect: () => setSelectedId(clip.id)
  }))) : /*#__PURE__*/React.createElement("div", {
    className: "empty"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "\u6CA1\u6709\u627E\u5230\u8BB0\u5F55"), /*#__PURE__*/React.createElement("br", null), "\u6362\u4E00\u4E2A\u5173\u952E\u8BCD\u6216\u5206\u7C7B\u8BD5\u8BD5"))), /*#__PURE__*/React.createElement("div", {
    className: "list-foot"
  }, /*#__PURE__*/React.createElement("span", null, "\u672C\u5730\u4FDD\u5B58 \xB7 \u5F53\u524D\u5C55\u793A ", filtered.length, " \u6761"))), /*#__PURE__*/React.createElement("section", {
    className: "detail"
  }, selected ? /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "detail-head"
  }, /*#__PURE__*/React.createElement("div", {
    className: "detail-overline"
  }, /*#__PURE__*/React.createElement(Icon, {
    name: selected.type === 'image' ? 'image' : selected.type === 'url' ? 'link' : 'stack',
    size: 13
  }), typeNames[selected.type], " \xB7 \u8BE6\u7EC6\u5185\u5BB9"), /*#__PURE__*/React.createElement("h2", {
    className: "detail-title"
  }, selected.title), /*#__PURE__*/React.createElement("div", {
    className: "detail-meta"
  }, /*#__PURE__*/React.createElement("span", null, selected.source), /*#__PURE__*/React.createElement("span", null, "\xB7"), /*#__PURE__*/React.createElement("span", null, selected.time, "\u590D\u5236"), selected.pinned && /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("span", null, "\xB7"), /*#__PURE__*/React.createElement("span", {
    className: "pin"
  }, "\u5DF2\u7F6E\u9876")))), /*#__PURE__*/React.createElement("div", {
    className: "detail-body"
  }, /*#__PURE__*/React.createElement("div", {
    className: "preview-toolbar"
  }, /*#__PURE__*/React.createElement("span", null, "\u5185\u5BB9\u9884\u89C8"), /*#__PURE__*/React.createElement("span", null, selected.type === 'image' ? 'PNG / 1440 × 900' : `${selected.content.length} 个字符`)), /*#__PURE__*/React.createElement("div", {
    className: 'preview-box ' + (selected.type === 'image' ? 'image' : selected.type === 'text' || selected.type === 'prompt' ? 'text' : '')
  }, selected.type === 'image' ? /*#__PURE__*/React.createElement(SampleImage, null) : selected.content), /*#__PURE__*/React.createElement("div", {
    className: "info-grid"
  }, /*#__PURE__*/React.createElement("div", {
    className: "info"
  }, /*#__PURE__*/React.createElement("span", null, "\u590D\u5236\u6B21\u6570"), /*#__PURE__*/React.createElement("strong", null, selected.copies)), /*#__PURE__*/React.createElement("div", {
    className: "info"
  }, /*#__PURE__*/React.createElement("span", null, "\u7C98\u8D34\u6B21\u6570"), /*#__PURE__*/React.createElement("strong", null, selected.pastes)), /*#__PURE__*/React.createElement("div", {
    className: "info"
  }, /*#__PURE__*/React.createElement("span", null, "\u6765\u6E90\u5E94\u7528"), /*#__PURE__*/React.createElement("strong", null, selected.source)))), /*#__PURE__*/React.createElement("div", {
    className: "detail-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "btn ghost",
    onClick: () => togglePin(selected.id)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "pin",
    size: 14
  }), selected.pinned ? '取消置顶' : '置顶'), /*#__PURE__*/React.createElement("button", {
    className: "btn ghost danger",
    onClick: () => setConfirmDeleteId(selected.id)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "trash",
    size: 14
  }), "\u5220\u9664"), /*#__PURE__*/React.createElement("span", {
    className: "grow"
  }), selected.type !== 'image' && /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => paste(selected, true)
  }, "\u7EAF\u6587\u672C\u7C98\u8D34"), /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => copy(selected)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "copy",
    size: 14
  }), "\u590D\u5236"), /*#__PURE__*/React.createElement("button", {
    className: "btn primary",
    onClick: () => paste(selected)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "paste",
    size: 14
  }), "\u7C98\u8D34"))) : /*#__PURE__*/React.createElement("div", {
    className: "empty"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "\u9009\u62E9\u4E00\u6761\u8BB0\u5F55"), /*#__PURE__*/React.createElement("br", null), "\u67E5\u770B\u5B8C\u6574\u5185\u5BB9\u5E76\u6267\u884C\u64CD\u4F5C")))), /*#__PURE__*/React.createElement("div", {
    className: "kbd-row"
  }, /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u2191"), /*#__PURE__*/React.createElement("kbd", null, "\u2193"), "\u9009\u62E9\u8BB0\u5F55"), /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u21B5"), "\u7C98\u8D34"), /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u2318"), /*#__PURE__*/React.createElement("kbd", null, "\u21B5"), "\u7EAF\u6587\u672C"), /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u2318"), /*#__PURE__*/React.createElement("kbd", null, "P"), "\u7F6E\u9876"), /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("kbd", null, "\u2318"), /*#__PURE__*/React.createElement("kbd", null, "F"), "\u641C\u7D22"))) : null, screen === 'menu' ? /*#__PURE__*/React.createElement("div", {
    className: "menu-stage",
    "data-screen-label": "\u83DC\u5355\u680F"
  }, /*#__PURE__*/React.createElement("div", {
    className: "menubar"
  }, /*#__PURE__*/React.createElement("div", {
    className: "menu-header"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "ForgeClip"), /*#__PURE__*/React.createElement("small", null, "\u5FEB\u901F\u53D6\u7528\u6700\u8FD1\u5185\u5BB9"))), /*#__PURE__*/React.createElement("div", {
    className: "menu-footer-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: "\u5237\u65B0",
    onClick: () => showToast('列表已刷新（演示）')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "refresh",
    size: 17
  })), /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: "\u6253\u5F00\u5386\u53F2\u9762\u677F",
    onClick: () => setScreen('panel')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "stack",
    size: 17
  })), /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: "\u8BBE\u7F6E",
    onClick: () => setScreen('settings')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "settings",
    size: 17
  })))), /*#__PURE__*/React.createElement("div", {
    style: {
      padding: '12px 16px',
      borderBottom: '1px solid var(--line)'
    }
  }, /*#__PURE__*/React.createElement(SearchField, {
    value: query,
    onChange: setQuery,
    inputRef: searchRef,
    placeholder: "\u5FEB\u901F\u641C\u7D22\u5386\u53F2\u8BB0\u5F55"
  })), /*#__PURE__*/React.createElement("div", {
    className: "menu-scroll"
  }, filtered.slice(0, 5).map(clip => /*#__PURE__*/React.createElement(ClipRow, {
    key: clip.id,
    clip: clip,
    active: selected?.id === clip.id,
    onSelect: () => {
      setSelectedId(clip.id);
      showToast('已选择：' + clip.title);
    }
  })), !filtered.length && /*#__PURE__*/React.createElement("div", {
    className: "empty"
  }, /*#__PURE__*/React.createElement("strong", null, "\u6CA1\u6709\u5339\u914D\u7684\u5185\u5BB9"))), /*#__PURE__*/React.createElement("div", {
    className: "menu-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "btn ghost",
    disabled: !selected,
    onClick: () => selected && togglePin(selected.id)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "pin",
    size: 13
  }), "\u7F6E\u9876"), /*#__PURE__*/React.createElement("span", {
    className: "grow"
  }), /*#__PURE__*/React.createElement("button", {
    className: "btn",
    disabled: !selected,
    onClick: () => copy(selected)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "copy",
    size: 13
  }), "\u590D\u5236"), /*#__PURE__*/React.createElement("button", {
    className: "btn primary",
    disabled: !selected,
    onClick: () => paste(selected)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "paste",
    size: 13
  }), "\u7C98\u8D34")), /*#__PURE__*/React.createElement("div", {
    className: "menu-footer"
  }, /*#__PURE__*/React.createElement("div", {
    className: "menu-footer-line"
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 7
    }
  }, /*#__PURE__*/React.createElement("span", {
    className: 'dot' + (monitoring ? '' : ' off')
  }), monitoring ? '剪贴板监听中' : '剪贴板监听已暂停'), /*#__PURE__*/React.createElement("div", {
    className: "menu-footer-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: monitoring ? '暂停监听' : '开始监听',
    onClick: () => setMonitoring(!monitoring)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: monitoring ? 'pause' : 'play',
    size: 16
  })), /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: "\u6253\u5F00\u5386\u53F2\u9762\u677F",
    onClick: () => setScreen('panel')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "arrow",
    size: 16
  })), /*#__PURE__*/React.createElement("button", {
    className: "icon-button",
    title: "\u9000\u51FA ForgeClip",
    onClick: () => showToast('退出为交互演示')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "power",
    size: 16
  })))), /*#__PURE__*/React.createElement("div", {
    className: "menu-footer-note"
  }, "\u2318\u21E7V \u6253\u5F00\u5B8C\u6574\u9762\u677F \xB7 \u8BB0\u5F55\u4EC5\u4FDD\u5B58\u5728\u672C\u673A")))) : null, screen === 'settings' ? /*#__PURE__*/React.createElement("div", {
    className: "window settings",
    "data-screen-label": "\u8BBE\u7F6E"
  }, /*#__PURE__*/React.createElement(WindowBar, {
    title: "ForgeClip \xB7 \u8BBE\u7F6E"
  }), /*#__PURE__*/React.createElement("div", {
    className: "settings-grid"
  }, /*#__PURE__*/React.createElement("aside", {
    className: "settings-nav"
  }, /*#__PURE__*/React.createElement("div", {
    className: "brand"
  }, /*#__PURE__*/React.createElement("div", null, /*#__PURE__*/React.createElement("strong", null, "ForgeClip"), /*#__PURE__*/React.createElement("small", null, "\u504F\u597D\u8BBE\u7F6E"))), /*#__PURE__*/React.createElement("div", {
    className: "side-caption"
  }, "\u8BBE\u7F6E\u5206\u7C7B"), [['general', '通用', 'settings'], ['privacy', '隐私保护', 'shield'], ['developer', '开发者', 'terminal']].map(([id, label, icon]) => /*#__PURE__*/React.createElement("button", {
    className: 'nav-item' + (settingsTab === id ? ' active' : ''),
    key: id,
    onClick: () => setSettingsTab(id)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: icon,
    size: 15
  }), label)), /*#__PURE__*/React.createElement("div", {
    className: "sidebar-bottom"
  }, /*#__PURE__*/React.createElement("div", {
    className: "separator"
  }), /*#__PURE__*/React.createElement("button", {
    className: "nav-item",
    onClick: () => setScreen('panel')
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "chevron",
    size: 15
  }), "\u8FD4\u56DE\u5386\u53F2\u9762\u677F"))), /*#__PURE__*/React.createElement("div", {
    className: "settings-main"
  }, /*#__PURE__*/React.createElement("div", {
    className: "settings-head"
  }, /*#__PURE__*/React.createElement("h2", null, settingsTab === 'general' ? '通用' : settingsTab === 'privacy' ? '隐私保护' : '开发者'), /*#__PURE__*/React.createElement("p", null, settingsTab === 'general' ? '调整记录范围和日常操作习惯。' : settingsTab === 'privacy' ? '决定哪些内容可以进入本地历史记录。' : '通过同一份本地历史数据使用命令行。')), /*#__PURE__*/React.createElement("div", {
    className: "settings-content"
  }, settingsTab === 'general' ? /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u5386\u53F2\u8BB0\u5F55"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u5386\u53F2\u8BB0\u5F55\u4E0A\u9650"), /*#__PURE__*/React.createElement("span", null, "\u8D85\u51FA\u4E0A\u9650\u65F6\u81EA\u52A8\u6E05\u7406\u6700\u65E9\u7684\u975E\u7F6E\u9876\u8BB0\u5F55\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "setting-control"
  }, /*#__PURE__*/React.createElement("input", {
    type: "number",
    min: "1",
    value: settings.maxHistory,
    onChange: e => updateSetting('maxHistory', e.target.value)
  }), /*#__PURE__*/React.createElement("label", null, "\u6761"))), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u5355\u6761\u6587\u672C\u6700\u5927\u957F\u5EA6"), /*#__PURE__*/React.createElement("span", null, "\u8D85\u8FC7\u6B64\u957F\u5EA6\u7684\u6587\u672C\u4E0D\u4F1A\u8FDB\u5165\u5386\u53F2\u8BB0\u5F55\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "setting-control"
  }, /*#__PURE__*/React.createElement("input", {
    type: "number",
    min: "1",
    value: settings.maxLength,
    onChange: e => updateSetting('maxLength', e.target.value)
  }), /*#__PURE__*/React.createElement("label", null, "\u5B57\u7B26")))), /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u64CD\u4F5C"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u6253\u5F00\u5386\u53F2\u9762\u677F\u7684\u5FEB\u6377\u952E"), /*#__PURE__*/React.createElement("span", null, "\u5F53\u524D\u901A\u8FC7\u7CFB\u7EDF\u5FEB\u6377\u952E\u5F55\u5236\u5668\u8BBE\u7F6E\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "setting-control"
  }, /*#__PURE__*/React.createElement("span", {
    className: "key",
    style: {
      fontSize: 12,
      padding: '6px 10px'
    }
  }, "\u2318 \u21E7 V"))))) : settingsTab === 'privacy' ? /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u654F\u611F\u5185\u5BB9"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u542F\u7528\u654F\u611F\u5173\u952E\u8BCD\u68C0\u6D4B"), /*#__PURE__*/React.createElement("span", null, "\u5BF9\u5BC6\u7801\u3001\u4EE4\u724C\u548C\u79C1\u94A5\u76F8\u5173\u6587\u672C\u6267\u884C\u672C\u5730\u68C0\u6D4B\u3002")), /*#__PURE__*/React.createElement("button", {
    className: 'toggle' + (settings.detectSensitive ? ' on' : ''),
    onClick: () => updateSetting('detectSensitive', !settings.detectSensitive),
    "aria-label": "\u542F\u7528\u654F\u611F\u5173\u952E\u8BCD\u68C0\u6D4B"
  })), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u4ECD\u7136\u4FDD\u5B58\u547D\u4E2D\u7684\u5185\u5BB9"), /*#__PURE__*/React.createElement("span", null, "\u9ED8\u8BA4\u5173\u95ED\uFF1B\u5F00\u542F\u540E\u5339\u914D\u5185\u5BB9\u4F1A\u8FDB\u5165\u672C\u5730\u5386\u53F2\u3002")), /*#__PURE__*/React.createElement("button", {
    className: 'toggle' + (settings.recordSensitive ? ' on' : ''),
    onClick: () => updateSetting('recordSensitive', !settings.recordSensitive),
    "aria-label": "\u4FDD\u5B58\u654F\u611F\u5185\u5BB9"
  }))), /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u6392\u9664\u5E94\u7528"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "excluded-list"
  }, exclusions.map(id => /*#__PURE__*/React.createElement("span", {
    className: "exclude-pill",
    key: id
  }, id, /*#__PURE__*/React.createElement("button", {
    title: "\u79FB\u9664",
    onClick: () => setExclusions(xs => xs.filter(x => x !== id))
  }, "\xD7")))), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u6DFB\u52A0\u5E94\u7528 Bundle ID"), /*#__PURE__*/React.createElement("span", null, "\u6765\u81EA\u8BE5\u5E94\u7528\u7684\u590D\u5236\u5185\u5BB9\u5C06\u88AB\u5FFD\u7565\u3002")), /*#__PURE__*/React.createElement("div", {
    className: "setting-control"
  }, /*#__PURE__*/React.createElement("input", {
    className: "bundle",
    type: "text",
    value: newBundle,
    onChange: e => setNewBundle(e.target.value),
    placeholder: "com.example.app"
  }), /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: addExcluded
  }, "\u6DFB\u52A0")))), /*#__PURE__*/React.createElement("p", {
    className: "help-note"
  }, "\u9ED8\u8BA4\u6392\u9664\u5E38\u89C1\u5BC6\u7801\u7BA1\u7406\u5668\u4E0E\u7CFB\u7EDF\u94A5\u5319\u4E32\u76F8\u5173\u5E94\u7528\u3002\u66F4\u6539\u8BBE\u7F6E\u540E\uFF0C\u5F53\u524D\u5B9E\u73B0\u4E2D\u7684\u90E8\u5206\u76D1\u542C\u53C2\u6570\u9700\u91CD\u542F\u5E94\u7528\u624D\u751F\u6548\u3002"), /*#__PURE__*/React.createElement("button", {
    className: "btn danger",
    onClick: () => setConfirmClear(true)
  }, /*#__PURE__*/React.createElement(Icon, {
    name: "trash",
    size: 14
  }), "\u6E05\u7A7A\u5168\u90E8\u5386\u53F2\u8BB0\u5F55")) : /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("div", {
    className: "section-title"
  }, "\u547D\u4EE4\u884C"), /*#__PURE__*/React.createElement("p", {
    className: "help-note"
  }, "CLI \u4E0E macOS \u5E94\u7528\u5171\u7528\u672C\u5730 SQLite \u5386\u53F2\u5E93\u3002\u4EE5\u4E0B\u547D\u4EE4\u662F\u5F53\u524D\u5DF2\u5B9E\u73B0\u80FD\u529B\u3002"), /*#__PURE__*/React.createElement("div", {
    className: "cli-code"
  }, /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip recent --limit 10 --json", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip search \"swift\" --json", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip get <id> --raw", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip pin <id>", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip unpin <id>", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip delete <id>", /*#__PURE__*/React.createElement("br", null), /*#__PURE__*/React.createElement("em", null, "$"), " forgeclip clear --older-than 30d"), /*#__PURE__*/React.createElement("div", {
    className: "section-title",
    style: {
      marginTop: 25
    }
  }, "\u6570\u636E\u4F4D\u7F6E"), /*#__PURE__*/React.createElement("div", {
    className: "setting-card"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u672C\u5730\u5386\u53F2\u5E93"), /*#__PURE__*/React.createElement("span", null, "\u4F4D\u4E8E\u7528\u6237\u7684 Application Support / ForgeClip \u76EE\u5F55\u3002")), /*#__PURE__*/React.createElement(Icon, {
    name: "stack",
    size: 16
  })), /*#__PURE__*/React.createElement("div", {
    className: "setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "setting-copy"
  }, /*#__PURE__*/React.createElement("strong", null, "\u56FE\u7247\u8D44\u6E90"), /*#__PURE__*/React.createElement("span", null, "\u56FE\u7247\u6587\u4EF6\u4FDD\u5B58\u5728\u540C\u4E00\u5E94\u7528\u6570\u636E\u76EE\u5F55\u4E2D\u3002")), /*#__PURE__*/React.createElement(Icon, {
    name: "image",
    size: 16
  }))))), /*#__PURE__*/React.createElement("div", {
    className: "settings-foot"
  }, /*#__PURE__*/React.createElement("span", null, "\u6F14\u793A\u8BBE\u7F6E\u4E0D\u4F1A\u5199\u5165\u5B9E\u9645\u5E94\u7528"), /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      gap: 8
    }
  }, /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => {
      setSettings(initialSettings);
      setExclusions(initialExclusions);
      showToast('已恢复演示设置');
    }
  }, "\u6062\u590D\u6F14\u793A"), /*#__PURE__*/React.createElement("button", {
    className: "btn primary",
    onClick: () => showToast('设置保存为交互演示')
  }, "\u4FDD\u5B58\u8BBE\u7F6E")))))) : null), /*#__PURE__*/React.createElement("div", {
    className: "design-note"
  }, /*#__PURE__*/React.createElement("span", null, /*#__PURE__*/React.createElement("strong", null, "\u4EA4\u4E92\uFF1A"), "\u53EF\u5207\u6362\u9875\u9762\u4E0E\u660E\u6697\u4E3B\u9898\u3001\u641C\u7D22\u7B5B\u9009\u3001\u7F6E\u9876\u3001\u6682\u505C\u76D1\u542C\u3001\u5355\u6761\u5220\u9664\u3001\u8BBE\u7F6E\u548C\u6E05\u7A7A\u786E\u8BA4\u3002"), /*#__PURE__*/React.createElement("span", null, "\u6837\u4F8B\u5185\u5BB9\u5DF2\u8131\u654F \xB7 \u8BBE\u8BA1\u7A3F\u4E0D\u8FDE\u63A5\u771F\u5B9E\u526A\u8D34\u677F\u6570\u636E\u5E93")), toast && /*#__PURE__*/React.createElement("div", {
    className: "toast",
    role: "status"
  }, toast), confirmClear && /*#__PURE__*/React.createElement("div", {
    className: "confirm-backdrop"
  }, /*#__PURE__*/React.createElement("div", {
    className: "confirm",
    role: "dialog",
    "aria-modal": "true"
  }, /*#__PURE__*/React.createElement("h3", null, "\u6E05\u7A7A\u5168\u90E8\u5386\u53F2\u8BB0\u5F55\uFF1F"), /*#__PURE__*/React.createElement("p", null, "\u5728\u5B9E\u9645\u5E94\u7528\u4E2D\uFF0C\u6B64\u64CD\u4F5C\u4F1A\u5220\u9664\u6240\u6709\u5386\u53F2\u8BB0\u5F55\uFF0C\u5305\u62EC\u7F6E\u9876\u5185\u5BB9\uFF1B\u4E0D\u4F1A\u4FEE\u6539\u5F53\u524D\u7CFB\u7EDF\u526A\u8D34\u677F\u3002\u6B64\u5904\u53EA\u6E05\u7A7A\u6F14\u793A\u6570\u636E\u3002"), /*#__PURE__*/React.createElement("div", {
    className: "confirm-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => setConfirmClear(false)
  }, "\u53D6\u6D88"), /*#__PURE__*/React.createElement("button", {
    className: "btn primary",
    style: {
      background: 'var(--red)',
      borderColor: 'var(--red)'
    },
    onClick: () => {
      setClips([]);
      setConfirmClear(false);
      showToast('演示记录已清空');
    }
  }, "\u786E\u8BA4\u6E05\u7A7A")))), confirmDeleteId && /*#__PURE__*/React.createElement("div", {
    className: "confirm-backdrop"
  }, /*#__PURE__*/React.createElement("div", {
    className: "confirm",
    role: "dialog",
    "aria-modal": "true"
  }, /*#__PURE__*/React.createElement("h3", null, "\u5220\u9664\u8FD9\u6761\u8BB0\u5F55\uFF1F"), /*#__PURE__*/React.createElement("p", null, "\u4EC5\u5220\u9664\u5F53\u524D\u9009\u62E9\u7684\u526A\u8D34\u677F\u8BB0\u5F55\u3002\u6B64\u5904\u53EA\u4FEE\u6539\u6F14\u793A\u6570\u636E\u3002"), /*#__PURE__*/React.createElement("div", {
    className: "confirm-actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "btn",
    onClick: () => setConfirmDeleteId(null)
  }, "\u53D6\u6D88"), /*#__PURE__*/React.createElement("button", {
    className: "btn primary",
    style: {
      background: 'var(--fc-danger)',
      borderColor: 'var(--fc-danger)'
    },
    onClick: () => {
      setClips(current => current.filter(c => c.id !== confirmDeleteId));
      setConfirmDeleteId(null);
      showToast('演示记录已删除');
    }
  }, "\u5220\u9664\u8BB0\u5F55")))));
}
ReactDOM.createRoot(document.getElementById('root')).render(/*#__PURE__*/React.createElement(App, null));
})(); } catch (e) { __ds_ns.__errors.push({ path: "app.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeButton.jsx
try { (() => {
function ForgeButton({
  children,
  variant = "secondary",
  disabled = false,
  onClick,
  type = "button"
}) {
  return /*#__PURE__*/React.createElement("button", {
    type: type,
    className: `fc-button fc-button--${variant}`,
    disabled: disabled,
    onClick: onClick
  }, children);
}
Object.assign(__ds_scope, { ForgeButton });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeButton.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeClipRow.jsx
try { (() => {
function ForgeClipRow({
  title,
  preview,
  type,
  source,
  time,
  pinned = false,
  selected = false,
  onClick
}) {
  return /*#__PURE__*/React.createElement("button", {
    type: "button",
    className: "fc-clip-row",
    "aria-selected": selected,
    onClick: onClick
  }, /*#__PURE__*/React.createElement("div", {
    className: "fc-clip-row__title"
  }, title, pinned ? "  ·  已置顶" : ""), /*#__PURE__*/React.createElement("div", {
    className: "fc-clip-row__preview"
  }, preview), /*#__PURE__*/React.createElement("div", {
    className: "fc-clip-row__meta"
  }, /*#__PURE__*/React.createElement("span", {
    className: "fc-type-badge"
  }, type), /*#__PURE__*/React.createElement("span", null, source), /*#__PURE__*/React.createElement("span", {
    style: {
      marginLeft: "auto"
    }
  }, time)));
}
Object.assign(__ds_scope, { ForgeClipRow });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeClipRow.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeDialog.jsx
try { (() => {
function ForgeDialog({
  title,
  description,
  confirmLabel = "确认",
  onConfirm,
  onCancel,
  danger = false
}) {
  return /*#__PURE__*/React.createElement("section", {
    className: "fc-dialog",
    role: "dialog",
    "aria-modal": "true",
    "aria-label": title
  }, /*#__PURE__*/React.createElement("h3", null, title), /*#__PURE__*/React.createElement("p", null, description), /*#__PURE__*/React.createElement("div", {
    className: "fc-dialog__actions"
  }, /*#__PURE__*/React.createElement("button", {
    className: "fc-button",
    type: "button",
    onClick: onCancel
  }, "\u53D6\u6D88"), /*#__PURE__*/React.createElement("button", {
    className: `fc-button fc-button--${danger ? "danger" : "primary"}`,
    type: "button",
    onClick: onConfirm
  }, confirmLabel)));
}
Object.assign(__ds_scope, { ForgeDialog });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeDialog.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeSearchField.jsx
try { (() => {
function ForgeSearchField({
  value = "",
  onChange,
  placeholder = "搜索历史记录"
}) {
  return /*#__PURE__*/React.createElement("label", {
    className: "fc-search"
  }, /*#__PURE__*/React.createElement("span", {
    "aria-hidden": "true"
  }, "\u2315"), /*#__PURE__*/React.createElement("input", {
    type: "search",
    value: value,
    onChange: event => onChange?.(event.target.value),
    placeholder: placeholder,
    "aria-label": placeholder
  }), /*#__PURE__*/React.createElement("span", {
    "aria-hidden": "true"
  }, "\u2318 F"));
}
Object.assign(__ds_scope, { ForgeSearchField });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeSearchField.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeSettingRow.jsx
try { (() => {
function ForgeSettingRow({
  title,
  description,
  children
}) {
  return /*#__PURE__*/React.createElement("div", {
    className: "fc-setting-row"
  }, /*#__PURE__*/React.createElement("div", {
    className: "fc-setting-row__copy"
  }, /*#__PURE__*/React.createElement("strong", null, title), /*#__PURE__*/React.createElement("small", null, description)), children);
}
Object.assign(__ds_scope, { ForgeSettingRow });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeSettingRow.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeSidebarItem.jsx
try { (() => {
function ForgeSidebarItem({
  label,
  count,
  selected = false,
  onClick
}) {
  return /*#__PURE__*/React.createElement("button", {
    type: "button",
    className: "fc-sidebar-item",
    "aria-current": selected ? "page" : undefined,
    onClick: onClick
  }, /*#__PURE__*/React.createElement("span", null, label), count != null && /*#__PURE__*/React.createElement("span", {
    className: "fc-sidebar-item__count"
  }, count));
}
Object.assign(__ds_scope, { ForgeSidebarItem });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeSidebarItem.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeStatus.jsx
try { (() => {
function ForgeStatus({
  active = true
}) {
  return /*#__PURE__*/React.createElement("span", {
    className: `fc-status${active ? "" : " fc-status--paused"}`
  }, active ? "剪贴板监听中" : "监听已暂停");
}
Object.assign(__ds_scope, { ForgeStatus });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeStatus.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeToggle.jsx
try { (() => {
function ForgeToggle({
  checked = false,
  onChange,
  label
}) {
  return /*#__PURE__*/React.createElement("button", {
    type: "button",
    className: "fc-toggle",
    role: "switch",
    "aria-label": label,
    "aria-checked": checked,
    onClick: () => onChange?.(!checked)
  });
}
Object.assign(__ds_scope, { ForgeToggle });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeToggle.jsx", error: String((e && e.message) || e) }); }

// components/core/ForgeTypeBadge.jsx
try { (() => {
function ForgeTypeBadge({
  label,
  accent = false
}) {
  return /*#__PURE__*/React.createElement("span", {
    className: `fc-type-badge${accent ? " fc-type-badge--accent" : ""}`
  }, label);
}
Object.assign(__ds_scope, { ForgeTypeBadge });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/ForgeTypeBadge.jsx", error: String((e && e.message) || e) }); }

__ds_ns.ForgeButton = __ds_scope.ForgeButton;

__ds_ns.ForgeClipRow = __ds_scope.ForgeClipRow;

__ds_ns.ForgeDialog = __ds_scope.ForgeDialog;

__ds_ns.ForgeSearchField = __ds_scope.ForgeSearchField;

__ds_ns.ForgeSettingRow = __ds_scope.ForgeSettingRow;

__ds_ns.ForgeSidebarItem = __ds_scope.ForgeSidebarItem;

__ds_ns.ForgeStatus = __ds_scope.ForgeStatus;

__ds_ns.ForgeToggle = __ds_scope.ForgeToggle;

__ds_ns.ForgeTypeBadge = __ds_scope.ForgeTypeBadge;

})();
