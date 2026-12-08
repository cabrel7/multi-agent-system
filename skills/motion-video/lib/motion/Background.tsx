import React from 'react';
import {AbsoluteFill, interpolate, useCurrentFrame, useVideoConfig} from 'remotion';
import {EASE} from './easing';

const hex = (color: string, alpha: number): string => {
  const a = Math.round(Math.max(0, Math.min(1, alpha)) * 255)
    .toString(16)
    .padStart(2, '0');
  return `${color}${a}`;
};

const GRAIN_URI =
  "url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='240' height='240'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='0.85' numOctaves='2' stitchTiles='stitch'/%3E%3C/filter%3E%3Crect width='240' height='240' filter='url(%23n)'/%3E%3C/svg%3E\")";

export type BackgroundProps = {
  base?: string;
  accent?: string;
  accent2?: string;
  seed?: number;
  intensity?: number;
  grain?: boolean;
  sweep?: boolean;
  grid?: boolean;
};

export const Background: React.FC<BackgroundProps> = ({
  base = '#0B0D13',
  accent = '#FF6A1A',
  accent2 = accent,
  seed = 0,
  intensity = 0.7,
  grain = true,
  sweep = false,
  grid = false,
}) => {
  const frame = useCurrentFrame();
  const {durationInFrames, fps} = useVideoConfig();
  const t = frame / fps;

  const ax = 62 + Math.sin(t * 0.21 + seed * 1.7) * 16;
  const ay = 38 + Math.cos(t * 0.17 + seed * 2.3) * 13;
  const bx = 22 + Math.cos(t * 0.13 + seed * 3.1) * 12;
  const by = 74 + Math.sin(t * 0.19 + seed * 1.1) * 10;
  const pulse = 1 + Math.sin(t * 0.6 + seed) * 0.06;

  const halo = 0.16 * intensity;
  const core = 0.3 * intensity;

  const sweepX = interpolate(frame, [0, durationInFrames], [-45, 145], {
    easing: EASE.inOut,
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });

  const gx = ((t * 6 + seed * 40) % 96) - 48;
  const gy = ((t * 3 + seed * 24) % 96) - 48;

  return (
    <AbsoluteFill style={{background: base, overflow: 'hidden'}}>
      <AbsoluteFill
        style={{
          background: `radial-gradient(circle at ${ax}% ${ay}%, ${hex(accent, halo)} 0%, transparent 58%)`,
        }}
      />
      <AbsoluteFill
        style={{
          background: `radial-gradient(circle at ${bx}% ${by}%, ${hex(accent2, halo * 0.8)} 0%, transparent 52%)`,
        }}
      />
      <AbsoluteFill
        style={{
          background: `radial-gradient(circle ${Math.round(300 * pulse)}px at ${ax}% ${ay}%, ${hex(accent, core)} 0%, transparent 70%)`,
        }}
      />
      {grid ? (
        <AbsoluteFill
          style={{
            backgroundImage: `linear-gradient(${hex('#FFFFFF', 0.03)} 1px, transparent 1px), linear-gradient(90deg, ${hex('#FFFFFF', 0.03)} 1px, transparent 1px)`,
            backgroundSize: '96px 96px',
            backgroundPosition: `${gx}px ${gy}px`,
          }}
        />
      ) : null}
      {sweep ? (
        <AbsoluteFill style={{overflow: 'hidden'}}>
          <div
            style={{
              position: 'absolute',
              top: '-30%',
              bottom: '-30%',
              left: 0,
              width: '60%',
              transform: `translateX(${sweepX}%) skewX(-14deg)`,
              background: `linear-gradient(90deg, transparent 0%, ${hex(accent, 0.05)} 45%, ${hex(accent, 0.1)} 50%, ${hex(accent, 0.05)} 55%, transparent 100%)`,
            }}
          />
        </AbsoluteFill>
      ) : null}
      {grain ? (
        <AbsoluteFill
          style={{
            backgroundImage: GRAIN_URI,
            backgroundPosition: `${(frame * 13) % 240}px ${(frame * 7) % 240}px`,
            opacity: 0.055,
            mixBlendMode: 'overlay',
          }}
        />
      ) : null}
    </AbsoluteFill>
  );
};
