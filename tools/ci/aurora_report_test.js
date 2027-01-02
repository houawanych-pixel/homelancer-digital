// v13.663: the floating Aurora takes a problem report. Runs web/aurora/aurora.js with the real page's styles, report box
// and start call (cut from web_shell.html) in a phone-size browser. Needs playwright. node tools/ci/aurora_report_test.js
const { chromium } = require('playwright'), fs = require('fs'), path = require('path'), R = path.join(__dirname, '../..');
const sh = fs.readFileSync(R + '/web_shell.html', 'utf8'), cut = (a, b) => { const i = sh.indexOf(a), j = sh.indexOf(b, i); if (i < 0 || j < 0) throw Error('not in the shell: ' + a); return sh.slice(i, j); };
const html = '<!doctype html><body><canvas id="canvas"></canvas><script>' + cut('window.hlDiag = {', '</script>') + '</script><script src="http://t.test/aurora/aurora.js"></script>'
  + cut('<style>\n/* v13.608', '<script>window.__engine') + '<script>window.__hlAurora={version:"T",screen:"flight",state:"flying",facts:"Jobs. On the board.",report:"GAME REPORT LINE",buttons:{cloak:"CLOAK",form:"TRANSFORM",slot_0:"MISSILE 1"}};' + cut('function hlAuroraStart()', '\n  }\n') + '\n  }\nhlAuroraStart();</script>';
(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 915, height: 412 } }); let brain = 0, bad = 0;
  await p.route('**/*', r => { const u = r.request().url(); if (u === 'http://t.test/') return r.fulfill({ contentType: 'text/html', body: html }); if (u.includes('/aurora/')) { const f = R + '/web/aurora/' + path.basename(u.split('?')[0]); return fs.existsSync(f) ? r.fulfill({ path: f }) : r.abort(); } if (u.includes('echo-brain')) { brain++; return r.fulfill({ contentType: 'application/json', body: '{"choices":[{"message":{"content":"Just a chat answer."}}]}' }); } return r.abort(); });
  p.on('pageerror', e => { bad++; console.log('PAGE ERROR', e.message); });
  const ok = (n, v) => { if (!v) bad++; console.log((v ? 'PASS ' : 'FAIL ') + n); };
  const fresh = async () => { await p.goto('http://t.test/'); await p.waitForFunction(() => window.AURORA && window.AURORA.ui); brain = 0; await p.evaluate(() => window.AURORA.ui.enter(true)); };
  const box = () => p.evaluate(() => { const d = document.getElementById('hlReport'); return d && d.style.display !== 'none' ? d.querySelector('textarea').value : ''; });
  const said = () => p.evaluate(() => [...document.querySelectorAll('#aul .hers')].pop().textContent), ask = q => p.evaluate(q => window.AURORA.ui.ask(q), q);
  for (const q of ['report a problem', 'Aurora, can you help me report a problem', 'I have a bug to report', 'something is wrong', 'give me a code block']) {
    await fresh(); await ask(q); ok('"' + q + '": she asks what went wrong', /what went wrong/i.test(await said()) && !await box() && !brain);
    await ask('I blew up the ship and the mission did not finish'); const t = await box(); ok('   then the report is on screen with his words and the game’s state', t.includes('I blew up the ship') && t.includes('GAME REPORT LINE'));
  }
  for (const q of ['the screen went black', 'report a problem, the door will not open on deck two']) { await fresh(); await ask(q); ok('"' + q + '": written up at once', (await box()).includes(q)); }
  for (const q of ['where do I go next', 'what is the problem with the Imperium', 'who do I report to']) { await fresh(); await ask(q); ok('"' + q + '": just an answer', !await box() && brain > 0); }
  await fresh(); await p.waitForTimeout(400); if (process.env.SHOT) await p.screenshot({ path: process.env.SHOT.replace('.png', '_win.png') });
  const w = await p.locator('#aur').boundingBox(); ok('her window is small (' + Math.round(w.width) + 'x' + Math.round(w.height) + ')', w.width <= 130 && w.height <= 192);
  await p.locator('#hlrep').click({ timeout: 3000 }); ok('the REPORT button: she asks what went wrong', /what went wrong/i.test(await said()));
  await ask('the door is stuck'); ok('   and writes it up', (await box()).includes('the door is stuck'));
  await fresh(); await p.locator('#hlrep').click(); await p.locator('#hlrep').click(); await p.waitForTimeout(300); ok('REPORT twice: written up without a word', (await box()).includes('GAME REPORT LINE'));
  for (const [q, k] of [['what does the cloak button do', 'cloak'], ['where is transform', 'form'], ['where do I go next', '']]) { await fresh(); await p.waitForTimeout(300); await ask(q); ok('"' + q + '" lights up ' + (k || 'nothing'), (await p.evaluate(() => window.__hlGlow || '')) === k && await p.evaluate(() => document.getElementById('aur').open)); }
  await fresh(); await ask('the screen went black'); await p.locator('#hlRepCopy').click({ timeout: 3000 }); await p.waitForTimeout(300); ok('COPY can be tapped and says COPIED', (await p.locator('#hlRepCopy').textContent()) === 'COPIED');
  ok('2 x 2 needs no brain', await p.evaluate(() => window.AURORA.lookup('what is 2 x 2?')) === '2 times 2 is 4.');   // v13.665
  ok('she may talk about anything, and still knows the game', await p.evaluate(() => { const t = window.AURORA.system('what jobs are there?'); return /talk to you about anything/.test(t) && /Jobs\. On the board/.test(t); }));
  if (process.env.SHOT) { await p.waitForTimeout(500); await p.screenshot({ path: process.env.SHOT }); }
  await p.locator('#hlRepClose').click();
  // v13.666: a call comes up on top of her; her mic shuts; she is back after, or when her round button is tapped
  await p.addInitScript(() => { window.SpeechRecognition = class { start() { window.__mic = 1; } abort() { window.__mic = 0; } }; });
  const C = on => p.evaluate(on => { window.__hlComms = { r: .995, l: .876, t: .344, b: .657, on, talk: on }; }, on), vis = () => p.locator('#aumic').isVisible(), st = () => p.evaluate(() => [window.__mic | 0, window.__hlAurOpen, window.__hlQuiet]);
  await fresh(); await C(false); await p.evaluate(() => window.AURORA.ui.enter()); await p.waitForTimeout(400); const q0 = await p.locator('#aur').boundingBox();
  ok('she stands where the calls come up, just over COMMS (bottom ' + Math.round(q0.y + q0.height) + ')', Math.abs(q0.y + q0.height - 271) < 3 && q0.x + q0.width > 900 && q0.y > 80 && await vis() && (await st()).join() === '1,1,2');
  if (process.env.SHOT) await p.screenshot({ path: process.env.SHOT.replace('.png', '_her.png') });
  await C(true); await p.waitForTimeout(400); const rb = await p.locator('#aurb').boundingBox();
  ok('a call comes in: she is out of its way, mic shut, the game can be heard, her button off the picture', !await vis() && (await st()).join() === '0,0,0' && rb.y + rb.height <= .344 * 412);
  await C(false); await p.waitForTimeout(400); ok('the call ends: she is back and listening', await vis() && (await st()).join() === '1,1,2');
  await C(true); await p.waitForTimeout(400); await p.locator('#aurb').click(); await p.waitForTimeout(400); ok('her button during a call brings her to the front', await vis() && (await st())[0] === 1);
  await fresh(); await ask('the screen went black'); await p.locator('#hlRepClose').click(); ok('CLOSE puts it away', !await box()); await b.close(); process.exit(bad ? 1 : 0);
})();
