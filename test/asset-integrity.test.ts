import assert from 'node:assert/strict';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import test from 'node:test';

const RAW = 'entry/src/main/resources/rawfile';
const ETS_ROOT = 'entry/src/main/ets';

function sourceFiles(dir: string): string[] {
  const files: string[] = [];
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) {
      files.push(...sourceFiles(path));
    } else if (entry.name.endsWith('.ets') || entry.name.endsWith('.ts')) {
      files.push(path);
    }
  }
  return files;
}

test('every static ${UI_ROOT} artwork reference resolves to a real file', () => {
  const referenced = new Set<string>();
  for (const file of sourceFiles(ETS_ROOT)) {
    const source = readFileSync(file, 'utf8');
    for (const match of source.matchAll(/\$\{UI_ROOT\}\/([A-Za-z0-9_./-]+\.png)/g)) {
      referenced.add(match[1]);
    }
  }
  assert.ok(referenced.size > 50, 'expected the HUD to reference the recovered artwork');
  const missing = [...referenced].filter((asset) => !existsSync(`${RAW}/game_assets/ui/${asset}`));
  assert.deepEqual(missing, [], `missing UI artwork: ${missing.join(', ')}`);
});

test('skill icon fallback points at the real game_assets path', () => {
  const battle = readFileSync(`${ETS_ROOT}/game/BattleView.ets`, 'utf8');
  assert.ok(!battle.includes('ui/window/skill/skill_lightning_icon.png'));
  assert.match(battle, /game_assets\/skills\/skill_lightning_icon[.]png/);
  assert.ok(existsSync(`${RAW}/game_assets/skills/skill_lightning_icon.png`));
});

test('every generated skill / hero asset referenced by content.ts exists', () => {
  const content = readFileSync(`${ETS_ROOT}/game/content.ts`, 'utf8');
  const prefixes = [...content.matchAll(/'game_assets\/[a-z_]+\/skill_[a-z_]+_icon\.png'/g)].map((m) => m[0].slice(1, -1));
  assert.ok(prefixes.length >= 3, 'expected the original skill icons to be mapped');
  for (const path of prefixes) {
    assert.ok(existsSync(`${RAW}/${path}`), path);
  }
});

test('every tower and hero has its recovered artwork and battle animation manifest', () => {
  const originalData = readFileSync(`${ETS_ROOT}/game/originalData.ts`, 'utf8');
  const towerRows = [...originalData.matchAll(/\{"id":(\d+),"type":\d+,"nameId":\d+,.*?"model":"(tower\/[^"]+)"/g)]
    .map((match) => ({ id: match[1], model: match[2] }));
  assert.equal(towerRows.length, 24, 'all 24 original towers must be present');
  for (const tower of towerRows) {
    const previewName = `${tower.model.split('/').pop()}_preview.png`;
    assert.ok(existsSync(`${RAW}/game_assets/towers/${previewName}`), `tower preview ${previewName}`);
    assert.ok(
      existsSync(`${RAW}/game_assets/tower_battle_animations/tower_${tower.id}/tower_${tower.id}.json`),
      `tower ${tower.id} animation manifest`,
    );
  }

  const heroIds = [...new Set([...originalData.matchAll(/"id":(7\d{3}|8\d{3})/g)].map((match) => match[1]))];
  assert.ok(heroIds.length >= 10, 'original hero artwork must be present');
  for (const id of heroIds) {
    assert.ok(existsSync(`${RAW}/game_assets/heroes/hero_${id}.png`), `hero ${id} artwork`);
  }
});
