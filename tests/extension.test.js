// Runs extension/lyricsColor.js against a minimal fake of the browser and of Spicetify,
// then drives the panel the way a user would. No Spotify needed.
//
// It checks the logic (what CSS is written, what is saved, which language is used).
// It cannot check how the panel looks; that is the manual checklist in docs/TESTING.md.
//
// Usage: node tests/extension.test.js

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const source = fs.readFileSync(path.join(__dirname, '..', 'extension', 'lyricsColor.js'), 'utf8');

let failed = false;
function check(name, condition) {
  console.log(`${condition ? 'PASS' : 'FAIL'}  ${name}`);
  if (!condition) failed = true;
}

function makeElement(tag) {
  const listeners = {};
  return {
    tag,
    style: { cssText: '' },
    children: [],
    attributes: {},
    textContent: '',
    value: '',
    append(...nodes) { for (const node of nodes) { if (node && typeof node === 'object') node.parent = this; } this.children.push(...nodes); },
    contains() { return false; },
    appendChild(node) { this.children.push(node); return node; },
    after() {},
    replaceChildren(...nodes) { this.children = nodes; },
    setAttribute(name, value) { this.attributes[name] = value; },
    getAttribute(name) { return name in this.attributes ? this.attributes[name] : null; },
    // Every fake element is a 100 by 100 box at the top left corner.
    getBoundingClientRect() { return { left: 0, top: 0, width: 100, height: 100 }; },
    addEventListener(type, fn) { (listeners[type] = listeners[type] || []).push(fn); },
    fire(type, event) { for (const fn of listeners[type] || []) fn(event); },
  };
}

// Loads the extension in a fresh fake environment and returns handles to poke at it.
function boot({ locale, stored, playbar = true, lyricsButton = 'closed', album = null }) {
  const storage = new Map(stored ? [['lyrics-color:settings', JSON.stringify(stored)]] : []);
  const byId = {};
  const head = makeElement('head');
  head.appendChild = (node) => { if (node.id) byId[node.id] = node; return node; };
  const state = { menu: null, bar: null, modal: null, lyricsClicks: 0, popupRemoved: 0, displays: 0, timeline: [], copied: null };
  const clipboard = { copy: (text) => { state.copied = text; }, writeText: (text) => { state.copied = text; } };

  // The lyrics container, carrying the colors Spotify took from the album cover.
  const lyricsNodes = album ? [{ style: { getPropertyValue: (name) => album.colors[name.replace('--lyrics-color-', '')] || '' } }] : [];

  // Spotify's own lyrics button, in one of four states.
  let nativeButton = null;
  if (lyricsButton !== 'missing') {
    nativeButton = makeElement('button');
    nativeButton.disabled = lyricsButton === 'disabled';
    if (lyricsButton === 'open') nativeButton.attributes['aria-pressed'] = 'true';
    // 'stuck' is a button that is pressed but never reports the lyrics as open.
    nativeButton.click = () => { state.lyricsClicks++; state.timeline.push('lyrics'); if (lyricsButton !== 'stuck') nativeButton.attributes['aria-pressed'] = 'true'; };
  }

  // Spicetify's popup: an element with a close button and an overlay around the dialog.
  const popup = makeElement('generic-modal');
  popup.isConnected = false;
  popup.closeButton = makeElement('button');
  popup.overlay = makeElement('div');
  popup.dialog = makeElement('div');
  popup.dialog.contains = (node) => node !== popup.overlay;
  popup.querySelector = (selector) => ({
    '.spicetify-popup-closeBtn': popup.closeButton,
    '.GenericModal__overlay': popup.overlay,
    '.GenericModal': popup.dialog,
  })[selector] || null;
  popup.display = (modal) => { state.modal = modal; state.displays++; state.timeline.push('panel'); popup.isConnected = true; };
  popup.remove = () => { popup.isConnected = false; state.popupRemoved++; };

  const Spicetify = {
    LocalStorage: { get: (k) => storage.get(k) ?? null, set: (k, v) => storage.set(k, v), remove: (k) => storage.delete(k) },
    Locale: { getLocale: () => locale },
    Menu: { Item: class { constructor(label, _on, onClick) { state.menu = { label, onClick }; } register() {} } },
    PopupModal: popup,
    Platform: { ClipboardAPI: clipboard },
    Player: { data: { item: album ? { album: { name: album.name } } : {} } },
  };
  if (playbar) Spicetify.Playbar = { Button: class { constructor(label, _icon, onClick) { this.label = label; this.onClick = onClick; this.active = false; state.bar = this; } } };

  const sandbox = {
    window: { Spicetify },
    document: {
      head,
      createElement: makeElement,
      getElementById: (id) => byId[id] || null,
      querySelector: (selector) => (selector === '[data-testid="lyrics-button"]' ? nativeButton : null),
      querySelectorAll: () => lyricsNodes,
    },
    navigator: { language: 'en-US', platform: 'Win32', clipboard },
    console,
    setTimeout: (fn) => fn(), // run "later" work at once, so the test stays synchronous
    clearTimeout: () => {},
  };
  vm.runInNewContext(source, sandbox);

  const find = (node, test, out = []) => {
    if (test(node)) out.push(node);
    for (const child of node.children || []) find(child, test, out);
    return out;
  };
  return {
    state,
    popup,
    css: () => byId['lyrics-color-style'].textContent,
    saved: () => JSON.parse(storage.get('lyrics-color:settings') || 'null'),
    open() { state.menu.onClick(); return state.modal.content; },
    // Preset buttons only: they are the ones that report a pressed state.
    buttons: (panel) => find(panel, (n) => n.tag === 'button' && 'aria-pressed' in n.attributes),
    toggle: (panel) => find(panel, (n) => n.tag === 'button' && n.attributes.role === 'switch')[0],
    swatches: (panel) => find(panel, (n) => n.tag === 'button' && 'data-field' in n.attributes),
    hexInputs: (panel) => find(panel, (n) => n.tag === 'input' && n.type === 'text' && !n.placeholder),
    // The color square and the hue bar are the two elements that track the pointer.
    square: (panel) => find(panel, (n) => n.tag === 'div' && /cursor:crosshair/.test(n.style.cssText))[0],
    hueBar: (panel) => find(panel, (n) => n.tag === 'div' && /cursor:pointer/.test(n.style.cssText) && /linear-gradient/.test(n.style.cssText))[0],
    deleteButtons: (panel) => find(panel, (n) => n.tag === 'button' && n.attributes['data-action'] === 'delete'),
    action: (panel, name) => find(panel, (n) => n.tag === 'button' && n.attributes['data-action'] === name)[0],
    form: (panel) => find(panel, (n) => n.children.some((c) => c.attributes && c.attributes.role === 'status' && !c.attributes['data-for']))[0],
    albumMessage: (panel) => find(panel, (n) => n.attributes['data-for'] === 'album')[0],
    nameInput: (panel) => find(panel, (n) => n.tag === 'input' && n.type === 'text' && n.placeholder)[0],
    saveButton: (panel) => find(panel, (n) => n.tag === 'button' && n.attributes['data-action'] === 'save')[0],
    albumButton: (panel) => find(panel, (n) => n.tag === 'button' && n.attributes['data-action'] === 'album')[0],
    message: (panel) => find(panel, (n) => n.attributes.role === 'status' && !n.attributes['data-for'])[0],
    resetButton: (panel) => find(panel, (n) => n.tag === 'button' && n.attributes['data-action'] === 'reset')[0],
    all: (panel) => find(panel, () => true),
  };
}

const typeHex = (app, panel, index, value) => { const field = app.hexInputs(panel)[index]; field.value = value; field.fire('change'); return field; };

const names = (app, panel) => app.buttons(panel).map((b) => b.textContent).join('|');
const pressed = (app, panel) => app.buttons(panel).map((b) => (b.attributes['aria-pressed'] === 'true' ? 'x' : '-')).join('');

console.log('--- first start, Spotify in English');
let app = boot({ locale: 'en' });
check('writes the default background on start', app.css().includes('--lyrics-color-background: #1e1e1e !important'));
check('uses the stronger selector', app.css().startsWith(':root:root, :root:root *'));
check('registers the menu item', app.state.menu && app.state.menu.label === 'Lyrics Color');
check('registers the bottom bar button', app.state.bar && app.state.bar.label === 'Lyrics Color');
check('the bottom bar button is marked as on while the custom colors are on', app.state.bar.active === true);
check('the bottom bar button is not marked when the custom colors start off', boot({ locale: 'en', stored: { enabled: false } }).state.bar.active === false);

let panel = app.open();
check('opening the panel with the lyrics closed presses Spotify\'s lyrics button once', app.state.lyricsClicks === 1);
check('the lyrics open first and the panel opens once, after them', app.state.timeline.join() === 'lyrics,panel');
check('the panel offers three colors: background, current line, other lines', app.swatches(panel).map((b) => b.attributes['data-field']).join('|') === 'background|active|inactive');
check('it does not use the browser color picker', app.all(panel).every((n) => n.type !== 'color'));
check('it starts with three presets, the first one selected', names(app, panel) === 'Gray|Black|White' && pressed(app, panel) === 'x--');
check('panel has an on/off switch, on by default', app.toggle(panel).attributes['aria-checked'] === 'true');
check('the form is always there, about the selected preset', app.form(panel).style.display !== 'none' && app.nameInput(panel).value === 'Gray' && app.saveButton(panel).textContent === 'Save changes');
check('the form has no cancel button', app.action(panel, 'cancel') === undefined);

console.log('--- opening the lyrics');
app = boot({ locale: 'en', lyricsButton: 'open' });
app.open();
check('with the lyrics already open, the button is not pressed (it would close them)', app.state.lyricsClicks === 0);
app = boot({ locale: 'en', lyricsButton: 'disabled' });
app.open();
check('a song without lyrics: the disabled button is left alone, the panel still opens', app.state.lyricsClicks === 0 && app.state.modal !== null);
app = boot({ locale: 'en', lyricsButton: 'stuck' });
app.open();
check('lyrics that never report as open: the panel opens anyway, once', app.state.displays === 1 && app.state.lyricsClicks === 1);
app = boot({ locale: 'en', lyricsButton: 'missing' });
app.open();
check('no lyrics button on the page: the panel still opens', app.state.modal !== null);

console.log('--- closing the panel');
app = boot({ locale: 'en' });
panel = app.open();
app.popup.closeButton.fire('click');
check('the close button always removes the popup', app.popup.isConnected === false && app.state.popupRemoved === 1);
panel = app.open();
app.popup.overlay.fire('click', { target: panel });
check('a click inside the panel does not close it', app.popup.isConnected === true);
app.popup.overlay.fire('click', { target: app.popup.overlay });
check('a click outside the panel closes it', app.popup.isConnected === false);

console.log('--- the color picker');
app = boot({ locale: 'en' });
panel = app.open();
app.swatches(panel)[0].fire('click');
check('clicking a color opens the picker for it', app.swatches(panel)[0].attributes['aria-expanded'] === 'true');
check('the picker floats over the panel instead of pushing it down', /position:absolute/.test(app.square(panel).parent.style.cssText));
app.hueBar(panel).fire('pointerdown', { clientX: 0, clientY: 50 });
app.square(panel).fire('pointerdown', { clientX: 100, clientY: 0 });
check('top right of the square at hue 0 is pure red', app.css().includes('--lyrics-color-background: #ff0000 !important'));
app.square(panel).fire('pointermove', { clientX: 100, clientY: 100 });
check('dragging to the bottom gives black', app.css().includes('--lyrics-color-background: #000000 !important'));
app.square(panel).fire('pointerup');
app.square(panel).fire('pointermove', { clientX: 100, clientY: 0 });
check('moving without pressing changes nothing', app.css().includes('--lyrics-color-background: #000000 !important'));
app.square(panel).fire('pointerdown', { clientX: 100, clientY: 0 });
app.hueBar(panel).fire('pointerdown', { clientX: 100 / 3, clientY: 5 });
check('the hue bar changes the hue: one third along is green', app.css().includes('--lyrics-color-background: #00ff00 !important'));
check('the picked color is saved', app.saved().background === '#00ff00');
app.swatches(panel)[0].fire('click');
check('clicking the color again closes the picker', app.swatches(panel)[0].attributes['aria-expanded'] === 'false');
app.swatches(panel)[1].fire('click');
panel.fire('pointerdown', { target: {} });
check('a click elsewhere in the panel closes the picker', app.swatches(panel)[1].attributes['aria-expanded'] === 'false');

console.log('--- typing hex values');
typeHex(app, panel, 0, '#9a3c3c');
check('a valid hex value applies at once', app.css().includes('--lyrics-color-background: #9a3c3c !important'));
check('and is saved', app.saved().background === '#9a3c3c');
check('the preset stays selected while its colors are being changed', pressed(app, panel) === 'x--');
check('changing colors does not change the preset until it is saved', app.saved().presets === undefined || app.saved().presets[0].colors.background === '#1e1e1e');
typeHex(app, panel, 2, '#1f770e');
check('"other lines" also drives the sung-lines and notices colors', app.css().includes('--lyrics-color-inactive: #1f770e') && app.css().includes('--lyrics-color-passed: #1f770e') && app.css().includes('--lyrics-color-messaging: #1f770e'));
const hex = typeHex(app, panel, 0, 'red; } body { display:none');
check('an invalid value is rejected', app.css().includes('--lyrics-color-background: #9a3c3c !important') && !app.css().includes('display:none'));
check('and the field snaps back', hex.value === '#9a3c3c');

console.log('--- switching off and on');
const toggle = app.toggle(panel);
toggle.fire('click');
check('off removes the override, so the album color shows', app.css() === '');
check('the switch shows off', toggle.attributes['aria-checked'] === 'false');
check('the chosen colors are kept', app.saved().background === '#9a3c3c' && app.saved().enabled === false);
toggle.fire('click');
check('on brings the same colors back', app.css().includes('--lyrics-color-background: #9a3c3c !important') && toggle.attributes['aria-checked'] === 'true');
toggle.fire('click');
const lockedBody = () => app.all(panel).find((n) => n.style.pointerEvents === 'none');
check('while off, the colors and presets are locked and the album button is off', lockedBody() !== undefined && lockedBody().inert === true && app.albumButton(panel).disabled === true);
app.swatches(panel)[0].fire('click');
toggle.fire('click');
toggle.fire('click');
check('switching off closes the color picker', app.swatches(panel)[0].attributes['aria-expanded'] === 'false');
toggle.fire('click');
check('switching on unlocks them', lockedBody() === undefined && app.albumButton(panel).disabled === false);

console.log('--- choosing a preset');
app.buttons(panel)[1].fire('click');
check('a preset applies its colors and is selected', app.css().includes('--lyrics-color-background: #000000 !important') && pressed(app, panel) === '-x-' && app.saved().enabled === true);
check('the form follows the selection', app.nameInput(panel).value === 'Black');
app.buttons(panel)[2].fire('click');
check('the White preset uses dark text', app.css().includes('--lyrics-color-background: #ffffff') && app.css().includes('--lyrics-color-active: #000000'));

console.log('--- editing a preset, the starting ones included');
const nameField = app.nameInput(panel);
const saveShown = () => app.saveButton(panel).style.visibility === 'visible';
app.buttons(panel)[1].fire('click');
check('with nothing changed, the save button is hidden', !saveShown());
nameField.value = 'Blacker';
nameField.fire('input');
check('typing a different name shows it', saveShown());
nameField.value = 'Black';
nameField.fire('input');
check('typing the original name back hides it again', !saveShown());
typeHex(app, panel, 0, '#050505');
check('changing a color shows it', saveShown());
app.saveButton(panel).fire('click');
check('after saving it is hidden again', !saveShown());
check('new colors can be saved into a starting preset', app.saved().presets[1].colors.background === '#050505' && names(app, panel) === 'Gray|Black|White');
check('which keeps following Spotify\'s language while its name is unchanged', app.saved().presets[1].label === 'presetBlack');
nameField.value = 'A name that is much longer than the limit of fifty characters allows';
nameField.fire('input');
check('the name field is cut at 50 characters', nameField.value.length === 50 && nameField.attributes.maxlength === '50');
nameField.value = 'Pitch black';
nameField.fire('keydown', { key: 'Enter' });
check('and it can be renamed', names(app, panel) === 'Gray|Pitch black|White' && app.saved().presets[1].name === 'Pitch black');
nameField.value = '   ';
app.saveButton(panel).fire('click');
check('an empty name is not saved', app.saved().presets[1].name === 'Pitch black');
app.buttons(panel)[1].fire('click');
app.saveButton(panel).fire('click');
check('saving with nothing changed is accepted', app.saved().presets.length === 3 && app.message(panel).textContent === '');

console.log('--- a new preset');
const save = (name) => { app.action(panel, 'new').fire('click'); nameField.value = name; app.saveButton(panel).fire('click'); };
typeHex(app, panel, 0, '#2a1f3d');
app.action(panel, 'new').fire('click');
check('for a new preset the save button waits for a name', !saveShown());
check('"+ New" turns the form into a new preset: empty name, no delete, nothing selected', nameField.value === '' && app.saveButton(panel).textContent === 'Save' && app.deleteButtons(panel)[0].style.display === 'none' && pressed(app, panel) === '---');
app.buttons(panel)[1].fire('click');
check('clicking a preset leaves that', app.saveButton(panel).textContent === 'Save changes' && pressed(app, panel) === '-x-');
typeHex(app, panel, 0, '#2a1f3d');
save('Night purple');
check('saving adds it with the current colors and selects it', names(app, panel) === 'Gray|Pitch black|White|Night purple' && pressed(app, panel) === '---x' && app.saved().presets[3].colors.background === '#2a1f3d');
check('the form is now about it', nameField.value === 'Night purple' && app.saveButton(panel).textContent === 'Save changes');

console.log('--- no repeated presets');
typeHex(app, panel, 0, '#203040');
save('night PURPLE');
check('a new preset cannot reuse a name', app.saved().presets.length === 4 && /already exists/.test(app.message(panel).textContent));
save('White');
check('nor the name of a starting preset', app.saved().presets.length === 4);
typeHex(app, panel, 0, '#2a1f3d');
save('Copy');
check('nor the same colors under another name', app.saved().presets.length === 4 && /already saved as "Night purple"/.test(app.message(panel).textContent));
app.buttons(panel)[0].fire('click');
nameField.value = 'White';
app.saveButton(panel).fire('click');
check('an existing preset cannot be renamed to a taken name', app.saved().presets[0].label === 'presetDarkModern');

console.log('--- the limit of five presets');
app.buttons(panel)[3].fire('click');
typeHex(app, panel, 0, '#101010');
save('Fifth');
check('five presets in all can exist', app.saved().presets.length === 5);
check('then "+ New" and the album button are switched off', app.action(panel, 'new').disabled === true && app.albumButton(panel).disabled === true);
app.action(panel, 'new').fire('click');
check('and clicking "+ New" does nothing', app.saveButton(panel).textContent === 'Save changes');
app.buttons(panel)[2].fire('click');
nameField.value = 'Paper';
app.saveButton(panel).fire('click');
check('but any preset can still be edited', names(app, panel) === 'Gray|Pitch black|Paper|Night purple|Fifth');

console.log('--- deleting');
app.buttons(panel)[4].fire('click');
let stopped = false;
app.deleteButtons(panel)[0].fire('click', { stopPropagation() { stopped = true; } });
check('deleting keeps the panel open', stopped && app.popup.isConnected === true);
check('it removes the selected preset, then selects and applies its neighbour', names(app, panel) === 'Gray|Pitch black|Paper|Night purple' && pressed(app, panel) === '---x' && app.css().includes('--lyrics-color-background: #2a1f3d !important') && nameField.value === 'Night purple');
check('and makes room again', app.action(panel, 'new').disabled === false);
app.buttons(panel)[0].fire('click');
app.deleteButtons(panel)[0].fire('click', {});
check('a starting preset can be deleted too', names(app, panel) === 'Pitch black|Paper|Night purple' && pressed(app, panel) === 'x--');
app.deleteButtons(panel)[0].fire('click', {});
app.deleteButtons(panel)[0].fire('click', {});
check('down to the last one, which cannot be deleted', names(app, panel) === 'Night purple' && app.deleteButtons(panel)[0].disabled === true);
app.deleteButtons(panel)[0].fire('click', {});
check('so one preset is always selected', app.saved().presets.length === 1 && pressed(app, panel) === 'x');

console.log('--- uninstall');
const box = (name) => app.all(panel).find((n) => n.attributes['data-box'] === name);
const faded = () => box('content').style.opacity === '0.25' && box('content').style.pointerEvents === 'none' && box('content').inert === true;
check('the uninstall box is hidden at first and the panel is usable', box('uninstall').style.display === 'none' && !faded());
app.action(panel, 'uninstall').fire('click');
check('"Uninstall" opens a box in the middle of the panel, with the panel dimmed behind', box('uninstall').style.display === 'flex' && /top:50%/.test(box('uninstall').style.cssText) && faded());
check('nothing is erased before confirming', app.saved().presets.length === 1);
app.action(panel, 'uninstall-cancel').fire('click');
check('cancel closes the box and unlocks the panel', box('uninstall').style.display === 'none' && !faded() && app.saved() !== null);
app.action(panel, 'uninstall').fire('click');
panel.fire('click', { target: box('content') });
check('so does a click on the faded panel', box('uninstall').style.display === 'none' && !faded());
app.action(panel, 'uninstall').fire('click');
app.action(panel, 'uninstall-confirm').fire('click');
check('confirming erases everything saved', app.saved() === null && names(app, panel) === 'Gray|Black|White');
check('then says how to finish: close Spotify, use the Start menu entry', box('uninstall').style.display === 'flex' && app.all(panel).some((n) => /Start menu and choose "Uninstall Lyrics Color"/.test(n.textContent) && n.children.length === 0));
check('it never touches the clipboard and shows no command to paste', app.state.copied === null && !app.all(panel).some((n) => /powershell|ExecutionPolicy|Ctrl\+V/i.test(n.textContent)));
app.action(panel, 'uninstall-close').fire('click');
check('OK closes the box', box('uninstall').style.display === 'none' && !faded());
check('the footer shows only the version', app.all(panel).some((n) => n.textContent === 'v1.0.0') && !app.all(panel).some((n) => /^Lyrics Color 1/.test(n.textContent)));

console.log('--- restoring the defaults');
typeHex(app, panel, 0, '#123456');
app.resetButton(panel).fire('click');
check('the first click only asks for confirmation', app.saved().background === '#123456' && app.resetButton(panel).textContent === 'Confirm?');
app.resetButton(panel).fire('click');
check('the second click removes everything saved', app.saved() === null);
check('and goes back to the default colors, switched on', app.css().includes('--lyrics-color-background: #1e1e1e !important') && app.toggle(panel).attributes['aria-checked'] === 'true');
check('with the three starting presets, the first one selected', names(app, panel) === 'Gray|Black|White' && pressed(app, panel) === 'x--' && nameField.value === 'Gray');

console.log('--- saving the album colors');
app = boot({ locale: 'en', album: { name: 'A Very Long Album Name (Super Deluxe Anniversary Edition, Remastered)', colors: { background: 'rgb(200, 16, 46)', active: '#FFFFFF', inactive: 'rgba(0, 0, 0, 0.5)' } } });
panel = app.open();
app.albumButton(panel).fire('click');
let albumPreset = app.saved().presets[3];
check('it adds a preset named after the album, cut at 50 characters', albumPreset.name === 'A Very Long Album Name (Super Deluxe Anniversary E' && albumPreset.name.length === 50);
check('with the album colors, see-through ones mixed with the background', albumPreset.colors.background === '#c8102e' && albumPreset.colors.active === '#ffffff' && albumPreset.colors.inactive === '#640817');
check('the colors in use and the selection do not change', app.css().includes('--lyrics-color-background: #1e1e1e !important') && pressed(app, panel) === 'x---');
check('a notice says it was saved, floating over the panel', /^Saved as/.test(app.albumMessage(panel).textContent) && /position:absolute/.test(app.albumMessage(panel).style.cssText));
app.albumButton(panel).fire('click');
check('the same album is not saved twice', app.saved().presets.length === 4 && /already/.test(app.albumMessage(panel).textContent));
app = boot({ locale: 'en' });
panel = app.open();
app.albumButton(panel).fire('click');
check('with no album colors on the page, nothing is saved and a message says why', app.saved() === null && /album colors/.test(app.albumMessage(panel).textContent));

console.log('--- restart with saved settings, Spotify in Portuguese');
const good = { background: '#111111', active: '#eeeeee', inactive: '#888888' };
app = boot({ locale: 'pt-BR', stored: { enabled: true, background: '#112233', active: '#ffffff', inactive: '#858585', selected: 1, presets: [{ label: 'presetBlack', colors: good }, { name: 'Minha', colors: { background: '#112233', active: '#ffffff', inactive: '#858585' } }] } });
check('saved colors are restored', app.css().includes('--lyrics-color-background: #112233 !important'));
check('menu item is in Portuguese', app.state.menu.label === 'Cor da letra');
panel = app.open();
check('saved presets and the selection come back, starting ones in Portuguese', names(app, panel) === 'Preto|Minha' && pressed(app, panel) === '-x' && app.toggle(panel).attributes['aria-label'] === 'Cores personalizadas');

console.log('--- other situations');
app = boot({ locale: 'es-419' });
check('Spanish is supported', app.state.menu.label === 'Color de la letra' && names(app, app.open()) === 'Gris|Negro|Blanco');
app = boot({ locale: 'zh-CN' });
check('Chinese is supported', app.state.menu.label === '歌词颜色' && names(app, app.open()) === '灰色|黑色|白色');
app = boot({ locale: 'zh-CN', stored: { enabled: true, presets: [{ name: 'Meu nome', colors: { background: '#111111', active: '#eeeeee', inactive: '#888888' } }] } });
check('a name the user gave to a preset is never translated', names(app, app.open()) === 'Meu nome');
const table = source.slice(source.indexOf('const TEXTS = {'), source.indexOf('function currentLanguage'));
const keysOf = (lang) => { const start = table.indexOf('    ' + lang + ': {'); return [...table.slice(start, table.indexOf('    },', start)).matchAll(/^      (\w+): /gm)].map((m) => m[1]).join(); };
check('every language has the same texts as English', ['pt', 'es', 'zh'].every((lang) => keysOf(lang) === keysOf('en')) && keysOf('en').split(',').length > 30);
app = boot({ locale: 'ja' });
check('an unsupported language falls back to English', app.state.menu.label === 'Lyrics Color');
app = boot({ locale: 'en', stored: { enabled: true, presets: [{ name: 'Mine', colors: good }, { name: 'Broken', colors: { background: 'url(x)' } }, 'junk', { label: 'notALabel', colors: good }] } });
check('malformed saved presets are dropped', names(app, app.open()) === 'Mine');
app = boot({ locale: 'en', stored: { enabled: true, presets: ['junk'] } });
check('if none survive, the starting presets come back', names(app, app.open()) === 'Gray|Black|White');
app = boot({ locale: 'en', stored: { enabled: true, presets: [{ name: 'x'.repeat(60), colors: good }] } });
check('an over-long saved preset name is cut on load', app.buttons(app.open())[0].textContent.length === 50);
app = boot({ locale: 'en', stored: { enabled: true, presets: Array.from({ length: 12 }, (_, n) => ({ name: 'p' + n, colors: good })) } });
check('more than five saved presets are cut to five on load', app.buttons(app.open()).length === 5);
app = boot({ locale: 'en', stored: { enabled: true, background: '#000000', active: '#ffffff', inactive: '#6e6e6e', custom: [{ name: 'Old one', colors: good }, { name: 'Old two', colors: good }, { name: 'Old three', colors: good }] } });
panel = app.open();
check('presets from an earlier build are kept after the starting ones, up to five', names(app, panel) === 'Gray|Black|White|Old one|Old two');
check('and the preset matching the colors in use is selected', pressed(app, panel) === '-x---');
app = boot({ locale: 'en', stored: { enabled: true, background: 'javascript:alert(1)', active: '#fff', selected: 99 } });
check('tampered saved values fall back to the defaults', app.css().includes('--lyrics-color-background: #1e1e1e') && app.css().includes('--lyrics-color-active: #ffffff') && pressed(app, app.open()) === 'x--');
app = boot({ locale: 'en', stored: { enabled: false } });
check('starts with the album color when that was the last choice', app.css() === '');
app = boot({ locale: 'en', playbar: false });
check('works without the bottom bar API', app.state.menu !== null && app.state.bar === null);

console.log(failed ? '\nSome checks FAILED.' : '\nAll checks passed.');
process.exit(failed ? 1 : 0);
