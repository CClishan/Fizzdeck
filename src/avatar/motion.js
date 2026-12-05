import motionData from './grok-motion.json';
import expressionData from './grok-expressions.json';
import { ALL_STATES, CURATED_STATES, stateDefinition } from './states.js';

const DEFAULT_EASE = [0.42, 0, 0.58, 1];
const BRIDGE_EASE = [0.4, 0, 0.2, 1];
const FACE_EASE = [0.4, 0.06, 0.18, 1];
const BLINK_SECONDS = 0.26;
export const BRIDGE_SECONDS = 0.35;
export const FACE_MORPH_SECONDS = 0.28;
const TRACK_ALIASES = motionData.aliases;
const EXPRESSION_ALIASES = motionData.expressionAliases;
const EXPRESSION_NAMES = new Set(motionData.expressionNames);

export const EXPRESSION_PRESETS = expressionData;
export const EYE_GEOMETRY_SCALE = { x: 28, y: 50 };

const EXPRESSION_LABELS = {
  neutral: '平静',
  happy: '开心',
  surprised: '惊讶',
  sad: '难过',
  sleepy: '困倦',
  squinted: '眯眼',
  calm: '放松',
  inspecting: '审视',
  confused: '困惑',
};

export const EXPRESSION_CATALOG = motionData.expressionNames.map((id) => ({
  id,
  label: EXPRESSION_LABELS[id] || id,
}));

export const MOTION_STATES = CURATED_STATES;

function cubicBezierAt(x1, y1, x2, y2, time) {
  if (time <= 0) return 0;
  if (time >= 1) return 1;
  const curveX = (t) => 3 * (1 - t) * (1 - t) * t * x1 + 3 * (1 - t) * t * t * x2 + t * t * t;
  const curveY = (t) => 3 * (1 - t) * (1 - t) * t * y1 + 3 * (1 - t) * t * t * y2 + t * t * t;
  let low = 0;
  let high = 1;
  for (let index = 0; index < 18; index += 1) {
    const middle = (low + high) / 2;
    if (curveX(middle) < time) low = middle;
    else high = middle;
  }
  return curveY((low + high) / 2);
}

function normalizeEase(ease) {
  return Array.isArray(ease) && ease.length === 4 ? ease : DEFAULT_EASE;
}

function sampleTrack(track, time) {
  if (!track?.length) return null;
  if (time <= track[0].t) return track[0].v;
  const last = track[track.length - 1];
  if (time >= last.t) return last.v;
  let index = 0;
  while (index < track.length - 2 && track[index + 1].t <= time) index += 1;
  const from = track[index];
  const to = track[index + 1];
  const progress = Math.max(0, Math.min(1, (time - from.t) / Math.max(to.t - from.t, 1e-9)));
  const eased = cubicBezierAt(...normalizeEase(from.ease), progress);
  return from.v.map((value, valueIndex) => value + (to.v[valueIndex] - value) * eased);
}

function wrapTime(elapsed, duration) {
  if (!duration || duration <= 0) return 0;
  return ((Math.max(0, elapsed) % duration) + duration) % duration;
}

function normalizeExpression(name) {
  if (typeof name !== 'string') return 'neutral';
  const key = name.trim().toLowerCase();
  const resolved = EXPRESSION_ALIASES[key] || key;
  return EXPRESSION_NAMES.has(resolved) ? resolved : 'neutral';
}

function compileClip(clip) {
  const tracks = {};
  const expressions = [];
  for (const [sourceKey, keyframes] of Object.entries(clip.tracks || {})) {
    const trackName = TRACK_ALIASES[sourceKey] || sourceKey;
    if (trackName === 'expression') {
      for (const keyframe of keyframes) {
        if (keyframe.v !== 'blink') {
          expressions.push({ t: keyframe.t, name: normalizeExpression(keyframe.v) });
        }
      }
      continue;
    }
    tracks[trackName] = keyframes.map((keyframe) => ({
      t: keyframe.t,
      v: Array.isArray(keyframe.v) ? keyframe.v : [keyframe.v],
      ease: normalizeEase(keyframe.ease),
    }));
  }

  const blinkEvents = (clip.tracks?.expression || []).filter((keyframe) => keyframe.v === 'blink');
  if (blinkEvents.length) {
    const lids = tracks.lids ? [...tracks.lids] : [];
    for (const event of blinkEvents) {
      lids.push(
        { t: event.t, v: [0], ease: DEFAULT_EASE },
        { t: event.t + BLINK_SECONDS * 0.45, v: [1], ease: DEFAULT_EASE },
        { t: event.t + BLINK_SECONDS, v: [0], ease: DEFAULT_EASE },
      );
    }
    lids.sort((a, b) => a.t - b.t);
    tracks.lids = lids;
  }
  expressions.sort((a, b) => a.t - b.t);
  return {
    name: clip.name,
    duration: clip.duration,
    restTime: clip.restTime,
    tracks,
    expressions,
  };
}

const CLIPS = Object.fromEntries(motionData.clips.map((clip) => [clip.name, compileClip(clip)]));

export const CLIP_CATALOG = motionData.clips
  .map((clip) => ({ name: clip.name, duration: clip.duration }))
  .sort((a, b) => a.name.localeCompare(b.name));

export const CLIP_USAGE = Object.fromEntries(
  CLIP_CATALOG.map(({ name }) => [
    name,
    ALL_STATES.filter((state) => state.clips.includes(name)).length,
  ]),
);

export function sampleClip(name, time, fallbackExpression = 'neutral') {
  const clip = CLIPS[name];
  if (!clip) {
    return {
      rotation: [0, 0, 0],
      position: [0, 0],
      squash: [1, 1],
      scale: null,
      lids: 0,
      expression: fallbackExpression,
      clipName: name,
      localTime: time,
      duration: 0,
      totalDuration: 0,
      stateElapsed: time,
      clipIndex: 0,
      clipDuration: 0,
      clips: [],
    };
  }
  let expression = fallbackExpression;
  for (const event of clip.expressions) {
    if (event.t > time + 1e-9) break;
    expression = event.name;
  }
  const lids = sampleTrack(clip.tracks.lids, time)?.[0] || 0;
  return {
    rotation: sampleTrack(clip.tracks.rotation, time) || [0, 0, 0],
    position: sampleTrack(clip.tracks.position, time) || [0, 0],
    squash: sampleTrack(clip.tracks.squash, time) || [1, 1],
    scale: sampleTrack(clip.tracks.zoom, time),
    lids: Math.max(0, Math.min(1, lids)),
    expression,
    clipName: clip.name,
    localTime: time,
    duration: clip.duration,
    totalDuration: clip.duration,
    stateElapsed: time,
    clipIndex: 0,
    clipDuration: clip.duration,
    clips: [clip.name],
  };
}

export function sampleClipLoop(name, elapsed, fallbackExpression = 'neutral') {
  const clip = CLIPS[name];
  if (!clip) return sampleClip(name, 0, fallbackExpression);
  const localTime = wrapTime(elapsed, clip.duration);
  return {
    ...sampleClip(name, localTime, fallbackExpression),
    stateId: `clip:${name}`,
    stateExpression: fallbackExpression,
    totalDuration: clip.duration,
    stateElapsed: localTime,
    clipIndex: 0,
    clipDuration: clip.duration,
    clips: [name],
  };
}

export function bridgeMotion(from, to, progress) {
  if (!from) return to;
  const t = cubicBezierAt(...BRIDGE_EASE, Math.max(0, Math.min(1, progress)));
  const fromScale = from.scale || [0.6];
  const toScale = to.scale || [0.6];
  const blend = (start, end) => start.map((value, index) => (
    value + ((end[index] ?? value) - value) * t
  ));
  const blendRotation = from.rotation.map((value, index) => {
    const target = to.rotation[index] ?? value;
    const nearest = target + 360 * Math.round((value - target) / 360);
    return value + (nearest - value) * t;
  });
  return {
    ...to,
    rotation: blendRotation,
    position: blend(from.position, to.position),
    squash: blend(from.squash, to.squash),
    scale: to.scale || from.scale ? blend(fromScale, toScale) : null,
    lids: from.lids + (to.lids - from.lids) * t,
    expression: to.expression,
  };
}

function lerp(from, to, progress) {
  return from + (to - from) * progress;
}

function hashSeed(value) {
  let hash = 2166136261;
  for (let index = 0; index < value.length; index += 1) {
    hash ^= value.charCodeAt(index);
    hash = Math.imul(hash, 16777619);
  }
  return hash >>> 0;
}

function shuffleClips(clips, stateId, cycle) {
  if (clips.length < 2) return clips;
  let seed = hashSeed(`${stateId}:${cycle}`);
  const random = () => {
    seed += 0x6d2b79f5;
    let value = seed;
    value = Math.imul(value ^ (value >>> 15), value | 1);
    value ^= value + Math.imul(value ^ (value >>> 7), value | 61);
    return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
  };
  const shuffled = [...clips];
  for (let index = shuffled.length - 1; index > 0; index -= 1) {
    const swapIndex = Math.floor(random() * (index + 1));
    [shuffled[index], shuffled[swapIndex]] = [shuffled[swapIndex], shuffled[index]];
  }
  return shuffled;
}

export function blendExpressionPresets(from, to, progress) {
  const t = cubicBezierAt(...FACE_EASE, Math.max(0, Math.min(1, progress)));
  const fromEyes = Array.isArray(from) ? from : EXPRESSION_PRESETS.neutral;
  const toEyes = Array.isArray(to) ? to : EXPRESSION_PRESETS.neutral;
  const hasOval = fromEyes.some((eye) => eye.oval) || toEyes.some((eye) => eye.oval);

  if (hasOval) {
    return {
      preset: t < 0.5 ? fromEyes : toEyes,
      dip: 1 - Math.sin(Math.PI * t) ** 2 * 0.96,
    };
  }

  return {
    preset: fromEyes.map((eye, eyeIndex) => {
      const target = toEyes[eyeIndex] || toEyes[0];
      return {
        off: [
          lerp(eye.off[0], target.off[0], t),
          lerp(eye.off[1], target.off[1], t),
        ],
        wid: lerp(eye.wid, target.wid, t),
        pts: eye.pts.map(([x, y], pointIndex) => {
          const targetPoint = target.pts[pointIndex] || target.pts[0];
          return [
            lerp(x, targetPoint[0], t),
            lerp(y, targetPoint[1], t),
          ];
        }),
      };
    }),
    dip: 1,
  };
}

export function sampleState(stateId, elapsed, fallbackExpression = null) {
  if (stateId?.startsWith('clip:')) {
    return sampleClipLoop(
      stateId.slice(5),
      elapsed,
      fallbackExpression || 'neutral',
    );
  }
  if (stateId?.startsWith('expr:')) {
    const expression = normalizeExpression(stateId.slice(5));
    return {
      ...sampleClipLoop('Idle_B', elapsed, expression),
      stateId,
      stateExpression: expression,
    };
  }

  const state = stateDefinition(stateId) || MOTION_STATES[0];
  const fallback = fallbackExpression || state.expression || 'neutral';
  const sourceClips = state.clips.map((name) => CLIPS[name]).filter(Boolean);
  if (!sourceClips.length) {
    return {
      ...sampleClip('', 0, fallback),
      stateId: state.id,
      stateExpression: fallback,
      totalDuration: 0,
      stateElapsed: 0,
      clipIndex: 0,
      clipDuration: 0,
      clips: [],
    };
  }
  const totalDuration = sourceClips.reduce((sum, clip) => sum + clip.duration, 0);
  const cycle = totalDuration > 0 ? Math.floor(Math.max(0, elapsed) / totalDuration) : 0;
  const clips = shuffleClips(sourceClips, state.id, cycle);
  const time = wrapTime(elapsed, totalDuration);
  let offset = 0;
  for (let index = 0; index < clips.length; index += 1) {
    const clip = clips[index];
    if (time < offset + clip.duration || index === clips.length - 1) {
      const frame = sampleClip(clip.name, time - offset, fallback);
      return {
        ...frame,
        stateId: state.id,
        stateExpression: fallback,
        stateElapsed: time,
        totalDuration,
        clipIndex: index,
        clipDuration: clip.duration,
        clips: clips.map((item) => item.name),
      };
    }
    offset += clip.duration;
  }
  return {
    ...sampleClip(clips[0].name, 0, fallback),
    stateId: state.id,
    stateExpression: fallback,
    stateElapsed: 0,
    totalDuration,
    clipIndex: 0,
    clipDuration: clips[0].duration,
    clips: clips.map((item) => item.name),
  };
}

export function expressionPreset(name) {
  return EXPRESSION_PRESETS[name] || EXPRESSION_PRESETS.neutral;
}

export function expressionLabel(name) {
  return EXPRESSION_LABELS[name] || name;
}

export function stateMeta(stateId) {
  if (stateId?.startsWith('clip:')) {
    const name = stateId.slice(5);
    const clip = CLIPS[name];
    return {
      id: stateId,
      label: 'Clip 播放',
      detail: clip ? `单条 clip 循环 · ${clip.duration.toFixed(1)}s` : '未知 clip',
      expression: 'neutral',
      clips: clip ? [name] : [],
      isClip: true,
    };
  }
  if (stateId?.startsWith('expr:')) {
    const expression = normalizeExpression(stateId.slice(5));
    return {
      id: stateId,
      label: `表情 · ${expressionLabel(expression)}`,
      detail: 'Idle_B 循环 · 使用覆盖表情',
      expression,
      clips: ['Idle_B'],
      isExpression: true,
    };
  }
  return stateDefinition(stateId) || MOTION_STATES[0];
}
