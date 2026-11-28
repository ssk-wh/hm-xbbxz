import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import AdmZip from 'adm-zip';

const scriptDir = dirname(fileURLToPath(import.meta.url));
const root = resolve(scriptDir, '..');
const args = process.argv.slice(2);
const option = (name, fallback = '') => {
  const prefix = `--${name}=`;
  const value = args.find((arg) => arg.startsWith(prefix));
  if (value) {
    return value.slice(prefix.length);
  }
  const index = args.indexOf(`--${name}`);
  const next = index >= 0 ? args[index + 1] : undefined;
  return next && !next.startsWith('--') ? next : fallback;
};
const has = (name) => args.includes(`--${name}`);
const runId = new Date().toISOString().replace(/[:.]/g, '-');
const outputDir = resolve(root, option('out', `../preview/offline-verify/${runId}`));
const hap = resolve(root, option('hap', 'entry/build/default/outputs/default/entry-default-unsigned.hap'));
const bundleName = 'com.sskwh.roosterdefense';
const report = {
  startedAt: new Date().toISOString(),
  outputDir,
  hap,
  checks: {},
};

mkdirSync(outputDir, { recursive: true });

function execute(command, commandArgs, options = {}) {
  const result = spawnSync(command, commandArgs, {
    cwd: root,
    encoding: 'utf8',
    stdio: options.capture === false ? 'inherit' : 'pipe',
    ...options,
  });
  if (result.error) {
    throw result.error;
  }
  if (result.status !== 0 && !options.allowFailure) {
    const details = [result.stdout, result.stderr].filter(Boolean).join('\n').trim();
    throw new Error(`${command} ${commandArgs.join(' ')} failed (${result.status})\n${details}`);
  }
  return result;
}

function record(name, fn) {
  try {
    const value = fn();
    report.checks[name] = { ok: true, ...(value ?? {}) };
    console.log(`PASS ${name}`);
  } catch (error) {
    report.checks[name] = { ok: false, error: error.message };
    console.error(`FAIL ${name}: ${error.message}`);
    throw error;
  }
}

function runTests() {
  const tsx = resolve(root, 'node_modules/tsx/dist/cli.mjs');
  const testDir = resolve(root, 'test');
  if (!existsSync(tsx) || !existsSync(testDir)) {
    throw new Error('Local test dependencies are missing. Run npm ci --offline before verification.');
  }
  const files = readdirSync(testDir)
    .filter((name) => name.endsWith('.test.ts'))
    .sort()
    .map((name) => resolve(testDir, name));
  execute(process.execPath, [tsx, '--test', ...files], { capture: false });
  return { tests: files.length };
}

function runBuild() {
  const script = resolve(root, 'build-local.ps1');
  if (process.platform !== 'win32' || !existsSync(script)) {
    throw new Error('--build requires Windows and build-local.ps1. Build the HAP separately on other platforms.');
  }
  execute('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script, '-Task', 'hap'], { capture: false });
  return {};
}

function inspectHap() {
  if (!existsSync(hap)) {
    throw new Error(`HAP not found: ${hap}. Run with --build or pass --hap=<path>.`);
  }
  const zip = new AdmZip(hap);
  const entries = zip.getEntries().map((entry) => entry.entryName);
  const names = new Set(entries);
  const required = [
    'ets/modules.abc',
    'module.json',
    'resources/rawfile/game_assets/ui/ui/window/guide/bubble1.png',
    'resources/rawfile/game_assets/ui/ui/window/guide/cricleshine.png',
    'resources/rawfile/game_assets/ui/ui/window/guide/finger.png',
    'resources/rawfile/game_assets/tower_battle_animations/tower_normal_s2_1/tower_normal_s2_1.json',
  ];
  const missing = required.filter((name) => !names.has(name));
  if (missing.length > 0) {
    throw new Error(`HAP is missing required files: ${missing.join(', ')}`);
  }
  const moduleJson = JSON.parse(zip.readAsText('module.json'));
  const permissions = moduleJson.module?.requestPermissions ?? [];
  if (permissions.some((item) => item.name === 'ohos.permission.INTERNET')) {
    throw new Error('HAP unexpectedly requests INTERNET permission.');
  }
  const towerManifests = entries.filter((name) => /^resources\/rawfile\/game_assets\/tower_battle_animations\/[^/]+\/[^/]+[.]json$/.test(name));
  if (towerManifests.length !== 40) {
    throw new Error(`Expected 40 tower animation manifests in HAP, found ${towerManifests.length}.`);
  }
  const variant = JSON.parse(zip.readAsText('resources/rawfile/game_assets/tower_battle_animations/tower_normal_s2_1/tower_normal_s2_1.json'));
  if (variant.baseTowerId !== 6 || variant.source.bundle !== 'res_tower.835676363') {
    throw new Error('Alternate tower manifest lost its base tower or source bundle mapping.');
  }
  const bytes = readFileSync(hap);
  return {
    bytes: bytes.length,
    sha256: createHash('sha256').update(bytes).digest('hex'),
    towerManifests: towerManifests.length,
    guideAssets: 3,
    internetPermission: false,
  };
}

function defaultHdc() {
  const configured = process.env.HDC;
  if (configured) {
    return configured;
  }
  const local = resolve(root, '../tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe');
  return existsSync(local) ? local : 'hdc';
}

function wait(ms) {
  Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);
}

function runDeviceSmoke() {
  const hdc = option('device', defaultHdc());
  const target = option('target', '');
  const prefix = target ? ['-t', target] : [];
  const hdcRun = (commandArgs, allowFailure = false) => execute(hdc, [...prefix, ...commandArgs], { allowFailure });
  const targets = hdcRun(['list', 'targets']).stdout;
  const connected = targets.split(/\r?\n/).map((line) => line.trim()).filter((line) => line && !line.startsWith('List of targets') && line !== '[Empty]');
  if (connected.length === 0) {
    throw new Error('No HarmonyOS device is connected. Connect it by USB and enable USB debugging; internet access is not required.');
  }
  if (connected.length > 1 && !target) {
    throw new Error(`Multiple devices connected (${connected.join(', ')}). Pass --target=<connect-key>.`);
  }

  const install = hdcRun(['install', '-r', hap]);
  writeFileSync(resolve(outputDir, 'install.txt'), `${install.stdout}\n${install.stderr}`);
  hdcRun(['shell', 'aa', 'start', '-b', bundleName, '-a', 'ohos.want.action.home']);
  wait(1800);

  const remoteBase = '/data/local/tmp/xbbxz-offline-verify';
  hdcRun(['shell', 'mkdir', '-p', remoteBase]);

  function capture(label) {
    const remotePng = `${remoteBase}/${label}.png`;
    const remoteLayout = `${remoteBase}/${label}.json`;
    hdcRun(['shell', 'snapshot_display', '-f', remotePng]);
    hdcRun(['shell', 'uitest', 'dumpLayout', '-p', remoteLayout]);
    const png = resolve(outputDir, `${label}.png`);
    const layout = resolve(outputDir, `${label}.json`);
    hdcRun(['file', 'recv', remotePng, png]);
    hdcRun(['file', 'recv', remoteLayout, layout]);
    if (!existsSync(png) || !existsSync(layout)) {
      throw new Error(`Device capture failed for ${label}.`);
    }
    const pngBytes = readFileSync(png);
    if (pngBytes.length < 24 || pngBytes.toString('ascii', 1, 4) !== 'PNG') {
      throw new Error(`Invalid screenshot for ${label}.`);
    }
    return {
      png,
      layout,
      width: pngBytes.readUInt32BE(16),
      height: pngBytes.readUInt32BE(20),
      text: readFileSync(layout, 'utf8'),
    };
  }

  function clickLogical(captureResult, x, y) {
    const scale = Math.min(captureResult.width / 750, captureResult.height / 1334);
    const left = (captureResult.width - 750 * scale) / 2;
    const top = (captureResult.height - 1334 * scale) / 2;
    hdcRun(['shell', 'uitest', 'input', 'click', String(Math.round(left + x * scale)), String(Math.round(top + y * scale))]);
  }

  const entrance = capture('01-entrance');
  const guideObserved = entrance.text.includes('指挥官，敌人已经靠近了');
  const startObserved = entrance.text.includes('开始第');
  if (!guideObserved && !startObserved) {
    throw new Error('Entrance rendered without either the first guide or the start-level label.');
  }
  clickLogical(entrance, 375, 1251);
  wait(1800);
  const preparation = capture('02-battle-preparation');
  if (!preparation.text.includes('开始战斗') || !preparation.text.includes('选择炮塔')) {
    throw new Error('Construct entry did not open the battle preparation screen.');
  }
  clickLogical(preparation, 657, 1248);
  wait(1800);
  const running = capture('03-battle-running');
  if (!running.text.includes('暂停') || running.text.includes('开始战斗')) {
    throw new Error('Battle did not enter the running state after Start Battle was clicked.');
  }

  hdcRun(['shell', 'aa', 'force-stop', bundleName]);
  hdcRun(['shell', 'aa', 'start', '-b', bundleName, '-a', 'ohos.want.action.home']);
  wait(1800);
  const relaunched = capture('04-entrance-relaunch');
  if (!relaunched.text.includes('开始第') || relaunched.text.includes('指挥官，敌人已经靠近了')) {
    throw new Error('Guide completion was not persisted across relaunch.');
  }

  return {
    device: connected[0],
    guideObserved,
    screenshots: [entrance.png, preparation.png, running.png, relaunched.png],
    persistenceVerified: true,
  };
}

try {
  record('local-tests', runTests);
  if (has('build')) {
    record('local-build', runBuild);
  }
  record('hap-structure', inspectHap);
  if (has('device')) {
    record('usb-device-smoke', runDeviceSmoke);
  } else {
    report.checks['usb-device-smoke'] = { ok: true, skipped: true, reason: 'No --device flag; runtime visual verification was not requested.' };
    console.log('SKIP usb-device-smoke (pass --device to run it over USB)');
  }
  report.finishedAt = new Date().toISOString();
  report.ok = Object.values(report.checks).every((check) => check.ok);
} catch (error) {
  report.finishedAt = new Date().toISOString();
  report.ok = false;
  report.error = error.message;
  console.error(error.stack ?? error.message);
} finally {
  writeFileSync(resolve(outputDir, 'report.json'), `${JSON.stringify(report, null, 2)}\n`);
  console.log(`Report: ${resolve(outputDir, 'report.json')}`);
}

if (!report.ok) {
  process.exitCode = 1;
}
