import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import test from 'node:test';
import { heroDefinitions, skills, towerDefinitions } from '../entry/src/main/ets/game/content';
import { UI_ROOT, WORLD_CHAPTER_ART, WORLD_NODES, heroAnimation, heroAnimationDisplaySize, heroAnimationFrames, heroPortrait, uiScale, worldNodeRect } from '../entry/src/main/ets/ui/uiLayout';

const RAW = 'entry/src/main/resources/rawfile';

test('registers the original loading entrance world map and battle flow', () => {
  const pages = JSON.parse(readFileSync('entry/src/main/resources/base/profile/main_pages.json', 'utf8'));
  assert.deepEqual(pages.src, ['pages/Loading', 'pages/Index', 'pages/WorldMap', 'pages/Battle']);
  const ability = readFileSync('entry/src/main/ets/entryability/EntryAbility.ets', 'utf8');
  assert.match(ability, /loadContent\('pages\/Loading'/);
  const loading = readFileSync('entry/src/main/ets/pages/Loading.ets', 'utf8');
  assert.match(loading, /loadingbg_ovs_cn\/loading_bg[.]png/);
  assert.match(loading, /replaceUrl\(\{ url: 'pages\/Index' \}\)/);
  const entrance = readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.match(entrance, /button_construct[.]png/);
  assert.match(entrance, /Text\(`\$\{this[.]profile[.]coins\}`\)/);
  assert.doesNotMatch(entrance, /Text\('25'\)/);
  assert.match(entrance, /url: 'pages\/WorldMap'/);
  assert.match(entrance, /url: 'pages\/Battle'/);
  const map = readFileSync('entry/src/main/ets/pages/WorldMap.ets', 'utf8');
  assert.match(map, /AppStorage[.]set\('worldChapter'/);
  assert.match(map, /router[.]back\(\)/);
  const storage = readFileSync('entry/src/main/ets/game/storage.ets', 'utf8');
  assert.match(storage, /readNumber\('coins', profile[.]coins\)/);
  assert.match(storage, /putSync\('coins', profile[.]coins\)/);
  assert.match(storage, /readBoolean\('entranceGuideCompleted', false\)/);
  assert.match(storage, /putSync\('entranceGuideCompleted', profile[.]entranceGuideCompleted\)/);
});

test('shows the original first entrance guide and persists completion', () => {
  const entrance = readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.match(entrance, /guideVisible = !this[.]profile[.]entranceGuideCompleted/);
  assert.match(entrance, /if \(this[.]guideVisible\)/);
  assert.match(entrance, /buildEntranceGuide/);
  assert.match(entrance, /button_construct[.]png/);
  assert.match(entrance, /Text\(`开始第 \$\{this[.]selectedLevel\} 关`\)/);
  assert.match(entrance, /startSelectedLevel\(\)/);
  assert.match(entrance, /profile[.]entranceGuideCompleted = true/);
  assert.match(entrance, /this[.]saveProfile\(\)/);
  assert.match(entrance, /重播新手引导/);
  assert.match(entrance, /Text\('指挥官，敌人已经靠近了，\\n快建造炮塔'\)/);
  assert.match(entrance, /private buildEntranceGuide\(\)[\s\S]*?[.]hitTestBehavior\(HitTestMode[.]Default\)[\s\S]*?[.]onClick\(\(\) => this[.]startSelectedLevel\(\)\)[\s\S]*?private heroAnimationImages/);
  assert.doesNotMatch(entrance, /[.]onClick\(\(\) => \{\}\)/);
  for (const asset of ['bubble1.png', 'cricleshine.png', 'finger.png']) {
    const path = `${RAW}/${UI_ROOT}/ui/window/guide/${asset}`;
    assert.ok(existsSync(path), asset);
    const png = readFileSync(path);
    assert.deepEqual(Array.from(png.subarray(0, 8)), [137, 80, 78, 71, 13, 10, 26, 10]);
  }
});

test('uses recovered world map node geometry and chapter artwork', () => {
  assert.equal(WORLD_NODES.length, 16);
  assert.deepEqual(WORLD_NODES[0], { x: -62.8, y: -396 });
  assert.deepEqual(WORLD_NODES[15], { x: 213.2, y: 447.1 });
  assert.equal(WORLD_CHAPTER_ART.length, 5);
  for (const art of WORLD_CHAPTER_ART) {
    assert.ok(existsSync(`${RAW}/${UI_ROOT}/ui/window/worldmap/${art}`));
  }
  assert.deepEqual(worldNodeRect(0), { x: -104.8, y: -438, width: 84, height: 84 });
});

test('keeps all original entrance portraits available with the correct hero mapping', () => {
  assert.equal(heroPortrait('hero_11'), `${UI_ROOT}/ui/icon/record/active/12.png`);
  assert.equal(heroPortrait('hero_12'), `${UI_ROOT}/ui/icon/record/active/11.png`);
  assert.equal(heroPortrait('hero_7006'), `${UI_ROOT}/ui/icon/record/active/monkey_6.png`);
  assert.equal(heroPortrait('hero_8001'), `${UI_ROOT}/ui/icon/record/active/peng_1.png`);
  assert.equal(new Set(heroDefinitions.map((hero) => heroPortrait(hero.id))).size, 24);
  for (const hero of heroDefinitions) {
    assert.ok(existsSync(`${RAW}/${heroPortrait(hero.id)}`), heroPortrait(hero.id));
  }
  for (const item of [...skills, ...towerDefinitions]) {
    assert.ok(existsSync(`${RAW}/${item.asset}`), item.asset);
  }
});

test('ships complete RGBA UI Spine loops with undistorted hero previews', () => {
  let totalFrames = 0;
  for (const hero of heroDefinitions) {
    const animation = heroAnimation(hero.id)!;
    const frames = heroAnimationFrames(hero.id);
    assert.ok(animation, hero.id);
    assert.equal(frames.length, animation.frameCount, hero.id);
    assert.equal(frames[0], `game_assets/hero_animations/hero_${hero.sourceId}/frame_000.png`);
    assert.equal(frames[frames.length - 1],
      `game_assets/hero_animations/hero_${hero.sourceId}/frame_${String(animation.frameCount - 1).padStart(3, '0')}.png`);
    for (const frame of frames) {
      assert.ok(existsSync(`${RAW}/${frame}`), frame);
    }
    const png = readFileSync(`${RAW}/${frames[0]}`);
    assert.deepEqual(Array.from(png.subarray(0, 8)), [137, 80, 78, 71, 13, 10, 26, 10]);
    assert.equal(png.readUInt32BE(16), animation.width, hero.id);
    assert.equal(png.readUInt32BE(20), animation.height, hero.id);
    assert.equal(png[25], 6, hero.id);
    const display = heroAnimationDisplaySize(hero.id, 112);
    assert.ok(Math.max(display.width, display.height) <= 112.000001, hero.id);
    assert.ok(Math.abs(display.width / display.height - animation.width / animation.height) < 0.000001, hero.id);
    totalFrames += frames.length;
  }
  assert.equal(totalFrames, 950);
  assert.equal(heroAnimation('hero_9999'), undefined);
  assert.deepEqual(heroAnimationFrames('hero_9999'), []);
  assert.deepEqual(heroAnimationDisplaySize('hero_9999', 112), { width: 112, height: 112 });
  const entrance = readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.match(entrance, /ImageAnimator\(\)/);
  assert.match(entrance, /[.]iterations\(-1\)/);
  assert.match(entrance, /buildHeroAnimation/);
});

test('keeps entrance decoration from blocking the construct button hit area', () => {
  const entrance = readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  // boarder.png 是覆盖整屏底部的装饰图，默认参与命中测试会抢走底部按钮的点击。
  const boarders = entrance.match(/Image\(\$rawfile\(`\$\{UI_ROOT\}\/ui\/window\/entrance\/boarder[.]png`\)\)[\s\S]*?(?=\n\s{6}Image|\n\s{2}[})])/g) ?? [];
  assert.equal(boarders.length, 2);
  for (const boarder of boarders) {
    assert.match(boarder, /[.]hitTestBehavior\(HitTestMode[.]None\)/);
  }
  // “开始第 N 关”文字是玩家实际看到的入口，必须自身可点，而不只是靠下层按钮。
  assert.match(entrance, /Text\(`开始第 \$\{this[.]selectedLevel\} 关`\)[\s\S]*?[.]onClick\(\(\) => this[.]startSelectedLevel\(\)\)/);
});

test('uses ArkTS supported component state and builder syntax', () => {
  for (const name of ['Index', 'WorldMap']) {
    const source = readFileSync(`entry/src/main/ets/pages/${name}.ets`, 'utf8');
    assert.match(source, /@State private uiFactor: number/);
    assert.doesNotMatch(source, /@State private scale: number/);
    assert.doesNotMatch(source, /: \{ x: number; y: number \}/);
  }
  const entrance = readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.match(entrance, /[.]rotate\(\{ angle: 180 \}\)/);
});

test('builds every battle HUD section from recovered artwork', () => {
  const assets = [
    'ui/window/upgrade/button_actived.png',
    'ui/window/upgrade/button_close.png',
    'ui/window/upgrade/button_master.png',
    'ui/window/upgrade/tower_expert_bg.png',
    'ui/window/upgrade/tower_shadow.png',
    'ui/window/entrance/map_button_bg2.png',
    'ui/window/entrance/icon_coin.png',
    'ui/window/entrance/hp_red.png',
    'ui/window/entrance/button_menu.png',
    'ui/window/skill/skill_button_bg_new.png',
    'ui/window/skill/skill_progress_bg.png',
    'ui/window/skill/skill_progress_bar.png',
    'ui/window/level/hint_normal_bg.png',
    'ui/window/level/hint_pass_bg.png',
    'ui/window/level/hint_pass_title.png',
    'ui/window/level/hint_pass_wing.png',
    'ui/window/level/hint_pass_flag.png',
    'ui/window/level/hint_fail_bg.png',
    'ui/window/level/hint_fail_title.png',
    'ui/window/level/hint_fail_wing.png',
    'ui/window/level/hint_fail_flag.png',
  ];
  for (const asset of assets) {
    assert.ok(existsSync(`${RAW}/${UI_ROOT}/${asset}`), asset);
  }
  const battle = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');
  for (const builder of ['buildTopBar', 'buildBottomBar', 'buildBuildTray', 'buildTowerPanel', 'buildPauseOverlay', 'buildResultOverlay']) {
    assert.match(battle, new RegExp(`private ${builder}\\(\\)`));
  }
  assert.match(battle, /@State (?:private )?uiFactor: number/);
  assert.match(battle, /engine[.]castSkill\(skill[.]id\)/);
  assert.match(battle, /engine[.]sellSelected\(\)/);
  assert.match(battle, /skillEnergy \/ MAX_SKILL_ENERGY/);
  assert.match(battle, /createEngine\(profile[.]coins\)/);
  assert.match(battle, /saveCoins\(this[.]engine[.]gold\)/);
  assert.match(battle, /HitTestMode[.]Transparent/);
  assert.doesNotMatch(battle, /Button\('开始战斗'\)/);
  assert.doesNotMatch(battle, /[.]onClick\(\(\) => \{\s*(?:const|let|var)\s/);
});

test('starts the battle automatically like the original instead of waiting for a button', () => {
  const engine = readFileSync('entry/src/main/ets/game/engine.ts', 'utf8');
  // 原版没有「开始战斗」按钮：进关后倒计时结束自动开波。
  assert.match(engine, /const PREPARATION_SECONDS = \d+/);
  assert.match(engine, /private updatePreparation\(deltaSeconds: number\)/);
  assert.match(engine, /this[.]preparationElapsed >= PREPARATION_SECONDS/);
  assert.match(engine, /this[.]startWave\(\)/);
  // 波次结束后回到准备阶段要重置倒计时。
  assert.match(engine, /this[.]preparationElapsed = 0/);
});

test('scales the recovered 750 by 1334 canvas without distortion', () => {
  assert.equal(uiScale(750, 1334, 1), 1);
  assert.equal(uiScale(1500, 2668, 2), 1);
  assert.ok(Math.abs(uiScale(360, 800, 3) - 0.16) < 0.000001);
  assert.equal(uiScale(10, 10, 1), 0.1);
});
