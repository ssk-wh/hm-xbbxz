#!/usr/bin/env node
/**
 * 把构建好的 HAP 推到 Hokit 的 WebTransfer 收件目录，并在设备端回读大小。
 *
 * 为什么不用 Hokit 的 HTTP 接口：2026-11-29 实测 192.168.3.175:53318 长时间无响应，
 * 而 `hdc file send` 稳定可用。这个脚本只负责「上传 + 校验」，不签名、不安装。
 *
 * 用法：
 *   node .agent/skills/hm-build-and-verify/scripts/push-hap.mjs --target=192.168.3.175:33865
 *   node .agent/skills/hm-build-and-verify/scripts/push-hap.mjs --hap=<path> --name=test.hap --dry-run
 */
import { existsSync, statSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { basename, dirname, resolve } from 'node:path';

const DEFAULT_HDC = 'D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe';
const DEFAULT_HAP = 'entry/build/default/outputs/default/entry-default-unsigned.hap';
const DEFAULT_TARGET = '192.168.3.175:33865';
const DEFAULT_REMOTE_DIR = '/storage/media/100/local/files/Docs/Download/com.hokit.app/webtransfer/receive';
const TRANSFER_TIMEOUT_MS = 300000;

function usage() {
  return [
    '用法: node .agent/skills/hm-build-and-verify/scripts/push-hap.mjs [选项]',
    '',
    '把 HAP 推到 Hokit 收件目录，并在设备端回读文件大小。不签名、不安装。',
    '',
    '选项:',
    `  --hap=<路径>         本地 HAP，默认 ${DEFAULT_HAP}`,
    `  --name=<文件名>      设备端文件名，默认沿用本地文件名`,
    `  --target=<key>       hdc 连接地址，默认 ${DEFAULT_TARGET}`,
    `  --hdc=<路径>         hdc 可执行文件，默认 ${DEFAULT_HDC}`,
    `  --remote-dir=<目录>  设备端收件目录，默认 ${DEFAULT_REMOTE_DIR}`,
    '  --dry-run            只打印将执行的命令，不连设备',
    '  -h, --help           显示本帮助',
  ].join('\n');
}

function fail(message) {
  console.error(`[push-hap] 失败: ${message}`);
  process.exit(1);
}

function parseArgs(argv) {
  const options = {
    hap: DEFAULT_HAP,
    name: '',
    target: DEFAULT_TARGET,
    hdc: DEFAULT_HDC,
    remoteDir: DEFAULT_REMOTE_DIR,
    dryRun: false,
    help: false,
  };

  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    if (arg === '-h' || arg === '--help') {
      options.help = true;
      continue;
    }
    if (arg === '--dry-run') {
      options.dryRun = true;
      continue;
    }
    const match = arg.match(/^--(hap|name|target|hdc|remote-dir)(?:=(.*))?$/);
    if (!match) {
      fail(`不认识的参数 ${arg}；用 --help 查看用法`);
    }
    let value = match[2];
    if (value === undefined) {
      index += 1;
      value = argv[index];
      if (value === undefined) {
        fail(`参数 --${match[1]} 缺少值`);
      }
    }
    const key = match[1] === 'remote-dir' ? 'remoteDir' : match[1];
    options[key] = value;
  }

  return options;
}

function printCommand(prefix, hdc, args, cwd) {
  const quote = (value) => (/^[\w./:=@-]+$/.test(value) ? value : `"${value.replace(/"/g, '\\"')}"`);
  const parts = [quote(hdc), ...args.map(quote)].join(' ');
  const command = cwd ? `(cd ${quote(cwd)} && ${parts})` : parts;
  console.log(`[push-hap] ${prefix} ${command}`);
}

function createRunner(options) {
  return function runHdc(args, extra = {}) {
    const { global: useGlobalTarget = true, ...spawnOptions } = extra;
    const fullArgs = useGlobalTarget && options.target ? ['-t', options.target, ...args] : args;
    if (options.dryRun) {
      printCommand('(dry-run)', options.hdc, fullArgs, spawnOptions.cwd);
      return { status: 0, stdout: '', stderr: '' };
    }
    const result = spawnSync(options.hdc, fullArgs, {
      encoding: 'utf8',
      timeout: TRANSFER_TIMEOUT_MS,
      ...spawnOptions,
    });
    if (result.error) {
      fail(`无法执行 hdc：${result.error.message}`);
    }
    return {
      status: result.status ?? 1,
      stdout: result.stdout ?? '',
      stderr: result.stderr ?? '',
    };
  };
}

function outputOf(result) {
  return `${result.stdout}\n${result.stderr}`.trim();
}

function listTargets(runHdc) {
  const result = runHdc(['list', 'targets'], { global: false });
  const text = outputOf(result);
  if (/error|failed|not found/i.test(text)) {
    fail(`hdc list targets 出错：${text}`);
  }
  return text
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => line !== '' && !/^\[?empty\]?$/i.test(line));
}

function ensureDevice(options, runHdc) {
  if (options.dryRun) {
    return;
  }
  let targets = listTargets(runHdc);
  if (!targets.includes(options.target)) {
    console.log(`[push-hap] 未在设备列表中找到 ${options.target}，尝试 tconn ...`);
    runHdc(['tconn', options.target], { global: false });
    targets = listTargets(runHdc);
  }
  if (!targets.includes(options.target)) {
    fail(
      `设备 ${options.target} 不在线（当前: ${targets.length ? targets.join(', ') : '无'}）。\n` +
        '  提示：本环境的命令执行器会回收 hdc server，请先在后台 job 里保活：\n' +
        `  hdc start; hdc tconn ${options.target}; sleep 1800\n` +
        '  然后重试本脚本。手机需与电脑同网并开启无线调试。',
    );
  }
}

function ensureRemoteDir(options, runHdc) {
  if (options.dryRun) {
    return;
  }
  const result = runHdc(['shell', 'ls', '-d', options.remoteDir]);
  const text = outputOf(result);
  if (result.status !== 0 || /no such file|not found|permission denied/i.test(text)) {
    fail(
      `设备端收件目录不可用：${options.remoteDir}\n${text}\n` +
        '  提示：该目录由 Hokit WebTransfer 创建；先打开 Hokit 的传输/WebTransfer 页面一次，' +
        '确认目录存在后再推送。不要往 Download 根目录写（shell 无权限）。',
    );
  }
}

function remoteSize(runHdc, remotePath) {
  const stat = runHdc(['shell', 'stat', '-c', '%s', remotePath]);
  const statText = outputOf(stat);
  const statMatch = statText.match(/^\s*(\d+)\s*$/m);
  if (resultLooksOk(stat) && statMatch) {
    return Number(statMatch[1]);
  }

  const wc = runHdc(['shell', 'wc', '-c', remotePath]);
  const wcMatch = outputOf(wc).match(/^\s*(\d+)\s+/m);
  if (resultLooksOk(wc) && wcMatch) {
    return Number(wcMatch[1]);
  }

  const ls = runHdc(['shell', 'ls', '-l', remotePath]);
  const lsText = outputOf(ls);
  const lsMatch = lsText.match(/^\S+\s+\d+\s+\S+\s+\S+\s+(\d+)\s+/m);
  if (resultLooksOk(ls) && lsMatch) {
    return Number(lsMatch[1]);
  }

  fail(`无法回读设备端文件大小：${remotePath}\n${statText}`);
}

function resultLooksOk(result) {
  return result.status === 0 && !/no such file|not found|permission denied|error/i.test(outputOf(result));
}

function main() {
  const options = parseArgs(process.argv.slice(2));
  if (options.help) {
    console.log(usage());
    return;
  }

  const hap = resolve(options.hap);
  if (!existsSync(hap)) {
    fail(`本地 HAP 不存在：${hap}\n  先在仓库根运行 build-local.ps1 -Task hap。`);
  }
  const stats = statSync(hap);
  if (!stats.isFile() || stats.size === 0) {
    fail(`本地 HAP 不是有效文件：${hap}`);
  }
  if (!/\.hap$/i.test(hap)) {
    console.log(`[push-hap] 警告：${basename(hap)} 不是 .hap 后缀，继续按文件推送。`);
  }
  if (!options.dryRun && !existsSync(options.hdc)) {
    fail(`找不到 hdc：${options.hdc}\n  用 --hdc=<路径> 指定 HarmonyOS SDK 里的 hdc.exe。`);
  }

  const localName = basename(hap);
  const name = options.name || localName;
  if (!/^[A-Za-z0-9._-]+\.hap$/i.test(name)) {
    fail(`设备端文件名只允许字母、数字、点、下划线和短横线：${name}\n  用 --name=<文件名.hap> 指定。`);
  }
  const remoteDir = options.remoteDir.replace(/\/+$/, '');
  const remotePath = `${remoteDir}/${name}`;
  const runHdc = createRunner(options);

  console.log(`[push-hap] 本地 HAP: ${hap} (${(stats.size / 1024 / 1024).toFixed(1)} MiB)`);
  console.log(`[push-hap] 目标设备: ${options.target}`);
  console.log(`[push-hap] 远端路径: ${remotePath}`);
  if (options.dryRun) {
    console.log('[push-hap] dry-run：只打印命令，不连接设备。');
  }

  ensureDevice(options, runHdc);
  ensureRemoteDir(options, runHdc);

  console.log('[push-hap] 推送中 ...');
  const send = runHdc(['file', 'send', localName, remotePath], { cwd: dirname(hap) });
  const sendText = outputOf(send);
  if (send.status !== 0 || /error|failed|no such file|permission denied/i.test(sendText)) {
    fail(`hdc file send 失败：\n${sendText}`);
  }

  if (options.dryRun) {
    printCommand('(dry-run)', options.hdc, ['-t', options.target, 'shell', 'stat', '-c', '%s', remotePath]);
    return;
  }

  const size = remoteSize(runHdc, remotePath);
  if (size !== stats.size) {
    fail(`大小不一致：本地 ${stats.size} 字节，设备端 ${size} 字节；重新推送。`);
  }

  console.log(`[push-hap] 成功：${remotePath}（${size} 字节，与本地一致）`);
  console.log('[push-hap] 下一步：在 Hokit「签名」页选择该文件并点「执行」，然后回读 installTime。');
}

main();
