import React, { useEffect, useId, useMemo, useRef } from 'react';
import { useReducedMotion } from '../stageshow/kit/reduced-motion.ts';
import {
  BRIDGE_SECONDS,
  EXPRESSION_PRESETS,
  blendExpressionPresets,
  bridgeMotion,
  sampleState,
  stateMeta,
} from './motion.js';
import {
  bodyLayers,
  eyeMetrics,
  localPoint,
  matrixString,
  polygonPath,
  pathFromPoints,
  planeAffine,
  projectLocal,
  rotationMatrix,
  specFor,
  squashAffine,
  surfaceNormalFromOutline,
  surfaceZFromOutline,
  translateAffine,
} from './shape3d.js';
import outlines from './shape-outlines.json';

const VIEW_SIZE = 171;
const BLINK_MS = 260;
const FRONT_EPSILON = 0.03;
const MESH_SHADE_COUNT = 10;
const MESH_PATH_COUNT = MESH_SHADE_COUNT;
const LIGHT = (() => {
  const length = Math.hypot(-0.5, 0.6, 0.62);
  return [-0.5 / length, 0.6 / length, 0.62 / length];
})();

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

function shapePhase(id) {
  let hash = 0;
  for (let index = 0; index < id.length; index += 1) {
    hash = (hash * 31 + id.charCodeAt(index)) >>> 0;
  }
  return (hash % 7200) / 1000;
}

function blinkAmount(now, start) {
  if (!start) return 0;
  const progress = clamp((now - start) / BLINK_MS, 0, 1);
  if (progress <= 0 || progress >= 1) return 0;
  return progress < 0.4 ? progress / 0.4 : 1 - (progress - 0.4) / 0.6;
}

function emptyActionPose() {
  return {
    pitch: 0,
    yaw: 0,
    lift: 0,
    squashX: 1,
    squashY: 1,
  };
}

function actionDuration(type) {
  if (type === 'spin') return 0.9;
  if (type === 'nod') return 0.5;
  return 0.62;
}

function sampleAction(action, now) {
  const pose = emptyActionPose();
  if (!action) return { pose, done: true };
  const turns = Math.max(1, action.turns || 1);
  const duration = action.type === 'spin'
    ? 0.9 + 0.4 * (turns - 1)
    : actionDuration(action.type);
  const progress = clamp((now - action.start) / (duration * 1000), 0, 1);
  if (progress >= 1) return { pose, done: true };

  if (action.type === 'spin') {
    pose.yaw = 180 * turns * (1 - Math.cos(Math.PI * progress));
  } else if (action.type === 'nod') {
    pose.pitch = 16 * Math.sin(Math.PI * progress) ** 2;
  } else {
    const arc = clamp((progress - 0.14) / 0.72, 0, 1);
    const compress =
      Math.sin(Math.PI * clamp(progress / 0.18, 0, 1)) ** 2
      + Math.sin(Math.PI * clamp((progress - 0.82) / 0.18, 0, 1)) ** 2;
    const stretch = Math.sin(Math.PI * clamp((progress - 0.18) / 0.64, 0, 1)) ** 2;
    pose.lift = 0.3 * Math.sin(Math.PI * arc);
    pose.squashX = 1 + 0.08 * compress - 0.04 * stretch;
    pose.squashY = 1 - 0.1 * compress + 0.06 * stretch;
  }

  return { pose, done: false };
}

function fallbackPalette(tone) {
  if (tone === 'dark') {
    return {
      body: '#f2eadf',
      bodyHi: '#fffaf0',
      bodyMid: '#f1eadd',
      bodyLo: '#cfc5b5',
      eye: '#161513',
      eyeGlow: 'rgba(255, 248, 235, 0.28)',
      shadow: 'rgba(0, 0, 0, 0.42)',
    };
  }
  return {
    body: '#18181b',
    bodyHi: '#3b3b40',
    bodyMid: '#161619',
    bodyLo: '#050506',
    eye: '#fffdf7',
    eyeGlow: 'rgba(255, 253, 247, 0.24)',
    shadow: 'rgba(23, 22, 20, 0.26)',
  };
}

function expressionTarget(name) {
  return EXPRESSION_PRESETS[name] || EXPRESSION_PRESETS.neutral;
}

function buildEyeLoops(expression, spec, openness, gaze = { x: 0, y: 0 }) {
  const metrics = eyeMetrics(spec);
  const widthScale = metrics.width / 0.26;
  const offsetScale = metrics.height / 0.57;
  const gapScale = metrics.gap / 0.64;
  const lid = clamp(openness, 0.02, 1);
  const gazeX = (gaze.x || 0) * spec.halfSize * 0.018;
  const gazeY = (gaze.y || 0) * spec.halfSize * 0.014;
  return [0, 1].map((index) => {
    const desc = expression?.[index] || expression?.[0];
    if (!desc) return null;
    const side = index === 0 ? -1 : 1;
    const tilt = desc.tilt || 0;
    const cos = Math.cos(tilt);
    const sin = Math.sin(tilt);
    const centerX = spec.center.x
      + side * (0.32 + (desc.off?.[0] || 0)) * gapScale * spec.halfSize;
    const centerY = spec.center.y
      + (Math.sin(metrics.shiftY || 0) - (desc.off?.[1] || 0) * offsetScale) * spec.halfSize;
    const scale = widthScale * spec.halfSize;
    const mapPoint = (x, y) => [
      centerX + side * (x * cos - y * sin) * scale + gazeX,
      centerY - (x * sin + y * cos) * scale * lid - gazeY,
    ];
    if (desc.oval?.[0] > 0 && desc.oval?.[1] > 0) {
      const points = Array.from({ length: 48 }, (_, pointIndex) => {
        const angle = (pointIndex / 48) * Math.PI * 2;
        return mapPoint(
          desc.oval[0] * Math.cos(angle),
          desc.oval[1] * Math.sin(angle) * lid,
        );
      });
      return {
        points,
        center: mapPoint(0, 0),
        closed: true,
        oval: true,
        width: 0,
      };
    }
    return {
      points: desc.pts.map(([x, y]) => mapPoint(x, y)),
      center: mapPoint(0, 0),
      closed: false,
      oval: false,
      width: 2 * (desc.wid || 0.13) * scale,
    };
  }).filter(Boolean);
}

function visibleRuns(points, visible) {
  const runs = [];
  let run = [];
  for (let index = 0; index < points.length; index += 1) {
    if (visible[index]) {
      run.push(points[index]);
    } else if (run.length) {
      runs.push(run);
      run = [];
    }
  }
  if (run.length) runs.push(run);
  return runs;
}

function runPath(run) {
  if (run.length === 1) {
    return `M${run[0][0].toFixed(2)} ${run[0][1].toFixed(2)}L${run[0][0].toFixed(2)} ${run[0][1].toFixed(2)}`;
  }
  return pathFromPoints(run);
}

function colorChannels(value, fallback) {
  const match = /^#?([0-9a-f]{3}|[0-9a-f]{6})$/i.exec(String(value || '').trim());
  const hex = match ? match[1] : fallback;
  const expanded = hex.length === 3
    ? hex.split('').map((letter) => `${letter}${letter}`).join('')
    : hex;
  return [
    parseInt(expanded.slice(0, 2), 16),
    parseInt(expanded.slice(2, 4), 16),
    parseInt(expanded.slice(4, 6), 16),
  ];
}

function mixRgb(from, to, amount) {
  const [red, green, blue] = from.map((channel, index) => Math.round(
    channel + (to[index] - channel) * amount,
  ));
  return `rgb(${red}, ${green}, ${blue})`;
}

function buildShadeColors(palette) {
  const low = colorChannels(palette.sideLo || palette.bodyLo, '101014');
  const high = colorChannels(palette.sideHi || palette.bodyHi, '36363c');
  return Array.from({ length: MESH_SHADE_COUNT }, (_, index) => (
    mixRgb(low, high, index / (MESH_SHADE_COUNT - 1))
  ));
}

function shadeIndex(dot) {
  const lit = clamp(dot, 0, 1);
  return Math.min(
    MESH_SHADE_COUNT - 1,
    Math.max(0, Math.round(lit * (MESH_SHADE_COUNT - 1))),
  );
}

function smoothClosedOutline(points) {
  if (points.length < 8) return points;
  const smoothed = [];
  for (let index = 0; index < points.length; index += 1) {
    const point = points[index];
    const next = points[(index + 1) % points.length];
    smoothed.push([
      point[0] * 0.75 + next[0] * 0.25,
      point[1] * 0.75 + next[1] * 0.25,
    ]);
    smoothed.push([
      point[0] * 0.25 + next[0] * 0.75,
      point[1] * 0.25 + next[1] * 0.75,
    ]);
  }
  return smoothed;
}

export function ShapeAvatar({
  shape,
  size = 160,
  state = 'idle',
  action = null,
  gazeRef = null,
  tone = 'light',
  palette = null,
  imageUrl = '',
  reducedMotion = false,
  className = '',
}) {
  const rootRef = useRef(null);
  const sphereRef = useRef(null);
  const meshPathRefs = useRef([]);
  const sphereGlossRef = useRef(null);
  const eyeRefs = useRef([]);
  const eyePathRefs = useRef([]);
  const stateRef = useRef(state);
  const gazePropRef = useRef(gazeRef);
  const reducedRef = useRef(reducedMotion);
  const stateStartRef = useRef(
    performance.now() - (size < 100 ? shapePhase(shape.id) * 1000 : 0),
  );
  const lastMotionRef = useRef(null);
  const bridgeRef = useRef(null);
  const actionRef = useRef(null);
  const triggeredActionRef = useRef(null);
  const blinkStartRef = useRef(0);
  const lookRef = useRef({ x: 0, y: 0 });
  const gazeCurrentRef = useRef({ x: 0, y: 0 });
  const headGazeRef = useRef({ x: 0, y: 0 });
  const faceRef = useRef({
    name: 'neutral',
    from: EXPRESSION_PRESETS.neutral,
    to: EXPRESSION_PRESETS.neutral,
    start: -Infinity,
  });
  const visibleRef = useRef(true);
  const systemReduced = useReducedMotion();
  const reduced = reducedMotion || systemReduced;
  const uid = useId().replace(/[^a-zA-Z0-9_-]/g, '') || 'shape';
  const bodyGradientId = `fizz-shape-body-${uid}`;
  const glossGradientId = `fizz-shape-gloss-${uid}`;
  const imagePatternId = `fizz-shape-image-${uid}`;
  const spec = useMemo(() => specFor(shape), [shape]);
  const layers = useMemo(() => bodyLayers(spec), [spec]);
  const outline = useMemo(() => outlines[shape.id] || [], [shape.id]);
  const meshOutline = useMemo(() => {
    let area = 0;
    for (let index = 0; index < outline.length; index += 1) {
      const [x, y] = outline[index];
      const [nextX, nextY] = outline[(index + 1) % outline.length];
      const localX = x - spec.center.x;
      const localY = -(y - spec.center.y);
      const nextLocalX = nextX - spec.center.x;
      const nextLocalY = -(nextY - spec.center.y);
      area += localX * nextLocalY - nextLocalX * localY;
    }
    return smoothClosedOutline(area >= 0 ? outline : [...outline].reverse());
  }, [outline, spec]);
  const info = stateMeta(state);
  const colors = palette || fallbackPalette(tone);
  const compact = size < 48;
  const gradientCenterX = spec.center.x - spec.halfSize * 0.34;
  const gradientCenterY = spec.center.y - spec.halfSize * 0.42;
  const gradientRadius = spec.halfSize * 1.62;
  const shadeColors = useMemo(() => buildShadeColors(colors), [colors]);

  useEffect(() => {
    gazePropRef.current = gazeRef;
  }, [gazeRef]);

  useEffect(() => {
    reducedRef.current = reduced;
    if (reduced) {
      blinkStartRef.current = 0;
      actionRef.current = null;
      lookRef.current = { x: 0, y: 0 };
      headGazeRef.current = { x: 0, y: 0 };
    }
  }, [reduced]);

  useEffect(() => {
    const now = performance.now();
    if (lastMotionRef.current && stateRef.current !== state) {
      bridgeRef.current = { from: lastMotionRef.current, start: now };
    }
    stateRef.current = state;
    stateStartRef.current = now;
  }, [state]);

  useEffect(() => {
    lastMotionRef.current = null;
    bridgeRef.current = null;
    lookRef.current = { x: 0, y: 0 };
    gazeCurrentRef.current = { x: 0, y: 0 };
    headGazeRef.current = { x: 0, y: 0 };
    faceRef.current = {
      name: 'neutral',
      from: EXPRESSION_PRESETS.neutral,
      to: EXPRESSION_PRESETS.neutral,
      start: -Infinity,
    };
  }, [shape]);

  useEffect(() => {
    if (!action?.id || triggeredActionRef.current === action.id) return;
    triggeredActionRef.current = action.id;
    if (reducedRef.current) return;
    if (action.type === 'blink') {
      blinkStartRef.current = performance.now();
      actionRef.current = null;
      return;
    }
    actionRef.current = {
      type: action.type,
      start: performance.now(),
    };
  }, [action?.id, action?.type]);

  useEffect(() => {
    const element = rootRef.current;
    if (!element) return undefined;
    if (typeof IntersectionObserver === 'undefined') {
      visibleRef.current = true;
      return undefined;
    }
    const observer = new IntersectionObserver(
      ([entry]) => {
        visibleRef.current = entry.isIntersecting;
      },
      { rootMargin: '120px' },
    );
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    let blinkTimer = 0;
    let saccadeTimer = 0;
    let saccadeReset = 0;

    const scheduleBlink = () => {
      blinkTimer = window.setTimeout(() => {
        if (!reducedRef.current && visibleRef.current) {
          blinkStartRef.current = performance.now();
        }
        scheduleBlink();
      }, 2800 + Math.random() * 3200);
    };

    const scheduleSaccade = () => {
      saccadeTimer = window.setTimeout(() => {
        const pointer = gazePropRef.current?.current;
        if (
          !reducedRef.current
          && visibleRef.current
          && stateRef.current === 'idle'
          && !pointer?.active
        ) {
          lookRef.current = {
            x: Math.random() * 2 - 1,
            y: Math.random() * 2 - 1,
          };
          saccadeReset = window.setTimeout(() => {
            lookRef.current = { x: 0, y: 0 };
          }, 420 + Math.random() * 720);
        }
        scheduleSaccade();
      }, 1900 + Math.random() * 2600);
    };

    scheduleBlink();
    scheduleSaccade();
    return () => {
      window.clearTimeout(blinkTimer);
      window.clearTimeout(saccadeTimer);
      window.clearTimeout(saccadeReset);
    };
  }, []);

  useEffect(() => {
    let frame = 0;
    let last = performance.now();
    let lastPaint = 0;

    const paint = (now, dt) => {
      let motion = sampleState(
        stateRef.current,
        reduced ? 0 : (now - stateStartRef.current) / 1000,
      );
      if (reduced) {
        bridgeRef.current = null;
      } else if (bridgeRef.current) {
        const progress = (now - bridgeRef.current.start) / (BRIDGE_SECONDS * 1000);
        if (progress >= 1) {
          bridgeRef.current = null;
        } else {
          motion = bridgeMotion(bridgeRef.current.from, motion, progress);
        }
      }
      lastMotionRef.current = motion;

      const pointer = gazePropRef.current?.current;
      const canGaze = !reduced && size >= 32;
      const targetGaze = pointer?.active
        ? { x: pointer.x, y: -pointer.y }
        : lookRef.current;
      const headTarget = pointer?.active
        ? { x: pointer.x, y: -pointer.y }
        : { x: 0, y: 0 };
      const gazeFollow = reduced ? 1 : 1 - Math.exp(-dt * (pointer?.active ? 14 : 6));
      const headFollow = reduced ? 1 : 1 - Math.exp(-dt * 11);
      if (canGaze) {
        gazeCurrentRef.current.x += (targetGaze.x - gazeCurrentRef.current.x) * gazeFollow;
        gazeCurrentRef.current.y += (targetGaze.y - gazeCurrentRef.current.y) * gazeFollow;
        headGazeRef.current.x += (headTarget.x - headGazeRef.current.x) * headFollow;
        headGazeRef.current.y += (headTarget.y - headGazeRef.current.y) * headFollow;
      } else {
        gazeCurrentRef.current.x *= 1 - gazeFollow;
        gazeCurrentRef.current.y *= 1 - gazeFollow;
        headGazeRef.current.x *= 1 - headFollow;
        headGazeRef.current.y *= 1 - headFollow;
      }

      const sampledAction = reduced
        ? { pose: emptyActionPose(), done: true }
        : sampleAction(actionRef.current, now);
      if (sampledAction.done && actionRef.current) actionRef.current = null;

      const manualBlink = reduced ? 0 : blinkAmount(now, blinkStartRef.current);
      if (blinkStartRef.current && now - blinkStartRef.current >= BLINK_MS) {
        blinkStartRef.current = 0;
      }
      const openness = clamp(1 - Math.max(motion.lids, manualBlink), 0.04, 1);
      const breathe = reduced ? 0 : Math.sin((now / 1000) * 1.45);
      const zoom = clamp((motion.scale?.[0] ?? 0.6) / 0.6, 0.72, 1.35) * (1 + breathe * 0.004);
      const gazeWeight = pointer?.active ? 0.82 : 0.24;
      const gazeX = gazeCurrentRef.current.x;
      const gazeY = gazeCurrentRef.current.y;
      const headGazeX = headGazeRef.current.x;
      const headGazeY = headGazeRef.current.y;
      const rotation = [
        motion.rotation[0] + headGazeY * -20 * gazeWeight + sampledAction.pose.pitch,
        motion.rotation[1] + headGazeX * 26 * gazeWeight + sampledAction.pose.yaw,
        motion.rotation[2],
      ];
      const matrix3 = rotationMatrix(rotation);
      const squash = [
        motion.squash[0] * sampledAction.pose.squashX,
        motion.squash[1] * sampledAction.pose.squashY,
      ];
      const anchorY = spec.center.y + (motion.squashAnchor < 0 ? spec.halfSize : 0);
      const offsetX =
        motion.position[0] * spec.halfSize
        + headGazeX * spec.halfSize * 0.042
        + breathe * 0.12;
      const offsetY =
        -motion.position[1] * spec.halfSize
        - sampledAction.pose.lift * spec.halfSize
        - headGazeY * spec.halfSize * 0.034
        + breathe * 0.4;

      const finish = (affine) => translateAffine(
        squashAffine(affine, squash, spec.center.x, anchorY),
        offsetX,
        offsetY,
      );
      const frontVisible = matrix3[8] > FRONT_EPSILON;

      if (spec.kind === 'sphere') {
        const base = [
          zoom,
          0,
          0,
          zoom,
          spec.center.x - zoom * spec.center.x,
          spec.center.y - zoom * spec.center.y,
        ];
        const sphereTransform = matrixString(finish(base));
        sphereRef.current?.setAttribute('transform', sphereTransform);
        sphereGlossRef.current?.setAttribute('transform', sphereTransform);
      } else {
        const rings = layers.map((layer) => {
          const ringScale = layer.scale * zoom;
          const z = layer.z * zoom;
          return meshOutline.map(([x, y]) => {
            const [localX, localY] = localPoint(x, y, z, spec);
            const scaledX = localX * ringScale;
            const scaledY = localY * ringScale;
            const rotatedX = matrix3[0] * scaledX + matrix3[1] * scaledY + matrix3[2] * z;
            const rotatedY = matrix3[3] * scaledX + matrix3[4] * scaledY + matrix3[5] * z;
            const rotatedZ = matrix3[6] * scaledX + matrix3[7] * scaledY + matrix3[8] * z;
            return [
              spec.center.x + (spec.center.x + rotatedX - spec.center.x) * squash[0] + offsetX,
              anchorY + (spec.center.y - rotatedY - anchorY) * squash[1] + offsetY,
              rotatedZ,
            ];
          });
        });
        const faces = [];
        const addFace = (corners) => {
          if (corners.length < 3) return;
          const ax = corners[1][0] - corners[0][0];
          const ay = corners[1][1] - corners[0][1];
          const az = corners[1][2] - corners[0][2];
          const bx = corners[2][0] - corners[0][0];
          const by = corners[2][1] - corners[0][1];
          const bz = corners[2][2] - corners[0][2];
          const nx = ay * bz - az * by;
          const ny = az * bx - ax * bz;
          const nz = ax * by - ay * bx;
          const length = Math.hypot(nx, ny, nz);
          if (length < 1e-7 || nz <= 1e-7) return;
          const normalX = nx / length;
          const normalY = ny / length;
          const normalZ = nz / length;
          const depth = corners.reduce((sum, point) => sum + point[2], 0) / corners.length;
          faces.push({
            d: polygonPath(corners.map(([x, y]) => [x, y])),
            shade: shadeIndex(
              normalX * LIGHT[0] + normalY * LIGHT[1] + normalZ * LIGHT[2],
            ),
            depth,
          });
        };

        for (let ringIndex = 0; ringIndex < rings.length - 1; ringIndex += 1) {
          const ring = rings[ringIndex];
          const next = rings[ringIndex + 1];
          for (let pointIndex = 0; pointIndex < ring.length; pointIndex += 1) {
            const nextIndex = (pointIndex + 1) % ring.length;
            addFace([
              ring[pointIndex],
              ring[nextIndex],
              next[nextIndex],
              next[pointIndex],
            ]);
          }
        }
        addFace([...rings[0]].reverse());
        addFace(rings[rings.length - 1]);
        faces.sort((first, second) => first.depth - second.depth);

        const faceBuckets = Array.from(
          { length: MESH_SHADE_COUNT },
          () => ({ d: '', depth: 0, count: 0, shade: 0 }),
        );
        faces.forEach((face) => {
          const bucket = faceBuckets[face.shade];
          bucket.d += face.d;
          bucket.depth += face.depth;
          bucket.count += 1;
          bucket.shade = face.shade;
        });
        const faceGroups = faceBuckets
          .filter((bucket) => bucket.count > 0)
          .map((bucket) => ({ ...bucket, depth: bucket.depth / bucket.count }))
          .sort((first, second) => first.depth - second.depth);
        meshPathRefs.current.forEach((path, index) => {
          if (!path) return;
          const group = faceGroups[index];
          const fill = imageUrl && group
            ? `url(#${imagePatternId})`
            : (group ? shadeColors[group.shade] : 'none');
          path.setAttribute('d', group?.d || '');
          path.setAttribute('opacity', group ? '1' : '0');
          path.setAttribute('fill', fill);
          path.setAttribute('stroke', fill);
          path.setAttribute('stroke-width', group ? '0.35' : '0');
          path.setAttribute('stroke-linejoin', 'round');
        });
      }

      sphereGlossRef.current?.setAttribute(
        'opacity',
        imageUrl ? '0.22' : String(clamp(0.9 - Math.abs(rotation[1]) / 240, 0.58, 0.9)),
      );

      const targetExpression = motion.expression || 'neutral';
      if (targetExpression !== faceRef.current.name) {
        const current = faceRef.current.progress >= 1
          ? faceRef.current.to
          : blendExpressionPresets(
            faceRef.current.from,
            faceRef.current.to,
            clamp(faceRef.current.progress || 0, 0, 1),
          ).preset;
        faceRef.current = {
          name: targetExpression,
          from: current || expressionTarget(targetExpression),
          to: expressionTarget(targetExpression),
          start: now,
          progress: 0,
        };
      }
      const faceProgress = clamp((now - faceRef.current.start) / 280, 0, 1);
      faceRef.current.progress = faceProgress;
      const faceBlend = faceProgress >= 1
        ? { preset: faceRef.current.to, dip: 1 }
        : blendExpressionPresets(faceRef.current.from, faceRef.current.to, faceProgress);
      const expression = faceBlend.preset;
      const eyeOpenness = openness * (faceBlend.dip ?? 1);
      const eyes = buildEyeLoops(
        expression,
        spec,
        eyeOpenness,
        gazeCurrentRef.current,
      );
      const frontSeat = spec.kind === 'extrusion';
      eyes.forEach((eye, index) => {
        const group = eyeRefs.current[index];
        const path = eyePathRefs.current[index];
        if (!group || !path || !eye) return;
        if (frontSeat) {
          const affine = planeAffine(spec, matrix3, spec.faceZ * zoom, zoom);
          const final = finish(affine);
          group.setAttribute('transform', matrixString(final));
          group.setAttribute('opacity', frontVisible ? '1' : '0');
          path.setAttribute(
            'd',
            eye.oval
              ? `${pathFromPoints(eye.points)}Z`
              : pathFromPoints(eye.points),
          );
          path.setAttribute('fill', eye.oval ? colors.eye : 'none');
          path.setAttribute('stroke', eye.oval ? 'none' : colors.eye);
          path.setAttribute('stroke-width', String(eye.oval ? 0 : eye.width));
        } else {
          const scale = zoom * Math.sqrt(Math.abs(squash[0] * squash[1]));
          const facing = clamp(matrix3[8], 0.2, 1);
          const visible = [];
          const points = eye.points.map(([x, y], pointIndex) => {
            const z = surfaceZFromOutline(spec, outline, x, y);
            const normal = surfaceNormalFromOutline(spec, outline, x, y);
            const normalZ = (
              matrix3[6] * normal[0]
              + matrix3[7] * normal[1]
              + matrix3[8] * normal[2]
            );
            visible[pointIndex] = normalZ > 0.055;
            const projected = projectLocal(
              localPoint(x, y, z, spec),
              matrix3,
              spec,
              zoom,
            );
            return [
              spec.center.x + (projected[0] - spec.center.x) * squash[0] + offsetX,
              anchorY + (projected[1] - anchorY) * squash[1] + offsetY,
            ];
          });
          let pathData = '';
          if (eye.oval) {
            const centerVisible = visible[Math.floor(visible.length / 2)] ?? false;
            if (centerVisible) pathData = `${pathFromPoints(points)}Z`;
          } else {
            pathData = visibleRuns(points, visible).map(runPath).join('');
          }
          group.removeAttribute('transform');
          group.setAttribute('opacity', pathData ? '1' : '0');
          path.setAttribute('d', pathData);
          path.setAttribute('fill', eye.oval ? colors.eye : 'none');
          path.setAttribute('stroke', eye.oval ? 'none' : colors.eye);
          path.setAttribute('stroke-width', String(eye.width * scale * facing));
        }
      });

      if (rootRef.current) {
        rootRef.current.setAttribute('data-expression', targetExpression);
        rootRef.current.setAttribute('data-motion', motion.clipName || stateRef.current);
        rootRef.current.setAttribute('data-front', frontVisible ? '1' : '0');
      }
    };

    if (reduced) {
      paint(performance.now(), 1 / 60);
      return undefined;
    }

    const tick = (now) => {
      frame = window.requestAnimationFrame(tick);
      if (document.hidden || !visibleRef.current) {
        last = now;
        return;
      }
      if (compact && now - lastPaint < 1000 / 30) return;
      lastPaint = now;
      const dt = clamp((now - last) / 1000, 0.001, 0.05);
      last = now;
      paint(now, dt);
    };

    frame = window.requestAnimationFrame(tick);
    return () => window.cancelAnimationFrame(frame);
  }, [compact, imageUrl, layers, reduced, shape, size, spec, state]);

  return (
    <div
      ref={rootRef}
      className={`fizz-shape${className ? ` ${className}` : ''}`}
      style={{ '--size': `${size}px`, '--shape-shadow': colors.shadow }}
      data-tone={tone}
      data-compact={compact ? 'true' : undefined}
      data-reduced={reduced ? 'true' : undefined}
      data-expression={info.expression}
      data-shape={shape.id}
      role="img"
      aria-label={`FizzDeck ${shape.label} 头像，当前状态：${info.label}`}
    >
      <div className="fizz-shape-shadow" aria-hidden="true" />
      <svg className="fizz-shape-scene" viewBox={`0 0 ${VIEW_SIZE} ${VIEW_SIZE}`} aria-hidden="true">
        <defs>
          <radialGradient
            id={bodyGradientId}
            gradientUnits="userSpaceOnUse"
            cx={gradientCenterX}
            cy={gradientCenterY}
            r={gradientRadius}
          >
            <stop offset="0" stopColor={colors.bodyHi} />
            <stop offset="0.52" stopColor={colors.bodyMid} />
            <stop offset="1" stopColor={colors.bodyLo} />
          </radialGradient>
          <radialGradient
            id={glossGradientId}
            gradientUnits="userSpaceOnUse"
            cx={gradientCenterX}
            cy={gradientCenterY}
            r={gradientRadius * 0.62}
          >
            <stop offset="0" stopColor="#fff" stopOpacity={imageUrl ? 0.24 : 0.22} />
            <stop offset="0.46" stopColor="#fff" stopOpacity="0.05" />
            <stop offset="1" stopColor="#fff" stopOpacity="0" />
          </radialGradient>
          {imageUrl && (
            <pattern
              id={imagePatternId}
              patternUnits="userSpaceOnUse"
              x="0"
              y="0"
              width={VIEW_SIZE}
              height={VIEW_SIZE}
            >
              <image
                href={imageUrl}
                x="0"
                y="0"
                width={VIEW_SIZE}
                height={VIEW_SIZE}
                preserveAspectRatio="xMidYMid slice"
              />
            </pattern>
          )}
        </defs>
        <g className="fizz-shape-art" data-volume="projected" transform={shape.transform || undefined}>
          {spec.kind === 'sphere' ? (
            <ellipse
              ref={sphereRef}
              className="fizz-shape-sphere"
              cx={spec.center.x}
              cy={spec.center.y}
              rx={spec.halfSize}
              ry={spec.halfSize}
              fill={imageUrl ? `url(#${imagePatternId})` : `url(#${bodyGradientId})`}
            />
          ) : (
            <g className="fizz-shape-mesh">
              {Array.from({ length: MESH_PATH_COUNT }, (_, index) => (
                <path
                  key={`${shape.id}-mesh-${index}`}
                  ref={(node) => {
                    meshPathRefs.current[index] = node;
                  }}
                  fill="none"
                  stroke="none"
                  fillRule="nonzero"
                />
              ))}
            </g>
          )}
          {spec.kind === 'sphere' && (
            <ellipse
              ref={sphereGlossRef}
              className="fizz-shape-gloss"
              cx={spec.center.x}
              cy={spec.center.y}
              rx={spec.halfSize}
              ry={spec.halfSize}
              fill={`url(#${glossGradientId})`}
              opacity="0.8"
            />
          )}
          <g className="fizz-shape-eyes">
            {[0, 1].map((index) => (
              <g
                key={`${shape.id}-eye-${index}`}
                ref={(node) => {
                  eyeRefs.current[index] = node;
                }}
              >
                <path
                  ref={(node) => {
                    eyePathRefs.current[index] = node;
                  }}
                  fill="none"
                  stroke={colors.eye}
                  strokeWidth="0"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  style={{ filter: `drop-shadow(0 0 1.4px ${colors.eyeGlow})` }}
                />
              </g>
            ))}
          </g>
        </g>
      </svg>
    </div>
  );
}
