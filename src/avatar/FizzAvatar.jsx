import React, { useEffect, useId, useRef } from 'react';
import { useReducedMotion } from '../stageshow/kit/reduced-motion.ts';

const SCENE = { width: 310, height: 372, cx: 155, cy: 210 };
const BODY = { width: 224, height: 224, power: 3.9, depth: 224, fillet: 28 };
const APERTURE = { width: 150, height: 116, radius: 28 };
const SCREEN = { width: 136, height: 102, radius: 22, y: -2, inset: 16, lip: 7 };
const EYES = { width: 24, height: 54, gap: 34, y: 0 };
const ANTENNA = { baseY: -112, stemHeight: 32, stemWidth: 24, ballRadius: 25 };
const BASE_POSE = { yaw: -25, pitch: -12, roll: 0 };
const BEVEL_STEPS = 12;
const GAZE = { yaw: 24, pitch: 18, offsetX: 7, offsetY: 5 };
const SPRINGS = {
  yaw: { omega: 10.5, zeta: 0.62 },
  pitch: { omega: 10.5, zeta: 0.64 },
  offsetX: { omega: 13, zeta: 0.68 },
  offsetY: { omega: 13, zeta: 0.68 },
  lift: { omega: 13, zeta: 0.4 },
  squashX: { omega: 13, zeta: 0.4 },
  squashY: { omega: 13, zeta: 0.4 },
  eyeX: { omega: 14, zeta: 0.68 },
  eyeY: { omega: 14, zeta: 0.68 },
  eyeOpen: { omega: 16, zeta: 0.8 },
  eyeWidth: { omega: 16, zeta: 0.8 },
  antenna: { omega: 7, zeta: 0.18 },
};
const DEG = Math.PI / 180;

function normalizeHex(value) {
  const hex = String(value || '').trim().replace(/^#/, '');
  return /^[0-9a-f]{6}$/i.test(hex) ? `#${hex.toLowerCase()}` : '#171614';
}

function mixHex(from, to, amount) {
  const parse = (value) => {
    const hex = normalizeHex(value).slice(1);
    return [0, 2, 4].map((index) => parseInt(hex.slice(index, index + 2), 16));
  };
  const a = parse(from);
  const b = parse(to);
  return `#${[0, 1, 2]
    .map((index) => Math.round(a[index] + (b[index] - a[index]) * amount)
      .toString(16)
      .padStart(2, '0'))
    .join('')}`;
}

function paletteStyle(palette) {
  if (!palette) return undefined;
  const body = normalizeHex(palette.body);
  const bodyHi = normalizeHex(palette.bodyHi);
  const bodyMid = normalizeHex(palette.bodyMid);
  const bodyLo = normalizeHex(palette.bodyLo);
  return {
    '--logo-body': body,
    '--logo-body-hi': bodyHi,
    '--logo-body-mid': bodyMid,
    '--logo-body-lo': bodyLo,
    '--logo-back': bodyLo,
    '--logo-side-hi': bodyHi,
    '--logo-side-mid': bodyMid,
    '--logo-side-lo': bodyLo,
    '--logo-side-top-hi': bodyHi,
    '--logo-side-top-mid': bodyMid,
    '--logo-side-top-lo': bodyLo,
    '--logo-bevel-hi': bodyHi,
    '--logo-bevel-mid': bodyMid,
    '--logo-bevel-lo': bodyLo,
    '--logo-back-bevel-hi': bodyMid,
    '--logo-back-bevel-mid': bodyLo,
    '--logo-back-bevel-lo': bodyLo,
    '--logo-face': mixHex(body, '#fff6dd', 0.84),
    '--logo-ink': mixHex(bodyLo, palette.eye, 0.18),
    '--logo-stem-hi': bodyHi,
    '--logo-stem-mid': bodyMid,
    '--logo-stem-lo': bodyLo,
    '--logo-ball-hi': bodyHi,
    '--logo-ball-mid': bodyMid,
    '--logo-ball-lo': bodyLo,
    '--logo-shadow': palette.shadow,
  };
}

const PRESETS = {
  idle: {
    yaw: 0,
    pitch: 0,
    roll: 0,
    eyeX: 0,
    eyeY: 0,
    eyeOpen: 1,
    eyeWidth: 1,
    antenna: 0,
    expression: 'neutral',
    breathe: 1,
  },
  listening: {
    yaw: -3.4,
    pitch: -2.2,
    roll: 0,
    eyeX: 2.4,
    eyeY: -1.2,
    eyeOpen: 1.06,
    eyeWidth: 1.02,
    antenna: 4,
    expression: 'neutral',
    breathe: 1.15,
  },
  working: {
    yaw: 3.2,
    pitch: 5.4,
    roll: 0,
    eyeX: -2.2,
    eyeY: 2.6,
    eyeOpen: 0.68,
    eyeWidth: 0.92,
    antenna: -1.8,
    expression: 'squint',
    breathe: 1.65,
  },
  waiting: {
    yaw: -2.2,
    pitch: 2.2,
    roll: 0,
    eyeX: 1.2,
    eyeY: 1.2,
    eyeOpen: 0.54,
    eyeWidth: 1,
    antenna: 0.8,
    expression: 'sleepy',
    breathe: 0.7,
  },
  success: {
    yaw: 0,
    pitch: -3.4,
    roll: 0,
    eyeX: 0,
    eyeY: -1.2,
    eyeOpen: 1,
    eyeWidth: 1,
    antenna: 7,
    expression: 'happy',
    breathe: 1.35,
  },
  error: {
    yaw: 0,
    pitch: 1.2,
    roll: 0,
    eyeX: 0,
    eyeY: 0,
    eyeOpen: 1.16,
    eyeWidth: 1.12,
    antenna: -6,
    expression: 'surprised',
    breathe: 1.2,
  },
  sleep: {
    yaw: 0,
    pitch: 9.4,
    roll: 0,
    eyeX: 0,
    eyeY: 1.8,
    eyeOpen: 0.045,
    eyeWidth: 1,
    antenna: -10,
    expression: 'sleepy',
    breathe: 0.5,
  },
};

const CURRENT_KEYS = ['yaw', 'pitch', 'roll', 'offsetX', 'offsetY', 'lift', 'squashX', 'squashY', 'eyeX', 'eyeY', 'eyeOpen', 'eyeWidth', 'blink', 'antenna'];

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

function initialCurrent() {
  const preset = PRESETS.idle;
  return {
    yaw: BASE_POSE.yaw,
    pitch: BASE_POSE.pitch,
    roll: BASE_POSE.roll,
    offsetX: 0,
    offsetY: 0,
    lift: 0,
    squashX: 1,
    squashY: 1,
    eyeX: preset.eyeX,
    eyeY: preset.eyeY,
    eyeOpen: preset.eyeOpen,
    eyeWidth: preset.eyeWidth,
    blink: 1,
    antenna: preset.antenna,
  };
}

function initialVelocity() {
  return Object.fromEntries(CURRENT_KEYS.map((key) => [key, 0]));
}

function roundedRect(width, height, radius, z, cx = 0, cy = 0, segments = 8) {
  const points = [];
  const halfW = width / 2;
  const halfH = height / 2;
  const r = Math.min(radius, halfW, halfH);
  const corners = [
    { cx: halfW - r, cy: -halfH + r, from: -Math.PI / 2, to: 0 },
    { cx: halfW - r, cy: halfH - r, from: 0, to: Math.PI / 2 },
    { cx: -halfW + r, cy: halfH - r, from: Math.PI / 2, to: Math.PI },
    { cx: -halfW + r, cy: -halfH + r, from: Math.PI, to: Math.PI * 1.5 },
  ];

  for (const corner of corners) {
    for (let index = 0; index <= segments; index += 1) {
      const angle = corner.from + ((corner.to - corner.from) * index) / segments;
      points.push({
        x: cx + corner.cx + Math.cos(angle) * r,
        y: cy + corner.cy + Math.sin(angle) * r,
        z,
      });
    }
  }
  return points;
}

function squircleRing(width, height, power, z, cx = 0, cy = 0, segments = 12) {
  const points = [];
  const count = Math.max(24, segments * 4);
  const halfW = width / 2;
  const halfH = height / 2;
  const exponent = 2 / power;
  for (let index = 0; index < count; index += 1) {
    const angle = (index / count) * Math.PI * 2;
    const cos = Math.cos(angle);
    const sin = Math.sin(angle);
    points.push({
      x: cx + Math.sign(cos) * Math.pow(Math.abs(cos), exponent) * halfW,
      y: cy + Math.sign(sin) * Math.pow(Math.abs(sin), exponent) * halfH,
      z,
    });
  }
  return points;
}

function rotatePoint(point, pose) {
  const yaw = pose.yaw * DEG;
  const pitch = pose.pitch * DEG;
  const roll = pose.roll * DEG;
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
  const xAfterRoll = xAfterYaw * cosRoll - yAfterPitch * sinRoll;
  const yAfterRoll = xAfterYaw * sinRoll + yAfterPitch * cosRoll;

  return { x: xAfterRoll, y: yAfterRoll, z: zAfterYaw };
}

function project(point, pose) {
  const rotated = rotatePoint(point, pose);
  return {
    x: SCENE.cx + rotated.x * pose.squashX + pose.offsetX,
    y: SCENE.cy + rotated.y * pose.squashY + pose.lift + pose.offsetY,
    z: rotated.z,
  };
}

function rotateNormal(normal, pose) {
  return rotatePoint(normal, { ...pose, squashX: 1, squashY: 1, lift: 0 });
}

function perimeterNormal(points, index) {
  const current = points[index];
  const next = points[(index + 1) % points.length];
  const dx = next.x - current.x;
  const dy = next.y - current.y;
  const length = Math.hypot(dx, dy) || 1;
  return { x: dy / length, y: -dx / length, z: 0 };
}

function toPath(points, close = true) {
  if (!points.length) return '';
  const commands = points.map((point, index) => {
    const x = point.x.toFixed(2);
    const y = point.y.toFixed(2);
    return `${index === 0 ? 'M' : 'L'}${x},${y}`;
  });
  return `${commands.join('')}${close ? 'Z' : ''}`;
}

function eyePoints(cx, cy, z, eyeWidth, eyeHeight, segments) {
  return roundedRect(eyeWidth, Math.max(1, eyeHeight), Math.max(0.5, Math.min(eyeWidth, eyeHeight) / 2), z, cx, cy, segments);
}

function happyPoints(cx, cy, z, width, archHeight) {
  const points = [];
  const count = 14;
  for (let index = 0; index <= count; index += 1) {
    const t = index / count;
    points.push({
      x: cx - width / 2 + width * t,
      y: cy + archHeight / 2 - Math.sin(Math.PI * t) * archHeight,
      z,
    });
  }
  return points;
}

function bodyRing(inset, z, segments) {
  return squircleRing(
    BODY.width - inset * 2,
    BODY.height - inset * 2,
    BODY.power,
    z,
    0,
    0,
    segments,
  );
}

function bodyBevelRings(sideZ, direction, segments) {
  const rings = [];
  for (let level = 0; level <= BEVEL_STEPS; level += 1) {
    const angle = (level / BEVEL_STEPS) * (Math.PI / 2);
    const inset = BODY.fillet * (1 - Math.cos(angle));
    rings.push(bodyRing(inset, sideZ + direction * BODY.fillet * Math.sin(angle), segments));
  }
  return rings;
}

function renderAvatar(refs, pose, segments) {
  const frontZ = BODY.depth / 2;
  const backZ = -BODY.depth / 2;
  const sideFrontZ = frontZ - BODY.fillet;
  const sideBackZ = backZ + BODY.fillet;
  const screenZ = frontZ - SCREEN.inset;
  const eyeZ = screenZ + 1.6;
  const frontSide = squircleRing(BODY.width, BODY.height, BODY.power, sideFrontZ, 0, 0, segments);
  const backSide = squircleRing(BODY.width, BODY.height, BODY.power, sideBackZ, 0, 0, segments);
  const frontCap = bodyRing(BODY.fillet, frontZ, segments);
  const backCap = bodyRing(BODY.fillet, backZ, segments);
  const frontInner = roundedRect(APERTURE.width, APERTURE.height, APERTURE.radius, frontZ, 0, SCREEN.y, segments);
  const screenWell = roundedRect(
    APERTURE.width - SCREEN.lip * 2,
    APERTURE.height - SCREEN.lip * 2,
    APERTURE.radius - SCREEN.lip,
    screenZ,
    0,
    SCREEN.y,
    segments,
  );
  const screenPanel = roundedRect(SCREEN.width, SCREEN.height, SCREEN.radius, screenZ + 0.8, 0, SCREEN.y, segments);

  const bevelRings = bodyBevelRings(sideFrontZ, 1, segments);
  const backBevelRings = bodyBevelRings(sideBackZ, -1, segments);

  const projectedFrontSide = frontSide.map((point) => project(point, pose));
  const projectedBackSide = backSide.map((point) => project(point, pose));
  const projectedFront = frontCap.map((point) => project(point, pose));
  const projectedBack = backCap.map((point) => project(point, pose));
  const projectedInner = frontInner.map((point) => project(point, pose));
  const projectedWell = screenWell.map((point) => project(point, pose));
  const projectedScreen = screenPanel.map((point) => project(point, pose));

  if (refs.back.current) {
    refs.back.current.setAttribute('d', toPath(projectedBack));
  }

  if (refs.side.current) {
    const sides = [];
    const topSides = [];
    for (let index = 0; index < frontSide.length; index += 1) {
      const next = (index + 1) % frontSide.length;
      const normal = rotateNormal(perimeterNormal(frontSide, index), pose);
      if (normal.z <= 0) continue;
      const quad = [projectedFrontSide[index], projectedFrontSide[next], projectedBackSide[next], projectedBackSide[index]];
      const sourceNormal = perimeterNormal(frontSide, index);
      if (Math.abs(sourceNormal.y) > Math.abs(sourceNormal.x)) {
        topSides.push(quad);
      } else {
        sides.push(quad);
      }
    }
    refs.side.current.setAttribute('d', sides.map((quad) => toPath(quad)).join(''));
    refs.sideTop.current.setAttribute('d', topSides.map((quad) => toPath(quad)).join(''));
  }

  if (refs.backBevel.current) {
    const strips = [];
    for (let level = 0; level < BEVEL_STEPS; level += 1) {
      const current = backBevelRings[level];
      const nextRing = backBevelRings[level + 1];
      const midAngle = ((level + 0.5) / BEVEL_STEPS) * (Math.PI / 2);
      const radialWeight = Math.cos(midAngle);
      const zWeight = -Math.sin(midAngle);
      for (let index = 0; index < current.length; index += 1) {
        const next = (index + 1) % current.length;
        const normal2d = perimeterNormal(current, index);
        const normal = rotateNormal(
          { x: normal2d.x * radialWeight, y: normal2d.y * radialWeight, z: zWeight },
          pose,
        );
        if (normal.z <= 0) continue;
        strips.push([
          project(current[index], pose),
          project(current[next], pose),
          project(nextRing[next], pose),
          project(nextRing[index], pose),
        ]);
      }
    }
    refs.backBevel.current.setAttribute('d', strips.map((quad) => toPath(quad)).join(''));
  }

  if (refs.bevel.current) {
    const strips = [];
    for (let level = 0; level < BEVEL_STEPS; level += 1) {
      const current = bevelRings[level];
      const nextRing = bevelRings[level + 1];
      const midAngle = ((level + 0.5) / BEVEL_STEPS) * (Math.PI / 2);
      const radialWeight = Math.cos(midAngle);
      const zWeight = Math.sin(midAngle);
      for (let index = 0; index < current.length; index += 1) {
        const next = (index + 1) % current.length;
        const normal2d = perimeterNormal(current, index);
        const normal = rotateNormal(
          { x: normal2d.x * radialWeight, y: normal2d.y * radialWeight, z: zWeight },
          pose,
        );
        if (normal.z <= 0) continue;
        strips.push([
          project(current[index], pose),
          project(current[next], pose),
          project(nextRing[next], pose),
          project(nextRing[index], pose),
        ]);
      }
    }
    refs.bevel.current.setAttribute('d', strips.map((quad) => toPath(quad)).join(''));
  }

  if (refs.screen.current) {
    refs.screen.current.setAttribute('d', toPath(projectedScreen));
  }
  if (refs.screenWell.current) {
    refs.screenWell.current.setAttribute('d', toPath(projectedWell));
  }
  if (refs.screenShade.current) {
    refs.screenShade.current.setAttribute('d', toPath(projectedScreen));
  }
  if (refs.screenClip.current) {
    refs.screenClip.current.setAttribute('d', toPath(projectedScreen));
  }

  if (refs.inner.current) {
    const walls = [];
    for (let index = 0; index < frontInner.length; index += 1) {
      const next = (index + 1) % frontInner.length;
      walls.push([projectedInner[index], projectedInner[next], projectedWell[next], projectedWell[index]]);
    }
    refs.inner.current.setAttribute('d', walls.map((quad) => toPath(quad)).join(''));
  }

  const eyeOpen = Math.max(0.02, pose.eyeOpen);
  const eyeHeight = EYES.height * eyeOpen * pose.blink;
  const eyeWidth = EYES.width * pose.eyeWidth;
  const leftCenter = { x: -EYES.gap + pose.eyeX, y: EYES.y + pose.eyeY };
  const rightCenter = { x: EYES.gap + pose.eyeX, y: EYES.y + pose.eyeY };

  if (refs.eyeLeft.current) {
    refs.eyeLeft.current.setAttribute('d', toPath(eyePoints(leftCenter.x, leftCenter.y, eyeZ, eyeWidth, eyeHeight, segments).map((point) => project(point, pose))));
  }
  if (refs.eyeRight.current) {
    refs.eyeRight.current.setAttribute('d', toPath(eyePoints(rightCenter.x, rightCenter.y, eyeZ, eyeWidth, eyeHeight, segments).map((point) => project(point, pose))));
  }

  const archHeight = 13 * Math.max(0.12, pose.blink);
  if (refs.happyLeft.current) {
    refs.happyLeft.current.setAttribute('d', toPath(happyPoints(leftCenter.x, leftCenter.y, eyeZ, eyeWidth * 1.05, archHeight).map((point) => project(point, pose)), false));
  }
  if (refs.happyRight.current) {
    refs.happyRight.current.setAttribute('d', toPath(happyPoints(rightCenter.x, rightCenter.y, eyeZ, eyeWidth * 1.05, archHeight).map((point) => project(point, pose)), false));
  }

  if (refs.front.current) {
    refs.front.current.setAttribute('d', `${toPath(projectedFront)}${toPath(projectedInner)}`);
  }
  if (refs.outerRim.current) {
    refs.outerRim.current.setAttribute('d', toPath(projectedFront));
  }
  if (refs.innerRim.current) {
    refs.innerRim.current.setAttribute('d', toPath(projectedInner));
  }

  const antennaAngle = pose.antenna * DEG;
  const base = { x: 0, y: ANTENNA.baseY, z: 0 };
  const top = {
    x: Math.sin(antennaAngle) * ANTENNA.stemHeight,
    y: ANTENNA.baseY - Math.cos(antennaAngle) * ANTENNA.stemHeight,
    z: 0,
  };
  const projectedBase = project(base, pose);
  const projectedTop = project(top, pose);
  const stemX = projectedTop.x - projectedBase.x;
  const stemY = projectedTop.y - projectedBase.y;
  const stemLength = Math.hypot(stemX, stemY) || 1;
  const halfStem = ANTENNA.stemWidth / 2;
  const stemNx = (-stemY / stemLength) * halfStem;
  const stemNy = (stemX / stemLength) * halfStem;
  const stemQuad = [
    { x: projectedBase.x + stemNx, y: projectedBase.y + stemNy },
    { x: projectedTop.x + stemNx, y: projectedTop.y + stemNy },
    { x: projectedTop.x - stemNx, y: projectedTop.y - stemNy },
    { x: projectedBase.x - stemNx, y: projectedBase.y - stemNy },
  ];
  const directionX = Math.sin(antennaAngle);
  const directionY = -Math.cos(antennaAngle);
  const ballWorld = {
    x: top.x + directionX * ANTENNA.ballRadius * 0.62,
    y: top.y + directionY * ANTENNA.ballRadius * 0.62,
    z: 0,
  };
  const projectedBall = project(ballWorld, pose);
  const ballRadius = ANTENNA.ballRadius * Math.sqrt(Math.max(0.4, pose.squashX * pose.squashY));

  if (refs.stem.current) refs.stem.current.setAttribute('d', toPath(stemQuad));
  if (refs.base.current) {
    refs.base.current.setAttribute('cx', projectedBase.x.toFixed(2));
    refs.base.current.setAttribute('cy', projectedBase.y.toFixed(2));
    refs.base.current.setAttribute('r', halfStem.toFixed(2));
  }
  if (refs.ball.current) {
    refs.ball.current.setAttribute('cx', projectedBall.x.toFixed(2));
    refs.ball.current.setAttribute('cy', projectedBall.y.toFixed(2));
    refs.ball.current.setAttribute('r', ballRadius.toFixed(2));
  }
  if (refs.shine.current) {
    refs.shine.current.setAttribute('cx', (projectedBall.x - ballRadius * 0.32).toFixed(2));
    refs.shine.current.setAttribute('cy', (projectedBall.y - ballRadius * 0.34).toFixed(2));
    refs.shine.current.setAttribute('r', (ballRadius * 0.25).toFixed(2));
  }
}

export function FizzAvatar({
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
  const backRef = useRef(null);
  const backBevelRef = useRef(null);
  const sideRef = useRef(null);
  const sideTopRef = useRef(null);
  const bevelRef = useRef(null);
  const innerRef = useRef(null);
  const screenRef = useRef(null);
  const screenWellRef = useRef(null);
  const screenShadeRef = useRef(null);
  const screenClipRef = useRef(null);
  const eyeLeftRef = useRef(null);
  const eyeRightRef = useRef(null);
  const happyLeftRef = useRef(null);
  const happyRightRef = useRef(null);
  const frontRef = useRef(null);
  const outerRimRef = useRef(null);
  const innerRimRef = useRef(null);
  const stemRef = useRef(null);
  const baseRef = useRef(null);
  const ballRef = useRef(null);
  const shineRef = useRef(null);
  const shadowRef = useRef(null);
  const stateRef = useRef(state);
  const gazePropRef = useRef(gazeRef);
  const reducedRef = useRef(reducedMotion);
  const currentRef = useRef(initialCurrent());
  const velocityRef = useRef(initialVelocity());
  const lookRef = useRef({ x: 0, y: 0 });
  const blinkRef = useRef(1);
  const spinRef = useRef(0);
  const shakeRef = useRef(0);
  const visibleRef = useRef(true);
  const timersRef = useRef(new Set());
  const systemReduced = useReducedMotion();
  const compact = size < 48;
  const compactRef = useRef(compact);
  const triggeredActionRef = useRef(null);
  const sceneRefs = { back: backRef, backBevel: backBevelRef, side: sideRef, sideTop: sideTopRef, bevel: bevelRef, inner: innerRef, screen: screenRef, screenWell: screenWellRef, screenShade: screenShadeRef, screenClip: screenClipRef, front: frontRef, outerRim: outerRimRef, innerRim: innerRimRef, eyeLeft: eyeLeftRef, eyeRight: eyeRightRef, happyLeft: happyLeftRef, happyRight: happyRightRef, stem: stemRef, base: baseRef, ball: ballRef, shine: shineRef };
  const uid = useId().replace(/[^a-zA-Z0-9_-]/g, '') || 'default';
  const sideGradientId = `fizz-side-${uid}`;
  const sideTopGradientId = `fizz-side-top-${uid}`;
  const bevelGradientId = `fizz-bevel-${uid}`;
  const backBevelGradientId = `fizz-back-bevel-${uid}`;
  const screenGradientId = `fizz-screen-${uid}`;
  const screenShadeId = `fizz-screen-shade-${uid}`;
  const frontGradientId = `fizz-front-${uid}`;
  const stemGradientId = `fizz-stem-${uid}`;
  const ballGradientId = `fizz-ball-${uid}`;
  const screenClipId = `fizz-screen-clip-${uid}`;

  const later = (callback, delay) => {
    const id = window.setTimeout(() => {
      timersRef.current.delete(id);
      callback();
    }, delay);
    timersRef.current.add(id);
    return id;
  };

  const blink = () => {
    if (reducedRef.current) return;
    blinkRef.current = 0.06;
    later(() => {
      blinkRef.current = 1;
    }, 95);
    if (Math.random() < 0.2) {
      later(() => {
        blinkRef.current = 0.06;
        later(() => {
          blinkRef.current = 1;
        }, 76);
      }, 190);
    }
  };

  const triggerAction = (type, now = performance.now()) => {
    if (!type || reducedRef.current) return;
    if (type === 'blink') blink();
    if (type === 'nod') {
      velocityRef.current.pitch -= 150;
      velocityRef.current.antenna -= 22;
    }
    if (type === 'bounce') {
      velocityRef.current.lift -= 380;
      velocityRef.current.squashX -= 1.0;
      velocityRef.current.squashY += 0.8;
      velocityRef.current.antenna += 42;
    }
    if (type === 'spin') spinRef.current = now;
  };

  useEffect(() => {
    stateRef.current = state;
    const now = performance.now();
    if (state === 'success') triggerAction('bounce', now);
    if (state === 'error') shakeRef.current = now;
  }, [state]);

  useEffect(() => {
    gazePropRef.current = gazeRef;
  }, [gazeRef]);

  useEffect(() => {
    reducedRef.current = reducedMotion || systemReduced;
  }, [reducedMotion, systemReduced]);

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
    let blinkTimer = 0;
    let saccadeTimer = 0;
    let saccadeReset = 0;

    const scheduleBlink = () => {
      blinkTimer = window.setTimeout(() => {
        if (!reducedRef.current) blink();
        scheduleBlink();
      }, 3200 + Math.random() * 3800);
    };

    const scheduleSaccade = () => {
      saccadeTimer = window.setTimeout(() => {
        const pointer = gazePropRef.current?.current;
        if (!reducedRef.current && stateRef.current === 'idle' && !pointer?.active) {
          lookRef.current = {
            x: Math.random() * 2 - 1,
            y: Math.random() * 2 - 1,
          };
          saccadeReset = window.setTimeout(() => {
            lookRef.current = { x: 0, y: 0 };
          }, 450 + Math.random() * 750);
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

    const tick = (now) => {
      frame = requestAnimationFrame(tick);
      if (document.hidden || !visibleRef.current) {
        last = now;
        return;
      }

      const dt = clamp((now - last) / 1000, 0.001, 0.05);
      last = now;
      const preset = PRESETS[stateRef.current] || PRESETS.idle;
      const isCompact = compactRef.current;
      const isReduced = reducedRef.current;
      const pointer = gazePropRef.current?.current;
      const seconds = now / 1000;

      let gazeX = 0;
      let gazeY = 0;
      if (!isCompact && !isReduced) {
        if (pointer?.active) {
          gazeX = clamp(pointer.x, -1, 1);
          gazeY = clamp(pointer.y, -1, 1);
        } else {
          gazeX = lookRef.current.x;
          gazeY = lookRef.current.y;
        }
      }

      let spinYaw = 0;
      if (spinRef.current) {
        const progress = (now - spinRef.current) / 720;
        if (progress >= 1) {
          spinRef.current = 0;
        } else {
          spinYaw = 360 * easeOutCubic(progress);
        }
      }

      let shakeRoll = 0;
      if (shakeRef.current) {
        const progress = (now - shakeRef.current) / 620;
        if (progress >= 1) {
          shakeRef.current = 0;
        } else {
          shakeRoll = Math.sin(progress * Math.PI * 11) * 4 * Math.exp(-progress * 3.2);
        }
      }

      const breathe = Math.sin(seconds * (stateRef.current === 'sleep' ? 0.8 : 1.45)) * preset.breathe;
      const gazeScale = isCompact ? 0.22 : 1;
      const yawTarget = isReduced
        ? BASE_POSE.yaw + preset.yaw
        : BASE_POSE.yaw + preset.yaw + gazeX * GAZE.yaw * gazeScale;
      const pitchTarget = isReduced
        ? BASE_POSE.pitch + preset.pitch
        : BASE_POSE.pitch + preset.pitch - gazeY * GAZE.pitch * gazeScale;
      const rollTarget = isReduced
        ? BASE_POSE.roll + preset.roll
        : BASE_POSE.roll + preset.roll;
      const antennaTarget = isReduced
        ? preset.antenna
        : preset.antenna - (yawTarget - BASE_POSE.yaw) * 0.26 - (pitchTarget - BASE_POSE.pitch) * 0.17 + Math.sin(seconds * 1.15) * (isCompact ? 0.35 : 1.1);

      const target = {
        yaw: yawTarget,
        pitch: pitchTarget,
        roll: rollTarget,
        offsetX: isReduced ? 0 : gazeX * GAZE.offsetX * gazeScale,
        offsetY: isReduced ? 0 : gazeY * GAZE.offsetY * gazeScale,
        lift: isReduced ? 0 : breathe * 1.3,
        squashX: isReduced ? 1 : 1 - breathe * 0.004,
        squashY: isReduced ? 1 : 1 + breathe * 0.009,
        eyeX: isReduced ? 0 : preset.eyeX + gazeX * (isCompact ? 1.6 : 8),
        eyeY: isReduced ? 0 : preset.eyeY + gazeY * (isCompact ? 1.2 : 5.5) + breathe * 0.2,
        eyeOpen: preset.eyeOpen,
        eyeWidth: preset.eyeWidth,
        blink: blinkRef.current,
        antenna: antennaTarget,
      };

      const current = currentRef.current;
      const blinkFollow = 1 - Math.exp(-dt * 26);
      const velocity = velocityRef.current;

      if (isReduced) {
        for (const key of CURRENT_KEYS) {
          current[key] = target[key];
          velocity[key] = 0;
        }
      } else {
        for (const key of CURRENT_KEYS) {
          if (key === 'blink') {
            current.blink += (target.blink - current.blink) * blinkFollow;
            velocity.blink = 0;
            continue;
          }
          const spring = SPRINGS[key] || SPRINGS.yaw;
          const next = stepSpring(current[key], velocity[key], target[key], dt, spring);
          current[key] = next.value;
          velocity[key] = next.velocity;
        }
      }

      const renderPose = { ...current, yaw: current.yaw + spinYaw, roll: current.roll + shakeRoll };
      renderAvatar(sceneRefs, renderPose, isCompact ? 5 : 12);

      if (shadowRef.current) {
        const shadowScale = clamp(1 - current.lift * 0.006, 0.94, 1.04);
        const shadowOpacity = clamp(0.46 + Math.abs(current.lift) * 0.012, 0.4, 0.62);
        shadowRef.current.style.setProperty('--shadow-scale', shadowScale.toFixed(3));
        shadowRef.current.style.setProperty('--shadow-opacity', shadowOpacity.toFixed(3));
      }
    };

    frame = requestAnimationFrame(tick);
    return () => {
      cancelAnimationFrame(frame);
      for (const id of timersRef.current) window.clearTimeout(id);
      timersRef.current.clear();
    };
  }, []);

  return (
    <div
      ref={rootRef}
      className={`fizz-avatar${className ? ` ${className}` : ''}`}
      style={{ '--size': `${size}px`, ...paletteStyle(palette) }}
      data-tone={tone}
      data-expression={(PRESETS[state] || PRESETS.idle).expression}
      data-compact={compact ? 'true' : undefined}
      role="img"
      aria-label={`FizzDeck 动画 logo，当前状态：${state}`}
    >
      <div className="fizz-avatar-shadow" ref={shadowRef} aria-hidden="true" />
      <svg className="fizz-avatar-scene" viewBox={`0 0 ${SCENE.width} ${SCENE.height}`} aria-hidden="true">
        <defs>
          <linearGradient id={sideGradientId} gradientUnits="userSpaceOnUse" x1="160" y1="62" x2="226" y2="286">
            <stop offset="0" className="fizz-avatar-side-stop-hi" />
            <stop offset="0.42" className="fizz-avatar-side-stop-mid" />
            <stop offset="1" className="fizz-avatar-side-stop-lo" />
          </linearGradient>
          <linearGradient id={sideTopGradientId} gradientUnits="userSpaceOnUse" x1="80" y1="74" x2="230" y2="220">
            <stop offset="0" className="fizz-avatar-side-top-stop-hi" />
            <stop offset="0.5" className="fizz-avatar-side-top-stop-mid" />
            <stop offset="1" className="fizz-avatar-side-top-stop-lo" />
          </linearGradient>
          <radialGradient id={bevelGradientId} cx="0.34" cy="0.16" r="0.94">
            <stop offset="0" className="fizz-avatar-bevel-stop-hi" />
            <stop offset="0.52" className="fizz-avatar-bevel-stop-mid" />
            <stop offset="1" className="fizz-avatar-bevel-stop-lo" />
          </radialGradient>
          <radialGradient id={backBevelGradientId} cx="0.4" cy="0.28" r="0.9">
            <stop offset="0" className="fizz-avatar-back-bevel-stop-hi" />
            <stop offset="0.58" className="fizz-avatar-back-bevel-stop-mid" />
            <stop offset="1" className="fizz-avatar-back-bevel-stop-lo" />
          </radialGradient>
          <linearGradient id={screenGradientId} x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" className="fizz-avatar-screen-stop-hi" />
            <stop offset="0.6" className="fizz-avatar-screen-stop-mid" />
            <stop offset="1" className="fizz-avatar-screen-stop-lo" />
          </linearGradient>
          <linearGradient id={screenShadeId} x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" className="fizz-avatar-shade-stop-top" />
            <stop offset="0.52" className="fizz-avatar-shade-stop-mid" />
            <stop offset="1" className="fizz-avatar-shade-stop-bottom" />
          </linearGradient>
          <linearGradient id={frontGradientId} x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" className="fizz-avatar-front-stop-hi" />
            <stop offset="0.58" className="fizz-avatar-front-stop-mid" />
            <stop offset="1" className="fizz-avatar-front-stop-lo" />
          </linearGradient>
          <linearGradient id={stemGradientId} x1="0" y1="0" x2="1" y2="0">
            <stop offset="0.08" className="fizz-avatar-stem-stop-hi" />
            <stop offset="0.48" className="fizz-avatar-stem-stop-mid" />
            <stop offset="1" className="fizz-avatar-stem-stop-lo" />
          </linearGradient>
          <radialGradient id={ballGradientId} cx="0.34" cy="0.28" r="0.78">
            <stop offset="0" className="fizz-avatar-ball-stop-hi" />
            <stop offset="0.44" className="fizz-avatar-ball-stop-mid" />
            <stop offset="1" className="fizz-avatar-ball-stop-lo" />
          </radialGradient>
          <clipPath id={screenClipId}>
            <path ref={screenClipRef} />
          </clipPath>
        </defs>
        <path ref={backRef} className="fizz-avatar-back" />
        <path ref={backBevelRef} className="fizz-avatar-back-bevel" style={{ fill: `url(#${backBevelGradientId})` }} />
        <path ref={sideRef} className="fizz-avatar-side" style={{ fill: `url(#${sideGradientId})` }} />
        <path ref={sideTopRef} className="fizz-avatar-side-top" style={{ fill: `url(#${sideTopGradientId})` }} />
        <path ref={bevelRef} className="fizz-avatar-bevel" style={{ fill: `url(#${bevelGradientId})` }} />
        <path ref={screenWellRef} className="fizz-avatar-screen-well" />
        <path ref={screenRef} className="fizz-avatar-screen" style={{ fill: `url(#${screenGradientId})` }} />
        {imageUrl && (
          <image
            className="fizz-avatar-upload"
            href={imageUrl}
            x="0"
            y="0"
            width={SCENE.width}
            height={SCENE.height}
            preserveAspectRatio="xMidYMid slice"
            clipPath={`url(#${screenClipId})`}
          />
        )}
        <path ref={screenShadeRef} className="fizz-avatar-screen-shade" style={{ fill: `url(#${screenShadeId})` }} />
        <path ref={innerRef} className="fizz-avatar-inner" />
        <path ref={eyeLeftRef} className="fizz-avatar-eye-shape" />
        <path ref={eyeRightRef} className="fizz-avatar-eye-shape" />
        <path ref={happyLeftRef} className="fizz-avatar-eye-arc" />
        <path ref={happyRightRef} className="fizz-avatar-eye-arc" />
        <path ref={frontRef} className="fizz-avatar-front-face" style={{ fill: `url(#${frontGradientId})` }} fillRule="evenodd" />
        <path ref={outerRimRef} className="fizz-avatar-rim fizz-avatar-rim-outer" />
        <path ref={innerRimRef} className="fizz-avatar-rim fizz-avatar-rim-inner" />
        <path ref={stemRef} className="fizz-avatar-antenna-stem" style={{ fill: `url(#${stemGradientId})` }} />
        <circle ref={baseRef} className="fizz-avatar-antenna-base" />
        <circle ref={ballRef} className="fizz-avatar-antenna-ball" style={{ fill: `url(#${ballGradientId})` }} />
        <circle ref={shineRef} className="fizz-avatar-antenna-shine" />
      </svg>
    </div>
  );
}
