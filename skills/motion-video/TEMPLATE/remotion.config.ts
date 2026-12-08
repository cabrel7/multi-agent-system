import {Config} from '@remotion/cli/config';

Config.setBrowserExecutable(require('path').resolve(process.cwd(), 'browser-wrapper.sh'));
Config.setOverwriteOutput(true);
