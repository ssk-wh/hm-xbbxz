import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';

const SKILL = '.agent/skills/hm-build-and-verify/SKILL.md';
const PIPELINE = '.agent/skills/hm-build-and-verify/references/pipeline.md';
const PUSH_SCRIPT = '.agent/skills/hm-build-and-verify/scripts/push-hap.mjs';

function read(relativePath: string): string {
  return readFileSync(relativePath, 'utf8');
}

function frontMatter(text: string): string {
  const match = text.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n/);
  assert.ok(match, 'SKILL.md 必须以 YAML front matter 开头');
  return match[1];
}

test('构建与真机技能有可触发的 front matter', () => {
  assert.ok(existsSync(SKILL), `缺少 ${SKILL}`);

  const matter = frontMatter(read(SKILL));
  assert.match(matter, /^name:\s*hm-build-and-verify\s*$/m, 'front matter 的 name 必须是 hm-build-and-verify');

  const description = matter.match(/^description:\s*(.+)$/m);
  assert.ok(description, 'front matter 必须有 description');
  assert.ok(description[1].trim().length >= 20, 'description 要写清触发情形，不能只有几个字');
  assert.match(description[1], /构建|真机|签名/, 'description 应包含构建/真机/签名等触发词');
});

test('pipeline 文档包含实测命令与关键错误码', () => {
  assert.ok(existsSync(PIPELINE), `缺少 ${PIPELINE}`);
  const text = read(PIPELINE);

  const fragments = [
    'build-local.ps1',
    'hdc file send',
    'com.sskwh.roosterdefense',
    '9568257',
    '192.168.3.175:33865',
    'bm dump',
  ];
  for (const fragment of fragments) {
    assert.ok(text.includes(fragment), `pipeline.md 缺少关键片段: ${fragment}`);
  }
});

test('上传脚本存在、被 SKILL 引用且能通过 node --check', () => {
  assert.ok(existsSync(PUSH_SCRIPT), `缺少 ${PUSH_SCRIPT}`);
  assert.ok(read(SKILL).includes('scripts/push-hap.mjs'), 'SKILL.md 必须引用 scripts/push-hap.mjs');

  const check = spawnSync(process.execPath, ['--check', PUSH_SCRIPT], { encoding: 'utf8' });
  assert.equal(check.status, 0, `push-hap.mjs 语法检查失败:\n${check.stderr}`);

  const help = spawnSync(process.execPath, [PUSH_SCRIPT, '--help'], { encoding: 'utf8' });
  assert.equal(help.status, 0, `push-hap.mjs --help 失败:\n${help.stderr}`);
  for (const option of ['--hap', '--target', '--remote-dir', '--dry-run']) {
    assert.ok(help.stdout.includes(option), `push-hap.mjs --help 缺少选项说明: ${option}`);
  }
});

test('push-hap dry-run 打印可直接执行的推送命令', () => {
  const directory = mkdtempSync(join(tmpdir(), 'xbbxz-push-hap-'));
  try {
    const hap = join(directory, 'guard.hap');
    writeFileSync(hap, Buffer.alloc(16));

    const run = spawnSync(process.execPath, [PUSH_SCRIPT, '--hap', hap, '--name', 'guard.hap', '--dry-run'], {
      encoding: 'utf8',
    });
    assert.equal(run.status, 0, `push-hap.mjs --dry-run 失败:\n${run.stderr}`);
    assert.match(run.stdout, /\(cd .* && .*file send guard\.hap /);
    assert.ok(!run.stdout.includes('&&)'), 'dry-run 不应输出空命令 `&&)`');
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
});
