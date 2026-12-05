import React, { useEffect, useId, useRef } from 'react';
import { useReducedMotion } from '../stageshow/kit/reduced-motion.ts';
import {
  BRIDGE_SECONDS,
  EYE_GEOMETRY_SCALE,
  FACE_MORPH_SECONDS,
  blendExpressionPresets,
  bridgeMotion,
  expressionPreset,
  sampleState,
  stateMeta,
} from './motion.js';

const VIEW = { width: 84.47, height: 78.4, cx: 42.23015, cy: 39.1991, halfH: 39.1991 };
const DEPTH_UNIT = VIEW.halfH;
const LOFT_POWER = 0.72;
const RING_STEPS = 16;
const POINT_DATA = '42.24,0.00 39.92,0.25 37.62,0.67 35.35,1.26 33.12,1.96 30.94,2.79 28.78,3.70 26.68,4.71 24.61,5.80 22.59,6.98 20.61,8.23 18.69,9.55 16.81,10.95 14.99,12.42 13.23,13.96 11.55,15.58 9.93,17.26 8.39,19.03 6.94,20.86 5.60,22.78 4.36,24.76 3.25,26.82 2.27,28.94 1.47,31.13 0.81,33.38 0.35,35.67 0.07,37.99 0.09,40.32 0.76,42.54 2.19,44.36 4.00,45.84 6.06,46.94 8.23,47.80 8.40,49.99 8.37,52.33 8.34,54.67 8.32,57.01 8.29,59.35 8.05,61.57 6.29,63.10 4.62,64.74 3.14,66.55 1.91,68.53 1.34,70.77 1.88,72.97 3.83,74.18 6.11,74.65 8.44,74.69 10.78,74.54 13.09,74.25 15.40,73.87 17.69,73.40 19.97,72.88 22.09,72.72 23.73,74.12 25.46,75.69 27.37,77.03 29.51,77.96 31.79,78.40 34.08,78.01 36.17,76.98 37.96,75.49 39.56,73.79 40.96,71.92 42.21,69.94 43.44,71.84 44.84,73.72 46.43,75.43 48.22,76.93 50.30,77.97 52.58,78.39 54.87,77.97 57.01,77.06 58.92,75.72 60.66,74.16 62.29,72.73 64.40,72.85 66.68,73.37 68.97,73.84 71.27,74.22 73.59,74.52 75.93,74.67 78.26,74.64 80.55,74.19 82.51,73.00 83.08,70.81 82.53,68.56 81.31,66.58 79.83,64.77 78.17,63.12 76.41,61.59 76.17,59.36 76.14,57.02 76.12,54.68 76.09,52.34 76.06,50.00 76.21,47.79 78.38,46.94 80.44,45.84 82.25,44.37 83.69,42.54 84.36,40.33 84.39,38.00 84.12,35.68 83.66,33.38 83.01,31.14 82.20,28.95 81.22,26.83 80.12,24.76 78.88,22.78 77.54,20.87 76.08,19.04 74.55,17.27 72.93,15.58 71.24,13.96 69.48,12.43 67.67,10.95 65.79,9.56 63.87,8.23 61.89,6.98 59.87,5.80 57.80,4.72 55.70,3.70 53.54,2.79 51.36,1.96 49.13,1.26 46.86,0.67 44.56,0.25';
const POINTS = POINT_DATA.split(' ').map((pair) => {
  const [x, y] = pair.split(',').map(Number);
  return { x: x - VIEW.cx, y: y - VIEW.cy };
});
const LOFT_CENTER = POINTS.reduce(
  (center, point) => ({ x: center.x + point.x, y: center.y + point.y }),
  { x: 0, y: 0 },
);
LOFT_CENTER.x /= POINTS.length;
LOFT_CENTER.y /= POINTS.length;
const EYES = [
  { x: 31.94 - VIEW.cx, y: 37.28 - VIEW.cy, width: 7.4, height: 15.94 },
  { x: 52.53 - VIEW.cx, y: 37.28 - VIEW.cy, width: 7.4, height: 15.94 },
];
const BASE_POSE = { yaw: -16, pitch: -7, roll: 0 };
const BASE = {
  yaw: BASE_POSE.yaw,
  pitch: BASE_POSE.pitch,
  roll: BASE_POSE.roll,
  offsetX: 0,
  lift: 0,
  squashX: 1,
  squashY: 1,
  eyeX: 0,
  eyeY: 0,
  eyeOpen: 1,
  zoom: 1,
};
const CURRENT_KEYS = Object.keys(BASE);
const SPRINGS = {
  yaw: { omega: 9.5, zeta: 0.6 },
  pitch: { omega: 10, zeta: 0.62 },
  roll: { omega: 11, zeta: 0.58 },
  offsetX: { omega: 13, zeta: 0.68 },
  lift: { omega: 10, zeta: 0.48 },
  squashX: { omega: 12, zeta: 0.44 },
  squashY: { omega: 12, zeta: 0.44 },
  eyeX: { omega: 16, zeta: 0.68 },
  eyeY: { omega: 16, zeta: 0.68 },
  eyeOpen: { omega: 30, zeta: 1 },
  zoom: { omega: 12, zeta: 0.7 },
};
const GAZE = { yaw: 16, pitch: 10, eyeX: 0.95, eyeY: 0.65 };

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

function easeOutCubic(value) {
  return 1 - Math.pow(1 - value, 3);
}

function stepSpring(value, velocity, target, dt, config) {
  const steps = Math.max(1, Math.ceil(dt * 120));
  const step = dt / steps;
  let nextValue = value;
  let nextVelocity = velocity;
  for (let index = 0; index < steps; index += 1) {
    const acceleration =
      config.omega * config.omega * (target - nextValue) -
      2 * config.zeta * config.omega * nextVelocity;
    nextVelocity += acceleration * step;
    nextValue += nextVelocity * step;
  }
  return { value: nextValue, velocity: nextVelocity };
}

function initialVelocity() {
  return Object.fromEntries(CURRENT_KEYS.map((key) => [key, 0]));
}

function buildRings() {
  return Array.from({ length: RING_STEPS + 1 }, (_, index) => {
    const angle = -Math.PI / 2 + (Math.PI * index) / RING_STEPS;
    const scale = Math.pow(Math.max(0, Math.cos(angle)), LOFT_POWER);
    const z = Math.sin(angle);
    return {
      z,
      points: POINTS.map((point) => ({
        x: LOFT_CENTER.x + (point.x - LOFT_CENTER.x) * scale,
        y: LOFT_CENTER.y + (point.y - LOFT_CENTER.y) * scale,
        z,
      })),
    };
  });
}

const RINGS = buildRings();
const EQUATOR_INDEX = RING_STEPS / 2;
const RADIAL_RESOLUTION = 360;

function rawOutlineRadius(angle) {
  const directionX = Math.cos(angle);
  const directionY = Math.sin(angle);
  let radius = 0;
  for (let index = 0; index < POINTS.length; index += 1) {
    const start = POINTS[index];
    const end = POINTS[(index + 1) % POINTS.length];
    const startX = start.x - LOFT_CENTER.x;
    const startY = start.y - LOFT_CENTER.y;
    const edgeX = end.x - start.x;
    const edgeY = end.y - start.y;
    const denominator = directionX * edgeY - directionY * edgeX;
    if (Math.abs(denominator) < 1e-7) continue;
    const hitRadius = (startX * edgeY - startY * edgeX) / denominator;
    const edgeT = (startX * directionY - startY * directionX) / denominator;
    if (hitRadius > radius && edgeT >= -1e-6 && edgeT <= 1 + 1e-6) {
      radius = hitRadius;
    }
  }
  return radius;
}

const OUTLINE_RADII = Array.from(
  { length: RADIAL_RESOLUTION },
  (_, index) => rawOutlineRadius((index / RADIAL_RESOLUTION) * Math.PI * 2),
);

function outlineRadiusAt(x, y) {
  let angle = Math.atan2(y, x);
  if (angle < 0) angle += Math.PI * 2;
  const position = (angle / (Math.PI * 2)) * RADIAL_RESOLUTION;
  const index = Math.floor(position) % RADIAL_RESOLUTION;
  const next = (index + 1) % RADIAL_RESOLUTION;
  const blend = position - Math.floor(position);
  return OUTLINE_RADII[index] + (OUTLINE_RADII[next] - OUTLINE_RADII[index]) * blend;
}

function frontSurfaceZ(x, y) {
  const distance = Math.hypot(x, y);
  if (distance < 0.001) return 1;
  const boundary = outlineRadiusAt(x, y);
  const ringScale = clamp(distance / Math.max(boundary, 0.001), 0, 1);
  const cosine = Math.pow(ringScale, 1 / LOFT_POWER);
  return Math.sqrt(Math.max(0, 1 - cosine * cosine));
}

function rotatePoint(point, pose) {
  const yaw = pose.yaw * (Math.PI / 180);
  const pitch = pose.pitch * (Math.PI / 180);
  const roll = pose.roll * (Math.PI / 180);
  const cosYaw = Math.cos(yaw);
  const sinYaw = Math.sin(yaw);
  const cosPitch = Math.cos(pitch);
  const sinPitch = Math.sin(pitch);
  const cosRoll = Math.cos(roll);
  const sinRoll = Math.sin(roll);
  const yAfterPitch = point.y * cosPitch - point.z * sinPitch;
  const zAfterPitch = point.y * sinPitch + point.z * cosPitch;
  const xAfterYaw = point.x * cosYaw + zAfterPitch * sinYaw;
  const zAfterYaw = -point.x * sinYaw + zAfterPitch * cosYaw;
  return {
    x: xAfterYaw * cosRoll - yAfterPitch * sinRoll,
    y: xAfterYaw * sinRoll + yAfterPitch * cosRoll,
    z: zAfterYaw,
  };
}

function projectPoint(point, pose) {
  const rotated = rotatePoint({
    x: point.x * pose.squashX,
    y: point.y * pose.squashY,
    z: point.z,
  }, pose);
  return {
    x: VIEW.cx + rotated.x * pose.zoom + pose.offsetX,
    y: VIEW.cy + rotated.y * pose.zoom + pose.lift,
    z: rotated.z,
  };
}

function pathOf(points) {
  if (!points.length) return '';
  let path = `M${points[0].x.toFixed(2)} ${points[0].y.toFixed(2)}`;
  for (let index = 1; index < points.length; index += 1) {
    path += `L${points[index].x.toFixed(2)} ${points[index].y.toFixed(2)}`;
  }
  return `${path}Z`;
}

function ellipsePoints(centerX, centerY, radiusX, radiusY, segments = 20) {
  return Array.from({ length: segments }, (_, index) => {
    const angle = (index / segments) * Math.PI * 2;
    return {
      x: centerX + Math.cos(angle) * radiusX,
      y: centerY + Math.sin(angle) * radiusY,
    };
  });
}

function projectEyePoints(points, pose, depth) {
  return points.map((point) => {
    const z =
      frontSurfaceZ(point.x - LOFT_CENTER.x, point.y - LOFT_CENTER.y) * depth +
      depth * 0.008 +
      0.04;
    return projectPoint({ ...point, z }, pose);
  });
}

export function OctopusAvatar({
  size = 160,
  state = 'idle',
  action = null,
  gazeRef = null,
  depth = 1,
  tone = 'light',
  palette = null,
  reducedMotion = false,
  className = '',
}) {
  const rootRef = useRef(null);
  const shadowRef = useRef(null);
  const baseRef = useRef(null);
  const surfaceRef = useRef(null);
  const clipRef = useRef(null);
  const eyeGroupRef = useRef(null);
  const eyeLeftRef = useRef(null);
  const eyeRightRef = useRef(null);
  const stateRef = useRef(state);
  const gazePropRef = useRef(gazeRef);
  const reducedRef = useRef(reducedMotion);
  const depthRef = useRef(depth);
  const currentRef = useRef({ ...BASE });
  const velocityRef = useRef(initialVelocity());
  const lookRef = useRef({ x: 0, y: 0 });
  const blinkStartRef = useRef(0);
  const spinStartRef = useRef(0);
  const stateStartRef = useRef(performance.now());
  const motionRotationRef = useRef(null);
  const lastMotionRef = useRef(null);
  const bridgeRef = useRef(null);
  const bridgeVisibleRef = useRef(false);
  const initialExpression = stateMeta(state).expression;
  const expressionRef = useRef(initialExpression);
  const faceRef = useRef({
    from: expressionPreset(initialExpression),
    current: expressionPreset(initialExpression),
    toName: initialExpression,
    start: null,
  });
  const faceMorphingRef = useRef(false);
  const visibleRef = useRef(true);
  const triggeredActionRef = useRef(null);
  const compactRef = useRef(size < 48);
  const systemReduced = useReducedMotion();
  const uid = useId().replace(/[^a-zA-Z0-9_-]/g, '') || 'default';
  const bodyGradientId = `fizz-octopus-body-${uid}`;
  const clipId = `fizz-octopus-clip-${uid}`;
  const stateInfo = stateMeta(state);
  const compact = size < 48;

  const blink = () => {
    if (!reducedRef.current) blinkStartRef.current = performance.now();
  };

  const triggerAction = (type, now = performance.now()) => {
    if (!type || reducedRef.current) return;
    const velocity = velocityRef.current;
    if (type === 'blink') blink();
    if (type === 'nod') {
      velocity.pitch -= 42;
      velocity.eyeY += 5;
    }
    if (type === 'bounce') {
      velocity.lift -= 105;
      velocity.squashX -= 0.85;
      velocity.squashY += 1.4;
    }
    if (type === 'spin') spinStartRef.current = now;
  };

  useEffect(() => {
    const now = performance.now();
    if (lastMotionRef.current && stateRef.current !== state) {
      bridgeRef.current = { from: lastMotionRef.current, start: now };
    }
    stateRef.current = state;
    stateStartRef.current = now;
    motionRotationRef.current = null;
  }, [state]);

  useEffect(() => {
    gazePropRef.current = gazeRef;
  }, [gazeRef]);

  useEffect(() => {
    reducedRef.current = reducedMotion || systemReduced;
  }, [reducedMotion, systemReduced]);

  useEffect(() => {
    depthRef.current = depth;
  }, [depth]);

  useEffect(() => {
    compactRef.current = compact;
  }, [compact]);

  useEffect(() => {
    if (!action?.id || triggeredActionRef.current === action.id) return;
    triggeredActionRef.current = action.id;
    triggerAction(action.type);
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
      { rootMargin: '160px' },
    );
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    let saccadeTimer = 0;
    let saccadeReset = 0;

    const scheduleSaccade = () => {
      saccadeTimer = window.setTimeout(() => {
        const pointer = gazePropRef.current?.current;
        if (!reducedRef.current && stateRef.current === 'idle' && !pointer?.active) {
          lookRef.current = { x: Math.random() * 2 - 1, y: Math.random() * 2 - 1 };
          saccadeReset = window.setTimeout(() => {
            lookRef.current = { x: 0, y: 0 };
          }, 450 + Math.random() * 750);
        }
        scheduleSaccade();
      }, 1900 + Math.random() * 2600);
    };

    scheduleSaccade();
    return () => {
      window.clearTimeout(saccadeTimer);
      window.clearTimeout(saccadeReset);
    };
  }, []);

  useEffect(() => {
    let frame = 0;
    let last = performance.now();
    const pointStride = size < 96 ? 2 : 1;
    const ringStride = size < 48 ? 2 : 1;
    const selectedRings = [];
    for (let index = 0; index < RINGS.length; index += ringStride) selectedRings.push(RINGS[index]);
    if (selectedRings[selectedRings.length - 1] !== RINGS[RINGS.length - 1]) {
      selectedRings.push(RINGS[RINGS.length - 1]);
    }
    const equatorIndex = selectedRings.indexOf(RINGS[EQUATOR_INDEX]);

    const tick = (now) => {
      frame = requestAnimationFrame(tick);
      if (document.hidden || !visibleRef.current) {
        last = now;
        return;
      }

      const dt = clamp((now - last) / 1000, 0.001, 0.05);
      last = now;
      const isCompact = compactRef.current;
      const isReduced = reducedRef.current;
      const bodyDepth = depthRef.current * DEPTH_UNIT;
      const pointer = gazePropRef.current?.current;
      const seconds = now / 1000;
      const gazeScale = isCompact ? 0.32 : 1;
      let motion = sampleState(
        stateRef.current,
        isReduced ? 0 : (now - stateStartRef.current) / 1000,
      );
      if (isReduced) {
        bridgeRef.current = null;
      } else if (bridgeRef.current) {
        const progress = (now - bridgeRef.current.start) / (BRIDGE_SECONDS * 1000);
        if (progress >= 1) {
          bridgeRef.current = null;
        } else {
          motion = bridgeMotion(bridgeRef.current.from, motion, progress);
        }
      }
      const bridging = Boolean(bridgeRef.current);
      if (bridgeVisibleRef.current !== bridging) {
        bridgeVisibleRef.current = bridging;
        rootRef.current?.toggleAttribute('data-bridging', bridging);
      }
      const rotation = motionRotationRef.current
        ? motion.rotation.map((value, index) => (
          value + 360 * Math.round((motionRotationRef.current[index] - value) / 360)
        ))
        : motion.rotation;
      motionRotationRef.current = rotation;
      lastMotionRef.current = { ...motion, rotation };
      if (expressionRef.current !== motion.expression) {
        expressionRef.current = motion.expression;
        rootRef.current?.setAttribute('data-expression', motion.expression);
      }
      let faceMorphing = false;
      let faceDip = 1;
      const targetPreset = expressionPreset(motion.expression);
      if (isReduced) {
        faceRef.current = {
          from: targetPreset,
          current: targetPreset,
          toName: motion.expression,
          start: null,
        };
      } else {
        if (faceRef.current.toName !== motion.expression) {
          faceRef.current = {
            from: faceRef.current.current,
            current: faceRef.current.current,
            toName: motion.expression,
            start: now,
          };
        }
        const face = faceRef.current;
        if (face.start == null) {
          face.current = targetPreset;
          face.from = targetPreset;
        } else {
          const progress = (now - face.start) / (FACE_MORPH_SECONDS * 1000);
          if (progress >= 1) {
            face.current = targetPreset;
            face.from = targetPreset;
            face.start = null;
          } else {
            const blend = blendExpressionPresets(face.from, targetPreset, progress);
            face.current = blend.preset;
            faceDip = blend.dip;
            faceMorphing = true;
          }
        }
      }
      if (faceMorphingRef.current !== faceMorphing) {
        faceMorphingRef.current = faceMorphing;
        rootRef.current?.toggleAttribute('data-face-morphing', faceMorphing);
      }
      const expression = faceRef.current.current;
      let blinkOpen = 1;

      if (!isReduced && blinkStartRef.current) {
        const elapsed = now - blinkStartRef.current;
        if (elapsed < 70) {
          blinkOpen = 1 - easeOutCubic(elapsed / 70) * 0.98;
        } else if (elapsed < 115) {
          blinkOpen = 0.02;
        } else if (elapsed < 235) {
          blinkOpen = 0.02 + easeOutCubic((elapsed - 115) / 120) * 0.98;
        } else {
          blinkStartRef.current = 0;
        }
      }

      let gazeX = 0;
      let gazeY = 0;
      if (!isCompact || pointer?.active) {
        if (pointer?.active) {
          gazeX = clamp(pointer.x, -1, 1);
          gazeY = clamp(pointer.y, -1, 1);
        } else {
          gazeX = lookRef.current.x;
          gazeY = lookRef.current.y;
        }
      }

      const breathe = isReduced ? 0 : Math.sin(seconds * 1.35) * 0.4;
      const zoom = motion.scale ? clamp(motion.scale[0] / 0.6, 0.72, 1.28) : 1;
      const target = {
        yaw: BASE_POSE.yaw + rotation[1] * 0.8 + (isReduced ? 0 : gazeX * GAZE.yaw * gazeScale),
        pitch: BASE_POSE.pitch + rotation[0] * 0.55 - (isReduced ? 0 : gazeY * GAZE.pitch * gazeScale),
        roll: rotation[2] * 0.55 + (isReduced ? 0 : gazeX * 0.9 * gazeScale),
        offsetX: motion.position[0] * 60 + (isReduced ? 0 : gazeX * 0.8 * gazeScale),
        lift: motion.position[1] * 60 + (isReduced ? 0 : breathe * 0.4),
        squashX: isReduced ? 1 : motion.squash[0] - breathe * 0.0015,
        squashY: isReduced ? 1 : motion.squash[1] + breathe * 0.003,
        eyeX: isReduced ? 0 : gazeX * GAZE.eyeX * gazeScale,
        eyeY: isReduced ? 0 : gazeY * GAZE.eyeY * gazeScale + breathe * 0.04,
        eyeOpen: (1 - motion.lids) * blinkOpen * faceDip,
        zoom: isReduced ? 1 : zoom,
      };
      const current = currentRef.current;
      const velocity = velocityRef.current;
      if (isReduced) {
        for (const key of CURRENT_KEYS) {
          current[key] = target[key];
          velocity[key] = 0;
        }
      } else {
        for (const key of CURRENT_KEYS) {
          const next = stepSpring(current[key], velocity[key], target[key], dt, SPRINGS[key]);
          current[key] = next.value;
          velocity[key] = next.velocity;
        }
      }

      let spinAngle = 0;
      if (spinStartRef.current) {
        const progress = (now - spinStartRef.current) / 760;
        if (progress >= 1) {
          spinStartRef.current = 0;
        } else {
          spinAngle = 360 * easeOutCubic(progress);
        }
      }

      const pose = {
        ...current,
        yaw: current.yaw + spinAngle,
      };
      const projectedRings = [];
      const rotatedRings = [];
      for (const ring of selectedRings) {
        const projected = [];
        const rotated = [];
        for (let index = 0; index < ring.points.length; index += pointStride) {
          const point = ring.points[index];
          const rotatedPoint = rotatePoint({
            x: point.x * pose.squashX,
            y: point.y * pose.squashY,
            z: point.z * bodyDepth,
          }, pose);
          rotated.push(rotatedPoint);
          projected.push({
            x: VIEW.cx + rotatedPoint.x * pose.zoom + pose.offsetX,
            y: VIEW.cy + rotatedPoint.y * pose.zoom + pose.lift,
            z: rotatedPoint.z,
          });
        }
        projectedRings.push(projected);
        rotatedRings.push(rotated);
      }

      if (baseRef.current && equatorIndex >= 0) {
        baseRef.current.setAttribute('d', pathOf(projectedRings[equatorIndex]));
      }

      const quads = [];
      for (let ringIndex = 0; ringIndex < rotatedRings.length - 1; ringIndex += 1) {
        const backRing = rotatedRings[ringIndex];
        const frontRing = rotatedRings[ringIndex + 1];
        const backProjected = projectedRings[ringIndex];
        const frontProjected = projectedRings[ringIndex + 1];
        for (let index = 0; index < backRing.length; index += 1) {
          const next = (index + 1) % backRing.length;
          const tangent = {
            x: backRing[next].x - backRing[index].x,
            y: backRing[next].y - backRing[index].y,
            z: backRing[next].z - backRing[index].z,
          };
          const rise = {
            x: frontRing[index].x - backRing[index].x,
            y: frontRing[index].y - backRing[index].y,
            z: frontRing[index].z - backRing[index].z,
          };
          const normal = {
            x: rise.y * tangent.z - rise.z * tangent.y,
            y: rise.z * tangent.x - rise.x * tangent.z,
            z: rise.x * tangent.y - rise.y * tangent.x,
          };
          if (normal.z <= 0) continue;
          quads.push({
            depth:
              (backRing[index].z + backRing[next].z + frontRing[index].z + frontRing[next].z) / 4,
            path:
              `M${backProjected[index].x.toFixed(2)} ${backProjected[index].y.toFixed(2)}` +
              `L${backProjected[next].x.toFixed(2)} ${backProjected[next].y.toFixed(2)}` +
              `L${frontProjected[next].x.toFixed(2)} ${frontProjected[next].y.toFixed(2)}` +
              `L${frontProjected[index].x.toFixed(2)} ${frontProjected[index].y.toFixed(2)}Z`,
          });
        }
      }
      quads.sort((a, b) => a.depth - b.depth);
      const surfacePath = quads.map((quad) => quad.path).join('');
      if (surfaceRef.current) surfaceRef.current.setAttribute('d', surfacePath);
      if (clipRef.current) clipRef.current.setAttribute('d', surfacePath);

      const frontNormal = rotatePoint({ x: 0, y: 0, z: 1 }, pose);
      const frontVisible = frontNormal.z > 0.015;
      if (eyeGroupRef.current) {
        eyeGroupRef.current.style.display = frontVisible ? '' : 'none';
        eyeGroupRef.current.setAttribute(
          'opacity',
          frontVisible ? clamp(frontNormal.z * 8, 0, 1).toFixed(2) : '0',
        );
      }

      if (frontVisible) {
        for (const [index, ref] of [[0, eyeLeftRef], [1, eyeRightRef]]) {
          if (!ref.current) continue;
          const eye = EYES[index];
          const expressionEye = expression[index] || expression[0];
          const centerX = eye.x + expressionEye.off[0] * EYE_GEOMETRY_SCALE.x
            + current.eyeX;
          const centerY = eye.y + expressionEye.off[1] * EYE_GEOMETRY_SCALE.y
            + current.eyeY;
          const points = expressionEye.oval
            ? ellipsePoints(
              centerX,
              centerY,
              expressionEye.oval[0] * EYE_GEOMETRY_SCALE.x,
              expressionEye.oval[1] * EYE_GEOMETRY_SCALE.x * current.eyeOpen,
            )
            : expressionEye.pts.map(([x, y]) => ({
              x: centerX + x * EYE_GEOMETRY_SCALE.x,
              y: centerY + y * EYE_GEOMETRY_SCALE.y * current.eyeOpen,
            }));
          const projected = projectEyePoints(points, pose, bodyDepth);
          ref.current.setAttribute('class', expressionEye.oval
            ? 'fizz-octopus-eye-fill'
            : 'fizz-octopus-eye-stroke');
          if (expressionEye.oval) {
            ref.current.setAttribute('d', pathOf(projected));
          } else {
            ref.current.setAttribute('d', projected.map((point, pointIndex) => (
              `${pointIndex === 0 ? 'M' : 'L'}${point.x.toFixed(2)} ${point.y.toFixed(2)}`
            )).join(''));
            ref.current.setAttribute(
              'stroke-width',
              (expressionEye.wid * 2 * EYE_GEOMETRY_SCALE.x * current.zoom).toFixed(2),
            );
          }
        }
      }

      if (shadowRef.current) {
        const shadowScale = clamp(1 - current.lift * 0.012 - (current.squashY - 1) * 0.4, 0.84, 1.08);
        const shadowOpacity = clamp(0.42 + Math.abs(current.lift) * 0.018, 0.36, 0.56);
        shadowRef.current.style.setProperty('--shadow-scale', shadowScale.toFixed(3));
        shadowRef.current.style.setProperty('--shadow-opacity', shadowOpacity.toFixed(3));
      }
    };

    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, [size]);

  return (
    <div
      ref={rootRef}
      className={`fizz-octopus${className ? ` ${className}` : ''}`}
      style={{
        '--size': `${size}px`,
        ...(palette ? {
          '--octopus-body-hi': palette.bodyHi,
          '--octopus-body-mid': palette.bodyMid,
          '--octopus-body-lo': palette.bodyLo,
          '--octopus-eye': palette.eye,
          '--octopus-eye-glow': palette.eyeGlow,
          '--octopus-shadow': palette.shadow,
        } : null),
      }}
      data-tone={tone}
      data-expression={stateInfo.expression}
      data-compact={compact ? 'true' : undefined}
      role="img"
      aria-label={`FizzDeck 三维章鱼头像，当前状态：${stateInfo.label}`}
    >
      <div className="fizz-octopus-shadow" ref={shadowRef} aria-hidden="true" />
      <svg
        className="fizz-octopus-scene"
        viewBox={`-5 -8 ${VIEW.width + 10} ${VIEW.height + 18}`}
        aria-hidden="true"
        focusable="false"
      >
        <defs>
          <radialGradient id={bodyGradientId} cx="0.34" cy="0.14" r="0.95">
            <stop offset="0" className="fizz-octopus-body-hi" />
            <stop offset="0.52" className="fizz-octopus-body-mid" />
            <stop offset="1" className="fizz-octopus-body-lo" />
          </radialGradient>
          <clipPath id={clipId}>
            <path ref={clipRef} d="" />
          </clipPath>
        </defs>
        <path
          ref={baseRef}
          className="fizz-octopus-base"
          style={{ fill: `url(#${bodyGradientId})` }}
        />
        <path
          ref={surfaceRef}
          className="fizz-octopus-surface"
          style={{ fill: `url(#${bodyGradientId})` }}
        />
        <g ref={eyeGroupRef} clipPath={`url(#${clipId})`}>
          <path ref={eyeLeftRef} className="fizz-octopus-eye-stroke" />
          <path ref={eyeRightRef} className="fizz-octopus-eye-stroke" />
        </g>
      </svg>
    </div>
  );
}
