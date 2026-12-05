import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useReducedMotion } from '../stageshow/kit/reduced-motion.ts';
import {
  BRIDGE_SECONDS,
  CLIP_CATALOG,
  CLIP_USAGE,
  EXPRESSION_CATALOG,
  FACE_MORPH_SECONDS,
  MOTION_STATES,
  expressionLabel,
  sampleState,
  stateMeta,
} from './motion.js';
import { ALL_STATES, STATE_GROUPS } from './states.js';
import { MORPH_KINDS, MorphDecor } from './MorphDecor.jsx';
import { FizzAvatar } from './FizzAvatar.jsx';
import { OctopusAvatar } from './OctopusAvatar.jsx';
import { ShapeAvatar } from './ShapeAvatar.jsx';
import { SHAPE_BY_ID, SHAPE_PRESETS } from './shape-presets.js';
import { specFor } from './shape3d.js';

const ACTIONS = [
  { id: 'blink', label: '眨眼' },
  { id: 'nod', label: '点头' },
  { id: 'bounce', label: '弹跳' },
  { id: 'spin', label: '转圈' },
];

const TV_FORM = {
  id: 'tv',
  label: '小电视',
  source: 'FizzDeck',
  detail: 'FizzDeck 动态 3D logo',
  kind: 'tv',
};

const OCTOPUS_FORM = {
  id: 'octopus',
  label: '章鱼 3D',
  source: 'FizzDeck',
  detail: '放样软包，可调厚度',
  kind: 'octopus',
};

const KEPT_SHAPE_IDS = new Set(['sphere', 'cloud', 'square', 'sparkle', 'clover']);
const SHAPE_FORMS = SHAPE_PRESETS
  .filter((shape) => KEPT_SHAPE_IDS.has(shape.id))
  .map((shape) => ({
    ...shape,
    kind: 'shape',
    detail: `Grokbot · ${shape.source}`,
  }));

const FORM_CATALOG = [TV_FORM, OCTOPUS_FORM, ...SHAPE_FORMS];
const FORM_BY_ID = Object.fromEntries(FORM_CATALOG.map((item) => [item.id, item]));
const QUICK_FORM_IDS = ['tv', 'octopus', 'sphere', 'cloud', 'square', 'sparkle', 'clover'];

const COLOR_PRESETS = [
  { id: 'graphite', label: '石墨', body: '#18181b', eye: '#fffdf7' },
  { id: 'violet', label: '紫罗兰', body: '#6438ff', eye: '#fff8ff' },
  { id: 'cobalt', label: '钴蓝', body: '#1d5cff', eye: '#f7faff' },
  { id: 'mint', label: '薄荷', body: '#0f9f7a', eye: '#f5fff9' },
  { id: 'coral', label: '珊瑚', body: '#ff5c48', eye: '#fff9f5' },
  { id: 'amber', label: '琥珀', body: '#ffbe3d', eye: '#2b1b00' },
  { id: 'rose', label: '玫瑰', body: '#f04d83', eye: '#fff5f8' },
  { id: 'cream', label: '奶油', body: '#efe6d4', eye: '#181614' },
];

const COLOR_BY_ID = Object.fromEntries(COLOR_PRESETS.map((item) => [item.id, item]));

const SIZES = [
  { size: 24, label: '24 px', detail: '菜单栏' },
  { size: 32, label: '32 px', detail: '侧栏' },
  { size: 48, label: '48 px', detail: '头像' },
  { size: 64, label: '64 px', detail: '卡片' },
  { size: 96, label: '96 px', detail: '分享卡' },
  { size: 128, label: '128 px', detail: '首屏' },
];

function normalizeHex(value) {
  const hex = String(value || '').trim().replace(/^#/, '');
  if (/^[0-9a-f]{3}$/i.test(hex)) {
    return `#${hex.split('').map((letter) => `${letter}${letter}`).join('')}`.toLowerCase();
  }
  return /^[0-9a-f]{6}$/i.test(hex) ? `#${hex.toLowerCase()}` : '#18181b';
}

function hexRgb(value) {
  const hex = normalizeHex(value).slice(1);
  return [
    parseInt(hex.slice(0, 2), 16),
    parseInt(hex.slice(2, 4), 16),
    parseInt(hex.slice(4, 6), 16),
  ];
}

function mixHex(from, to, amount) {
  const a = hexRgb(from);
  const b = hexRgb(to);
  const channel = (index) => Math.round(a[index] + (b[index] - a[index]) * amount)
    .toString(16)
    .padStart(2, '0');
  return `#${channel(0)}${channel(1)}${channel(2)}`;
}

function rgbaHex(value, alpha) {
  const [red, green, blue] = hexRgb(value);
  return `rgba(${red}, ${green}, ${blue}, ${alpha})`;
}

function buildPalette(bodyValue, eyeValue) {
  const body = normalizeHex(bodyValue);
  const eye = normalizeHex(eyeValue);
  const bodyLo = mixHex(body, '#000000', 0.48);
  return {
    body,
    bodyHi: mixHex(body, '#ffffff', 0.28),
    bodyMid: mixHex(body, '#000000', 0.04),
    bodyLo,
    sideHi: mixHex(body, '#ffffff', 0.16),
    sideMid: mixHex(body, '#000000', 0.1),
    sideLo: mixHex(body, '#000000', 0.54),
    eye,
    eyeGlow: rgbaHex(eye, 0.28),
    shadow: rgbaHex(bodyLo, 0.3),
  };
}

function AvatarFigure({ form, palette, imageUrl, ...props }) {
  if (form === 'tv') {
    return <FizzAvatar palette={palette} imageUrl={imageUrl} {...props} />;
  }
  if (form === 'octopus' && !imageUrl) {
    return <OctopusAvatar palette={palette} {...props} />;
  }
  const shape = SHAPE_BY_ID[form === 'octopus' ? 'sphere' : form] || SHAPE_BY_ID.sphere;
  return <ShapeAvatar shape={shape} palette={palette} imageUrl={imageUrl} {...props} />;
}

function downloadBlob(blob, filename) {
  const link = document.createElement('a');
  link.href = URL.createObjectURL(blob);
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  link.remove();
  window.setTimeout(() => URL.revokeObjectURL(link.href), 1000);
}

async function copyText(text) {
  if (navigator.clipboard?.writeText) {
    try {
      await navigator.clipboard.writeText(text);
      return;
    } catch {
      // Fall through for browsers that expose the API but deny permission.
    }
  }
  const area = document.createElement('textarea');
  area.value = text;
  area.style.position = 'fixed';
  area.style.opacity = '0';
  document.body.appendChild(area);
  area.select();
  const copied = document.execCommand('copy');
  area.remove();
  if (!copied) throw new Error('copy failed');
}

function standaloneSvg(source, tone, title) {
  const clone = source.cloneNode(true);
  const originals = [source, ...source.querySelectorAll('*')];
  const copies = [clone, ...clone.querySelectorAll('*')];
  const properties = [
    'fill',
    'fill-opacity',
    'stroke',
    'stroke-width',
    'stroke-linecap',
    'stroke-linejoin',
    'opacity',
    'filter',
    'transform',
    'stop-color',
    'stop-opacity',
    'mix-blend-mode',
  ];

  originals.forEach((element, index) => {
    const computed = window.getComputedStyle(element);
    const target = copies[index];
    for (const property of properties) {
      const value = computed.getPropertyValue(property);
      if (value) target.style.setProperty(property, value);
    }
  });

  const viewBox = (clone.getAttribute('viewBox') || '0 0 100 100').split(/\s+/).map(Number);
  const [x, y, width, height] = viewBox;
  const background = document.createElementNS('http://www.w3.org/2000/svg', 'rect');
  background.setAttribute('x', String(x));
  background.setAttribute('y', String(y));
  background.setAttribute('width', String(width));
  background.setAttribute('height', String(height));
  background.setAttribute('fill', tone === 'dark' ? '#22201d' : '#f6f6f7');
  clone.insertBefore(background, clone.firstChild);
  clone.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
  clone.setAttribute('width', '1024');
  clone.setAttribute('height', '1024');
  clone.setAttribute('role', 'img');
  clone.setAttribute('aria-label', title);
  return `<?xml version="1.0" encoding="UTF-8"?>\n${new XMLSerializer().serializeToString(clone)}`;
}

function agentPrompt({
  form,
  label,
  shape,
  primitive,
  detail,
  state,
  stateLabel,
  expression,
  tone,
  palette,
  imageName,
}) {
  const colors = palette || {
    body: tone === 'dark' ? '#f2eadf' : '#18181b',
    eye: tone === 'dark' ? '#161513' : '#fffdf7',
  };
  return [
    '请按这份 FizzDeck Avatar 配置，实现一个可直接播放的网页头像：',
    '',
    `- 形象：${label}（${form}）`,
    `- 状态：${stateLabel}（${state}），表情：${expression}`,
    `- 主色：${colors.body}；眼睛：${colors.eye}；舞台：${tone === 'dark' ? '深色' : '浅色'}`,
    `- 动效：播放所选状态的位移、旋转和挤压，带视线、眨眼、点头、弹跳和转圈；支持 prefers-reduced-motion`,
    `- 输出：单文件 HTML，使用内联 SVG 和 CSS，不引入动画库`,
    form === 'tv'
      ? '- 形体：FizzDeck 小电视，圆角机身、奶油色屏幕、双眼、天线和小脚'
      : primitive
        ? [
          `- 3D 形体：${primitive.kind}；半尺寸 ${primitive.viewHalfSize.toFixed(2)}`,
          primitive.kind === 'extrusion'
            ? `- 挤出：halfDepth ${primitive.faceZ.toFixed(2)}，bevel ${primitive.bevel.toFixed(2)}`
            : null,
          primitive.kind === 'loft'
            ? `- 放样：halfDepth ${primitive.depth.toFixed(2)}，rh ${primitive.rh}`
            : null,
          '- 渲染：按轮廓生成分层环，逐面背面剔除和深度排序；眼睛贴正面或曲面',
        ].filter(Boolean).join('\n')
      : shape?.body
        ? [
          `- 轮廓 path：${shape.body}`,
          `- 眼睛 path：${shape.eyes.join('；')}`,
          `- 坐标变换：${shape.transform || '无'}`,
        ].join('\n')
        : `- 形体：${detail}`,
    imageName
      ? `- 表面：使用用户上传图片作为${form === 'tv' ? '电视屏幕' : '轮廓内'}的图片填充（${imageName}）`
      : null,
    '',
    '保持角色居中、眼睛清楚，形状和配色以配置为准。',
  ].filter(Boolean).join('\n');
}

function formatTrack(values) {
  if (values == null) return '—';
  const list = Array.isArray(values) ? values : [values];
  return list
    .map((value) => (Number.isFinite(value) ? Number(value).toFixed(2) : '—'))
    .join(' / ');
}

function StateCard({ item, form, depth, palette, reducedMotion, active, onSelect }) {
  const [action, setAction] = useState(null);
  const actionId = useRef(0);
  const tags = [
    item.face ? `表情：${expressionLabel(item.face)}` : null,
    item.morph ? '带动画装饰' : null,
    item.next
      ? `自动转${stateMeta(item.next).label}${item.holdSeconds ? `，${item.holdSeconds}s 后` : ''}`
      : null,
  ].filter(Boolean);

  const handleClick = () => {
    actionId.current += 1;
    setAction({ type: 'bounce', id: actionId.current });
    onSelect(item.id);
  };

  return (
    <button
      type="button"
      className={`avatar-state-card${active ? ' is-active' : ''}`}
      onClick={handleClick}
      aria-pressed={active}
      title={item.detail}
    >
      <span className="avatar-state-card-thumb">
        <AvatarFigure
          form={form}
          size={56}
          state={item.id}
          action={action}
          depth={depth}
          tone="light"
          palette={palette}
          reducedMotion={reducedMotion}
        />
      </span>
      <span className="avatar-state-card-copy">
        <strong>{item.label}</strong>
        <code>{item.id}</code>
        <span className="avatar-state-card-tags">
          {tags.join(' · ') || `${item.clips.length} 段动作`}
        </span>
      </span>
    </button>
  );
}

function ShapeCard({ item, palette, active, reducedMotion, onSelect }) {
  const [action, setAction] = useState(null);
  const actionId = useRef(0);

  const handleClick = () => {
    actionId.current += 1;
    setAction({ type: 'bounce', id: actionId.current });
    onSelect(item.id);
  };

  return (
    <button
      type="button"
      className={`avatar-shape-card${active ? ' is-active' : ''}`}
      onClick={handleClick}
      aria-pressed={active}
      title={`${item.label} · ${item.detail}`}
    >
      <span className="avatar-shape-card-art">
        <AvatarFigure
          form={item.id}
          size={82}
          state="idle"
          action={action}
          tone="light"
          palette={palette}
          reducedMotion={reducedMotion}
        />
      </span>
      <span className="avatar-shape-card-copy">
        <strong>{item.label}</strong>
        <code>{item.id}</code>
      </span>
    </button>
  );
}

export function AvatarLab() {
  const [state, setState] = useState('idle');
  const [form, setForm] = useState('tv');
  const [octopusDepth, setOctopusDepth] = useState(1);
  const [squircleDepth, setSquircleDepth] = useState(1);
  const [action, setAction] = useState(null);
  const [tone, setTone] = useState('light');
  const [forceReduced, setForceReduced] = useState(false);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [group, setGroup] = useState('lifecycle');
  const [paletteId, setPaletteId] = useState('auto');
  const [customBody, setCustomBody] = useState('#6438ff');
  const [customEye, setCustomEye] = useState('#fffdf7');
  const [upload, setUpload] = useState(null);
  const [notice, setNotice] = useState('');
  const [frame, setFrame] = useState(() => ({ ...sampleState('idle', 0), clock: 0 }));
  const systemReduced = useReducedMotion();
  const gazeRef = useRef({ x: 0, y: 0, active: false });
  const stageRef = useRef(null);
  const imageInputRef = useRef(null);
  const noticeTimerRef = useRef(null);
  const actionId = useRef(0);
  const baseStateRef = useRef('idle');
  const reduced = systemReduced || forceReduced;
  const currentForm = FORM_BY_ID[form] || TV_FORM;
  const currentShape = form === 'tv'
    ? null
    : SHAPE_BY_ID[form === 'octopus' ? 'sphere' : form] || SHAPE_BY_ID.sphere;
  const currentSpec = currentShape ? specFor(currentShape) : null;
  const depth = form === 'octopus' ? octopusDepth : squircleDepth;
  const setDepth = form === 'octopus' ? setOctopusDepth : setSquircleDepth;
  const resolvedPalette = useMemo(() => {
    if (paletteId === 'auto') return null;
    if (paletteId === 'custom') return buildPalette(customBody, customEye);
    const preset = COLOR_BY_ID[paletteId] || COLOR_PRESETS[0];
    return buildPalette(preset.body, preset.eye);
  }, [paletteId, customBody, customEye]);
  const paletteName = paletteId === 'auto'
    ? '随主题'
    : paletteId === 'custom'
      ? '自定义'
      : COLOR_BY_ID[paletteId]?.label || '石墨';
  const pickerBody = paletteId === 'custom'
    ? customBody
    : COLOR_BY_ID[paletteId]?.body || (tone === 'dark' ? '#f2eadf' : '#18181b');
  const pickerEye = paletteId === 'custom'
    ? customEye
    : COLOR_BY_ID[paletteId]?.eye || (tone === 'dark' ? '#161513' : '#fffdf7');
  const stateInfo = stateMeta(state);
  const morphKind = MORPH_KINDS[stateInfo.morph] || null;
  const activeGroup = STATE_GROUPS.find((item) => item.id === group) || STATE_GROUPS[0];
  const live = frame?.stateId === state ? frame : sampleState(state, 0);
  const currentClip = live.clipName || '';
  const clipProgress = live.clipDuration > 0
    ? Math.min(100, (live.localTime / live.clipDuration) * 100)
    : 0;
  const sequence = live.clips?.length ? live.clips : (stateInfo.clips || []);
  const expressionName = live.expression || stateInfo.expression;
  const clock = frame?.stateId === state ? frame.clock || 0 : 0;
  const autoDelay = stateInfo.next
    ? (Number.isFinite(stateInfo.holdSeconds)
      ? stateInfo.holdSeconds
      : sampleState(state, 0).totalDuration)
    : 0;
  const autoRemaining = autoDelay > 0 ? Math.max(0, autoDelay - clock) : null;
  const animationSummary = useMemo(() => ({
    state,
    label: stateInfo.label,
    expression: expressionName,
    clips: sequence,
  }), [state, stateInfo.label, expressionName, sequence]);

  useEffect(() => () => {
    window.clearTimeout(noticeTimerRef.current);
  }, []);

  const announce = useCallback((message) => {
    setNotice(message);
    window.clearTimeout(noticeTimerRef.current);
    noticeTimerRef.current = window.setTimeout(() => setNotice(''), 2600);
  }, []);

  const trigger = useCallback((type) => {
    actionId.current += 1;
    setAction({ type, id: actionId.current });
  }, []);

  const selectForm = useCallback((nextForm) => {
    setForm(nextForm);
    actionId.current += 1;
    setAction({ type: 'bounce', id: actionId.current });
  }, []);

  const handleImage = useCallback((event) => {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (!file) return;
    if (!['image/png', 'image/jpeg', 'image/webp'].includes(file.type)) {
      announce('请选 PNG、JPG 或 WebP 图片');
      return;
    }
    if (file.size > 12 * 1024 * 1024) {
      announce('图片不要超过 12 MB');
      return;
    }

    const objectUrl = URL.createObjectURL(file);
    const image = new Image();
    image.onload = () => {
      const side = 1024;
      const canvas = document.createElement('canvas');
      canvas.width = side;
      canvas.height = side;
      const context = canvas.getContext('2d');
      const scale = Math.max(side / image.naturalWidth, side / image.naturalHeight);
      const width = image.naturalWidth * scale;
      const height = image.naturalHeight * scale;
      context.drawImage(image, (side - width) / 2, (side - height) / 2, width, height);
      setUpload({
        url: canvas.toDataURL('image/webp', 0.88),
        name: file.name,
      });
      announce(form === 'tv' ? '图片已铺到电视屏幕里' : '图片已铺到当前轮廓里面');
      URL.revokeObjectURL(objectUrl);
    };
    image.onerror = () => {
      URL.revokeObjectURL(objectUrl);
      announce('这张图片没能读出来，换一张试试');
    };
    image.src = objectUrl;
  }, [announce, form]);

  const downloadPreview = useCallback(() => {
    const source = stageRef.current?.querySelector('.avatar-stage-center .avatar-morph-core svg');
    if (!source) {
      announce('预览还没准备好');
      return;
    }
    const svg = standaloneSvg(
      source,
      tone,
      `${currentForm.label} · ${stateInfo.label}`,
    );
    downloadBlob(
      new Blob([svg], { type: 'image/svg+xml;charset=utf-8' }),
      `fizzdeck-${form}-${Date.now()}.svg`,
    );
    announce('SVG 已下载');
  }, [announce, currentForm.label, form, stateInfo.label, tone]);

  const exportPackage = useCallback(() => {
    const renderer = form === 'tv'
      ? 'fizz-tv'
      : !upload && form === 'octopus'
        ? 'octopus-3d'
        : 'shape-svg';
    const payload = {
      generator: 'FizzDeck Avatar Lab',
      version: 8,
      avatar: {
        id: form,
        label: currentForm.label,
        renderer,
        source: currentForm.source,
        geometry: renderer === 'shape-svg' && currentShape
          ? {
            viewBox: '0 0 171 171',
            transform: currentShape.transform || null,
            body: currentShape.body,
            eyes: currentShape.eyes,
            primitive: currentSpec
              ? {
                kind: currentSpec.kind,
                viewHalfSize: currentSpec.viewHalfSize,
                faceZ: currentSpec.faceZ,
                bevel: currentSpec.bevel,
                depth: currentSpec.depth,
                rh: currentSpec.rh,
                layers: currentSpec.layers,
              }
              : null,
          }
          : null,
        palette: resolvedPalette
          ? { mode: 'custom', body: resolvedPalette.body, eye: resolvedPalette.eye }
          : { mode: 'adaptive', tone },
        surface: upload
          ? {
            kind: 'image',
            fileName: upload.name,
            mimeType: 'image/webp',
            dataUrl: upload.url,
          }
          : { kind: 'solid' },
      },
      motion: animationSummary,
      accessibility: { reducedMotion: reduced },
    };
    downloadBlob(
      new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json;charset=utf-8' }),
      `fizzdeck-avatar-${form}.json`,
    );
    announce('动画包已下载');
  }, [
    animationSummary,
    currentForm.label,
    currentForm.source,
    currentShape,
    currentSpec,
    form,
    reduced,
    resolvedPalette,
    tone,
    upload,
  ]);

  const copyAgentPrompt = useCallback(async () => {
    const prompt = agentPrompt({
      form,
      label: currentForm.label,
      shape: currentShape,
      primitive: currentSpec,
      detail: currentForm.detail,
      state,
      stateLabel: stateInfo.label,
      expression: expressionName,
      tone,
      palette: resolvedPalette,
      imageName: upload?.name,
    });
    try {
      await copyText(prompt);
      announce('已复制，可以直接发给 Agent');
    } catch {
      announce('复制失败，请再点一次');
    }
  }, [
    currentForm.label,
    currentForm.detail,
    currentShape,
    currentSpec,
    expressionName,
    form,
    resolvedPalette,
    state,
    stateInfo.label,
    tone,
    upload,
  ]);

  const selectState = useCallback((nextState) => {
    baseStateRef.current = nextState;
    setState(nextState);
    setFrame(sampleState(nextState, 0));
  }, []);

  const selectClip = useCallback((name) => {
    const nextState = `clip:${name}`;
    setState(nextState);
    setFrame(sampleState(nextState, 0));
  }, []);

  const selectExpression = useCallback((name) => {
    const nextState = `expr:${name}`;
    setState(nextState);
    setFrame(sampleState(nextState, 0));
  }, []);

  const restoreState = useCallback(() => {
    setState(baseStateRef.current);
    setFrame(sampleState(baseStateRef.current, 0));
  }, []);

  const handlePointerMove = useCallback((event) => {
    if (event.target.closest('.avatar-stage-top, .avatar-stage-bottom')) return;
    const stage = stageRef.current;
    if (!stage) return;
    const rect = stage.getBoundingClientRect();
    gazeRef.current = {
      x: ((event.clientX - rect.left) / rect.width) * 2 - 1,
      y: ((event.clientY - rect.top) / rect.height) * 2 - 1,
      active: true,
    };
  }, []);

  const handlePointerLeave = useCallback(() => {
    gazeRef.current = { x: 0, y: 0, active: false };
  }, []);

  const handleStageClick = useCallback(() => {
    trigger('nod');
  }, [trigger]);

  useEffect(() => {
    const started = performance.now();
    const update = () => {
      if (document.hidden) return;
      const elapsed = reduced ? 0 : (performance.now() - started) / 1000;
      setFrame({ ...sampleState(state, elapsed), clock: elapsed });
    };

    update();
    if (reduced) return undefined;
    const timer = window.setInterval(update, 120);
    return () => window.clearInterval(timer);
  }, [state, reduced]);

  useEffect(() => {
    if (reduced) return undefined;
    const info = stateMeta(state);
    if (!info.next) return undefined;
    const delay = Number.isFinite(info.holdSeconds)
      ? info.holdSeconds
      : sampleState(state, 0).totalDuration;
    if (!(delay > 0)) return undefined;
    const timer = window.setTimeout(() => {
      selectState(info.next);
    }, delay * 1000);
    return () => window.clearTimeout(timer);
  }, [state, reduced, selectState]);

  useEffect(() => {
    if (!settingsOpen) return undefined;
    const closeOnEscape = (event) => {
      if (event.key === 'Escape') setSettingsOpen(false);
    };
    window.addEventListener('keydown', closeOnEscape);
    return () => window.removeEventListener('keydown', closeOnEscape);
  }, [settingsOpen]);

  return (
    <main className="avatar-lab">
      <header className="avatar-site-header">
        <a className="avatar-brand" href="/fizzdeck">FizzDeck</a>
        <nav className="avatar-site-nav" aria-label="Avatar Lab navigation">
          <a href="/">Index</a>
          <a href="#avatar-shapes">Shapes</a>
          <a href="#avatar-handoff">Export</a>
        </nav>
      </header>

      <header className="avatar-lab-head">
        <h1>让 logo 活一下</h1>
      </header>

      <section className={`avatar-bench${settingsOpen ? ' is-open' : ''}`}>
        <div
          ref={stageRef}
          className="avatar-stage"
          data-tone={tone}
          onPointerMove={handlePointerMove}
          onPointerLeave={handlePointerLeave}
          onClick={handleStageClick}
          role="presentation"
        >
          <div className="avatar-stage-top" onClick={(event) => event.stopPropagation()}>
            <a className="avatar-round" href="https://koroo.top/fizzdeck" aria-label="返回 FizzDeck" title="返回 FizzDeck">
              <svg viewBox="0 0 24 24" aria-hidden="true">
                <path d="M14.5 5 7.5 12l7 7" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
              </svg>
            </a>
            <span className="avatar-stage-status"><i />实时预览 · {stateInfo.label}</span>
            <button
              type="button"
              className="avatar-round"
              onClick={() => setSettingsOpen((open) => !open)}
              aria-expanded={settingsOpen}
              aria-controls="avatar-settings"
              aria-label={settingsOpen ? '收起设置' : '打开设置'}
              title={settingsOpen ? '收起设置' : '打开设置'}
            >
              <svg viewBox="0 0 24 24" aria-hidden="true">
                <rect x="4" y="5" width="16" height="14" rx="3" fill="none" stroke="currentColor" strokeWidth="1.7" />
                <path d="M15 5v14" fill="none" stroke="currentColor" strokeWidth="1.7" />
              </svg>
            </button>
          </div>
          <div className="avatar-stage-center">
            <MorphDecor morph={stateInfo.morph} reducedMotion={reduced}>
              <AvatarFigure
                form={form}
                size={240}
                state={state}
                action={action}
                gazeRef={gazeRef}
                depth={depth}
                tone={tone}
                palette={resolvedPalette}
                imageUrl={upload?.url}
                reducedMotion={forceReduced}
              />
            </MorphDecor>
          </div>
          <div className="avatar-stage-bottom" onClick={(event) => event.stopPropagation()}>
            <span className="avatar-stage-hint">
              移动鼠标 · 点击点头
            </span>
            <button
              type="button"
              className="avatar-plus"
              onClick={() => setSettingsOpen((open) => !open)}
              aria-expanded={settingsOpen}
              aria-controls="avatar-settings"
              aria-label={settingsOpen ? '收起设置' : '打开设置'}
              title={settingsOpen ? '收起设置' : '打开设置'}
            >
              <svg viewBox="0 0 24 24" aria-hidden="true">
                <path d="M12 5v14M5 12h14" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
              </svg>
            </button>
          </div>
        </div>

        <aside className="avatar-panel" id="avatar-settings" aria-label="角色设置" aria-hidden={!settingsOpen}>
          <div className="avatar-panel-titlebar">
            <h2>调一调</h2>
            <button
              type="button"
              className="avatar-round avatar-panel-close"
              onClick={() => setSettingsOpen(false)}
              aria-label="收起设置"
              title="收起设置"
            >
              <svg viewBox="0 0 24 24" aria-hidden="true">
                <path d="m6 6 12 12M18 6 6 18" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" />
              </svg>
            </button>
          </div>
          <div className="avatar-panel-scroll">
            <section className="avatar-panel-block">
              <div className="avatar-panel-head">
                <h2>形象</h2>
                <span>{FORM_CATALOG.length} 个</span>
              </div>
              <div className="avatar-current-form">
                <span className="avatar-current-form-art">
                  <AvatarFigure
                    form={form}
                    size={54}
                    state={state}
                    tone="light"
                    depth={depth}
                    palette={resolvedPalette}
                    imageUrl={upload?.url}
                    reducedMotion
                  />
                </span>
                <span className="avatar-current-form-copy">
                  <strong>{currentForm.label}</strong>
                  <code>{form}</code>
                  <span>
                    {upload ? `图片表面 · ${upload.name}` : currentForm.detail}
                  </span>
                </span>
              </div>
              <div className="avatar-quick-shapes">
                {QUICK_FORM_IDS.map((id) => {
                  const item = FORM_BY_ID[id];
                  return (
                    <button
                      key={id}
                      type="button"
                      className={`avatar-quick-shape${form === id ? ' is-active' : ''}`}
                      onClick={() => selectForm(id)}
                      aria-pressed={form === id}
                      title={`${item.label} · ${item.detail}`}
                    >
                      <span className="avatar-quick-shape-art">
                        <AvatarFigure
                          form={id}
                          size={27}
                          state="idle"
                          tone="light"
                          palette={resolvedPalette}
                          reducedMotion
                        />
                      </span>
                      <span>{item.label}</span>
                    </button>
                  );
                })}
              </div>
              <div className="avatar-upload-row">
                <button
                  type="button"
                  className="avatar-secondary-button"
                  onClick={() => imageInputRef.current?.click()}
                >
                  {upload ? '更换图片' : '上传图片当表面'}
                </button>
                {upload && (
                  <button
                    type="button"
                    className="avatar-text-button"
                    onClick={() => {
                      setUpload(null);
                      announce('图片表面已移除');
                    }}
                  >
                    清除
                  </button>
                )}
              </div>
              <input
                ref={imageInputRef}
                className="avatar-file-input"
                type="file"
                accept="image/png,image/jpeg,image/webp"
                onChange={handleImage}
              />
              <a
                className="avatar-panel-link"
                href="#avatar-shapes"
                onClick={() => setSettingsOpen(false)}
              >
                全部形象 ↓
              </a>
              {form === 'octopus' && !upload && (
                <label className="avatar-depth">
                  <span className="avatar-depth-head">
                    <span>体积</span>
                    <output>{depth.toFixed(2)}</output>
                  </span>
                  <input
                    type="range"
                    min="0.15"
                    max="1.4"
                    step="0.01"
                    value={depth}
                    onChange={(event) => setDepth(Number(event.target.value))}
                  />
                  <span className="avatar-depth-scale">
                    <span>薄</span>
                    <span>厚</span>
                  </span>
                </label>
              )}
            </section>

            <section className="avatar-panel-block">
              <div className="avatar-panel-head">
                <h2>颜色</h2>
                <span>{paletteName}</span>
              </div>
              <div className="avatar-palette-row" role="group" aria-label="角色配色">
                <button
                  type="button"
                  className={`avatar-palette avatar-palette-auto${paletteId === 'auto' ? ' is-active' : ''}`}
                  onClick={() => setPaletteId('auto')}
                  aria-pressed={paletteId === 'auto'}
                  aria-label="随主题"
                  title="随主题"
                >
                  <span />
                </button>
                {COLOR_PRESETS.map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    className={`avatar-palette${paletteId === item.id ? ' is-active' : ''}`}
                    style={{ '--swatch-body': item.body, '--swatch-eye': item.eye }}
                    onClick={() => setPaletteId(item.id)}
                    aria-pressed={paletteId === item.id}
                    aria-label={item.label}
                    title={item.label}
                  >
                    <span />
                  </button>
                ))}
              </div>
              <div className="avatar-color-row">
                <label className="avatar-color-control">
                  <input
                    type="color"
                    value={pickerBody}
                    onChange={(event) => {
                      setCustomBody(event.target.value);
                      setPaletteId('custom');
                    }}
                  />
                  <span>主色<code>{pickerBody}</code></span>
                </label>
                <label className="avatar-color-control">
                  <input
                    type="color"
                    value={pickerEye}
                    onChange={(event) => {
                      setCustomEye(event.target.value);
                      setPaletteId('custom');
                    }}
                  />
                  <span>眼睛<code>{pickerEye}</code></span>
                </label>
              </div>
            </section>

            <section className="avatar-panel-block">
              <div className="avatar-panel-head">
                <h2>状态</h2>
                <span>{MOTION_STATES.length} 精选</span>
              </div>
              <div className="avatar-state-grid">
                {MOTION_STATES.map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    className={`avatar-state${state === item.id ? ' is-active' : ''}`}
                    onClick={() => selectState(item.id)}
                    title={item.detail}
                  >
                    <span className="avatar-state-dot" />
                    <span>{item.label}</span>
                  </button>
                ))}
              </div>
              <div className="avatar-panel-foot">
                <p className="avatar-panel-note">{stateInfo.detail}</p>
                <a className="avatar-panel-link" href="#avatar-states">
                  全部状态 ↓
                </a>
              </div>
            </section>

            <section className="avatar-panel-block">
              <div className="avatar-panel-head">
                <h2>动作</h2>
                <span>可打断</span>
              </div>
              <div className="avatar-action-row">
                {ACTIONS.map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    className="avatar-action"
                    onClick={() => trigger(item.id)}
                  >
                    {item.label}
                  </button>
                ))}
              </div>
            </section>

            <section className="avatar-panel-block">
              <div className="avatar-panel-head">
                <h2>预览</h2>
              </div>
              <div className="avatar-toggle-row">
                <button
                  type="button"
                  className={`avatar-toggle${tone === 'light' ? ' is-active' : ''}`}
                  onClick={() => setTone('light')}
                >
                  浅底
                </button>
                <button
                  type="button"
                  className={`avatar-toggle${tone === 'dark' ? ' is-active' : ''}`}
                  onClick={() => setTone('dark')}
                >
                  深底
                </button>
              </div>
              <label className="avatar-check">
                <input
                  type="checkbox"
                  checked={forceReduced}
                  onChange={(event) => setForceReduced(event.target.checked)}
                />
                <span>减少动态</span>
              </label>
            </section>
            <p className="avatar-panel-feedback" aria-live="polite">{notice}</p>
          </div>
        </aside>
        <details className="avatar-debug">
          <summary className="avatar-debug-summary">
            <span className="avatar-debug-copy">
              <span className="avatar-debug-kicker">动作细节</span>
              <strong>看每一段动作和当前表情</strong>
            </span>
            <span className="avatar-debug-meta">
              改了立刻看上方
            </span>
            <span className="avatar-debug-action">
              <span className="avatar-debug-action-closed">展开</span>
              <span className="avatar-debug-action-open">收起</span>
              <svg viewBox="0 0 24 24" aria-hidden="true">
                <path d="m6 9 6 6 6-6" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" />
              </svg>
            </span>
          </summary>
          <div className="avatar-debug-body">
            <div className="avatar-engine-grid">
              <section className="avatar-engine-panel">
                <div className="avatar-engine-head">
                  <div>
                    <span className="avatar-engine-kicker">动作库</span>
                    <h3>动作库</h3>
                  </div>
                  <button type="button" className="avatar-mini-button" onClick={restoreState}>
                    回到当前状态
                  </button>
                </div>
                <div className="avatar-clip-grid">
                  {CLIP_CATALOG.map((clip) => (
                    <button
                      key={clip.name}
                      type="button"
                      className={[
                        'avatar-clip',
                        state === `clip:${clip.name}` ? 'is-active' : '',
                        currentClip === clip.name ? 'is-playing' : '',
                      ].filter(Boolean).join(' ')}
                      onClick={() => selectClip(clip.name)}
                      aria-pressed={state === `clip:${clip.name}`}
                      title={`${clip.name} · ${CLIP_USAGE[clip.name] || 0} 个状态使用`}
                    >
                      <span>{clip.name}</span>
                      <code>{clip.duration.toFixed(1)}s</code>
                    </button>
                  ))}
                </div>
              </section>

              <section className="avatar-engine-panel">
                <div className="avatar-engine-head">
                  <div>
                    <span className="avatar-engine-kicker">表情库</span>
                    <h3>{EXPRESSION_CATALOG.length} 种表情</h3>
                  </div>
                  <button type="button" className="avatar-mini-button" onClick={restoreState}>
                    回到当前状态
                  </button>
                </div>
                <div className="avatar-expression-grid">
                  {EXPRESSION_CATALOG.map((item) => (
                    <button
                      key={item.id}
                      type="button"
                      className={[
                        'avatar-expression',
                        state === `expr:${item.id}` ? 'is-active' : '',
                        expressionName === item.id ? 'is-playing' : '',
                      ].filter(Boolean).join(' ')}
                      onClick={() => selectExpression(item.id)}
                      aria-pressed={state === `expr:${item.id}`}
                      title={`覆盖为 ${item.label} 表情`}
                    >
                      <span>{item.label}</span>
                      <code>{item.id}</code>
                    </button>
                  ))}
                </div>
                <p className="avatar-engine-note">
                  单独点表情时，会先播放 Idle_B 方便看清眼型；点“回到当前状态”即可还原。
                </p>
              </section>

              <section className="avatar-engine-panel avatar-readout">
                <div className="avatar-engine-head">
                  <div>
                    <span className="avatar-engine-kicker">播放详情</span>
                    <h3>正在播放</h3>
                  </div>
                  <span className="avatar-live-pill"><i />实时</span>
                </div>

                <div className="avatar-readout-identity">
                  <strong>{stateInfo.label}</strong>
                  <code>{state}</code>
                </div>

                <div className="avatar-readout-rows">
                  <div><span>动作</span><code>{currentClip || '—'}</code></div>
                  <div><span>表情</span><code>{expressionLabel(expressionName)}</code></div>
                  <div>
                    <span>变形</span>
                    <code>{morphKind ? `${stateInfo.morph} → ${morphKind}` : '—'}</code>
                  </div>
                  <div><span>旋转</span><code>{formatTrack(live.rotation)}</code></div>
                  <div><span>位置</span><code>{formatTrack(live.position)}</code></div>
                  <div><span>挤压</span><code>{formatTrack(live.squash)}</code></div>
                  <div><span>眼皮</span><code>{formatTrack(live.lids)}</code></div>
                  <div>
                    <span>切换</span>
                    <code>
                      整体 {BRIDGE_SECONDS.toFixed(2)}s · 表情 {FACE_MORPH_SECONDS.toFixed(2)}s
                    </code>
                  </div>
                  {autoRemaining != null && (
                    <div>
                      <span>下一步</span>
                      <code>
                        {reduced
                          ? `${stateMeta(stateInfo.next).label} · 已暂停`
                          : `${stateMeta(stateInfo.next).label} · ${autoRemaining.toFixed(1)}s 后`}
                      </code>
                    </div>
                  )}
                </div>

                <div className="avatar-clip-sequence-label">
                  <span>播放顺序</span>
                  <code>{live.clipIndex + 1}/{sequence.length || 1}</code>
                </div>
                <div className="avatar-clip-sequence">
                  {sequence.map((name, index) => (
                    <span
                      key={`${name}-${index}`}
                      className={index === live.clipIndex ? 'is-active' : ''}
                    >
                      {name}
                    </span>
                  ))}
                </div>
                <div className="avatar-progress">
                  <i style={{ width: `${clipProgress}%` }} />
                </div>
                <p className="avatar-readout-time">
                  {live.localTime.toFixed(2)}s / {live.clipDuration.toFixed(2)}s
                </p>
              </section>
            </div>
          </div>
        </details>
      </section>

      <section id="avatar-shapes" className="avatar-shape-library" aria-labelledby="avatar-shapes-title">
        <div className="avatar-section-head">
          <div>
            <div className="avatar-section-kicker">形象库</div>
            <h2 id="avatar-shapes-title">挑一个形象</h2>
            <p>点一张卡，会回到上方主预览。每张卡都会跟着状态动。</p>
          </div>
        </div>
        <div className="avatar-shape-grid">
          {FORM_CATALOG.map((item) => (
            <ShapeCard
              key={item.id}
              item={item}
              palette={resolvedPalette}
              active={form === item.id}
              reducedMotion={reduced}
              onSelect={selectForm}
            />
          ))}
        </div>
      </section>

      <section id="avatar-handoff" className="avatar-handoff" aria-labelledby="avatar-handoff-title">
        <div className="avatar-handoff-copy">
          <span className="avatar-section-kicker">形象确认</span>
          <h2 id="avatar-handoff-title">样子定了，就带走吧</h2>
          <p>下载动画参数和 SVG，或者把这份配置直接复制给 Agent。</p>
          <div className="avatar-handoff-summary">
            <span>
              <i style={{ background: resolvedPalette?.body || (tone === 'dark' ? '#f2eadf' : '#18181b') }} />
              {currentForm.label}
            </span>
            <span>{paletteName}</span>
            <span>{stateInfo.label}</span>
          </div>
          <div className="avatar-handoff-actions">
            <button type="button" className="avatar-primary-button" onClick={exportPackage}>
              导出动画包
            </button>
            <button type="button" className="avatar-secondary-button" onClick={downloadPreview}>
              下载 SVG
            </button>
          </div>
          <p className="avatar-feedback" aria-live="polite">
            {notice || '图片表面只留在当前页面，不会写进动画包。'}
          </p>
        </div>
        <div className="avatar-prompt-card">
          <pre>{`shape   ${form}
color   ${resolvedPalette?.body || `theme / ${tone}`}
eyes    ${resolvedPalette?.eye || (tone === 'dark' ? '#161513' : '#fffdf7')}
state   ${state}
motion  ${animationSummary.clips.join(' → ') || 'idle'}`}</pre>
          <button type="button" onClick={copyAgentPrompt}>复制给 Agent</button>
        </div>
      </section>

      <section id="avatar-states" className="avatar-gallery" aria-labelledby="avatar-states-title">
        <div className="avatar-section-head avatar-gallery-head">
          <div>
            <div className="avatar-section-kicker">状态陈列</div>
            <h2 id="avatar-states-title">按用途看状态</h2>
            <p>换表情、加变形，就能拼出不同状态。</p>
          </div>
          <div className="avatar-gallery-tabs" role="tablist" aria-label="状态分组">
            {STATE_GROUPS.map((item) => (
              <button
                key={item.id}
                type="button"
                role="tab"
                aria-selected={group === item.id}
                className={`avatar-gallery-tab${group === item.id ? ' is-active' : ''}`}
                onClick={() => setGroup(item.id)}
              >
                {item.label}<span>{item.states.length}</span>
              </button>
            ))}
          </div>
        </div>
        <div className="avatar-gallery-grid">
          {activeGroup.states.map((item) => (
            <StateCard
              key={item.id}
              item={item}
              form={form}
              depth={depth}
              palette={resolvedPalette}
              reducedMotion={reduced}
              active={state === item.id}
              onSelect={selectState}
            />
          ))}
        </div>
        <p className="avatar-gallery-note">
          每张卡都是实时预览，离开屏幕后会暂停。点一下，会把它带到上面的主舞台。
        </p>
      </section>

      <section className="avatar-sizes" aria-labelledby="avatar-sizes-title">
        <div className="avatar-sizes-head">
          <h2 id="avatar-sizes-title">尺寸对照</h2>
          <p>小尺寸只保留轮廓、眨眼和轻微呼吸；明显倾斜与视线留到大尺寸。</p>
        </div>
        <div className="avatar-size-scroll-note">横向滑动查看全部 →</div>
        <div className="avatar-size-strip">
          {SIZES.map((item) => (
            <div className="avatar-size-item" key={item.size}>
              <div className="avatar-size-art">
                <AvatarFigure
                  form={form}
                  size={item.size}
                  state={state}
                  tone="light"
                  depth={depth}
                  palette={resolvedPalette}
                  imageUrl={upload?.url}
                  reducedMotion={reduced}
                />
              </div>
              <strong>{item.label}</strong>
              <span>{item.detail}</span>
            </div>
          ))}
        </div>
      </section>

      <footer className="avatar-footer">
        <span>FizzDeck Avatar Lab · 第七版</span>
      </footer>
    </main>
  );
}
