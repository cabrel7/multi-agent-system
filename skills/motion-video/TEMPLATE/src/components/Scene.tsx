import React from 'react';
import {AbsoluteFill, interpolate, useCurrentFrame, useVideoConfig} from 'remotion';
import {C} from '../theme';

const CLAMP = {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'} as const;

export const Scene: React.FC<{
  fadeIn?: number;
  fadeOut?: number;
  bg?: string;
  children: React.ReactNode;
}> = ({fadeIn = 10, fadeOut = 15, bg = C.ink, children}) => {
  const frame = useCurrentFrame();
  const {durationInFrames} = useVideoConfig();
  const inOpacity = fadeIn > 0 ? interpolate(frame, [0, fadeIn], [0, 1], CLAMP) : 1;
  const outOpacity =
    fadeOut > 0
      ? interpolate(
          frame,
          [durationInFrames - fadeOut, durationInFrames],
          [1, 0],
          CLAMP,
        )
      : 1;
  const opacity = Math.min(inOpacity, outOpacity);
  return <AbsoluteFill style={{background: bg, opacity}}>{children}</AbsoluteFill>;
};
