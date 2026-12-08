import type {Enter, Exit} from './Scene';

export type ScenePlan = {
  id: string;
  startF: number;
  endF: number;
  enter?: Enter;
  exit?: Exit;
};

export type SequencePlan = {
  id: string;
  from: number;
  duration: number;
  enter: Enter;
  exit: Exit;
};

export type PlanOptions = {
  trans?: number;
  style?: 'cover' | 'dip';
  cycle?: Enter[];
};

const DEFAULT_CYCLE: Enter[] = ['wipeL', 'whip', 'wipeR', 'zoom'];

export const planSequences = (
  scenes: ScenePlan[],
  opts: PlanOptions = {}
): SequencePlan[] => {
  const trans = opts.trans ?? 14;
  const style = opts.style ?? 'cover';
  const cycle = opts.cycle ?? DEFAULT_CYCLE;

  return scenes.map((scene, i) => {
    const next = scenes[i + 1];
    const first = i === 0;
    const last = next === undefined;
    const from = Math.max(0, scene.startF);
    const own = Math.max(1, scene.endF - scene.startF);

    if (style === 'dip') {
      return {
        id: scene.id,
        from,
        duration: own,
        enter: scene.enter ?? 'fade',
        exit: scene.exit ?? 'fade',
      };
    }

    let duration = own;
    if (next !== undefined) {
      duration = Math.max(own, Math.max(1, next.startF - from) + trans);
    }

    return {
      id: scene.id,
      from,
      duration,
      enter: scene.enter ?? (first ? 'fade' : cycle[(i - 1) % cycle.length]),
      exit: scene.exit ?? (last ? 'fade' : 'none'),
    };
  });
};
