import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import test from 'node:test';

function runScript(args: string[], env: NodeJS.ProcessEnv = {}) {
  return new Promise<{ code: number | null; stdout: string; stderr: string }>((resolveRun, reject) => {
    const child = spawn(process.execPath, args, { env: { ...process.env, ...env }, stdio: ['ignore', 'pipe', 'pipe'] });
    let stdout = '';
    let stderr = '';
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { stdout += chunk; });
    child.stderr.on('data', (chunk) => { stderr += chunk; });
    child.on('error', reject);
    child.on('close', (code) => resolveRun({ code, stdout, stderr }));
  });
}

test('uploads a HAP in Hokit chunks, verifies it and moves it without overwriting', { timeout: 30000 }, async () => {
  const temp = mkdtempSync(join(tmpdir(), 'xbbxz-hokit-upload-'));
  const hap = join(temp, 'test.hap');
  const bytes = Buffer.alloc(5 * 1024 * 1024 + 257, 0x5a);
  writeFileSync(hap, bytes);

  const files = new Map<string, Buffer>();
  const chunks = new Map<string, Buffer[]>();
  const server = createServer(async (request, response) => {
    response.setHeader('Content-Type', 'application/json');
    const url = new URL(request.url ?? '/', 'http://127.0.0.1');
    try {
      if (request.method === 'GET' && url.pathname === '/api/files') {
        const directory = url.searchParams.get('path') ?? '';
        const prefix = directory === '/' ? '/' : `${directory}/`;
        const entries = [...files.entries()]
          .filter(([path]) => path.startsWith(prefix))
          .map(([path, content]) => ({ name: path.slice(prefix.length), path, size: content.length, isDir: false }));
        response.end(JSON.stringify({ entries }));
        return;
      }
      if (request.method === 'POST' && url.pathname === '/api/upload') {
        const parts = [];
        for await (const chunk of request) {
          parts.push(chunk);
        }
        const uploadId = url.searchParams.get('uploadId') ?? '';
        const chunkIndex = Number(url.searchParams.get('chunkIndex'));
        const totalChunks = Number(url.searchParams.get('totalChunks'));
        const list = chunks.get(uploadId) ?? [];
        list[chunkIndex] = Buffer.concat(parts);
        chunks.set(uploadId, list);
        if (chunkIndex === totalChunks - 1) {
          assert.equal(list.length, totalChunks);
          files.set(`/uploads/${url.searchParams.get('filename') ?? ''}`, Buffer.concat(list));
        }
        response.end(JSON.stringify({ success: true }));
        return;
      }
      if (request.method === 'POST' && url.pathname === '/api/mv') {
        const parts = [];
        for await (const chunk of request) {
          parts.push(chunk);
        }
        const { src, dest } = JSON.parse(Buffer.concat(parts).toString('utf8'));
        const content = files.get(src);
        assert.ok(content);
        assert.equal(content.length, bytes.length);
        files.set(dest, content);
        files.delete(src);
        response.end(JSON.stringify({ success: true }));
        return;
      }
      response.statusCode = 404;
      response.end(JSON.stringify({ message: `Not found: ${request.method} ${request.url}` }));
    } catch (error) {
      response.statusCode = 500;
      response.end(JSON.stringify({ message: error.message }));
    }
  });

  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const address = server.address();
  assert.ok(address && typeof address === 'object');
  const base = `http://127.0.0.1:${address.port}`;
  const script = resolve('.agent/skills/xbbxz-offline-port/scripts/hokit-upload.mjs');
  const args = [script, `--hap=${hap}`, `--hokit=${base}`, '--name=unique.hap'];
  const env = { NO_PROXY: '127.0.0.1,localhost', no_proxy: '127.0.0.1,localhost' };

  try {
    const first = await runScript(args, env);
    assert.equal(first.code, 0, first.stderr);
    assert.match(first.stdout, /上传 1\/2/);
    assert.match(first.stdout, /"destination": "\/phone\/unique[.]hap"/);
    assert.equal(files.get('/phone/unique.hap')?.length, bytes.length);

    const second = await runScript(args, env);
    assert.equal(second.code, 1);
    assert.match(second.stderr, /下载目录已存在 unique[.]hap/);
    assert.equal(files.get('/phone/unique.hap')?.length, bytes.length);
  } finally {
    await new Promise<void>((resolveClose) => server.close(() => resolveClose()));
    rmSync(temp, { recursive: true, force: true });
  }
});
