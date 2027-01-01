// Plays the built web app in headless Chromium and reports what happened.
// It finds things on screen by their accessibility labels, the same labels a
// screen reader would speak, and taps them like a mouse would.
//
// Needs Node with Playwright (both are present in the cloud environment) and
// a release build in build/web made with the flags in the deploy workflow:
//
//   node tool/browser_check.js                      a tour of the board, 780x360, 4 players
//   node tool/browser_check.js --size 1280x800      another screen size
//   node tool/browser_check.js --players 2          another number of players
//   node tool/browser_check.js --game               also play a whole game to the end
//   node tool/browser_check.js --js                 load the JavaScript build, as Firefox and Safari do
//   node tool/browser_check.js --look prototype     in the look with that id, as if it had been chosen before
//   node tool/browser_check.js --shots <folder>     save a screenshot of each step there, and
//                                                   film some moves: eight frames to a sheet
//   node tool/browser_check.js --url <address>      check a deployed copy instead of build/web
//
// It prints the build id shown on the set-up screen, and exits with status 1
// if anything went wrong.

const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium, devices } = require('playwright');

const args = process.argv.slice(2);
const option = (name, fallback) => {
  const at = args.indexOf(name);
  return at >= 0 && at + 1 < args.length ? args[at + 1] : fallback;
};
const [width, height] = option('--size', '780x360').split('x').map(Number);
const players = Number(option('--players', '4'));
const shots = option('--shots', null);
const tag = `${width}x${height}-${players}p`;
const forceJs = args.includes('--js');
const wholeGame = args.includes('--game');
const look = option('--look', null);
const deployed = option('--url', null);
// What the game is called at the head of its screens.
const named = look === null || look === 'plunder' ? 'Plunder' : 'Luminor';
// In Plunder a patron is called a pirate, and is recruited. The look is changed on the
// way, so either will do.
const choosePatron = /^Choose (patron|pirate): /;
const takePatron = /^(Take patron|Recruit)$/;
const root = path.resolve(__dirname, '..', 'build', 'web');

const types = {
  '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png',
  '.webp': 'image/webp', '.ttf': 'font/ttf', '.otf': 'font/otf', '.csv': 'text/csv',
};
const loaded = [];
const server = http.createServer((request, response) => {
  let file = decodeURIComponent(new URL(request.url, 'http://x').pathname);
  if (!file.startsWith('/luminor/')) { response.writeHead(404); response.end(); return; }
  file = file.slice('/luminor'.length);
  if (file.endsWith('/')) file += 'index.html';
  const full = path.join(root, file);
  if (!full.startsWith(root) || !fs.existsSync(full) || fs.statSync(full).isDirectory()) {
    response.writeHead(404); response.end(); return;
  }
  let body = fs.readFileSync(full);
  if (forceJs && file === '/index.html') {
    // Switch WebAssembly off in the loader, which is what it does by itself
    // in browsers other than Chromium.
    const call = '_flutter.loader.load({';
    const html = body.toString('utf8');
    if (!html.includes(call)) throw new Error('loader call not found in index.html');
    body = Buffer.from(html.replace(call, call + 'config: {wasmAllowList: {blink: false}},'));
  }
  response.writeHead(200, { 'Content-Type': types[path.extname(full)] || 'application/octet-stream' });
  response.end(body);
});

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const escape = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const exactly = (label) => new RegExp('^' + escape(label) + '$');

async function main() {
  if (deployed && forceJs) throw new Error('--js only works with the local build.');
  if (!deployed && !fs.existsSync(path.join(root, 'index.html'))) {
    throw new Error('No build found in build/web. Build the web app first.');
  }
  if (shots) fs.mkdirSync(shots, { recursive: true });
  if (!deployed) await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const url = deployed || `http://127.0.0.1:${server.address().port}/luminor/`;
  // A deployed copy is reached through the proxy the environment provides.
  const proxy = deployed && process.env.HTTPS_PROXY ? { server: process.env.HTTPS_PROXY } : undefined;
  const browser = await chromium.launch({ proxy });
  const context = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 2 });
  // The lights in the tokens are steady but for the step that is about them.
  // The cloud environment has no graphics chip, and takes a good part of a
  // second for each picture of the screen: lights that go up and down all the
  // time would hold everything up.
  const chosenBefore = (id) => {
    if (id && localStorage.getItem('luminor.look') === null) localStorage.setItem('luminor.look', JSON.stringify(id));
    if (localStorage.getItem('luminor.pulse') === null) localStorage.setItem('luminor.pulse', JSON.stringify('steady'));
  };
  await context.addInitScript(chosenBefore, look);
  await context.addInitScript(() => {
    window.firstFrame = false;
    window.addEventListener('flutter-first-frame', () => { window.firstFrame = true; });
    // There is no on-screen keyboard here, so one is imitated. A keyboard
    // makes the visible part of the page (the visual viewport) shorter and
    // says so. showKeyboard(height) does the same, with a stand-in for the
    // visual viewport that the page reads its size from.
    const real = window.visualViewport;
    const told = new EventTarget();
    const shorter = {
      keyboard: 0,
      get width() { return real.width; },
      get height() { return real.height - this.keyboard; },
      get offsetLeft() { return 0; }, get offsetTop() { return 0; },
      get pageLeft() { return 0; }, get pageTop() { return 0; },
      get scale() { return 1; },
      addEventListener: (...all) => told.addEventListener(...all),
      removeEventListener: (...all) => told.removeEventListener(...all),
      dispatchEvent: (event) => told.dispatchEvent(event),
    };
    real.addEventListener('resize', () => told.dispatchEvent(new Event('resize')));
    Object.defineProperty(window, 'visualViewport', { get: () => shorter, configurable: true });
    window.showKeyboard = (height) => { shorter.keyboard = height; told.dispatchEvent(new Event('resize')); };
  });
  const page = await context.newPage();
  const problems = [];
  const elsewhere = new Set();
  page.on('console', (message) => { if (message.type() === 'error') problems.push(message.text().slice(0, 300)); });
  page.on('pageerror', (error) => problems.push('page error: ' + error.message.slice(0, 300)));
  // A picture that is missing is drawn without, so nobody would notice.
  page.on('response', (response) => {
    if (response.status() >= 400) problems.push(`${response.status()} for ${new URL(response.url()).pathname}`);
  });
  page.on('request', (request) => {
    const origin = new URL(request.url()).origin;
    if (origin !== new URL(url).origin) elsewhere.add(origin);
    if (/main\.dart\.[0-9a-f]+\.(wasm|js)$/.test(request.url())) loaded.push(path.extname(request.url()).slice(1));
  });

  // Flutter draws on a canvas. Its accessibility tree, which is what this
  // script reads and taps, only appears once its hidden switch is clicked.
  const open = async (tab = page) => {
    await tab.waitForFunction(() => window.firstFrame, null, { timeout: 60000 });
    await sleep(500);
    await tab.evaluate(() => {
      const button = document.querySelector('flt-semantics-placeholder');
      const box = button.getBoundingClientRect();
      button.dispatchEvent(new MouseEvent('click', {
        bubbles: true, cancelable: true,
        clientX: box.left + box.width / 2, clientY: box.top + box.height / 2,
      }));
      window.labelOf = (node) => {
        const spoken = node.getAttribute('aria-label');
        if (spoken) return spoken.trim();
        if (node.querySelector('flt-semantics')) return null;
        const input = node.querySelector('input,textarea');
        return ((input && input.getAttribute('aria-label')) || node.textContent || '').trim() || null;
      };
    });
    await sleep(800);
  };
  const labels = (tab = page) => tab.evaluate(
    () => [...document.querySelectorAll('flt-semantics')].map(window.labelOf).filter(Boolean));
  const find = (pattern, tab = page) => tab.evaluate((source) => {
    const wanted = new RegExp(source);
    for (const node of document.querySelectorAll('flt-semantics')) {
      const label = window.labelOf(node);
      if (label && wanted.test(label)) {
        const box = node.getBoundingClientRect();
        return {
          label, x: box.left + box.width / 2, y: box.top + box.height / 2,
          tappable: node.hasAttribute('flt-tappable'),
        };
      }
    }
    return null;
  }, pattern.source);
  // What to say when something expected is not on screen: the labels that
  // tell whose turn it is and what the game is waiting for.
  const lost = async (pattern) => new Error(
    'nothing on screen is labelled ' + pattern + '\n  On screen: ' + (await labels()).filter((label) =>
      /, to play:|^Staged: |^(Take|Buy|Reserve.*|Give back|Skip turn|Exit)$|^Keeping/.test(label)
        || choosePatron.test(label) || takePatron.test(label)).join(' | '));
  const tap = async (pattern) => {
    const target = await find(pattern);
    if (!target) throw await lost(pattern);
    await page.mouse.click(target.x, target.y);
    await sleep(140);
    return target.label;
  };
  const picture = (name) => page.screenshot({ path: path.join(shots, `${name}-${tag}.png`) });
  // Films what the page draws while [action] runs and for a moment after,
  // and saves eight of the frames side by side, each with its time. This is
  // how to see pieces on their way: a screenshot is too slow to catch them.
  const debugging = await context.newCDPSession(page);
  const film = async (name, action, lasting = 2400) => {
    const frames = [];
    const keep = (event) => {
      frames.push({ at: event.metadata.timestamp, data: event.data });
      debugging.send('Page.screencastFrameAck', { sessionId: event.sessionId }).catch(() => {});
    };
    debugging.on('Page.screencastFrame', keep);
    await debugging.send('Page.startScreencast', { format: 'png', everyNthFrame: 1 });
    await sleep(120);
    const from = Date.now() / 1000 - 0.02;
    const result = await action();
    await sleep(lasting);
    await debugging.send('Page.stopScreencast');
    debugging.off('Page.screencastFrame', keep);
    const during = frames.filter((frame) => frame.at >= from);
    if (during.length < 2) return result;
    const count = Math.min(8, during.length);
    const picked = [];
    for (let i = 0; i < count; i++) picked.push(during[Math.round(i * (during.length - 1) / (count - 1))]);
    const sheet = await browser.newPage({
      viewport: { width: width * 2 + 12, height: (height + 22) * Math.ceil(count / 2) + 4 },
    });
    await sheet.setContent('<body style="margin:4px;background:#000;color:#fff;font:12px sans-serif">' +
      picked.map((frame) => '<div style="display:inline-block;margin:0 2px 2px 0"><div>' +
        Math.round((frame.at - during[0].at) * 1000) + ' ms</div><img width="' + width + '" height="' + height +
        '" src="data:image/png;base64,' + frame.data + '"></div>').join('') + '</body>');
    await sheet.screenshot({ path: path.join(shots, `${name}-${tag}.png`) });
    await sheet.close();
    return result;
  };
  // A screenshot of the table at rest: pieces sent to the staging area take
  // a moment to get there.
  const shot = async (name) => {
    await sleep(1000);
    if (shots) await picture(name);
  };
  const expect = (condition, what) => {
    console.log(`${condition ? 'ok  ' : 'FAIL'} ${what}`);
    if (!condition) problems.push(what);
  };
  const toPlay = async () => (await labels()).find((label) => /, to play:/.test(label)) || '';
  // Whose move it is, going by the labels on screen: the player marked as
  // the one to play or, while a sheet hides the hands, the player the sheet
  // is for.
  const whoseMove = (all) => {
    for (const label of all) {
      const found = label.match(/^(.*), to play:/)
        || label.match(/^(.*): over \d+ tokens, /)
        || label.match(/^(.*): (?:choose one patron|recruit one pirate)$/);
      if (found) return found[1];
    }
    return '';
  };
  // Taps a button that makes a move, and waits until the move has been
  // carried out on the table. The pieces take a moment to travel; when they
  // have landed, either the mark of the player to move passes on or a sheet
  // comes up. With [filmed], the move is filmed under that name.
  const confirm = async (pattern, filmed) => {
    const mover = whoseMove(await labels());
    const target = await find(pattern);
    if (!target) throw await lost(pattern);
    const click = () => page.mouse.click(target.x, target.y);
    if (filmed && shots) await film(filmed, click); else await click();
    // A button on a sheet takes its sheet with it: that one has to go
    // before another sheet for the same player counts.
    const onSheet = (label) => label === 'Give back' || takePatron.test(label);
    let closing = onSheet(target.label);
    for (let waited = 0; waited < 5000; waited += 50) {
      await sleep(50);
      const all = await labels();
      if (all.includes('Game over')) break;
      const now = whoseMove(all);
      if (now && now !== mover) break;
      if (closing && all.includes(target.label)) continue;
      closing = false;
      if (all.some(onSheet)) break;
    }
    await sleep(150);
    return target.label;
  };
  // The scores: what each player has points for, going by the labels of the
  // cards and patrons that are out, and what their hand says they have.
  const scored = async () => {
    const found = {};
    for (const label of await labels()) {
      const total = label.match(/^(.*?)(?:, to play|, finished|, \d(?:st|nd|rd|th))?: (\d+) points/);
      if (total) (found[total[1]] ||= { pieces: 0, sum: 0, none: false }).total = Number(total[2]);
      const piece = label.match(/^(.*) scores: .*?(\d+) points?/);
      if (piece) {
        const player = (found[piece[1]] ||= { pieces: 0, sum: 0, none: false });
        player.pieces++;
        player.sum += Number(piece[2]);
      }
      const none = label.match(/^(.*) has no points$/);
      if (none) (found[none[1]] ||= { pieces: 0, sum: 0 }).none = true;
    }
    return Object.values(found);
  };
  // Gets the scores out, checks that they add up to what the hands say, and
  // puts them away again. With [filmed], they are filmed coming out.
  const checkScores = async (when, name, filmed) => {
    const before = await position();
    const button = await find(/^Scores$/);
    const press = () => page.mouse.click(button.x, button.y);
    if (filmed && shots) await film(filmed, press); else await press();
    await shot(name);
    const all = await scored();
    expect(all.length === players && all.every((player) => player.sum === player.total && player.none === (player.total === 0)),
      `${when}, what each player has points for adds up to their points: ${all.map((player) => `${player.pieces} for ${player.sum}`).join(', ')}`);
    expect(!(await labels()).some((label) => /^Market: |^Menu/.test(label)), 'and the table is covered meanwhile');
    await press();
    await sleep(900);
    expect((await position()) === before && !(await labels()).some((label) => / scores: | has no points$/.test(label)),
      'a second tap in the same place puts them away, with nothing changed');
  };
  // With the game over, looks through the largest deck, dragging its cards
  // off it and back, and at the reserved cards of whoever has any.
  const checkSecrets = async () => {
    const before = await position();
    const decks = (await labels()).map((label) => label.match(/^Tier (\d) deck, (\d+) cards left$/)).filter(Boolean)
      .map(([label, tier, left]) => ({ label, tier, left: Number(left) })).sort((a, b) => b.left - a.left);
    const { label, tier, left } = decks[0];
    const deck = await find(exactly(label));
    const inDeck = async () => (await labels()).filter((each) => /^In the deck: /.test(each));
    const press = () => page.mouse.click(deck.x, deck.y);
    const tapDeck = async (filmed) => {
      if (shots) await film(filmed, press); else await press();
      await sleep(1800);
    };
    await tapDeck('film-deck-out');
    await shot('13-deck');
    const cards = await inDeck();
    expect(cards.length === left && cards.every((each) => each.startsWith(`In the deck: tier ${tier} `)),
      `a deck can be looked through when the game is over: ${cards.length} cards of tier ${tier}`);
    // How far across the screen the cards are that are off the deck.
    const across = async () => {
      const found = [];
      for (const each of cards) found.push(Math.round((await find(exactly(each))).x));
      return found.filter((x) => x > deck.x + 20);
    };
    const drag = async (way) => {
      const from = width * (way > 0 ? 0.4 : 0.9);
      await page.mouse.move(from, height * 0.4);
      await page.mouse.down();
      for (let i = 1; i <= 30; i++) { await page.mouse.move(from + way * i * width * 0.016, height * 0.4); await sleep(24); }
      await page.mouse.up();
    };
    const atFirst = await across();
    if (shots) await film('film-deck-dragged', () => drag(1)); else await drag(1);
    await sleep(1500);
    await shot('13-deck-dragged');
    const further = await across();
    if (shots) await film('film-deck-dragged-back', () => drag(-1)); else await drag(-1);
    await sleep(1500);
    const atLast = await across();
    expect((await inDeck()).length === left && (left <= atFirst.length || further.length > atFirst.length)
        && atLast.length === atFirst.length,
      `and more of it dragged off and back on: ${atFirst.length}, then ${further.length}, then ${atLast.length} cards off it`);
    await tapDeck('film-deck-back');
    expect((await inDeck()).length === 0 && (await position()) === before, 'a tap puts its cards back');

    const held = (await labels()).filter((label) => /: reserved card \d, /.test(label));
    for (const name of new Set(held.map((label) => label.split(':')[0]))) {
      const own = held.filter((label) => label.startsWith(`${name}: `));
      const hand = await find(exactly(own[0]));
      await page.mouse.click(hand.x, hand.y);
      await shot(`13-reserved-by-${name.replace(/\W/g, '')}`);
      const shown = (await labels()).filter((label) => /^Reserved: /.test(label));
      await page.mouse.click(hand.x, hand.y);
      await sleep(900);
      expect(shown.length === own.length && (await position()) === before,
        `a tap on the hand of ${name} shows them, and another puts them back: ${shown.length}`);
    }
  };
  // The piles that a player can take from. What they are called is up to the
  // look, but for that of the wild tokens.
  const pilesLeft = async () => (await labels()).filter((label) => /^Supply: [1-9]\d* (?!wild)\w+$/.test(label));
  const takeTokens = async () => {
    for (const pile of (await pilesLeft()).slice(0, 3)) await tap(exactly(pile));
    await confirm(/^Take$/);
  };
  const staged = async () => (await labels()).filter((label) => /^Staged: /.test(label));
  // Everything about the game that is on screen, apart from whose move it is.
  // It is to be the same in every look, though one of them says purple for black, and
  // another pirate for patron.
  const position = async (tab = page) => (await labels(tab)).filter(
    (label) => /: \d+ points|^Supply|^Market|deck,|reserved card/.test(label)).join('\n')
    .replaceAll('purple', 'black').replaceAll('pirate', 'patron').replaceAll('Pirate', 'Patron');
  // Opens the menu, and says whether it offers to take the last move back.
  const undoOffered = async () => {
    await tap(/^Menu/);
    const button = await find(/^Undo last move$/);
    await tap(/^Back to game$/);
    return Boolean(button && button.tappable);
  };
  // Takes the last move back from the menu, and waits until the pieces are
  // back: the mark of the player to move goes back to whoever made it.
  // With [filmed], that is filmed under that name.
  const undo = async (filmed) => {
    const mover = whoseMove(await labels());
    await tap(/^Menu/);
    const button = await find(/^Undo last move$/);
    if (!button || !button.tappable) throw new Error('the menu does not offer to take the last move back');
    const press = () => page.mouse.click(button.x, button.y);
    if (filmed && shots) await film(filmed, press); else await press();
    for (let waited = 0; waited < 5000; waited += 50) {
      await sleep(50);
      const now = whoseMove(await labels());
      if (now && now !== mover) break;
    }
  };

  // Waits for something to be so, but not for ever, and says whether it is.
  const soon = async (isSo) => {
    for (let waited = 0; waited < 6000; waited += 100) {
      if (await isSo()) return true;
      await sleep(100);
    }
    return false;
  };
  // Holds the cog down for as long as it takes to bring up the looks there are.
  const holdCog = async () => {
    const cog = await find(/^Menu/);
    await page.mouse.move(cog.x, cog.y);
    await page.mouse.down();
    await soon(() => find(/^Theme: /));
    await page.mouse.up();
    await sleep(400);
  };
  const stored = (name) => page.evaluate((key) => JSON.parse(localStorage.getItem(key)), 'luminor.' + name);
  const keptLook = () => stored('look');

  await page.goto(url);
  await open();
  await shot('1-setup');
  expect(await page.evaluate(() => !document.getElementById('loading')), 'the sign that the page is loading is gone');
  console.log('Showing: ' + ((await labels()).find((label) => /^build /.test(label)) || 'no build id'));

  // The icons are shown by the browser and the phone, and not in the page, so
  // nobody would notice one that is missing.
  const icons = await page.evaluate(async () => {
    const manifest = document.querySelector('link[rel="manifest"]').href;
    const named = [
      ...[...document.querySelectorAll('link[rel$="icon"]')].map((link) => [link.href, link.sizes.value]),
      ...(await (await fetch(manifest)).json()).icons.map((icon) => [new URL(icon.src, manifest).href, icon.sizes]),
    ];
    return Promise.all(named.map(async ([src, sizes]) => {
      const image = new Image();
      image.src = src;
      await image.decode().catch(() => {});
      return { src, right: `${image.naturalWidth}x${image.naturalHeight}` === sizes };
    }));
  });
  const wrong = icons.filter((icon) => !icon.right).map((icon) => icon.src);
  expect(icons.length && !wrong.length, 'the icons are all there, each as large as is said of it ' + wrong.join(' '));

  // Full screen is offered to phones and tablets, which are looked at
  // further down. A computer is offered none.
  expect(!(await labels()).includes('Full screen'), 'on a computer the set-up screen has no button for full screen');
  await tap(exactly(`${players} players`));

  // ---- a keyboard over the names: the one being typed has to stay in view
  const typing = () => page.evaluate(() => {
    const box = document.activeElement;
    if (!box || !/^(INPUT|TEXTAREA)$/.test(box.tagName)) return null;
    // In the accessibility tree, which this script has switched on, the
    // browser pads the input and draws a border of its own round it. The
    // node it is in is the size of the name box, and that is what is asked
    // about.
    const at = (box.closest('flt-semantics') || box).getBoundingClientRect();
    return { top: at.top, bottom: at.bottom };
  });
  const strip = Math.round(height * 0.36);
  const inStrip = (at) => at !== null && at.top >= 0 && at.bottom <= strip;
  await tap(exactly(`Player ${players}`));
  await page.evaluate((keyboard) => window.showKeyboard(keyboard), height - strip);
  await sleep(700);
  if (shots) await page.screenshot({ path: path.join(shots, `1-typing-a-name-${tag}.png`), clip: { x: 0, y: 0, width, height: strip } });
  expect(inStrip(await typing()), 'with a keyboard up, the name being typed is in the part of the screen that is left');
  await page.keyboard.type('Zo');
  await sleep(400);
  expect(inStrip(await typing()), 'and it stays there while it is typed');
  await page.evaluate(() => window.showKeyboard(0));
  await sleep(600);

  // ---- who goes first: left to chance, until a place in the turn order is tapped
  const places = async () => (await labels()).filter((label) => /^Player \d+ goes first/.test(label));
  const unknown = async () => (await places()).length === players && (await places()).every((label) => /goes first$/.test(label));
  expect(await unknown(), 'who goes first is left to chance, and no place in the turn order is known');
  await tap(exactly(`Player ${players} goes first`));
  await shot('1-who-goes-first');
  expect((await places()).includes(`Player ${players} goes first, chosen`) && (await places()).includes('Player 1 goes first, now 2nd'),
    'tapping a place makes that player the first, and the others follow round the list');
  await tap(exactly(`Player ${players} goes first, chosen`));
  expect(await unknown(), 'tapping the first again leaves it to chance');
  await tap(exactly(`Player ${players} goes first`));

  // ---- avatars: one by each name, picked on a screen of its own
  await tap(exactly(`Avatar for Player ${players}`));
  await shot('1-avatars');
  expect((await labels()).includes('Avatar for Zo') && (await labels()).includes('Avatar 1')
      && (await labels()).includes(`Avatar ${players}, chosen`) && !(await labels()).includes('Start game'),
    'tapping an avatar brings up a screen with all of them');
  await tap(exactly('Avatar 1'));
  await tap(exactly(`Avatar for Player ${players}`));
  expect((await labels()).includes('Avatar 1, chosen'), 'one that another player has can be picked as well');
  await tap(exactly('Avatar 9'));
  await sleep(300);
  expect((await labels()).includes(`Avatar for Player ${players}`) && (await places()).length === players,
    'picking one comes back to the names, with nothing else changed');

  // The market is dealt card by card, which takes a little over three seconds.
  const start = () => tap(/^Start game$/);
  if (shots) await film('2-dealing', start, 3400); else await start();
  await sleep(shots ? 500 : 3600);
  expect((await labels()).filter((label) => /: 0 points, 0 tokens/.test(label)).length === players
      && (await labels()).some((label) => /^Zo(,| 1st|:)/.test(label)),
    `a game for ${players} players starts, the last of them with the name that was typed`);
  await shot('2-game');

  // ---- a tour of the staging area and everything else on the board
  const first = (await toPlay()).split(',')[0];
  expect(first === 'Zo', 'the player chosen to go first is the one to play');
  const counted = async () => (await labels()).filter((label) => /^Tokens: /.test(label)).join();
  const none = await counted();
  const three = (await pilesLeft()).slice(0, 3);
  for (const pile of three) await tap(exactly(pile));
  await shot('3-tokens-staged');
  const take = await find(/^Take$/);
  expect((await staged()).length === 3 && take.tappable,
    'three tapped tokens wait in the staging area, ready to take');
  expect((await labels()).some((label) => label.startsWith(`${first}, to play: 0 points, 0 tokens`)),
    'nothing is taken before the move is confirmed');
  expect(none === 'Tokens: 0 of 10' && (await counted()) === 'Tokens: 3 of 10, with what is staged',
    'how many tokens the player to move would have is told beside the button');
  await confirm(/^Take$/, '3-taking');
  expect((await labels()).some((label) => label.startsWith(`${first}: 0 points, 3 tokens`)) && (await staged()).length === 0,
    'confirming gives the tokens to the player and passes the turn');
  expect((await counted()) === 'Tokens: 0 of 10', 'the number of tokens is then that of the next player');

  const second = (await toPlay()).split(',')[0];
  // Two of one resource may only be taken from a pile of four or more.
  const pile = (await pilesLeft()).find((label) => /^Supply: ([4-9]|\d\d+) /.test(label));
  await tap(exactly(pile));
  await tap(new RegExp('^' + escape(pile) + ', 1 picked$'));
  await confirm(/^Take$/);
  expect((await labels()).some((label) => label.startsWith(`${second}: 0 points, 2 tokens`)),
    'tapping one pile twice takes two of that resource');

  const third = (await toPlay()).split(',')[0];
  const dear = await tap(/^Market: tier 3 /);
  await shot('4-card-staged');
  const reserveIt = await find(/^Reserve$/);
  expect((await staged()).length === 2 && (await staged()).includes('Staged: wild token')
      && reserveIt.tappable && !(await find(/^Buy$/)) && !(await labels()).includes(dear),
    'a card the player cannot afford moves to the staging area with a wild token, to be reserved but not bought');
  expect(reserveIt.x === take.x && reserveIt.y === take.y, 'with the button in the place the one for tokens had');
  await confirm(/^Reserve$/, '4-reserving');
  expect((await labels()).includes(`${third}: reserved card 1, face down`),
    'a reserved card lies face down, even one taken from the market');

  const fourth = (await toPlay()).split(',')[0];
  const unreserved = await position();
  await tap(/^Tier 1 deck/);
  await shot('5-deck-staged');
  expect((await staged()).includes('Staged: unseen tier 1 card'), 'the top of a deck is staged unseen');
  await confirm(/^Reserve$/);
  expect((await labels()).includes(`${fourth}: reserved card 1, face down`),
    'reserving from a deck puts the card face down with its holder');

  // ---- the last move can be taken back from the menu, and only the last
  await undo('5-undoing');
  await shot('5-undone');
  expect((await toPlay()).startsWith(fourth + ',') && (await position()) === unreserved,
    'taking the last move back leaves the game as it was before it, with the same player to move');
  expect(!(await undoOffered()), 'and then nothing more can be taken back until another move is made');
  await tap(/^Tier 1 deck/);
  await confirm(/^Reserve$/);
  expect((await labels()).includes(`${fourth}: reserved card 1, face down`) && (await undoOffered()),
    'made again, the move can be taken back again');

  for (let turn = 0; turn < 12 && !(await toPlay()).startsWith(third + ','); turn++) await takeTokens();
  // Her reserved cards are got out by tapping them, and put back by tapping
  // the table, which is done near its right end.
  const onTheirBacks = async () => (await labels()).filter((label) => /: reserved card 1, face down/.test(label)).length === 2;
  const dearOne = dear.replace('Market: ', '');
  const ownCard = new RegExp('^' + escape(third) + ': reserved card 1, face down');
  const lookAt = async () => { await tap(ownCard); await sleep(300); };
  const getOut = await find(ownCard);
  if (shots) await film('6-getting-out', () => page.mouse.click(getOut.x, getOut.y)); else await lookAt();
  await shot('6-out-to-look-at');
  const out = await labels();
  expect(out.includes(`Reserved: ${dearOne}`) && out.filter((label) => /^Reserved: /.test(label)).length === 1
      && out.includes(`${fourth}: reserved card 1, face down`) && !out.some((label) => /^Market: |^Menu/.test(label)),
    'tapping their reserved cards holds the player\'s own up over the table, and nobody else\'s');
  await page.mouse.click(width * 0.96, height * 0.94);
  await sleep(600);
  expect((await onTheirBacks()) && (await labels()).some((label) => /^Market: /.test(label)),
    'tapping the table puts them back');
  const herName = await find(new RegExp('^' + escape(third) + ', to play:'));
  const herTokens = await find(new RegExp('^' + escape(third) + ': \\d+ blue bonuses'));
  const gotOut = [];
  for (const place of [herName, herTokens]) {
    await page.mouse.click(place.x, place.y);
    await sleep(600);
    gotOut.push((await labels()).includes(`Reserved: ${dearOne}`));
    await page.mouse.click(width * 0.96, height * 0.94);
    await sleep(600);
  }
  expect(gotOut.every(Boolean) && await onTheirBacks(),
    `a tap anywhere on her hand gets them out as well: ${gotOut.join(', ')}`);
  const others = await find(new RegExp('^' + escape(fourth) + ': '));
  const shut = [];
  for (const place of [getOut, herTokens, others]) {
    await page.mouse.click(getOut.x, getOut.y);
    await sleep(600);
    const opened = (await labels()).some((label) => /^Reserved: /.test(label));
    await page.mouse.click(place.x, place.y);
    await sleep(600);
    shut.push(opened && await onTheirBacks() && !(await labels()).some((label) => /^Reserved: /.test(label)));
  }
  expect(shut.every(Boolean),
    `so does a second tap in the same place, or one anywhere on a hand: ${shut.join(', ')}`);
  await lookAt();
  await tap(/^Reserved: /);
  await shot('7-own-card-staged');
  expect(!(await find(/^Buy$/)).tappable && !(await find(/^Reserve/))
      && (await staged()).join() === `Staged: ${dearOne}`,
    'one the player picks is staged, and cannot be bought if they cannot afford it');
  await tap(/^Cancel move$/);
  await sleep(300);
  expect(await onTheirBacks(), 'the cross puts it back, face down');

  expect(!(await labels()).includes('Full screen'), 'nor has the game, with the scores and the menu in its corner');
  await checkScores('early in a game', '7-scores');
  await tap(/^Menu/);
  await shot('8-menu');
  expect((await labels()).includes('Back to game') && !(await labels()).includes('Full screen'),
    'and the menu does not offer it either');
  expect((await find(/^Undo last move$/)).tappable, 'the menu offers to take the last move back');
  await tap(/^New game$/);
  await tap(/^Keep playing$/);
  await tap(/^Back to game$/);

  const before = await position();
  const lookBefore = await keptLook();
  await holdCog();
  await shot('8-looks');
  const offered = (await labels()).filter((label) => /^Theme: /.test(label));
  const inUse = offered.find((label) => / chosen$/.test(label));
  const another = offered.find((label) => !/ chosen$/.test(label));
  expect(Boolean(inUse && another) && !(await labels()).includes('Undo last move') && lookBefore === look,
    `holding the cog down brings up the looks there are, and not the menu: ${offered.join(' | ')}`);

  // The lights in the tokens go up and down in the way that is chosen from a
  // list beside the looks. That can be seen, but nobody is told of it.
  const lightsNow = async () => (await labels()).filter((label) => /^Lights: /.test(label));
  const standsStill = async () => {
    const one = await page.screenshot();
    for (let i = 0; i < 2; i++) {
      await sleep(700);
      if (!one.equals(await page.screenshot())) return false;
    }
    return true;
  };
  const tryLights = async () => {
    await tap(/^Lights: /);
    await shot('8-lights');
    const ways = await lightsNow();
    expect(ways.length > 1 && ways.filter((label) => / chosen$/.test(label)).length === 1 && !(await labels()).includes('Back to game'),
      `there is a list of the ways the lights can go: ${ways.join(' | ')}`);
    await tap(/^Lights: .*, chosen$/);
    for (const [way, moves] of [['Together', true], ['Steady', false]]) {
      await tap(/^Lights: /);
      await soon(() => find(exactly(`Lights: ${way}`)));
      await tap(exactly(`Lights: ${way}`));
      expect(await soon(async () => (await lightsNow()).join() === `Lights: ${way}` && (await labels()).includes('Back to game'))
        && (await stored('pulse')) === way.toLowerCase(), `"${way}" can be chosen for them, and the looks are still there`);
      await tap(/^Back to game$/);
      await soon(async () => !(await find(/^Theme: /)));
      await sleep(400);
      expect((await standsStill()) !== moves, moves ? 'the lights then go up and down' : 'they then stay as they are');
      await holdCog();
    }
  };
  // It is one of the two looks that are gone through here that has any.
  let hasLights = (await find(/^Lights: /)).tappable;
  if (hasLights) await tryLights();
  await tap(exactly(another));
  if (!hasLights) {
    await soon(async () => (await labels()).includes(`${another}, chosen`));
    hasLights = (await find(/^Lights: /)).tappable;
    if (hasLights) await tryLights();
  }
  await tap(/^Back to game$/);
  await shot('8-in-the-other-look');
  // Things are read out in the order that they lie in, and tokens in clusters do not
  // lie where piles do.
  const inAnyOrder = (all) => all.split('\n').sort().join('\n');
  expect(inAnyOrder(await position()) === inAnyOrder(before) && ![null, lookBefore].includes(await keptLook()),
    'another one changes nothing about the game');
  await page.reload();
  await open();
  await sleep(300);
  await holdCog();
  expect((await labels()).includes(`${another}, chosen`), 'and is still there after a reload');
  if (hasLights) expect((await lightsNow()).join() === 'Lights: Steady', 'and so is the way that the lights go');
  await tap(exactly(inUse.replace(/, chosen$/, '')));
  await tap(/^Back to game$/);
  expect(!(await labels()).includes('Start game') && (await labels()).some((label) => /, to play:/.test(label)),
    'after a reload the page opens in the game, with nothing to press first');
  expect((await position()) === before, 'and the game is exactly as it was left');
  await shot('9-after-reload');
  expect(await undoOffered(), 'and its last move can still be taken back');
  await undo();
  await page.reload();
  await open();
  await sleep(300);
  expect(!(await undoOffered()), 'once taken back, there is nothing more to take back after a reload either');

  // ---- a whole game: buy whatever can be afforded, otherwise collect tokens
  if (wholeGame) {
    // What the player to move can afford is worked out here from what is on
    // screen, since the game marks only the reserved cards they can afford.
    const holdings = (all) => {
      const name = (all.find((label) => /, to play:/.test(label)) || '').split(',')[0];
      const have = { wild: 0 };
      for (const label of all) {
        let found = label.match(new RegExp('^' + escape(name) + ': (\\d+) (\\w+) bonuses, (\\d+) \\w+ tokens$'));
        if (found) have[found[2]] = [Number(found[1]), Number(found[3])];
        found = label.match(new RegExp('^' + escape(name) + ': (\\d+) wild tokens$'));
        if (found) have.wild = Number(found[1]);
      }
      return { name, have };
    };
    const affordable = (label, have) => {
      let missing = 0;
      for (const [, amount, colour] of label.matchAll(/(\d+) (\w+)/g)) {
        missing += Math.max(0, Number(amount) - have[colour][0] - have[colour][1]);
      }
      return missing <= have.wild;
    };
    let turns = 0;
    let finished = null;
    const seen = { buys: 0, buysFromMarket: 0, buysFromReserve: 0, reserves: 0, reservedThoughAffordable: 0, handBacks: 0, patronChoices: 0, skips: 0, finalRound: false, scores: false };
    for (let step = 0; step < 2500 && !finished; step++) {
      const all = await labels();
      finished = all.find((label) => /( wins| draws?)$|^Draw$/.test(label)) || null;
      if (finished) break;
      if (!seen.finalRound && all.some((label) => /, finished: /.test(label))) {
        // Whoever reached the target was not the last in the turn order.
        seen.finalRound = true;
        let said = all.includes('Final round');
        for (let waited = 0; waited < 1000 && !said; waited += 50) {
          await sleep(50);
          said = (await labels()).includes('Final round');
        }
        expect(said, 'when the final round begins, it is announced over the table');
        await shot('12-final-round');
      }
      if (!seen.scores && all.filter((label) => /: ([4-9]|1\d) points/.test(label)).length === players) {
        seen.scores = true;
        await checkScores('well into a game', '12-scores', '12-scores-coming-out');
      }
      if (all.includes('Skip turn')) { await confirm(/^Skip turn$/); seen.skips++; continue; }
      if (all.some((label) => /^Keeping: /.test(label))) {
        if (seen.handBacks++ === 0) {
          await shot('10-hand-back');
          // Giving the move up leaves it staged, and nothing has been made
          // of it: what is kept, the turn to take back too, is as it was.
          const keptNow = () => page.evaluate(() => localStorage.getItem('luminor.game'));
          const before = await keptNow();
          expect(!all.some((label) => /^Market: |^Menu|^Cancel move$/.test(label)) && Boolean(whoseMove(all)),
            'the choice of tokens to give back lies over the table, and the hands are still read out');
          await tap(exactly(all.find((label) => /^Keeping: [1-9]/.test(label))));
          await tap(/^Cancel$/);
          await sleep(300);
          const after = await labels();
          const again = after.find((label) => /^(Take|Reserve)$/.test(label));
          expect(!after.some((label) => /^Keeping: /.test(label)) && after.some((label) => /^Staged: /.test(label))
              && Boolean(again) && whoseMove(after) === whoseMove(all) && (await keptNow()) === before,
            'giving that move up makes no move, and leaves it staged');
          await tap(exactly(again));
          await sleep(300);
        }
        for (let i = 0; i < 4 && !(await find(/^Give back$/)).tappable; i++) {
          const kept = (await labels()).find((label) => /^Keeping: [1-9]\d* (?!wild)/.test(label));
          await tap(exactly(kept));
        }
        await confirm(/^Give back$/);
        continue;
      }
      if (all.some((label) => choosePatron.test(label))) {
        if (seen.patronChoices++ === 0) await shot('11-patron-choice');
        await tap(choosePatron);
        await confirm(takePatron);
        continue;
      }
      turns++;
      const { name, have } = holdings(all);
      const inMarket = all.find((label) => /^Market: /.test(label) && affordable(label.split('costs ')[1], have));
      const mine = all.filter((label) => new RegExp('^' + escape(name) + ': reserved card \\d, face down').test(label));
      const piles = all.filter((label) => /^Supply: [1-9]\d* (?!wild)\w+$/.test(label));
      if (inMarket) {
        const unbought = await position();
        await tap(exactly(inMarket));
        const instead = await find(/^Reserve instead$/);
        if (seen.buysFromMarket === 0) {
          await shot('12-buy-staged');
          const room = mine.length < 3;
          expect((await find(/^Buy$/)).tappable && Boolean(instead) === room,
            `a card the player can afford can be bought, and reserved instead ${room ? 'too' : 'only with room for it'}`);
        }
        // Now and then a card that could be bought is reserved instead.
        if (turns % 11 === 5 && instead) {
          const wild = all.some((label) => /^Supply: [1-9]\d* wild$/.test(label));
          await tap(/^Reserve instead$/);
          if (seen.reservedThoughAffordable++ === 0) {
            await shot('12-reserve-instead');
            expect((await find(/^Reserve$/)).tappable && (await find(/^Buy instead$/)).tappable
                && (await staged()).includes('Staged: wild token') === wild && whoseMove(await labels()) === name,
              'the button to reserve it changes what is to be done, and does not do it yet');
          }
          await confirm(/^Reserve$/);
          continue;
        }
        await confirm(/^Buy$/, seen.buysFromMarket === 0 ? '12-buying' : null);
        const sheet = (await labels()).some((label) => /^(Give back|Exit)$/.test(label) || takePatron.test(label));
        if (seen.buysFromMarket === 0 && !sheet) {
          // The first card bought is taken back, and bought again.
          await undo('12-undoing-the-buy');
          expect(whoseMove(await labels()) === name && (await position()) === unbought,
            'taking a purchase back puts the card back in the market, and everything else back as it was');
          await tap(exactly(inMarket));
          await confirm(/^Buy$/);
        }
        seen.buys++;
        seen.buysFromMarket++;
        continue;
      }
      // A reserved card that can be bought says so to its holder.
      const ready = mine.find((label) => /, can be bought$/.test(label));
      if (ready) {
        await tap(exactly(ready));
        const pick = (await labels()).find((label) => /^Reserved: /.test(label) && affordable(label.split('costs ')[1], have));
        if (seen.buysFromReserve++ === 0) {
          await shot('12-own-cards');
          expect(Boolean(pick), 'a reserved card that is marked as one to buy can be afforded');
        }
        await tap(exactly(pick));
        await confirm(/^Buy$/);
        seen.buys++;
        continue;
      }
      if (piles.length && turns % 9 !== 0) {
        // Start from a different pile each turn so that every resource gets collected.
        for (let i = 0; i < Math.min(3, piles.length); i++) await tap(exactly(piles[(turns + i) % piles.length]));
        await confirm(/^Take$/);
        continue;
      }
      await tap(/^Market: tier [23] /);
      const reserve = await find(/^Reserve$/);
      if (reserve && reserve.tappable) { await confirm(/^Reserve$/); seen.reserves++; continue; }
      await tap(/^Cancel move$/);
      await takeTokens();
    }
    await shot('13-game-over');
    expect(finished !== null, `a whole game finishes (${turns} turns: ${JSON.stringify(seen)}): ${finished}`);
    // The game can be looked back at, but not gone on with.
    const kept = () => page.evaluate(() => localStorage.getItem('luminor.game'));
    const ended = await kept();
    await tap(/^Back to game$/);
    await shot('13-back-to-the-game');
    const placed = (await labels()).map((label) => label.match(/^(.*), (\d)(?:st|nd|rd|th): (\d+) points/)).filter(Boolean)
      .map(([, name, place, points]) => ({ name, place: Number(place), points: Number(points) }));
    const winners = placed.filter((player) => player.place === 1);
    // A first place that is shared is a draw, and one between all who played names nobody.
    const first = winners.map((player) => player.name);
    const saysWho = first.length === 1 ? finished === `${first[0]} wins`
      : first.length === players ? finished === (players === 2 ? 'Draw' : 'Everyone draws')
      : / draw$/.test(finished) && first.every((name) => finished.includes(name));
    expect(placed.length === players && winners.length > 0 && saysWho
        && placed.every((one) => placed.every((other) => one.points <= other.points || one.place <= other.place)),
      `back in the game, each player has their place: ${placed.map((player) => `${player.name} ${player.place} with ${player.points}`).join(', ')}`);
    await checkScores('when the game is over', '13-final-scores');
    for (const pattern of [/^Supply: [1-9]/, /^Market: /]) {
      const target = await find(pattern);
      if (target) { await page.mouse.click(target.x, target.y); await sleep(200); }
    }
    expect((await staged()).length === 0 && (await kept()) === ended, 'and nothing on the table can be moved any more');
    await checkSecrets();
    expect((await kept()) === ended, 'and looking at them has changed nothing');
    await page.reload();
    await open();
    expect((await labels()).includes(finished) && (await kept()) === ended, 'after a reload the end of the game is there again');
    await tap(/^Exit$/);
    await sleep(300);
    expect((await labels()).includes('Start game') && (await kept()) === null, 'leaving it goes to the set-up screen, and the game is forgotten');
    await tap(/^Start game$/);
    for (let waited = 0; waited < 8000 && !(await toPlay()); waited += 200) await sleep(200);
    expect((await labels()).filter((label) => /: 0 points, 0 tokens/.test(label)).length === players
        && (await labels()).some((label) => /^Zo(,| 1st|:)/.test(label)),
      'where another game can be started, with the names still there');
  }

  // ---- one tab at a time: a second one waits, and carries on when the first is closed
  for (let waited = 0; waited < 8000 && !(await toPlay()); waited += 200) await sleep(200);
  const left = await position();
  const other = await context.newPage();
  await other.goto(url);
  await open(other);
  const waiting = await labels(other);
  // That is said in the look of a first visit, whichever was chosen.
  expect(waiting.includes('Plunder is open on another tab')
      && !waiting.some((label) => /, to play:|^Start game$|: \d+ points/.test(label)),
    'a second tab says that the game is open in another, and shows none of it');
  if (shots) await other.screenshot({ path: path.join(shots, `14-second-tab-${tag}.png`) });
  await page.close();
  for (let waited = 0; waited < 8000 && !(await labels(other)).some((label) => /, to play:/.test(label)); waited += 200) await sleep(200);
  expect((await position(other)) === left,
    'when the first tab is closed the second carries on by itself, with the game as it was left');
  if (shots) await other.screenshot({ path: path.join(shots, `15-second-tab-carries-on-${tag}.png`) });

  // ---- on a phone: the invitation to full screen, with the Android app on
  // offer under it, and past it a small button for full screen in the top
  // right corner of every screen
  {
    const phone = await browser.newContext({ ...devices['Pixel 7 landscape'] });
    await phone.addInitScript(chosenBefore, look);
    await phone.addInitScript(() => {
      window.firstFrame = false;
      window.addEventListener('flutter-first-frame', () => { window.firstFrame = true; });
    });
    // On a phone, Flutter's switch for the accessibility tree lies over the
    // whole page, and a tap on the exact middle of it is taken for a screen
    // reader's. The page puts it out of reach (web/index.html). Were it not,
    // a finger could switch the tree on, and the browser would then pass taps
    // on by the boxes of what is spoken, as it does for this script.
    {
      const stray = await phone.newPage();
      await stray.goto(url);
      await stray.waitForFunction(() => window.firstFrame, null, { timeout: 60000 });
      await sleep(500);
      const { width, height } = stray.viewportSize();
      await stray.touchscreen.tap(width / 2, height / 2);
      await sleep(2000);
      expect(await stray.evaluate(() => document.querySelector('flt-semantics') === null),
        'on a phone, a finger on the exact middle of the page does not switch the accessibility tree on');
      await stray.close();
    }
    const held = await phone.newPage();
    held.on('pageerror', (error) => problems.push('page error on the phone: ' + error.message.slice(0, 300)));
    await held.goto(url);
    await open(held);
    const size = held.viewportSize();
    const touch = async (pattern) => {
      const target = await find(pattern, held);
      if (!target) throw new Error('nothing on the phone is labelled ' + pattern + '\n  On screen: ' + (await labels(held)).join(' | '));
      await held.touchscreen.tap(target.x, target.y);
      await sleep(900);
    };
    const isFull = () => held.evaluate(() => document.fullscreenElement !== null);
    const snap = async (name) => { if (shots) await held.screenshot({ path: path.join(shots, `${name}-${tag}.png`) }); };

    const invited = (await labels(held)).join(' | ');
    expect(invited === `${named} | Full screen | Continue | Install app`,
      `a phone is first invited to go full screen, and shown nothing else but the offer of the Android app: ${invited}`);
    await snap('16-phone-invitation');
    // The app is not really fetched: something is given out in its place.
    const app = 'https://github.com/arthur-tacca/luminor/releases/latest/download/luminor.apk';
    await phone.route(app, (route) => route.fulfill({
      contentType: 'application/vnd.android.package-archive',
      headers: { 'Content-Disposition': 'attachment; filename=luminor.apk' },
      body: 'the app',
    }));
    const [download] = await Promise.all([
      held.waitForEvent('download', { timeout: 8000 }).catch(() => null),
      touch(/^Install app$/),
    ]);
    expect(download !== null && download.url() === app && download.suggestedFilename() === 'luminor.apk',
      'the app is downloaded at a touch');
    expect(held.url() === url && (await labels(held)).join(' | ') === invited, 'and the page stays as it is meanwhile');
    await touch(/^Continue$/);
    const corner = await find(/^Full screen$/, held);
    expect(corner !== null && corner.x > size.width * 0.8 && corner.y < size.height * 0.3
        && (await labels(held)).includes('Start game'),
      'past the invitation, the set-up screen has a button for full screen in its top right corner');
    await snap('17-phone-setup');
    await touch(/^Full screen$/);
    expect((await isFull()) && !(await labels(held)).includes('Full screen'),
      'it makes the page full screen, and is gone for as long as the page is');
    await held.evaluate(() => document.exitFullscreen());
    await sleep(900);
    expect(!(await isFull()) && (await labels(held)).includes('Full screen') && !(await labels(held)).includes('Continue'),
      'when full screen is left the button is back, and the invitation, which was turned down, is not');
    await touch(/^Start game$/);
    for (let waited = 0; waited < 8000 && !(await labels(held)).some((label) => /, to play:/.test(label)); waited += 200) await sleep(200);
    const cog = await find(/^Menu/, held);
    const beside = await find(/^Full screen$/, held);
    const scores = await find(/^Scores$/, held);
    expect(cog !== null && beside !== null && beside.x > cog.x && Math.abs(beside.y - cog.y) < 2,
      'in the game the button is in the corner too, beside the cog');
    expect(scores !== null && scores.x < cog.x && Math.abs(scores.y - cog.y) < 2, 'with the scores on the other side of the cog');
    await touch(/^Scores$/);
    expect((await labels(held)).filter((label) => / has no points$/.test(label)).length >= 2, 'which come out at a touch');
    await touch(/^Put the scores away$/);
    await snap('18-phone-game');
    await touch(/^Menu/);
    expect((await labels(held)).includes('Back to game') && !(await labels(held)).includes('Full screen'),
      'the menu of the game does not offer full screen: the button beside the cog is the way to it');
    await snap('19-phone-menu');
    await touch(/^Back to game$/);
    const fingers = await phone.newCDPSession(held);
    const at = await find(/^Menu/, held);
    await fingers.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: at.x, y: at.y }] });
    await sleep(900);
    await fingers.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    await sleep(500);
    expect((await labels(held)).some((label) => /^Theme: .*, chosen$/.test(label)), 'a finger held on the cog brings up the looks there are');
    await snap('20-phone-looks');
    await phone.close();
  }

  // ---- on a phone where full screen is left with the browser's own way back,
  // and the invitation to it has not been turned down. Two things say whether
  // the page is full screen, and a phone may change the second of them, the
  // display mode, a while after the first. Here they change at once, so there
  // is a stand-in for the second that is late.
  {
    const phone = await browser.newContext({ ...devices['Pixel 7 landscape'] });
    await phone.addInitScript(chosenBefore, look);
    await phone.addInitScript(() => {
      window.firstFrame = false;
      window.addEventListener('flutter-first-frame', () => { window.firstFrame = true; });
      const real = window.matchMedia.bind(window);
      const late = Object.assign(new EventTarget(), { matches: false });
      window.matchMedia = (query) => (query.includes('display-mode') ? late : real(query));
      document.addEventListener('fullscreenchange', () => setTimeout(() => {
        late.matches = document.fullscreenElement !== null;
        late.dispatchEvent(new Event('change'));
      }, 300));
    });
    const held = await phone.newPage();
    held.on('pageerror', (error) => problems.push('page error on the phone: ' + error.message.slice(0, 300)));
    await held.goto(url);
    await open(held);
    const touch = async (pattern) => {
      const target = await find(pattern, held);
      if (!target) throw new Error('nothing on the phone is labelled ' + pattern + '\n  On screen: ' + (await labels(held)).join(' | '));
      await held.touchscreen.tap(target.x, target.y);
      await sleep(900);
    };
    const invited = (await labels(held)).join(' | ');
    const leave = async () => {
      await held.evaluate(() => document.exitFullscreen());
      await sleep(900);
      return (await labels(held)).join(' | ');
    };
    await touch(/^Full screen$/);
    expect((await labels(held)).includes('Start game'), 'the invitation is gone once the page is full screen');
    expect((await leave()) === invited, 'when full screen is left the invitation is back at once, over the set-up screen');
    await touch(/^Full screen$/);
    await touch(/^Start game$/);
    for (let waited = 0; waited < 8000 && !(await labels(held)).some((label) => /, to play:/.test(label)); waited += 200) await sleep(200);
    expect((await leave()) === invited, 'and over the game');
    if (shots) await held.screenshot({ path: path.join(shots, `21-phone-invited-again-${tag}.png`) });
    await phone.close();
  }

  // ---- on a tablet that is not an Android one, which has no use for the app
  {
    const tablet = await browser.newContext({ ...devices['iPad (gen 7) landscape'] });
    await tablet.addInitScript(chosenBefore, look);
    await tablet.addInitScript(() => {
      // Flutter goes by this as well as by what the browser says it is.
      Object.defineProperty(navigator, 'platform', { get: () => 'iPad' });
      window.firstFrame = false;
      window.addEventListener('flutter-first-frame', () => { window.firstFrame = true; });
    });
    const held = await tablet.newPage();
    held.on('pageerror', (error) => problems.push('page error on the tablet: ' + error.message.slice(0, 300)));
    await held.goto(url);
    await open(held);
    const invited = (await labels(held)).join(' | ');
    expect(invited === `${named} | Full screen | Continue`, `an iPad is invited too, and not offered the Android app: ${invited}`);
    await tablet.close();
  }

  // ---- where only a refresh will help: the page has lost its graphics, as may happen while
  // a phone has it in the background, or it is an old one whose files are gone
  {
    const later = await browser.newContext({ viewport: { width, height } });
    await later.addInitScript(chosenBefore, look);
    await later.addInitScript(() => {
      window.firstFrame = false;
      window.addEventListener('flutter-first-frame', () => { window.firstFrame = true; });
      // What the game is drawn on is nowhere to be found on the page.
      window.drawnWith = null;
      for (const canvas of [OffscreenCanvas, HTMLCanvasElement]) {
        const getContext = canvas.prototype.getContext;
        canvas.prototype.getContext = function (...asked) {
          const given = getContext.apply(this, asked);
          if (/^webgl/.test(asked[0])) window.drawnWith = given;
          return given;
        };
      }
    });
    const tab = await later.newPage();
    const asks = () => tab.evaluate(() => {
      const message = document.getElementById('refresh');
      return message.open ? message.innerText.replace(/\s*\n\s*/g, ' | ') : null;
    });
    const asksSoon = async () => {
      for (let waited = 0; waited < 8000 && (await asks()) === null; waited += 200) await sleep(200);
      return asks();
    };
    const words = 'Refresh to continue | Refresh';
    await tab.goto(url);
    await open(tab);
    const start = await find(/^Start game$/, tab);
    await tab.mouse.click(start.x, start.y);
    for (let waited = 0; waited < 8000 && !(await labels(tab)).some((label) => /, to play:/.test(label)); waited += 200) await sleep(200);
    const stood = await position(tab);
    expect(stood.length > 0 && (await asks()) === null, 'while all is well nothing asks for a refresh');
    await tab.evaluate(() => window.drawnWith.getExtension('WEBGL_lose_context').loseContext());
    expect((await asksSoon()) === words, `a page that has lost its graphics asks for one: ${await asks()}`);
    if (shots) await tab.screenshot({ path: path.join(shots, `21-refresh-${tag}.png`) });
    await tab.click('#refresh button');
    await tab.waitForFunction(() => !document.getElementById('refresh').open);
    await open(tab);
    expect((await position(tab)) === stood && (await asks()) === null, 'and at a tap it is back, with the game as it was');
    await later.route(/main\.dart\.[0-9a-f]+\.(wasm|js)$/, (route) => route.fulfill({ status: 404 }));
    await tab.reload();
    expect((await asksSoon()) === words, 'an old page, whose files are gone, asks for a refresh as well');
    await later.close();
  }

  // ---- a picture that the network loses is asked for again
  {
    const patchy = await browser.newContext({ viewport: { width, height } });
    await patchy.addInitScript(chosenBefore, look);
    await patchy.addInitScript(() => {
      window.firstFrame = false;
      window.addEventListener('flutter-first-frame', () => { window.firstFrame = true; });
    });
    // The first picture that the page asks for does not come the first time.
    let lost = null;
    let asked = 0;
    await patchy.route(/\/looks\/[^/]+\/[^/]+\.webp$/, (route) => {
      lost ??= route.request().url();
      if (route.request().url() !== lost) return route.continue();
      return ++asked === 1 ? route.abort() : route.continue();
    });
    const tab = await patchy.newPage();
    await tab.goto(url);
    await tab.waitForFunction(() => window.firstFrame, null, { timeout: 60000 });
    for (let waited = 0; waited < 8000 && asked < 2; waited += 200) await sleep(200);
    // A look that draws without any pictures has none to lose.
    expect(lost === null || asked === 2, `a picture that did not come is asked for again by itself (${asked})`);
    await patchy.close();
  }

  expect(loaded.every((kind) => kind === (forceJs ? 'js' : 'wasm')) && loaded.length > 0,
    `the ${forceJs ? 'JavaScript' : 'WebAssembly'} build was the one loaded`);
  expect(elsewhere.size === 0, 'nothing was requested from another site ' + [...elsewhere].join(' '));
  await browser.close();
  server.close();
  if (problems.length) {
    console.log('\nProblems:\n  ' + problems.join('\n  '));
    process.exit(1);
  }
  console.log('\nAll checks passed.');
}

main().catch((error) => {
  console.error('The check could not run: ' + error.message);
  process.exit(1);
});
