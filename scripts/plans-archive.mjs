#!/usr/bin/env node
/**
 * 把 `plans/` 下已完成的文档移入 `plans/已归档/` 并在索引 §5 留归档记录。
 *
 * 对应根 `AGENTS.md` 的硬规则：「完成待办先在索引勾选写证据 → 文档移入已归档 → 索引留一行已归档：<文件名>」。
 * 本脚本只做「移动 + 补文首元信息 + 追加索引记录」三件事，不改业务文档正文。
 *
 * 用法：
 *   node scripts/plans-archive.mjs --doc 2026-11-29-某计划.md --ids C5,C6 --note "炮塔图鉴与弹层验收完成"
 *   node scripts/plans-archive.mjs --list                     # 列出可归档候选（plans 根下非索引文档）
 *   node scripts/plans-archive.mjs --check                    # 只跑 plans 规则校验
 */
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { basename, resolve } from 'node:path';
import { describeArchiveTarget, findIndexFile, lintPlans } from './plans-lint.mjs';

const args = process.argv.slice(2);
const has = (flag) => args.includes(flag);
const valueOf = (flag) => {
  const withEqual = args.find((arg) => arg.startsWith(`${flag}=`));
  if (withEqual) {
    return withEqual.slice(flag.length + 1);
  }
  const index = args.indexOf(flag);
  return index >= 0 ? args[index + 1] : undefined;
};

const docsDir = resolve('plans');
const archivedDir = resolve(docsDir, '已归档');

function listCandidates() {
  const indexName = findIndexFile(docsDir);
  return readdirSync(docsDir)
    .filter((name) => name.endsWith('.md') && name !== indexName);
}

if (has('--check')) {
  const result = lintPlans('.');
  if (!result.ok) {
    console.error(result.problems.join('\n'));
    process.exit(1);
  }
  console.log('plans 规则校验通过');
  process.exit(0);
}

if (has('--list')) {
  console.log('可归档候选（plans 根目录，已排除索引）：');
  for (const name of listCandidates()) {
    console.log(`- ${name}`);
  }
  process.exit(0);
}

const docName = valueOf('--doc');
if (!docName) {
  console.error('缺少 --doc <文件名>；用 --list 查看候选。');
  process.exit(1);
}
if (!listCandidates().includes(basename(docName))) {
  console.error(`plans/${docName} 不存在或就是索引文件，不能归档。`);
  process.exit(1);
}

const ids = (valueOf('--ids') ?? '').split(',').map((item) => item.trim()).filter(Boolean);
const note = valueOf('--note') ?? '';
const { source, target } = describeArchiveTarget(docsDir, basename(docName));

if (existsSync(target)) {
  console.error(`归档目标已存在：${target}`);
  process.exit(1);
}

mkdirSync(archivedDir, { recursive: true });

const today = new Date().toISOString().slice(0, 10);
const original = readFileSync(source, 'utf8');
const header = [
  '---',
  `归档日期：${today}`,
  `来源：plans/${basename(docName)}`,
  `关联待办：${ids.length > 0 ? ids.join('、') : '未指定'}`,
  `归档说明：${note || '按 AGENTS.md 归档规则移入'}`,
  '状态：已归档，仅作历史证据；后续变更回到 plans 索引新开条目。',
  '---',
  '',
].join('\n');

writeFileSync(source, header + original, 'utf8');
renameSync(source, target);

const indexName = findIndexFile(docsDir);
if (indexName) {
  const indexPath = resolve(docsDir, indexName);
  const index = readFileSync(indexPath, 'utf8');
  const record = `- 已归档：${basename(target)}（含 ${ids.length > 0 ? ids.join('、') : '未指定'}）${note ? `；${note}` : ''}`;
  const heading = '### 归档记录';
  if (!index.includes(record)) {
    if (index.includes(heading)) {
      writeFileSync(indexPath, `${index.replace(heading, `${heading}\n\n${record}`)}\n`, 'utf8');
    } else {
      console.warn(`索引里没有「${heading}」小节，跳过追加记录，请手动补一行：${record}`);
    }
  }
}

console.log(`已归档：plans/已归档/${basename(target)}`);
