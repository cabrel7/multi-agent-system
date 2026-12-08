#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';

const DEFAULT_FPS = 30;
const DEFAULT_STORYBOARD = 'storyboard.json';
const DEFAULT_MODE = 'boundaries';
const DEFAULT_PAD = 1;
const DEFAULT_MAX = 150;
const EXTENDED_SAMPLES = 4;

const USAGE = [
  'Usage: node qc-frames.mjs [--cwd .] [--storyboard storyboard.json]',
  '                         [--mode boundaries|extended] [--pad 1]',
  '                         [--max 150] [--json]',
  '',
  'Calcule les frames de QC à partir du storyboard.',
  '',
  'Modes :',
  '  boundaries (défaut) : frontières start/end ± pad, médiane de chaque',
  '                        scène, frame 0 et dernière frame',
  '  extended            : boundaries + 4 échantillons réguliers par scène',
  '',
  'stdout : une ligne "f1,f2,..." ; avec --json : une ligne JSON',
  '[{"frame":0,"reason":"start"}, ...]. Tous les logs passent par stderr.',
].join('\n');

const log = (message) => {
  process.stderr.write(`${message}\n`);
};

const parseArgv = (argv) => {
  const flags = {};
  for (let i = 0; i < argv.length; i += 1) {
    const token = argv[i];
    if (!token.startsWith('--')) {
      throw new Error(`argument inattendu : ${token}`);
    }
    const eq = token.indexOf('=');
    if (eq !== -1) {
      flags[token.slice(2, eq)] = token.slice(eq + 1);
      continue;
    }
    const key = token.slice(2);
    const next = argv[i + 1];
    if (next !== undefined && !next.startsWith('--')) {
      flags[key] = next;
      i += 1;
    } else {
      flags[key] = true;
    }
  }
  return flags;
};

const toInt = (label, raw, min) => {
  if (typeof raw !== 'string') {
    throw new Error(`${label} attend une valeur`);
  }
  const value = Number(raw);
  if (!Number.isInteger(value) || value < min) {
    throw new Error(`${label} invalide : ${raw}`);
  }
  return value;
};

const readStoryboard = (storyboardPath) => {
  let raw;
  try {
    raw = fs.readFileSync(storyboardPath, 'utf8');
  } catch {
    throw new Error(`storyboard introuvable : ${storyboardPath}`);
  }
  try {
    return JSON.parse(raw);
  } catch (error) {
    const detail = error instanceof Error ? error.message : String(error);
    throw new Error(`storyboard illisible (${storyboardPath}) : ${detail}`);
  }
};

const main = () => {
  const flags = parseArgv(process.argv.slice(2));
  if (flags.help === true) {
    log(USAGE);
    return;
  }

  const cwd = path.resolve(
    typeof flags.cwd === 'string' ? flags.cwd : process.cwd(),
  );
  const storyboardPath = path.resolve(
    cwd,
    typeof flags.storyboard === 'string'
      ? flags.storyboard
      : DEFAULT_STORYBOARD,
  );
  const mode =
    typeof flags.mode === 'string' ? flags.mode : DEFAULT_MODE;
  const pad =
    flags.pad !== undefined ? toInt('--pad', flags.pad, 0) : DEFAULT_PAD;
  const max =
    flags.max !== undefined ? toInt('--max', flags.max, 1) : DEFAULT_MAX;
  const asJson = flags.json === true || flags.json === 'true';

  if (mode !== 'boundaries' && mode !== 'extended') {
    throw new Error(`--mode invalide : ${mode}`);
  }

  const sb = readStoryboard(storyboardPath);
  const fps =
    sb && sb.format && sb.format.fps !== undefined
      ? sb.format.fps
      : DEFAULT_FPS;
  if (typeof fps !== 'number' || !Number.isFinite(fps) || fps <= 0) {
    throw new Error(`fps invalide dans le storyboard : ${fps}`);
  }
  const scenes = sb && sb.scenes;
  if (!Array.isArray(scenes) || scenes.length === 0) {
    throw new Error('storyboard : scenes manquantes ou vides');
  }

  for (const [index, scene] of scenes.entries()) {
    const label =
      typeof scene.id === 'string' && scene.id !== '' ? scene.id : `#${index}`;
    if (
      typeof scene.start !== 'number' ||
      typeof scene.end !== 'number' ||
      !Number.isFinite(scene.start) ||
      !Number.isFinite(scene.end)
    ) {
      throw new Error(`scène ${label} : start/end invalides`);
    }
    if (scene.end < scene.start) {
      throw new Error(`scène ${label} : end < start`);
    }
  }

  const toFrame = (seconds) => Math.round(seconds * fps);
  const reasons = new Map();
  const add = (frame, reason) => {
    if (frame < 0) {
      return;
    }
    if (!reasons.has(frame)) {
      reasons.set(frame, reason);
    }
  };

  const boundaries = new Map();
  const mark = (frame, reason) => {
    const previous = boundaries.get(frame);
    if (previous === undefined) {
      boundaries.set(frame, reason);
    } else if (previous !== reason) {
      boundaries.set(frame, 'boundary');
    }
  };

  for (const scene of scenes) {
    mark(toFrame(scene.start), 'start');
    mark(toFrame(scene.end), 'end');
  }
  for (const [frame, reason] of boundaries) {
    for (let delta = -pad; delta <= pad; delta += 1) {
      add(frame + delta, reason);
    }
  }

  for (const scene of scenes) {
    const from = toFrame(scene.start);
    const to = toFrame(scene.end);
    add(Math.round((from + to) / 2), 'median');
  }

  const duration = Math.max(...scenes.map((scene) => scene.end));
  add(0, 'first');
  add(Math.max(0, toFrame(duration) - 1), 'last');

  if (mode === 'extended') {
    for (const scene of scenes) {
      const span = scene.end - scene.start;
      for (let i = 1; i <= EXTENDED_SAMPLES; i += 1) {
        const seconds = scene.start + (span * i) / (EXTENDED_SAMPLES + 1);
        add(toFrame(seconds), 'sample');
      }
    }
  }

  const lastFrame = Math.max(0, toFrame(duration) - 1);
  let frames = [...reasons.keys()]
    .filter((frame) => frame <= lastFrame)
    .sort((a, b) => a - b);
  if (frames.length > max) {
    log(
      `warning : ${frames.length} frames candidates, tronquées à ${max} (--max ${max})`,
    );
    frames = frames.slice(0, max);
  }

  if (asJson) {
    const payload = frames.map((frame) => ({
      frame,
      reason: reasons.get(frame) ?? 'unknown',
    }));
    process.stdout.write(`${JSON.stringify(payload)}\n`);
  } else {
    process.stdout.write(`${frames.join(',')}\n`);
  }
};

try {
  main();
} catch (error) {
  if (error instanceof Error && error.stack) {
    log(error.stack);
  } else {
    log(String(error));
  }
  process.exit(1);
}
