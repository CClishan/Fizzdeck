import React, { useCallback, useEffect, useRef, useState } from 'react';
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
import { OctopusAvatar } from './OctopusAvatar.jsx';
import { SquircleAvatar } from './SquircleAvatar.jsx';

const ACTIONS = [
  { id: 'blink', label: '眨眼' },
  { id: 'nod', label: '点头' },
  { id: 'bounce', label: '弹跳' },
  { id: 'spin', label: '转圈' },
];

const FORMS = [
  { id: 'octopus', label: '章鱼 3D', detail: '放样软包，可转动' },
  { id: 'squircle', label: 'Squircle', detail: '超椭圆挤出，可调厚度' },
];

const SIZES = [
  { size: 24, label: '24 px', detail: '菜单栏' },
  { size: 32, label: '32 px', detail: '侧栏' },
  { size: 48, label: '48 px', detail: '头像' },
  { size: 64, label: '64 px', detail: '卡片' },
  { size: 96, label: '96 px', detail: '分享卡' },
  { size: 128, label: '128 px', detail: '首屏' },
];

function formatTrack(values) {
  if (values == null) return '—';
  const list = Array.isArray(values) ? values : [values];
  return list
    .map((value) => (Number.isFinite(value) ? Number(value).toFixed(2) : '—'))
    .join(' / ');
}

function StateCard({ item, form, depth, reducedMotion, active, onSelect }) {
  const [action, setAction] = useState(null);
  const actionId = useRef(0);
  const Avatar = form === 'octopus' ? OctopusAvatar : SquircleAvatar;
  const tags = [
    item.face ? `face ${item.face}` : null,
    item.morph ? `morph ${item.morph}` : null,
    item.next ? `→ ${item.next}${item.holdSeconds ? ` ${item.holdSeconds}s` : ''}` : null,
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
        <Avatar
          size={56}
          state={item.id}
          action={action}
          depth={depth}
          tone="light"
          reducedMotion={reducedMotion}
        />
      </span>
      <span className="avatar-state-card-copy">
        <strong>{item.label}</strong>
        <code>{item.id}</code>
        <span className="avatar-state-card-tags">
          {tags.join(' · ') || `${item.clips.length} clip`}
        </span>
      </span>
    </button>
  );
}

export function AvatarLab() {
  const [state, setState] = useState('idle');
  const [form, setForm] = useState('octopus');
  const [octopusDepth, setOctopusDepth] = useState(1);
  const [squircleDepth, setSquircleDepth] = useState(1);
  const [action, setAction] = useState(null);
  const [tone, setTone] = useState('light');
  const [forceReduced, setForceReduced] = useState(false);
  const [group, setGroup] = useState('lifecycle');
  const [frame, setFrame] = useState(() => ({ ...sampleState('idle', 0), clock: 0 }));
  const systemReduced = useReducedMotion();
  const gazeRef = useRef({ x: 0, y: 0, active: false });
  const stageRef = useRef(null);
  const actionId = useRef(0);
  const baseStateRef = useRef('idle');
  const reduced = systemReduced || forceReduced;
  const Avatar = form === 'octopus' ? OctopusAvatar : SquircleAvatar;
  const depth = form === 'octopus' ? octopusDepth : squircleDepth;
  const setDepth = form === 'octopus' ? setOctopusDepth : setSquircleDepth;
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

  const trigger = useCallback((type) => {
    actionId.current += 1;
    setAction({ type, id: actionId.current });
  }, []);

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

  return (
    <main className="avatar-lab">
      <header className="avatar-lab-head">
        <a className="avatar-lab-back" href="https://koroo.top/fizzdeck">
          <span aria-hidden="true">←</span>
          FizzDeck
        </a>
        <div className="avatar-lab-kicker">FizzDeck / Avatar Lab</div>
        <h1>让 logo 活一下</h1>
        <p>
          28 条 clip、9 个表情、13 种形变、53 个状态，全部跑同一台轨道求值器。
          <span className="avatar-lab-note">程序化 SVG，不使用动画库。</span>
        </p>
        <div className="avatar-badges" aria-label="引擎能力">
          <span>{CLIP_CATALOG.length} 条 clip</span>
          <span>{EXPRESSION_CATALOG.length} 个表情</span>
          <span>{Object.keys(MORPH_KINDS).length} 种 morph</span>
          <span>{ALL_STATES.length} 个状态</span>
          <span>0 动画库</span>
        </div>
      </header>

      <section className="avatar-lab-grid">
        <div
          ref={stageRef}
          className="avatar-stage"
          data-tone={tone}
          onPointerMove={handlePointerMove}
          onPointerLeave={handlePointerLeave}
          onClick={handleStageClick}
          role="presentation"
        >
          <div className="avatar-stage-meta">
            <span className="avatar-stage-live"><i />LIVE</span>
            <span>240 px · {reduced ? 'STATIC' : '60 FPS'}</span>
          </div>
          <div className="avatar-stage-center">
            <MorphDecor morph={stateInfo.morph} reducedMotion={reduced}>
              <Avatar
                size={240}
                state={state}
                action={action}
                gazeRef={gazeRef}
                depth={depth}
                tone={tone}
                reducedMotion={forceReduced}
              />
            </MorphDecor>
          </div>
          <div className="avatar-stage-hint">
            <span>移动鼠标 · 点击点头</span>
            <span className="avatar-stage-state">
              {stateInfo.label}{currentClip ? ` · ${currentClip}` : ''}
            </span>
          </div>
        </div>

        <aside className="avatar-panel">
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
                全量 {ALL_STATES.length} 种 ↓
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
              <h2>形象</h2>
              <span>{FORMS.length} 种</span>
            </div>
            <div className="avatar-toggle-row">
              {FORMS.map((item) => (
                <button
                  key={item.id}
                  type="button"
                  className={`avatar-toggle${form === item.id ? ' is-active' : ''}`}
                  onClick={() => setForm(item.id)}
                  title={item.detail}
                >
                  {item.label}
                </button>
              ))}
            </div>
            <label className="avatar-depth">
              <span className="avatar-depth-head">
                <span>{form === 'octopus' ? '深度' : '厚度'}</span>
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
                <span>片</span>
                <span>{form === 'octopus' ? '包' : '块'}</span>
              </span>
            </label>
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
        </aside>
      </section>

      <section className="avatar-engine" aria-labelledby="avatar-engine-title">
        <div className="avatar-section-head">
          <div>
            <div className="avatar-section-kicker">Engine assets</div>
            <h2 id="avatar-engine-title">把 clip、表情和轨道摊开</h2>
          </div>
          <p>每条 clip 都是独立的时间轨道；表情和状态只是不同的组合方式。</p>
        </div>

        <div className="avatar-engine-grid">
          <section className="avatar-engine-panel">
            <div className="avatar-engine-head">
              <div>
                <span className="avatar-engine-kicker">Clip bank</span>
                <h3>{CLIP_CATALOG.length} 条循环</h3>
              </div>
              <button type="button" className="avatar-mini-button" onClick={restoreState}>
                跟随状态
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
                <span className="avatar-engine-kicker">Face bank</span>
                <h3>{EXPRESSION_CATALOG.length} 个表情</h3>
              </div>
              <button type="button" className="avatar-mini-button" onClick={restoreState}>
                跟随状态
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
              表情覆盖会跑 Idle_B，方便单独核对眼型；退出后回到当前状态。
            </p>
          </section>

          <section className="avatar-engine-panel avatar-readout">
            <div className="avatar-engine-head">
              <div>
                <span className="avatar-engine-kicker">Frame telemetry</span>
                <h3>当前帧</h3>
              </div>
              <span className="avatar-live-pill"><i />LIVE</span>
            </div>

            <div className="avatar-readout-identity">
              <strong>{stateInfo.label}</strong>
              <code>{state}</code>
            </div>

            <div className="avatar-readout-rows">
              <div><span>clip</span><code>{currentClip || '—'}</code></div>
              <div><span>expression</span><code>{expressionLabel(expressionName)}</code></div>
              <div>
                <span>morph</span>
                <code>{morphKind ? `${stateInfo.morph} → ${morphKind}` : '—'}</code>
              </div>
              <div><span>rotation</span><code>{formatTrack(live.rotation)}</code></div>
              <div><span>position</span><code>{formatTrack(live.position)}</code></div>
              <div><span>squash</span><code>{formatTrack(live.squash)}</code></div>
              <div><span>lids</span><code>{formatTrack(live.lids)}</code></div>
              <div>
                <span>transition</span>
                <code>
                  bridge {BRIDGE_SECONDS.toFixed(2)}s · face {FACE_MORPH_SECONDS.toFixed(2)}s
                </code>
              </div>
              {autoRemaining != null && (
                <div>
                  <span>auto</span>
                  <code>
                    {reduced
                      ? `${stateInfo.next} · paused`
                      : `${stateInfo.next} · ${autoRemaining.toFixed(1)}s`}
                  </code>
                </div>
              )}
            </div>

            <div className="avatar-clip-sequence-label">
              <span>状态序列</span>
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
      </section>

      <section id="avatar-states" className="avatar-gallery" aria-labelledby="avatar-states-title">
        <div className="avatar-section-head avatar-gallery-head">
          <div>
            <div className="avatar-section-kicker">State museum</div>
            <h2 id="avatar-states-title">{ALL_STATES.length} 个状态，分组看全</h2>
            <p>底层只有 28 条 clip。状态靠 clip 池 × 表情 × 形变组合，不是 53 段独立动画。</p>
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
              reducedMotion={reduced}
              active={state === item.id}
              onSelect={selectState}
            />
          ))}
        </div>
        <p className="avatar-gallery-note">
          卡片里是同一台引擎的实时实例，离屏会自动停帧。点一下会戳它，并同步上方主舞台。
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
                <Avatar
                  size={item.size}
                  state={state}
                  tone="light"
                  depth={depth}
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
        <span>FizzDeck Avatar Lab · 第四版</span>
        <span>53 状态 · 28 clip · 9 表情 · 13 morph · Web 发布</span>
      </footer>
    </main>
  );
}
