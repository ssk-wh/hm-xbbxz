import fs from 'node:fs/promises';
import path from 'node:path';
import process from 'node:process';

const [repository, sha, previewRootArg] = process.argv.slice(2);
if (!repository || !sha) {
  console.error('Usage: node ci-run.mjs <owner/repo> <full-sha> [preview-root]');
  process.exit(64);
}

const repoRoot = path.resolve(process.cwd());
const previewRoot = path.resolve(previewRootArg ?? path.join(repoRoot, '..', 'preview'));
const headers = { Accept: 'application/vnd.github+json', 'User-Agent': 'xbbxz-offline-port-skill' };

async function getJson(url) {
  const response = await fetch(url, { headers });
  if (!response.ok) {
    throw new Error(`GitHub API ${response.status}: ${url}`);
  }
  return response.json();
}

try {
  const runs = await getJson(`https://api.github.com/repos/${repository}/actions/runs?head_sha=${encodeURIComponent(sha)}&per_page=5`);
  const run = runs.workflow_runs?.[0];
  if (!run) {
    console.log(JSON.stringify({ repository, sha, status: 'not_found' }));
    process.exit(0);
  }

  const directory = path.join(previewRoot, `run-${run.id}`);
  await fs.mkdir(directory, { recursive: true });
  await fs.writeFile(path.join(directory, 'run.json'), `${JSON.stringify(run, null, 2)}\n`);

  let artifactCount = null;
  if (run.status === 'completed') {
    const artifacts = await getJson(run.artifacts_url);
    artifactCount = artifacts.total_count;
    await fs.writeFile(path.join(directory, 'artifacts.json'), `${JSON.stringify(artifacts, null, 2)}\n`);
  }

  console.log(JSON.stringify({
    repository,
    sha,
    id: run.id,
    status: run.status,
    conclusion: run.conclusion,
    url: run.html_url,
    artifactCount,
    preview: directory,
  }, null, 2));
} catch (error) {
  console.error(`Failed to query CI metadata: ${error instanceof Error ? error.message : String(error)}`);
  process.exit(1);
}
