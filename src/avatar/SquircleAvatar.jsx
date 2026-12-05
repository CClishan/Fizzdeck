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

const VIEW = { width: 96, height: 96, cx: 48, cy: 48 };
const HALF_SIZE = 34;
const POWER = 3.2;
const BEVEL = 0.18;
const RING_STEPS = 4;
const FRONT_SCALE = 1 - BEVEL;
const OUTLINE = Array.from({ length: 128 }, (_, index) => {
  const angle = (index / 128) * Math.PI * 2;
  const cosine = Math.cos(angle);
  const sine = Math.sin(angle);
  return {
    x: Math.sign(cosine) * Math.pow(Math.abs(cosine), 2 / POWER) * HALF_SIZE,
    y: Math.sign(sine) * Math.pow(Math.abs(sine), 2 / POWER) * HALF_SIZE,
  };
});
const RINGS = (() => {
  const layers = [];
  const layer = (index, sign) => {
    const angle = (index / RING_STEPS) * (Math.PI / 2);
    return {
      z: sign * (1 - BEVEL + BEVEL * Math.sin(angle)),
      scale: 1 - BEVEL * (1 - Math.cos(angle)),
    };
  };
  for (let index = RING_STEPS; index >= 0; index -= 1) layers.push(layer(index, -1));
  for (let index = 0; index <= RING_STEPS; index += 1) layers.push(layer(index, 1));
  return layers.map(({ z, scale }) => ({
    z,
    points: OUTLINE.map((point) => ({
      x: point.x * scale,
      y: point.y * scale,
      z,
    })),
  }));
})();
const EYES = [
  { x: -10.6, y: -2.2, width: 7.2, height: 15.2 },
  { x: 10.6, y: -2.2, width: 7.2, height: 15.2 },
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
const GAZE = { yaw: 14, pitch: 9, eyeX: 0.9, eyeY: 0.6 };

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

function convexHull(points) {
  const sorted = [...points].sort((a, b) => a.x - b.x || a.y - b.y);
  const cross = (origin, a, b) => (
    (a.x - origin.x) * (b.y - origin.y) - (a.y - origin.y) * (b.x - origin.x)
  );
  const lower = [];
  for (const point of sorted) {
    while (lower.length >= 2 && cross(lower[lower.length - 2], lower[lower.length - 1], point) <= 0) {
      lower.pop();
    }
    lower.push(point);
  }
  const upper = [];
  for (let index = sorted.length - 1; index >= 0; index -= 1) {
    const point = sorted[index];
    while (upper.length >= 2 && cross(upper[upper.length - 2], upper[upper.length - 1], point) <= 0) {
      upper.pop();
    }
    upper.push(point);
  }
  return lower.slice(0, -1).concat(upper.slice(0, -1));
}

export function SquircleAvatar({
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
  const silhouetteRef = useRef(null);
  const backRef = useRef(null);
  const surfaceRef = useRef(null);
  const frontRef = useRef(null);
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
  const bodyGradientId = `fizz-squircle-body-${uid}`;
  const sideGradientId = `fizz-squircle-side-${uid}`;
  const clipId = `fizz-squircle-clip-${uid}`;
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
      const halfDepth = depthRef.current * HALF_SIZE;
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
            z: point.z * halfDepth,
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

      if (silhouetteRef.current) {
        const silhouette = convexHull(projectedRings[0].concat(projectedRings[projectedRings.length - 1]));
        silhouetteRef.current.setAttribute('d', pathOf(silhouette));
      }
      if (backRef.current) backRef.current.setAttribute('d', pathOf(projectedRings[0]));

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
      if (surfaceRef.current) {
        surfaceRef.current.setAttribute('d', quads.map((quad) => quad.path).join(''));
      }

      const frontPath = pathOf(projectedRings[projectedRings.length - 1]);
      const frontNormal = rotatePoint({ x: 0, y: 0, z: 1 }, pose);
      const frontVisible = frontNormal.z > 0.015;
      if (backRef.current) backRef.current.style.display = frontVisible ? 'none' : '';
      if (frontRef.current) {
        frontRef.current.setAttribute('d', frontPath);
        frontRef.current.style.display = frontVisible ? '' : 'none';
      }
      if (clipRef.current) clipRef.current.setAttribute('d', frontPath);
      if (eyeGroupRef.current) {
        eyeGroupRef.current.style.display = frontVisible ? '' : 'none';
        eyeGroupRef.current.setAttribute(
          'opacity',
          frontVisible ? clamp(frontNormal.z * 8, 0, 1).toFixed(2) : '0',
        );
      }

      if (frontVisible) {
        const eyeZ = halfDepth + Math.max(0.1, halfDepth * 0.008);
        for (const [index, ref] of [[0, eyeLeftRef], [1, eyeRightRef]]) {
          if (!ref.current) continue;
          const eye = EYES[index];
          const expressionEye = expression[index] || expression[0];
          const centerX = eye.x * FRONT_SCALE
            + expressionEye.off[0] * EYE_GEOMETRY_SCALE.x + current.eyeX;
          const centerY = eye.y * FRONT_SCALE
            + expressionEye.off[1] * EYE_GEOMETRY_SCALE.y + current.eyeY;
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
          const projected = points.map((point) => projectPoint({ ...point, z: eyeZ }, pose));
          ref.current.setAttribute('class', expressionEye.oval
            ? 'fizz-squircle-eye-fill'
            : 'fizz-squircle-eye-stroke');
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
      className={`fizz-squircle${className ? ` ${className}` : ''}`}
      style={{
        '--size': `${size}px`,
        ...(palette ? {
          '--squircle-body-hi': palette.bodyHi,
          '--squircle-body-mid': palette.bodyMid,
          '--squircle-body-lo': palette.bodyLo,
          '--squircle-side-hi': palette.sideHi,
          '--squircle-side-mid': palette.sideMid,
          '--squircle-side-lo': palette.sideLo,
          '--squircle-eye': palette.eye,
          '--squircle-eye-glow': palette.eyeGlow,
          '--squircle-shadow': palette.shadow,
        } : null),
      }}
      data-tone={tone}
      data-expression={stateInfo.expression}
      data-compact={compact ? 'true' : undefined}
      role="img"
      aria-label={`FizzDeck 三维 squircle 头像，当前状态：${stateInfo.label}`}
    >
      <div className="fizz-squircle-shadow" ref={shadowRef} aria-hidden="true" />
      <svg
        className="fizz-squircle-scene"
        viewBox={`-8 -8 ${VIEW.width + 16} ${VIEW.height + 16}`}
        aria-hidden="true"
        focusable="false"
      >
        <defs>
          <radialGradient id={bodyGradientId} cx="0.34" cy="0.14" r="0.95">
            <stop offset="0" className="fizz-squircle-body-hi" />
            <stop offset="0.52" className="fizz-squircle-body-mid" />
            <stop offset="1" className="fizz-squircle-body-lo" />
          </radialGradient>
          <linearGradient
            id={sideGradientId}
            gradientUnits="userSpaceOnUse"
            x1="8"
            y1="8"
            x2="88"
            y2="88"
          >
            <stop offset="0" className="fizz-squircle-side-hi" />
            <stop offset="0.45" className="fizz-squircle-side-mid" />
            <stop offset="1" className="fizz-squircle-side-lo" />
          </linearGradient>
          <clipPath id={clipId}>
            <path ref={clipRef} d="" />
          </clipPath>
        </defs>
        <path
          ref={silhouetteRef}
          className="fizz-squircle-silhouette"
          style={{ fill: `url(#${bodyGradientId})` }}
        />
        <path ref={backRef} className="fizz-squircle-back" style={{ fill: `url(#${bodyGradientId})` }} />
        <path ref={surfaceRef} className="fizz-squircle-surface" style={{ fill: `url(#${sideGradientId})` }} />
        <path ref={frontRef} className="fizz-squircle-front" style={{ fill: `url(#${bodyGradientId})` }} />
        <g ref={eyeGroupRef} clipPath={`url(#${clipId})`}>
          <path ref={eyeLeftRef} className="fizz-squircle-eye-stroke" />
          <path ref={eyeRightRef} className="fizz-squircle-eye-stroke" />
        </g>
      </svg>
    </div>
  );
}
