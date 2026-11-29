import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { lintPlans } from '../scripts/plans-lint.mjs';

function makeSandbox(files: Record<string, string>): string {
  const root = mkdtempSync(join(tmpdir(), 'plans-lint-'));
  mkdirSync(join(root, 'plans', '已归档'), { recursive: true });
  for (const [name, content] of Object.entries(files)) {
    writeFileSync(join(root, 'plans', name), content, 'utf8');
  }
  return root;
}

test('current plans directory satisfies the documented rules', () => {
  const result = lintPlans('.');
  assert.ok(result.ok, result.problems.join('\n'));
  assert.ok(result.archived.length >= 1, 'at least one archived document must exist');
});

test('flags plans documents without a creation date prefix', () => {
  const root = makeSandbox({
    '2026-11-29-待办与问题索引.md': '## 2. 待办清单\n\n| ID | 任务 |\n|---|---|\n| A1 | x |\n',
    'README-接手速查.md': '创建日期：2026-11-29\n',
  });
  try {
    const result = lintPlans(root);
    assert.equal(result.ok, false);
    assert.ok(result.problems.some((item) => item.includes('README-接手速查.md 缺少创建日期前缀')));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('flags todo ids that collide with the difference table ids', () => {
  const root = makeSandbox({
    '2026-11-29-待办与问题索引.md': [
      '创建日期：2026-11-29',
      '',
      '## 2. 待办清单',
      '',
      '| ID | 任务 |',
      '|---|---|',
      '| D2 | 回归测试 |',
      '',
      '## 3. 差异',
      '',
      '| # | 差异 |',
      '|---|---|',
      '| D2 | 顶栏偏移 |',
      '',
    ].join('\n'),
  });
  try {
    const result = lintPlans(root);
    assert.equal(result.ok, false);
    assert.ok(result.problems.some((item) => item.includes('撞号')));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('flags archived documents missing from the index archive record', () => {
  const root = makeSandbox({
    '2026-11-29-待办与问题索引.md': [
      '创建日期：2026-11-29',
      '',
      '## 5. 归档规则',
      '',
      '### 归档记录',
      '',
      '- 已归档：2026-11-29-旧里程碑.md（含 A1）',
      '',
    ].join('\n'),
    '已归档/2026-11-29-旧里程碑.md': '---\n归档日期：2026-11-29\n---\n',
    '已归档/2026-11-29-未登记.md': '---\n归档日期：2026-11-29\n---\n',
  });
  try {
    const result = lintPlans(root);
    assert.equal(result.ok, false);
    assert.ok(result.problems.some((item) => item.includes('索引 §5 缺少归档记录：已归档：2026-11-29-未登记.md')));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('requires archived documents to state the archive date', () => {
  const root = makeSandbox({
    '2026-11-29-待办与问题索引.md': '创建日期：2026-11-29\n\n### 归档记录\n\n- 已归档：2026-11-29-无日期.md（含 A1）\n',
    '已归档/2026-11-29-无日期.md': '# 旧文档\n',
  });
  try {
    const result = lintPlans(root);
    assert.equal(result.ok, false);
    assert.ok(result.problems.some((item) => item.includes('缺少「归档日期」')));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});
