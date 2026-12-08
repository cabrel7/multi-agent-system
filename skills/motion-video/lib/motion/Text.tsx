import React from 'react';
import {spring, useCurrentFrame, useVideoConfig} from 'remotion';
import {EASE, SPRING, ramp, stagger} from './easing';

export const Reveal: React.FC<{
  text: string;
  delay?: number;
  step?: number;
  dur?: number;
  style?: React.CSSProperties;
}> = ({text, delay = 0, step = 3, dur = 14, style}) => {
  const frame = useCurrentFrame();
  const words = text.split(' ');
  return (
    <span style={style}>
      {words.map((word, i) => {
        const start = stagger(i, step, delay);
        const p = ramp(frame, start, start + dur, 0, 1, EASE.out);
        return (
          <React.Fragment key={`${i}-${word}`}>
            <span
              style={{
                display: 'inline-block',
                overflow: 'hidden',
                verticalAlign: 'bottom',
                paddingBottom: '0.18em',
                marginBottom: '-0.18em',
              }}
            >
              <span
                style={{
                  display: 'inline-block',
                  transform: `translateY(${(1 - p) * 115}%)`,
                }}
              >
                {word}
              </span>
            </span>
            {i < words.length - 1 ? ' ' : null}
          </React.Fragment>
        );
      })}
    </span>
  );
};

export const BlurIn: React.FC<{
  delay?: number;
  dur?: number;
  y?: number;
  blur?: number;
  style?: React.CSSProperties;
  children: React.ReactNode;
}> = ({delay = 0, dur = 16, y = 28, blur = 10, style, children}) => {
  const frame = useCurrentFrame();
  const p = ramp(frame, delay, delay + dur, 0, 1, EASE.out);
  return (
    <div
      style={{
        opacity: p,
        filter: `blur(${(1 - p) * blur}px)`,
        transform: `translateY(${(1 - p) * y}px)`,
        ...style,
      }}
    >
      {children}
    </div>
  );
};

export const Underline: React.FC<{
  delay?: number;
  dur?: number;
  color?: string;
  height?: number;
  width?: number | string;
  style?: React.CSSProperties;
}> = ({delay = 0, dur = 18, color = '#FF6A1A', height = 8, width = '60%', style}) => {
  const frame = useCurrentFrame();
  const p = ramp(frame, delay, delay + dur, 0, 1, EASE.overshoot);
  return (
    <div
      style={{
        width,
        height,
        borderRadius: height / 2,
        background: color,
        transform: `scaleX(${p})`,
        transformOrigin: 'left center',
        ...style,
      }}
    />
  );
};

export const Pop: React.FC<{
  delay?: number;
  preset?: keyof typeof SPRING;
  style?: React.CSSProperties;
  children: React.ReactNode;
}> = ({delay = 0, preset = 'snappy', style, children}) => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  const s = spring({
    frame: frame - delay,
    fps,
    config: SPRING[preset],
    durationInFrames: 40,
  });
  return (
    <div
      style={{
        opacity: Math.min(1, s * 1.6),
        transform: `scale(${0.82 + 0.18 * s})`,
        ...style,
      }}
    >
      {children}
    </div>
  );
};
