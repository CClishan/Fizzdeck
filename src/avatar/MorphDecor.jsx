import React, { useEffect, useRef, useState } from 'react';

export const MORPH_KINDS = {
  thinking: 'dots',
  orbit: 'orbit',
  radar: 'radar',
  progress: 'progress',
  spawning: 'gather',
  dictating: 'wave',
  sending: 'send',
  receiving: 'receive',
  uploading: 'dock',
  writing: 'pencil',
  alerting: 'bang',
  bouncing: 'ball',
  'powering-down': 'standby',
};

const LAYER_EXIT_MS = 360;
const ORBIT_DOTS = Array.from({ length: 5 }, (_, index) => {
  const angle = (index / 5) * Math.PI * 2 - Math.PI / 2;
  return {
    cx: 160 + Math.cos(angle) * 140,
    cy: 160 + Math.sin(angle) * 62,
    r: index % 2 === 0 ? 6.5 : 5,
  };
});
const GATHER_DOTS = [
  { dx: -134, dy: -22, radius: 7, delay: '0s' },
  { dx: -82, dy: 111, radius: 5.5, delay: '.12s' },
  { dx: 6, dy: -142, radius: 6.5, delay: '.24s' },
  { dx: 118, dy: 84, radius: 8, delay: '.36s' },
  { dx: 138, dy: -62, radius: 5, delay: '.48s' },
];
const WAVE_BARS = [-2, -1, 0, 1, 2];

function DecorContent({ kind }) {
  switch (kind) {
    case 'dots':
      return (
        <g className="avatar-morph-dots">
          <circle className="avatar-morph-dot avatar-morph-dot-a" cx="144" cy="28" r="7" />
          <circle className="avatar-morph-dot avatar-morph-dot-b" cx="176" cy="28" r="7" />
        </g>
      );
    case 'orbit':
      return (
        <g className="avatar-morph-orbit">
          <ellipse
            className="avatar-morph-guide avatar-morph-orbit-guide"
            cx="160"
            cy="160"
            rx="140"
            ry="62"
          />
          <g className="avatar-morph-orbit-spin">
            {ORBIT_DOTS.map((dot, index) => (
              <circle
                key={index}
                className="avatar-morph-dot"
                cx={dot.cx}
                cy={dot.cy}
                r={dot.r}
              />
            ))}
          </g>
        </g>
      );
    case 'radar':
      return (
        <g className="avatar-morph-radar">
          <circle className="avatar-morph-guide avatar-morph-radar-guide" cx="160" cy="160" r="126" />
          {[0, 1, 2].map((index) => (
            <circle
              key={index}
              className="avatar-morph-radar-ring"
              cx="160"
              cy="160"
              r="128"
              style={{ animationDelay: `${index * 0.62}s` }}
            />
          ))}
          <path
            className="avatar-morph-radar-sweep"
            d="M160 160 L272 105 A140 140 0 0 1 272 215 Z"
          />
        </g>
      );
    case 'progress':
      return (
        <g className="avatar-morph-progress">
          <circle className="avatar-morph-guide" cx="160" cy="160" r="136" />
          <circle
            className="avatar-morph-progress-track"
            cx="160"
            cy="160"
            r="136"
            pathLength="100"
          />
          <circle
            className="avatar-morph-progress-arc"
            cx="160"
            cy="160"
            r="136"
            pathLength="100"
            transform="rotate(-90 160 160)"
          />
        </g>
      );
    case 'gather':
      return (
        <g className="avatar-morph-gather">
          {GATHER_DOTS.map((dot, index) => (
            <circle
              key={index}
              className="avatar-morph-gather-dot"
              cx="160"
              cy="160"
              r={dot.radius}
              style={{
                '--gather-x': `${dot.dx}px`,
                '--gather-y': `${dot.dy}px`,
                animationDelay: dot.delay,
              }}
            />
          ))}
        </g>
      );
    case 'wave':
      return (
        <g className="avatar-morph-wave">
          <path className="avatar-morph-guide avatar-morph-wave-baseline" d="M112 292H208" />
          {WAVE_BARS.map((offset) => (
            <rect
              key={offset}
              className="avatar-morph-wave-bar"
              x={158 + offset * 18}
              y="263"
              width="6"
              height="24"
              rx="3"
              style={{ animationDelay: `${Math.abs(offset) * 0.09}s` }}
            />
          ))}
        </g>
      );
    case 'send':
      return (
        <g className="avatar-morph-send">
          <path className="avatar-morph-guide avatar-morph-send-trail" d="M197 166L260 103" />
          <circle className="avatar-morph-dot avatar-morph-send-packet" cx="160" cy="160" r="8" />
          <circle
            className="avatar-morph-send-packet avatar-morph-send-packet-ghost"
            cx="160"
            cy="160"
            r="4"
          />
        </g>
      );
    case 'receive':
      return (
        <g className="avatar-morph-receive">
          <circle className="avatar-morph-receive-packet" cx="160" cy="160" r="8" />
          <circle
            className="avatar-morph-receive-ring"
            cx="160"
            cy="160"
            r="126"
          />
        </g>
      );
    case 'dock':
      return (
        <g className="avatar-morph-dock">
          <ellipse
            className="avatar-morph-guide avatar-morph-dock-guide"
            cx="160"
            cy="160"
            rx="138"
            ry="76"
          />
          <circle
            className="avatar-morph-dot avatar-morph-dock-packet"
            cx="160"
            cy="160"
            r="7"
            style={{
              '--dock-x': '-112px',
              '--dock-y': '28px',
              animationDelay: '0s',
            }}
          />
          <circle
            className="avatar-morph-dot avatar-morph-dock-packet"
            cx="160"
            cy="160"
            r="5.5"
            style={{
              '--dock-x': '118px',
              '--dock-y': '-18px',
              animationDelay: '.42s',
            }}
          />
        </g>
      );
    case 'pencil':
      return (
        <g className="avatar-morph-pencil">
          <path
            className="avatar-morph-pencil-ink"
            pathLength="100"
            d="M58 266C92 236 119 278 154 254S218 218 260 248"
          />
          <g className="avatar-morph-pencil-tool">
            <path className="avatar-morph-pencil-body" d="M0 0H31V9H0Z" />
            <path className="avatar-morph-pencil-tip" d="M31 0L42 4.5L31 9Z" />
            <path className="avatar-morph-pencil-band" d="M5 0V9" />
          </g>
        </g>
      );
    case 'bang':
      return (
        <g className="avatar-morph-bang">
          <circle className="avatar-morph-bang-ring" cx="160" cy="160" r="130" />
          <circle
            className="avatar-morph-bang-ring avatar-morph-bang-ring-late"
            cx="160"
            cy="160"
            r="130"
          />
          <g className="avatar-morph-bang-mark">
            <rect x="253" y="26" width="12" height="43" rx="6" />
            <circle cx="259" cy="84" r="7" />
          </g>
        </g>
      );
    case 'ball':
      return (
        <g className="avatar-morph-ball">
          <ellipse className="avatar-morph-ball-shadow" cx="252" cy="287" rx="20" ry="5" />
          <circle className="avatar-morph-ball-body" cx="252" cy="266" r="12" />
        </g>
      );
    case 'standby':
      return (
        <g className="avatar-morph-standby">
          <circle className="avatar-morph-standby-halo" cx="160" cy="160" r="130" />
          <circle className="avatar-morph-standby-core" cx="160" cy="160" r="8" />
        </g>
      );
    default:
      return null;
  }
}

function DecorLayer({ kind, phase }) {
  return (
    <svg
      className={`avatar-morph-layer is-${phase}`}
      viewBox="0 0 320 320"
      aria-hidden="true"
      focusable="false"
    >
      <DecorContent kind={kind} />
    </svg>
  );
}

export function MorphDecor({
  morph = null,
  reducedMotion = false,
  className = '',
  children,
}) {
  const kind = MORPH_KINDS[morph] || null;
  const [layers, setLayers] = useState(() => (
    kind ? [{ id: 0, kind, phase: 'in' }] : []
  ));
  const layerId = useRef(1);
  const removeTimer = useRef(0);

  useEffect(() => {
    window.clearTimeout(removeTimer.current);
    setLayers((current) => {
      const last = current[current.length - 1];
      if (!kind) {
        return current.map((layer) => (
          layer.phase === 'out' ? layer : { ...layer, phase: 'out' }
        ));
      }
      if (last?.kind === kind) return current;
      layerId.current += 1;
      return [
        ...current.slice(-1).map((layer) => ({ ...layer, phase: 'out' })),
        { id: layerId.current, kind, phase: 'in' },
      ];
    });
    removeTimer.current = window.setTimeout(() => {
      setLayers((current) => (
        kind ? current.filter((layer) => layer.kind === kind) : []
      ));
    }, LAYER_EXIT_MS);
    return () => window.clearTimeout(removeTimer.current);
  }, [kind]);

  return (
    <div
      className={`avatar-morph-decor${kind ? ' is-active' : ''}${className ? ` ${className}` : ''}`}
      data-morph-kind={kind || undefined}
      data-reduced={reducedMotion ? 'true' : undefined}
    >
      <div className="avatar-morph-art">
        {layers.map((layer) => (
          <DecorLayer key={layer.id} kind={layer.kind} phase={layer.phase} />
        ))}
      </div>
      <div className="avatar-morph-core">{children}</div>
    </div>
  );
}
