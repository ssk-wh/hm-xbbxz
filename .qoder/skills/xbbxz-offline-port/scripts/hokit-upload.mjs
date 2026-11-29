import { randomUUID } from 'node:crypto';
import { closeSync, openSync, readSync, statSync } from 'node:fs';
import { basename, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(fileURLToPath(new URL('../../../..', import.meta.url)));
const args = process.argv.slice(2);

function option(name, fallback = '') {
  const prefix = `--${name}=`;
  const assigned = args.find((arg) => arg.startsWith(prefix));
  if (assigned) {
    return assigned.slice(prefix.length);
  }
  const index = args.indexOf(`--${name}`);
  const value = index >= 0 ? args[index + 1] : undefined;
  return value && !value.startsWith('--') ? value : fallback;
}

function usageError(message) {
  console.error(`${message}\n用法: node .qoder/skills/xbbxz-offline-port/scripts/hokit-upload.mjs --hokit=http://<手机IP>:53318 [--hap=<HAP路径>] [--name=<唯一文件名.hap>]`);
  process.exitCode = 1;
}

const hap = resolve(root, option('hap', 'entry/build/default/outputs/default/entry-default-unsigned.hap'));
const hokit = option('hokit').replace(/\/+$/, '');
const name = option('name', basename(hap));

try {
  let base;
  try {
    base = new URL(hokit);
  } catch {
    throw new Error('--hokit 必须是完整的 Hokit WebTransfer 地址。');
  }
  if (!['http:', 'https:'].includes(base.protocol)) {
    throw new Error('--hokit 只支持 http 或 https。');
  }
  if (!name.endsWith('.hap') || name !== basename(name) || name === '.hap') {
    throw new Error('--name 必须是不含路径的 .hap 文件名。');
  }

  const stats = statSync(hap);
  if (!stats.isFile() || stats.size === 0) {
    throw new Error(`HAP 不存在或为空: ${hap}`);
  }

  const endpoint = base.origin;

  async function request(path, init = {}) {
    const response = await fetch(`${endpoint}${path}`, {
      ...init,
      signal: AbortSignal.timeout(300000),
    });
    const text = await response.text();
    if (!response.ok) {
      throw new Error(`${init.method ?? 'GET'} ${path} 失败: HTTP ${response.status} ${text.slice(0, 500)}`);
    }
    return text;
  }

  async function json(path, init = {}) {
    return JSON.parse(await request(path, init));
  }

  async function listFiles(path) {
    const data = await json(`/api/files?path=${encodeURIComponent(path)}`);
    if (!Array.isArray(data.entries)) {
      throw new Error(`Hokit 文件列表响应无效: ${path}`);
    }
    return data.entries;
  }

  const sourcePath = `/uploads/${name}`;
  const destinationPath = `/phone/${name}`;
  if ((await listFiles('/uploads')).some((entry) => entry.path === sourcePath)) {
    throw new Error(`上传区已存在 ${name}；请用新的 --name，避免覆盖手机文件。`);
  }
  if ((await listFiles('/phone')).some((entry) => entry.path === destinationPath)) {
    throw new Error(`下载目录已存在 ${name}；请用新的 --name，避免覆盖手机文件。`);
  }

  const chunkSize = 5 * 1024 * 1024;
  const totalChunks = Math.ceil(stats.size / chunkSize);
  const uploadId = randomUUID();
  const descriptor = openSync(hap, 'r');
  try {
    for (let chunkIndex = 0; chunkIndex < totalChunks; chunkIndex += 1) {
      const offset = chunkIndex * chunkSize;
      const length = Math.min(chunkSize, stats.size - offset);
      const body = Buffer.allocUnsafe(length);
      const bytesRead = readSync(descriptor, body, 0, length, offset);
      if (bytesRead !== length) {
        throw new Error(`读取 HAP 分块 ${chunkIndex + 1}/${totalChunks} 时字节数不足。`);
      }
      const query = new URLSearchParams({
        path: '/uploads',
        filename: name,
        chunkIndex: String(chunkIndex),
        totalChunks: String(totalChunks),
        uploadId,
      });
      await request(`/api/upload?${query}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/octet-stream' },
        body,
      });
      console.log(`上传 ${chunkIndex + 1}/${totalChunks}`);
    }
  } finally {
    closeSync(descriptor);
  }

  const uploaded = (await listFiles('/uploads')).find((entry) => entry.path === sourcePath);
  if (!uploaded || Number(uploaded.size) !== stats.size) {
    throw new Error('上传后的文件大小与本地 HAP 不一致。');
  }

  await request('/api/mv', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ src: sourcePath, dest: destinationPath }),
  });
  const moved = (await listFiles('/phone')).find((entry) => entry.path === destinationPath);
  if (!moved || Number(moved.size) !== stats.size) {
    throw new Error('文件未能完整移动到 Hokit 下载目录。');
  }

  console.log(JSON.stringify({
    name,
    bytes: stats.size,
    chunks: totalChunks,
    destination: destinationPath,
    next: '重开 Hokit，连接并保存设备，在签名页选择下载目录中的该 HAP 并执行。',
  }, null, 2));
} catch (error) {
  usageError(error.message);
}
