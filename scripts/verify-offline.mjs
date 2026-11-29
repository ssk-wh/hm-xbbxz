import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, relative, resolve, sep } from 'node:path';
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

function jpegSize(bytes) {
  if (bytes.length < 4 || bytes[0] !== 0xff || bytes[1] !== 0xd8) {
    throw new Error('Screenshot is not a JPEG file.');
  }
  const startOfFrame = new Set([0xc0, 0xc1, 0xc2, 0xc3, 0xc5, 0xc6, 0xc7, 0xc9, 0xca, 0xcb, 0xcd, 0xce, 0xcf]);
  let offset = 2;
  while (offset < bytes.length) {
    if (bytes[offset] !== 0xff) {
      offset += 1;
      continue;
    }
    while (offset < bytes.length && bytes[offset] === 0xff) {
      offset += 1;
    }
    if (offset >= bytes.length) {
      break;
    }
    const marker = bytes[offset];
    offset += 1;
    if (marker === 0xd8 || marker === 0xd9 || marker === 0x01 || (marker >= 0xd0 && marker <= 0xd7)) {
      continue;
    }
    if (offset + 2 > bytes.length) {
      break;
    }
    const length = bytes.readUInt16BE(offset);
    if (length < 2 || offset + length > bytes.length) {
      break;
    }
    if (startOfFrame.has(marker) && length >= 8) {
      return {
        width: bytes.readUInt16BE(offset + 5),
        height: bytes.readUInt16BE(offset + 3),
      };
    }
    offset += length;
  }
  throw new Error('JPEG dimensions were not found.');
}

function accessibilityText(layout) {
  const values = new Set();
  function visit(node) {
    if (Array.isArray(node)) {
      node.forEach(visit);
      return;
    }
    if (!node || typeof node !== 'object') {
      return;
    }
    const attributes = node.attributes;
    if (attributes && typeof attributes === 'object') {
      for (const key of ['text', 'originalText', 'description']) {
        const value = attributes[key];
        if (typeof value === 'string' && value.trim() !== '') {
          values.add(value);
        }
      }
    }
    Object.values(node).forEach(visit);
  }
  visit(layout);
  return [...values].join('\n');
}

function hdcLocalPath(path) {
  return relative(root, path).split(sep).join('/');
}

function runDeviceSmoke() {
  const hdc = option('device', defaultHdc());
  const target = option('target', '');
  const prefix = target ? ['-t', target] : [];
  const hdcRun = (commandArgs, allowFailure = false) => execute(hdc, [...prefix, ...commandArgs], {
    allowFailure,
    env: { ...process.env, MSYS_NO_PATHCONV: '1' },
  });
  const outputOf = (result) => [result.stdout, result.stderr].filter(Boolean).join('\n').trim();
  const targets = hdcRun(['list', 'targets']).stdout;
  const connected = targets.split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => line !== '' && line !== '[Empty]' && !line.startsWith('List of targets') && !/^COM\d+(?:\s|$)/i.test(line))
    .map((line) => line.replace(/\s+(?:TCP|USB)\s+Connected$/, ''));
  if (connected.length === 0) {
    throw new Error('No connected HarmonyOS device was found. Connect it by USB or hdc tconn and enable debugging; internet access is not required.');
  }
  if (target && !connected.includes(target)) {
    throw new Error(`Target ${target} is not connected. Connected targets: ${connected.join(', ')}.`);
  }
  if (connected.length > 1 && !target) {
    throw new Error(`Multiple devices connected (${connected.join(', ')}). Pass --target=<connect-key>.`);
  }
  const device = target || connected[0];

  if (has('skip-install')) {
    writeFileSync(resolve(outputDir, 'install.txt'), 'Skipped HDC installation; testing the app already installed on the device.\n');
  } else {
    const install = hdcRun(['install', '-r', hdcLocalPath(hap)]);
    const installOutput = outputOf(install);
    writeFileSync(resolve(outputDir, 'install.txt'), `${installOutput}\n`);
    if (/\[Fail\]|msg:error|error:|failed to install|code:\d+\s+error/i.test(installOutput) || !/AppMod finish/i.test(installOutput)) {
      throw new Error(`HAP installation failed:\n${installOutput}`);
    }
  }

  function startApp() {
    // 必须先强制停止：热启动会保留当前页面（战斗页/世界地图），不会回到入口页。
    hdcRun(['shell', 'aa', 'force-stop', bundleName], true);
    wait(600);
    const result = hdcRun(['shell', 'aa', 'start', '-b', bundleName, '-a', 'EntryAbility']);
    const output = outputOf(result);
    if (!/start ability successfully/i.test(output) || /\berror\b|does not exist|not installed/i.test(output)) {
      throw new Error(`Failed to start ${bundleName}:\n${output}`);
    }
  }

  let boundToken = '';

  function uiTestDaemons() {
    return outputOf(hdcRun(['shell', 'ps', '-ef'])).split(/\r?\n/)
      .filter((line) => line.includes('uitest start-daemon'));
  }

  function stopBoundUiTestDaemon() {
    if (boundToken === '') {
      return;
    }
    for (const line of uiTestDaemons().filter((item) => item.includes(boundToken))) {
      const pid = line.trim().split(/\s+/)[1];
      if (/^\d+$/.test(pid)) {
        hdcRun(['shell', 'kill', '-9', pid]);
      }
    }
    boundToken = '';
  }

  function bindUiTestDaemon() {
    const existing = uiTestDaemons();
    const foreign = existing.find((line) => !line.includes(bundleName));
    if (foreign) {
      throw new Error(`A uitest daemon is already bound to another app (${foreign.trim()}). Stop that UI test session before running this smoke test.`);
    }
    stopBoundUiTestDaemon();
    const pid = outputOf(hdcRun(['shell', 'pidof', bundleName]));
    const uid = outputOf(hdcRun(['shell', 'stat', '-c', '%u', `/proc/${pid}`]));
    if (!/^\d+$/.test(pid) || !/^\d+$/.test(uid)) {
      throw new Error(`Could not bind uitest to ${bundleName}; pid=${pid}, uid=${uid}.`);
    }
    boundToken = `${bundleName}@${pid}@${uid}@1`;
    hdcRun(['shell', 'uitest', 'start-daemon', boundToken]);
  }

  try {
    startApp();
    wait(1800);
    bindUiTestDaemon();

    const remoteBase = '/data/local/tmp/xbbxz-offline-verify';
    hdcRun(['shell', 'mkdir', '-p', remoteBase]);

    function capture(label) {
      const remoteJpeg = `${remoteBase}/${label}.jpeg`;
      const remoteLayout = `${remoteBase}/${label}.json`;
      hdcRun(['shell', 'snapshot_display', '-f', remoteJpeg]);
      hdcRun(['shell', 'uitest', 'dumpLayout', '-p', remoteLayout]);
      const jpeg = resolve(outputDir, `${label}.jpeg`);
      const layout = resolve(outputDir, `${label}.json`);
      hdcRun(['file', 'recv', remoteJpeg, hdcLocalPath(jpeg)]);
      hdcRun(['file', 'recv', remoteLayout, hdcLocalPath(layout)]);
      if (!existsSync(jpeg) || !existsSync(layout)) {
        throw new Error(`Device capture failed for ${label}.`);
      }
      const dimensions = jpegSize(readFileSync(jpeg));
      const parsedLayout = JSON.parse(readFileSync(layout, 'utf8'));
      return {
        jpeg,
        layout,
        ...dimensions,
        text: accessibilityText(parsedLayout),
        tree: parsedLayout,
      };
    }

    // 按布局树里的文本反查真实点击点，避免硬编码坐标随 UI 调整而失效。
    function clickText(captureResult, needle) {
      const parsed = JSON.parse(readFileSync(captureResult.layout, 'utf8'));
      let hit = null;
      const visit = (node) => {
        if (hit || !node || typeof node !== 'object') {
          return;
        }
        const attributes = node.attributes ?? {};
        const label = [attributes.text, attributes.originalText, attributes.description]
          .find((value) => typeof value === 'string' && value.includes(needle));
        const bounds = attributes.bounds ?? '';
        const match = bounds.match(/\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]/);
        if (label && match) {
          hit = {
            x: (Number(match[1]) + Number(match[3])) / 2,
            y: (Number(match[2]) + Number(match[4])) / 2,
          };
          return;
        }
        Object.values(node).forEach(visit);
      };
      visit(parsed);
      if (!hit) {
        throw new Error(`Text "${needle}" was not found in the captured layout.`);
      }
      hdcRun(['shell', 'uitest', 'uiInput', 'click', String(Math.round(hit.x)), String(Math.round(hit.y)), '0']);
      return hit;
    }

    const hasNodeType = (node, type) => {
      if (!node || typeof node !== 'object') {
        return false;
      }
      if (node.attributes && node.attributes.type === type) {
        return true;
      }
      return Object.values(node).some((child) => hasNodeType(child, type));
    };

    // 原版首屏就是「主菜单 + 战斗 HUD」合体界面：没有独立准备页、没有服务器下发引导。
    const entrance = capture('01-entrance');
    // 底栏两端「炮塔 / 商店」是按钮底图里的美术字，布局树里没有对应文本节点，
    // 所以断言只取真实存在的文本：顶栏「世界/科技/更多」+ 底栏计时与建造按钮。
    for (const label of ['世界', '科技', '更多', 'LV.1', '攻击x2', '收益x2']) {
      if (!entrance.text.includes(label)) {
        throw new Error(`Main menu is missing the original label "${label}".`);
      }
    }
    if (entrance.text.includes('开始战斗') || entrance.text.includes('选择炮塔')) {
      throw new Error('Main menu still shows the removed standalone preparation page.');
    }

    // 点底栏中央的「LV.1」建造按钮即开战（原版点关卡节点后直接进战斗）。
    clickText(entrance, 'LV.1');
    wait(2200);
    const battle = capture('02-battle-running');
    if (!hasNodeType(battle.tree, 'Canvas')) {
      throw new Error('Battle screen was not entered: no Canvas surface was found.');
    }
    for (const label of ['攻击x2', '收益x2', 'LV.1']) {
      if (!battle.text.includes(label)) {
        throw new Error(`Battle HUD is missing the bottom bar label "${label}".`);
      }
    }
    if (battle.text.includes('战斗暂停')) {
      throw new Error('Battle HUD opened in a paused state.');
    }

    // 引导必须本地驱动且不重复：重启后直接回到主菜单，不能再弹引导。
    stopBoundUiTestDaemon();
    hdcRun(['shell', 'aa', 'force-stop', bundleName]);
    startApp();
    wait(2000);
    bindUiTestDaemon();
    const relaunched = capture('03-menu-relaunch');
    if (!relaunched.text.includes('世界') || relaunched.text.includes('指挥官，敌人已经靠近了')) {
      throw new Error('Relaunch did not return to the main menu or replayed the remote guide.');
    }

    return {
      device,
      installSkipped: has('skip-install'),
      screenshots: [entrance.jpeg, battle.jpeg, relaunched.jpeg],
      layouts: [entrance.layout, battle.layout, relaunched.layout],
      visualReviewRequired: true,
    };
  } finally {
    stopBoundUiTestDaemon();
  }
}

try {
  record('local-tests', runTests);
  if (has('build')) {
    record('local-build', runBuild);
  }
  record('hap-structure', inspectHap);
  const deviceRequested = args.includes('--device') || args.some((arg) => arg.startsWith('--device='));
  if (deviceRequested) {
    record('device-smoke', runDeviceSmoke);
  } else {
    report.checks['device-smoke'] = { ok: true, skipped: true, reason: 'No --device flag; runtime visual verification was not requested.' };
    console.log('SKIP device-smoke (pass --device to run it over USB or wireless HDC)');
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
