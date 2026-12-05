const VIEW = 171;
const CENTER = VIEW / 2;
const DEG = Math.PI / 180;

const DEFAULT_EYES = {
  width: 0.2485,
  height: 0.561,
  gap: 0.62,
  shiftY: 0,
};

const SPECS = {
  sphere: {
    kind: 'sphere',
    halfSize: 51.3,
    eyes: DEFAULT_EYES,
  },
  cloud: {
    kind: 'loft',
    halfSize: 59.06,
    depth: 61,
    rh: 0.72,
    layers: 16,
    eyes: { width: 0.21294, height: 0.46683, gap: 0.470016, shiftY: 0.07 },
  },
  square: {
    kind: 'extrusion',
    halfSize: 45.73,
    faceZ: 30.8,
    bevel: 18.8,
    layers: 4,
    eyes: { width: 0.255326, height: 0.559753, gap: 0.529408, shiftY: 0.12 },
  },
  sparkle: {
    kind: 'extrusion',
    halfSize: 62.2,
    faceZ: 30.8,
    bevel: 18.8,
    layers: 4,
    eyes: { width: 0.18382, height: 0.40299, gap: 0.41216, shiftY: 0 },
  },
  clover: {
    kind: 'extrusion',
    halfSize: 47.75,
    faceZ: 30.8,
    bevel: 18.8,
    layers: 4,
    eyes: { width: 0.23296, height: 0.51072, gap: 0.559104, shiftY: -0.02 },
  },
};

const FALLBACK_HALF_SIZE = {
  heartChubby: 46,
  starFlower: 51,
  teardrop: 48,
  tablet: 57,
  wedge: 48,
  house: 50,
  star6: 53,
  pebble: 48,
  bean: 48,
  egg: 50,
  squircle: 51,
  capsule: 51,
  cylinder: 50,
  hex: 51,
  gem: 51,
  crystal: 50,
  shield: 49,
  dome: 50,
  arch: 50,
  leaf: 50,
};

const layerCache = new Map();
const specCache = new Map();

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

function parseMatrix(transform) {
  const match = /matrix\(([^)]+)\)/.exec(transform || '');
  if (!match) return { a: 1, b: 0, c: 0, d: 1, e: 0, f: 0 };
  const [a, b, c, d, e, f] = match[1].split(/[\s,]+/).map(Number);
  return {
    a: Number.isFinite(a) ? a : 1,
    d: Number.isFinite(d) ? d : 1,
    e: Number.isFinite(e) ? e : 0,
    f: Number.isFinite(f) ? f : 0,
    b: Number.isFinite(b) ? b : 0,
    c: Number.isFinite(c) ? c : 0,
  };
}

function fallbackSpec(shape) {
  const halfSize = FALLBACK_HALF_SIZE[shape.id] || 50;
  return {
    kind: 'extrusion',
    halfSize,
    faceZ: 0.6 * halfSize,
    bevel: 0.3 * halfSize,
    layers: 4,
    eyes: DEFAULT_EYES,
  };
}

export function specFor(shape) {
  if (specCache.has(shape.id)) return specCache.get(shape.id);
  const base = SPECS[shape.id] || fallbackSpec(shape);
  const fit = parseMatrix(shape.transform);
  const scale = Math.abs(fit.a) || 1;
  const determinant = fit.a * fit.d - fit.b * fit.c;
  const inverseDeterminant = determinant === 0 ? 1 : 1 / determinant;
  const spec = {
    ...base,
    fit,
    center: {
      x: (fit.d * (CENTER - fit.e) - fit.c * (CENTER - fit.f)) * inverseDeterminant,
      y: (-fit.b * (CENTER - fit.e) + fit.a * (CENTER - fit.f)) * inverseDeterminant,
    },
    halfSize: base.halfSize / scale,
    faceZ: base.faceZ != null ? base.faceZ / scale : null,
    bevel: base.bevel != null ? base.bevel / scale : null,
    depth: base.depth != null ? base.depth / scale : null,
    viewHalfSize: base.halfSize,
  };
  specCache.set(shape.id, spec);
  return spec;
}

export function eyeMetrics(spec) {
  return spec.eyes || DEFAULT_EYES;
}

export function bodyLayers(spec) {
  const key = `${spec.kind}:${spec.halfSize}:${spec.faceZ}:${spec.bevel}:${spec.depth}:${spec.layers}`;
  if (layerCache.has(key)) return layerCache.get(key);

  const layers = [];
  if (spec.kind === 'extrusion') {
    const steps = spec.layers;
    const halfDepth = spec.faceZ;
    const unit = Math.max(1e-4, spec.halfSize);
    const layer = (i, sign) => {
      const progress = (i / steps) * (Math.PI / 2);
      return {
        z: sign * (halfDepth - spec.bevel + spec.bevel * Math.sin(progress)),
        scale: 1 - (spec.bevel / unit) * (1 - Math.cos(progress)),
      };
    };
    for (let index = steps; index >= 0; index -= 1) layers.push(layer(index, -1));
    for (let index = 0; index <= steps; index += 1) layers.push(layer(index, 1));
  } else if (spec.kind === 'loft') {
    const steps = spec.layers;
    for (let index = 0; index <= steps; index += 1) {
      const angle = -Math.PI / 2 + (Math.PI * index) / steps;
      layers.push({
        z: spec.depth * Math.sin(angle),
        scale: Math.max(0, Math.cos(angle)) ** spec.rh,
      });
    }
  }

  const result = layers.filter((layer) => layer.scale > 0.035);
  layerCache.set(key, result);
  return result;
}

export function rotationMatrix(rotation) {
  const rx = (rotation?.[0] || 0) * DEG;
  const ry = (rotation?.[1] || 0) * DEG;
  const rz = (rotation?.[2] || 0) * DEG;
  const cx = Math.cos(rx);
  const sx = Math.sin(rx);
  const cy = Math.cos(ry);
  const sy = Math.sin(ry);
  const cz = Math.cos(rz);
  const sz = Math.sin(rz);
  return [
    cz * cy,
    cz * sy * sx - sz * cx,
    cz * sy * cx + sz * sx,
    sz * cy,
    sz * sy * sx + cz * cx,
    sz * sy * cx - cz * sx,
    -sy,
    cy * sx,
    cy * cx,
  ];
}

export function planeAffine(spec, matrix3, z, scale = 1) {
  const a = matrix3[0] * scale;
  const c = -matrix3[1] * scale;
  const b = -matrix3[3] * scale;
  const d = matrix3[4] * scale;
  const ox = matrix3[2] * z;
  const oy = -matrix3[5] * z;
  const { x: cx, y: cy } = spec.center;
  return [
    a,
    b,
    c,
    d,
    cx + ox - a * cx - c * cy,
    cy + oy - b * cx - d * cy,
  ];
}

export function squashAffine(affine, squash, anchorX, anchorY) {
  const [a, b, c, d, e, f] = affine;
  const [sx, sy] = squash;
  return [
    a * sx,
    b * sy,
    c * sx,
    d * sy,
    anchorX + (e - anchorX) * sx,
    anchorY + (f - anchorY) * sy,
  ];
}

export function translateAffine(affine, dx, dy) {
  return [affine[0], affine[1], affine[2], affine[3], affine[4] + dx, affine[5] + dy];
}

export function composeAffine(outer, inner) {
  const [a, b, c, d, e, f] = inner;
  return [
    outer.a * a + outer.c * b,
    outer.b * a + outer.d * b,
    outer.a * c + outer.c * d,
    outer.b * c + outer.d * d,
    outer.a * e + outer.c * f + outer.e,
    outer.b * e + outer.d * f + outer.f,
  ];
}

export function matrixString(affine) {
  return `matrix(${affine.map((value) => Number(value.toFixed(4))).join(' ')})`;
}

export function localPoint(x, y, z, spec) {
  return [x - spec.center.x, -(y - spec.center.y), z];
}

export function projectLocal(point, matrix3, spec, zoom = 1) {
  const [x, y, z] = point;
  const px = (matrix3[0] * x + matrix3[1] * y + matrix3[2] * z) * zoom;
  const py = (matrix3[3] * x + matrix3[4] * y + matrix3[5] * z) * zoom;
  return [spec.center.x + px, spec.center.y - py];
}

export function surfaceZ(spec, x, y) {
  const dx = x - spec.center.x;
  const dy = y - spec.center.y;
  const radius = clamp(Math.hypot(dx, dy) / Math.max(1e-4, spec.halfSize), 0, 0.995);
  if (spec.kind === 'sphere') {
    return spec.halfSize * Math.sqrt(Math.max(0, 1 - radius * radius));
  }
  if (spec.kind === 'loft') {
    return spec.depth * Math.sqrt(Math.max(0, 1 - radius ** (2 / spec.rh)));
  }
  return spec.faceZ ?? 0;
}

export function surfaceZFromOutline(spec, outline, x, y) {
  if (spec.kind === 'extrusion') return spec.faceZ ?? 0;
  const dx = x - spec.center.x;
  const dy = y - spec.center.y;
  const distance = Math.hypot(dx, dy);
  if (distance < 1e-4) {
    return spec.kind === 'sphere' ? spec.halfSize : spec.depth;
  }
  let boundary = spec.kind === 'sphere' ? spec.halfSize : 0;
  if (spec.kind !== 'sphere' && outline?.length >= 3) {
    const directionX = dx / distance;
    const directionY = dy / distance;
    let nearest = Infinity;
    for (let index = 0; index < outline.length; index += 1) {
      const start = outline[index];
      const end = outline[(index + 1) % outline.length];
      const edgeX = end[0] - start[0];
      const edgeY = end[1] - start[1];
      const denominator = directionX * edgeY - directionY * edgeX;
      if (Math.abs(denominator) < 1e-9) continue;
      const startX = start[0] - spec.center.x;
      const startY = start[1] - spec.center.y;
      const hit = (startX * edgeY - startY * edgeX) / denominator;
      const edgeT = (startX * directionY - startY * directionX) / denominator;
      if (hit > 0 && edgeT >= -1e-6 && edgeT <= 1 + 1e-6 && hit < nearest) {
        nearest = hit;
      }
    }
    if (Number.isFinite(nearest)) boundary = nearest;
  }
  if (boundary <= 0) boundary = spec.halfSize;
  const radius = clamp(distance / boundary, 0, 0.995);
  if (spec.kind === 'sphere') {
    return spec.halfSize * Math.sqrt(Math.max(0, 1 - radius * radius));
  }
  return spec.depth * Math.sqrt(Math.max(0, 1 - radius ** (2 / spec.rh)));
}

export function surfaceNormalFromOutline(spec, outline, x, y) {
  if (spec.kind === 'extrusion') return [0, 0, 1];
  const localX = x - spec.center.x;
  const localY = -(y - spec.center.y);
  const distance = Math.hypot(localX, localY);
  if (distance < 1e-4) return [0, 0, 1];

  const epsilon = Math.max(0.4, spec.halfSize * 0.012);
  const sample = (offsetX, offsetY) => surfaceZFromOutline(
    spec,
    outline,
    spec.center.x + localX + offsetX,
    spec.center.y - localY - offsetY,
  );
  const dzdx = (sample(epsilon, 0) - sample(-epsilon, 0)) / (epsilon * 2);
  const dzdy = (sample(0, epsilon) - sample(0, -epsilon)) / (epsilon * 2);
  const normalLength = Math.hypot(-dzdx, -dzdy, 1);
  return [-dzdx / normalLength, -dzdy / normalLength, 1 / normalLength];
}

export function faceVisible(matrix3) {
  return matrix3[8] > 0.02;
}

function eyePath(expression, index, spec) {
  const metrics = eyeMetrics(spec);
  const desc = expression?.[index] || expression?.[0];
  if (!desc) return null;
  const eyeWidth = metrics.width * spec.halfSize;
  const eyeHeight = metrics.height * spec.halfSize;
  const sx = eyeWidth / 0.26;
  const sy = eyeHeight / 0.31;
  const centerX = spec.center.x + (index === 0 ? -1 : 1) * (metrics.gap / 2) * spec.halfSize;
  const centerY = spec.center.y + (metrics.shiftY || 0) * spec.halfSize;
  const points = desc.pts.map(([x, y]) => [
    centerX + (x + (desc.off?.[0] || 0)) * sx,
    centerY + (y + (desc.off?.[1] || 0)) * sy,
  ]);
  return {
    points,
    centerX,
    centerY,
    width: Math.max(1.2, 2 * desc.wid * sx),
  };
}

export function eyeLayout(expression, spec, openness = 1, gaze = { x: 0, y: 0 }) {
  return [0, 1].map((index) => {
    const eye = eyePath(expression, index, spec);
    if (!eye) return null;
    const gazeX = (gaze.x || 0) * spec.halfSize * 0.018;
    const gazeY = -(gaze.y || 0) * spec.halfSize * 0.014;
    const points = eye.points.map(([x, y]) => [
      x + gazeX,
      eye.centerY + gazeY + (y - eye.centerY) * openness,
    ]);
    return {
      ...eye,
      centerX: eye.centerX + gazeX,
      centerY: eye.centerY + gazeY,
      points,
    };
  }).filter(Boolean);
}

export function pathFromPoints(points, offsetX = 0, offsetY = 0) {
  if (!points.length) return '';
  return points
    .map(([x, y], index) => `${index === 0 ? 'M' : 'L'}${(x + offsetX).toFixed(2)} ${(y + offsetY).toFixed(2)}`)
    .join('');
}

function signedArea(points) {
  let area = 0;
  for (let index = 0; index < points.length; index += 1) {
    const [x, y] = points[index];
    const [nextX, nextY] = points[(index + 1) % points.length];
    area += x * nextY - nextX * y;
  }
  return area / 2;
}

export function polygonPath(points) {
  if (points.length < 3) return '';
  const oriented = signedArea(points) < 0 ? [...points].reverse() : points;
  return `${pathFromPoints(oriented)}Z`;
}

export function ringPoints(points, spec, affine) {
  return points.map(([x, y]) => [
    affine[0] * x + affine[2] * y + affine[4],
    affine[1] * x + affine[3] * y + affine[5],
  ]);
}

export function eyePlaneAffine(spec, matrix3, zoom) {
  return planeAffine(spec, matrix3, surfaceZ(spec, spec.center.x, spec.center.y) * zoom, zoom);
}

export { CENTER, VIEW };
