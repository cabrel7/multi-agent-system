import React, {createContext, useContext} from 'react';
import {AbsoluteFill, interpolate, useCurrentFrame} from 'remotion';
import {EASE} from './easing';

export type CameraKey = {
  frame: number;
  x?: number;
  y?: number;
  z?: number;
  rot?: number;
};

export type CameraValue = {x: number; y: number; z: number; rot: number};

const DEFAULT_CAMERA: CameraValue = {x: 0, y: 0, z: 1, rot: 0};

const CameraContext = createContext<CameraValue>(DEFAULT_CAMERA);

const channelValue = (
  frame: number,
  keys: CameraKey[],
  pick: (k: CameraKey) => number | undefined,
  fallback: number,
  easing: (t: number) => number
): number => {
  const points: {frame: number; value: number}[] = [];
  for (const k of keys) {
    const v = pick(k);
    if (v === undefined) continue;
    points.push({frame: k.frame, value: v});
  }
  if (points.length === 0) return fallback;
  points.sort((a, b) => a.frame - b.frame);
  const deduped: {frame: number; value: number}[] = [];
  for (const p of points) {
    if (deduped.length > 0 && deduped[deduped.length - 1].frame === p.frame) {
      deduped[deduped.length - 1] = p;
    } else {
      deduped.push(p);
    }
  }
  if (deduped.length === 1) return deduped[0].value;
  return interpolate(
    frame,
    deduped.map((p) => p.frame),
    deduped.map((p) => p.value),
    {easing, extrapolateLeft: 'clamp', extrapolateRight: 'clamp'}
  );
};

export const Camera: React.FC<{
  keys: CameraKey[];
  easing?: (t: number) => number;
  children: React.ReactNode;
}> = ({keys, easing = EASE.inOut, children}) => {
  const frame = useCurrentFrame();
  const value: CameraValue = {
    x: channelValue(frame, keys, (k) => k.x, 0, easing),
    y: channelValue(frame, keys, (k) => k.y, 0, easing),
    z: channelValue(frame, keys, (k) => k.z, 1, easing),
    rot: channelValue(frame, keys, (k) => k.rot, 0, easing),
  };
  return (
    <CameraContext.Provider value={value}>
      <AbsoluteFill>{children}</AbsoluteFill>
    </CameraContext.Provider>
  );
};

export const Layer: React.FC<{
  depth?: number;
  style?: React.CSSProperties;
  children: React.ReactNode;
}> = ({depth = 1, style, children}) => {
  const {x, y, z, rot} = useContext(CameraContext);
  const dz = 1 + (z - 1) * depth;
  return (
    <AbsoluteFill
      style={{
        justifyContent: 'center',
        alignItems: 'center',
        transform: `translate(${x * depth}px, ${y * depth}px) scale(${dz}) rotate(${rot * depth}deg)`,
        ...style,
      }}
    >
      {children}
    </AbsoluteFill>
  );
};
