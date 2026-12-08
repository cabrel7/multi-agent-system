import '@fontsource/dm-sans/400.css';
import '@fontsource/dm-sans/500.css';
import '@fontsource/dm-sans/600.css';
import '@fontsource/dm-sans/700.css';
import '@fontsource/dm-mono/400.css';
import '@fontsource/dm-mono/500.css';
import React from 'react';
import {Composition} from 'remotion';
import {Launch} from './Launch';
import {DURATION_F, FPS, H, W} from './theme';

export const RemotionRoot: React.FC = () => {
  return (
    <Composition
      id="Main"
      component={Launch}
      durationInFrames={DURATION_F}
      fps={FPS}
      width={W}
      height={H}
    />
  );
};
