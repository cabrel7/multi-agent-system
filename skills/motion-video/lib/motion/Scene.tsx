import React from 'react';
import {AbsoluteFill, useCurrentFrame, useVideoConfig} from 'remotion';
import {EASE, ramp} from './easing';

export type Enter = 'fade' | 'wipeL' | 'wipeR' | 'whip' | 'zoom' | 'maskUp' | 'none';
export type Exit = 'fade' | 'whip' | 'zoom' | 'none';

export type SceneProps = {
  enter?: Enter;
  exit?: Exit;
  trans?: number;
  exitTrans?: number;
  accent?: string | null;
  bg?: string;
  children: React.ReactNode;
};

export const Scene: React.FC<SceneProps> = ({
  enter = 'fade',
  exit = 'fade',
  trans = 14,
  exitTrans,
  accent = '#FF6A1A',
  bg,
  children,
}) => {
  const frame = useCurrentFrame();
  const {durationInFrames} = useVideoConfig();
  const exTrans = Math.max(1, exitTrans ?? trans);

  const ein = enter === 'none' ? 1 : ramp(frame, 0, trans, 0, 1, EASE.out);
  const eout =
    exit === 'none'
      ? 0
      : ramp(frame, durationInFrames - exTrans, durationInFrames, 0, 1, EASE.in);

  let tx = 0;
  let ty = 0;
  let sc = 1;
  let op = 1;
  let bl = 0;
  let clip: string | undefined;

  if (enter === 'fade') op *= ein;
  if (enter === 'whip') {
    tx -= (1 - ein) * 14;
    bl += (1 - ein) * 10;
    op *= Math.min(1, ein * 1.8);
  }
  if (enter === 'zoom') {
    sc *= 1.14 - 0.14 * ein;
    bl += (1 - ein) * 4;
    op *= ein;
  }
  if (enter === 'wipeL') clip = `inset(0 ${(1 - ein) * 100}% 0 0)`;
  if (enter === 'wipeR') clip = `inset(0 0 0 ${(1 - ein) * 100}%)`;
  if (enter === 'maskUp') {
    clip = `inset(${(1 - ein) * 100}% 0 0 0)`;
    ty += (1 - ein) * 7;
  }

  if (exit === 'fade') op *= 1 - eout;
  if (exit === 'whip') {
    tx += eout * 14;
    bl += eout * 10;
    op *= 1 - eout;
  }
  if (exit === 'zoom') {
    sc *= 1 + 0.14 * eout;
    bl += eout * 4;
    op *= 1 - eout;
  }

  const wiping =
    accent !== null &&
    frame < trans &&
    (enter === 'wipeL' || enter === 'wipeR' || enter === 'maskUp') &&
    ein > 0 &&
    ein < 1;

  return (
    <AbsoluteFill>
      <AbsoluteFill
        style={{
          background: bg,
          opacity: op,
          clipPath: clip,
          transform: `translate(${tx}%, ${ty}%) scale(${sc})`,
          filter: bl > 0.05 ? `blur(${bl}px)` : undefined,
        }}
      >
        {children}
      </AbsoluteFill>
      {wiping ? (
        enter === 'maskUp' ? (
          <div
            style={{
              position: 'absolute',
              left: 0,
              right: 0,
              top: `${(1 - ein) * 100}%`,
              height: 5,
              background: accent,
              boxShadow: `0 0 28px ${accent}`,
            }}
          />
        ) : (
          <div
            style={{
              position: 'absolute',
              top: 0,
              bottom: 0,
              left: `${(1 - ein) * 100}%`,
              width: 5,
              background: accent,
              boxShadow: `0 0 28px ${accent}`,
            }}
          />
        )
      ) : null}
    </AbsoluteFill>
  );
};
