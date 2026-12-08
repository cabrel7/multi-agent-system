#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import {createRequire} from 'node:module';
import {pathToFileURL} from 'node:url';

const DEFAULT_ENTRY = 'src/index.ts';
const DEFAULT_COMPOSITION = 'Main';
const DEFAULT_OUT_DIR = 'out/qc';
const DEFAULT_SCALE = 1;
const DEFAULT_FORMAT = 'jpeg';
const DEFAULT_QUALITY = 90;
const TIMEOUT_MILLIS = 120000;
const BUNDLE_LOG_STEP = 10;
const MAX_RANGE_SPAN = 10000;

const USAGE = [
  'Usage: node qframe.mjs --frames=60,270,600-605 [options]',
  '',
  'Bundle le projet UNE fois en mémoire puis rend les frames demandées.',
  '',
  'Options :',
  '  --frames <liste>        frames à rendre : virgules + plages inclusives a-b',
  '  --cwd <dossier>         projet cible (défaut : répertoire courant)',
  '  --composition <id>      id de la composition (défaut : Main)',
  '  --entry <fichier>       point d\'entrée (défaut : src/index.ts)',
  '  --out <dossier>         dossier de sortie (défaut : out/qc)',
  '  --scale <n>             échelle de rendu (défaut : 1)',
  '  --format <jpeg|png>     format image (défaut : jpeg)',
  '  --quality <1-100>       qualité jpeg (défaut : 90)',
  '  --browser <chemin>      exécutable navigateur (sinon REMOTION_BROWSER,',
  '                          sinon ./browser-wrapper.sh)',
  '  --input-props <json>    inputProps au format JSON objet',
  '  --comps                 lister les compositions (id, durée) puis sortir',
  '  --help                  afficher cette aide',
  '',
  'stdout est réservé aux listes, tous les logs passent par stderr.',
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

const toFloat = (label, raw, min) => {
  if (typeof raw !== 'string') {
    throw new Error(`${label} attend une valeur`);
  }
  const value = Number(raw);
  if (!Number.isFinite(value) || value < min) {
    throw new Error(`${label} invalide : ${raw}`);
  }
  return value;
};

const parseFrames = (spec) => {
  const frames = new Set();
  for (const chunk of spec.split(',')) {
    const token = chunk.trim();
    if (token === '') {
      continue;
    }
    const range = /^(\d+)-(\d+)$/.exec(token);
    if (range) {
      const from = Number(range[1]);
      const to = Number(range[2]);
      if (to < from) {
        throw new Error(`plage inversée : ${token}`);
      }
      if (to - from > MAX_RANGE_SPAN) {
        throw new Error(
          `plage trop grande (${to - from + 1} frames) : ${token}`,
        );
      }
      for (let f = from; f <= to; f += 1) {
        frames.add(f);
      }
      continue;
    }
    if (/^\d+$/.test(token)) {
      frames.add(Number(token));
      continue;
    }
    throw new Error(`frame invalide : ${token}`);
  }
  if (frames.size === 0) {
    throw new Error('aucune frame à rendre');
  }
  return [...frames].sort((a, b) => a - b);
};

const loadProjectModule = async (requireInProject, name, cwd) => {
  try {
    return requireInProject(name);
  } catch (error) {
    const code = error && typeof error === 'object' ? error.code : undefined;
    if (code === 'ERR_REQUIRE_ESM') {
      const resolved = requireInProject.resolve(name);
      return await import(pathToFileURL(resolved).href);
    }
    if (code === 'MODULE_NOT_FOUND' || code === 'ERR_MODULE_NOT_FOUND') {
      throw new Error(
        `${name} introuvable dans ${cwd} — installez les dépendances (npm i)`,
      );
    }
    throw error;
  }
};

const getExport = (mod, name) => {
  if (mod && typeof mod[name] === 'function') {
    return mod[name];
  }
  if (mod && mod.default && typeof mod.default[name] === 'function') {
    return mod.default[name];
  }
  throw new Error(`export "${name}" introuvable`);
};

const resolveBrowser = (flags, cwd) => {
  if (typeof flags.browser === 'string') {
    return path.resolve(cwd, flags.browser);
  }
  if (process.env.REMOTION_BROWSER) {
    return process.env.REMOTION_BROWSER;
  }
  const wrapper = path.join(cwd, 'browser-wrapper.sh');
  if (fs.existsSync(wrapper)) {
    return wrapper;
  }
  return undefined;
};

const parseInputProps = (raw) => {
  if (raw === undefined) {
    return {};
  }
  if (typeof raw !== 'string') {
    throw new Error('--input-props attend une valeur');
  }
  let parsed;
  try {
    parsed = JSON.parse(raw);
  } catch (error) {
    const detail = error instanceof Error ? error.message : String(error);
    throw new Error(`--input-props invalide : ${detail}`);
  }
  if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) {
    throw new Error('--input-props invalide : attend un objet JSON');
  }
  return parsed;
};

const main = async () => {
  const flags = parseArgv(process.argv.slice(2));
  if (flags.help === true) {
    log(USAGE);
    return;
  }

  const listOnly = flags.comps === true || flags.comps === 'true';
  if (!listOnly) {
    if (flags.frames === true) {
      throw new Error('--frames attend une valeur');
    }
    if (typeof flags.frames !== 'string') {
      throw new Error('--frames manquant (ou utilisez --comps)');
    }
  }

  const cwd = path.resolve(
    typeof flags.cwd === 'string' ? flags.cwd : process.cwd(),
  );
  const entryPoint = path.resolve(
    cwd,
    typeof flags.entry === 'string' ? flags.entry : DEFAULT_ENTRY,
  );
  const outDir = path.resolve(
    cwd,
    typeof flags.out === 'string' ? flags.out : DEFAULT_OUT_DIR,
  );
  const compositionId =
    typeof flags.composition === 'string' ? flags.composition : DEFAULT_COMPOSITION;
  const imageFormat =
    typeof flags.format === 'string' ? flags.format : DEFAULT_FORMAT;
  const scale =
    flags.scale !== undefined ? toFloat('--scale', flags.scale, 0.01) : DEFAULT_SCALE;
  const quality =
    flags.quality !== undefined
      ? toInt('--quality', flags.quality, 1)
      : DEFAULT_QUALITY;

  if (imageFormat !== 'jpeg' && imageFormat !== 'png') {
    throw new Error(`--format invalide : ${imageFormat}`);
  }
  if (quality > 100) {
    throw new Error(`--quality invalide : ${quality}`);
  }

  const frames = listOnly ? [] : parseFrames(flags.frames);
  const inputProps = parseInputProps(flags['input-props']);
  const browserExecutable = resolveBrowser(flags, cwd);

  const requireInProject = createRequire(path.join(cwd, 'package.json'));
  const bundler = await loadProjectModule(
    requireInProject,
    '@remotion/bundler',
    cwd,
  );
  const renderer = await loadProjectModule(
    requireInProject,
    '@remotion/renderer',
    cwd,
  );
  const bundle = getExport(bundler, 'bundle');
  const getCompositions = getExport(renderer, 'getCompositions');
  const selectComposition = getExport(renderer, 'selectComposition');
  const renderStill = getExport(renderer, 'renderStill');

  log(`bundle ${path.relative(cwd, entryPoint)}`);
  const bundleStart = Date.now();
  let lastLogged = -BUNDLE_LOG_STEP;
  const serveUrl = await bundle({
    entryPoint,
    onProgress: ({progress}) => {
      const pct = Math.min(100, Math.floor(progress * 100));
      if (pct >= lastLogged + BUNDLE_LOG_STEP) {
        lastLogged = pct;
        log(`bundle ${pct}%`);
      }
    },
  });
  log(`bundle terminé en ${((Date.now() - bundleStart) / 1000).toFixed(1)}s`);

  if (listOnly) {
    const compositions = await getCompositions(serveUrl, {browserExecutable});
    for (const item of compositions) {
      process.stdout.write(`${item.id}\t${item.durationInFrames}\n`);
    }
    return;
  }

  const composition = await selectComposition({
    serveUrl,
    id: compositionId,
    inputProps,
    browserExecutable,
  });

  const outOfRange = frames.filter(
    (frame) => frame < 0 || frame >= composition.durationInFrames,
  );
  if (outOfRange.length > 0) {
    throw new Error(
      `frames hors bornes [0..${composition.durationInFrames - 1}] : ${outOfRange.join(', ')}`,
    );
  }

  fs.mkdirSync(outDir, {recursive: true});
  const extension = imageFormat === 'png' ? 'png' : 'jpg';
  const renderStart = Date.now();
  for (const frame of frames) {
    const output = path.join(
      outDir,
      `${composition.id}_${String(frame).padStart(5, '0')}.${extension}`,
    );
    await renderStill({
      composition,
      serveUrl,
      output,
      frame,
      inputProps,
      imageFormat,
      jpegQuality: quality,
      scale,
      overwrite: true,
      timeoutMillis: TIMEOUT_MILLIS,
      browserExecutable,
    });
    log(`frame ${frame} -> ${path.relative(cwd, output)}`);
  }

  const total = (Date.now() - renderStart) / 1000;
  const average = total / frames.length;
  log(
    `rendu : ${frames.length} frames en ${total.toFixed(1)}s (moyenne ${average.toFixed(2)} s/frame)`,
  );
};

main().catch((error) => {
  if (error instanceof Error && error.stack) {
    log(error.stack);
  } else {
    log(String(error));
  }
  process.exit(1);
});
