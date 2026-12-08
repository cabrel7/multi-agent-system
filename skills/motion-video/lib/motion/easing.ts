import {Easing, interpolate} from 'remotion';

export const EASE = {
  out: Easing.bezier(0.16, 1, 0.3, 1),
  inOut: Easing.bezier(0.65, 0, 0.35, 1),
  in: Easing.bezier(0.7, 0, 0.84, 0),
  overshoot: Easing.bezier(0.34, 1.56, 0.64, 1),
  snap: Easing.bezier(0.2, 0.9, 0.1, 1),
  gentle: Easing.bezier(0.4, 0, 0.2, 1),
} as const;

export const SPRING = {
  soft: {damping: 200, stiffness: 90, mass: 1},
  snappy: {damping: 26, stiffness: 220, mass: 0.9},
  bouncy: {damping: 12, stiffness: 180, mass: 0.8},
} as const;

export const ramp = (
  frame: number,
  from: number,
  to: number,
  a: number,
  b: number,
  easing: (t: number) => number = EASE.out
): number =>
  interpolate(frame, [from, to], [a, b], {
    easing,
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });

export const stagger = (index: number, step: number, base = 0): number =>
  base + index * step;
