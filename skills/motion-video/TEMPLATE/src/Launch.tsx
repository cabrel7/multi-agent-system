import React from 'react';
import {AbsoluteFill, interpolate, useCurrentFrame, useVideoConfig} from 'remotion';
import {Scene} from './components/Scene';
import {C, FONT} from './theme';

const CLAMP = {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'} as const;

export const Launch: React.FC = () => {
  const frame = useCurrentFrame();
  const {durationInFrames} = useVideoConfig();
  const titleOpacity = interpolate(frame, [0, 45], [0, 1], CLAMP);
  const scale = interpolate(frame, [0, durationInFrames], [1, 1.06], CLAMP);

  return (
    <Scene fadeIn={0} fadeOut={15} bg={C.inkLift}>
      <AbsoluteFill
        style={{
          alignItems: 'center',
          justifyContent: 'center',
          fontFamily: FONT.sans,
          color: C.cream,
          transform: `scale(${scale})`,
        }}
      >
        <div style={{fontSize: 96, fontWeight: 700, opacity: titleOpacity}}>
          Titre
        </div>
        <div
          style={{
            width: 240,
            height: 10,
            marginTop: 40,
            background: C.accentWarm,
          }}
        />
      </AbsoluteFill>
    </Scene>
  );
};
