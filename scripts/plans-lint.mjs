#!/usr/bin/env node
/**
 * plans 目录规则校验（纯本地，无依赖）。
 *
 * 硬规则来源：仓库根 `AGENTS.md`「文档与规格边界」与 `plans/<日期>-待办与问题索引.md` §5 归档规则。
 * 1. `plans/*.md` 文件名必须带创建日期前缀 `YYYY-MM-DD-`；
 * 2. `plans/已归档/*.md` 同样带日期前缀，且文首写明「归档日期」；
 * 3. 索引必须存在且唯一（`plans/` 下只有一个 `*-待办与问题索引.md`）；
 * 4. §2 待办 ID 不能与 §3 差异 ID 撞号（历史上 D1–D5 撞过 D1–D15）；
 * 5. `plans/已归档/` 里的每个文件都必须在索引 §5 留一行「已归档：<文件名>」。
 *
 * 用法：`node scripts/plans-lint.mjs`（退出码 1 表示有违规）。
 */
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { basename, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const DATE_PREFIX = /^\d{4}-\d{2}-\d{2}-/;
const INDEX_SUFFIX = '待办与问题索引.md';

function readText(path) {
  return readFileSync(path, 'utf8');
}

function sectionBody(text, headingPrefix) {
  const lines = text.split(/\r?\n/);
  const start = lines.findIndex((line) => line.startsWith(headingPrefix));
  if (start < 0) {
    return '';
  }
  const rest = lines.slice(start + 1);
  const end = rest.findIndex((line) => /^##\s/.test(line));
  return (end < 0 ? rest : rest.slice(0, end)).join('\n');
}

function tableIds(section) {
  const ids = [];
  for (const line of section.split(/\r?\n/)) {
    if (!line.startsWith('|')) {
      continue;
    }
    const first = line.split('|')[1]?.trim() ?? '';
    if (/^[A-Z]\d+$/.test(first)) {
      ids.push(first);
    }
  }
  return ids;
}

export function findIndexFile(docsDir) {
  const matches = readdirSync(docsDir).filter((name) => name.endsWith(INDEX_SUFFIX));
  return matches.length === 1 ? matches[0] : null;
}

export function lintPlans(root = '.') {
  const docsDir = resolve(root, 'plans');
  const archivedDir = resolve(docsDir, '已归档');
  const problems = [];

  if (!existsSync(docsDir)) {
    return { ok: false, problems: [`plans 目录不存在：${docsDir}`], archived: [] };
  }

  const docs = readdirSync(docsDir).filter((name) => name.endsWith('.md'));
  for (const name of docs) {
    if (!DATE_PREFIX.test(name)) {
      problems.push(`plans/${name} 缺少创建日期前缀（应形如 YYYY-MM-DD-<原名>.md）`);
      continue;
    }
    const text = readText(resolve(docsDir, name));
    if (!text.includes('创建日期')) {
      problems.push(`plans/${name} 文首缺少「创建日期」说明`);
    }
  }

  const indexName = findIndexFile(docsDir);
  if (!indexName) {
    problems.push('plans/ 下必须且只能有一个 *-待办与问题索引.md');
  }

  const archived = existsSync(archivedDir)
    ? readdirSync(archivedDir).filter((name) => name.endsWith('.md'))
    : [];
  for (const name of archived) {
    if (!DATE_PREFIX.test(name)) {
      problems.push(`plans/已归档/${name} 缺少创建日期前缀`);
      continue;
    }
    const text = readText(resolve(archivedDir, name));
    if (!text.includes('归档日期')) {
      problems.push(`plans/已归档/${name} 文首缺少「归档日期」说明`);
    }
  }

  if (indexName) {
    const index = readText(resolve(docsDir, indexName));
    const todoIds = tableIds(sectionBody(index, '## 2'));
    const diffIds = tableIds(sectionBody(index, '## 3'));

    const todoSeen = new Set();
    for (const id of todoIds) {
      if (todoSeen.has(id)) {
        problems.push(`索引 §2 待办 ID 重复：${id}`);
      }
      todoSeen.add(id);
    }
    const diffSeen = new Set();
    for (const id of diffIds) {
      if (diffSeen.has(id)) {
        problems.push(`索引 §3 差异 ID 重复：${id}`);
      }
      diffSeen.add(id);
    }
    for (const id of todoSeen) {
      if (diffSeen.has(id)) {
        problems.push(`索引 §2 待办 ${id} 与 §3 差异 ${id} 撞号，改掉其中一个前缀`);
      }
    }

    for (const name of archived) {
      if (!index.includes(`已归档：${name}`) && !index.includes(`已归档：\`${name}\``)) {
        problems.push(`索引 §5 缺少归档记录：已归档：${name}`);
      }
    }
  }

  return { ok: problems.length === 0, problems, archived };
}

export function describeArchiveTarget(docsDir, docName, today = new Date()) {
  const stamp = [
    today.getFullYear(),
    String(today.getMonth() + 1).padStart(2, '0'),
    String(today.getDate()).padStart(2, '0'),
  ].join('-');
  const source = resolve(docsDir, docName);
  const targetName = DATE_PREFIX.test(basename(docName)) ? basename(docName) : `${stamp}-${basename(docName)}`;
  return { source, target: resolve(docsDir, '已归档', targetName) };
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const result = lintPlans('.');
  if (!result.ok) {
    console.error('plans 规则校验失败：');
    for (const problem of result.problems) {
      console.error(`- ${problem}`);
    }
    process.exit(1);
  }
  console.log(`plans 规则校验通过（已归档 ${result.archived.length} 篇）`);
}
