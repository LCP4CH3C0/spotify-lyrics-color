// Shared harness for the live tests inside the real Spotify desktop app (Windows).
//
// Each extension has a "section" (an async function that receives the context below
// and runs its checks); live.test.mjs passes its sections to runLive(). The same file
// is used, unchanged, by Lyrics Color, Lyrics Study and the Audio Visualizer, so the
// combined test of all three is just a list of three sections.
//
// What it does around the sections:
//   - connects to Spotify on the DevTools port (see cdp.mjs and run-live.ps1);
//   - reads what the extensions saved, so that it can be written back at the end;
//   - lets each section prepare Spotify before the page is reloaded (settings that
//     an extension reads only when Spotify loads);
//   - plays a song with lyrics and an audio analysis, 60 seconds in, lyrics closed;
//   - at the end writes back what was saved, puts back the track that was playing,
//     paused, reloads the page and prints the results.

import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { connect } from './cdp.mjs';

// Shape of You: English, line-synced lyrics, and Spotify has an audio analysis for it
// (the visualizer and the word jump need one; Bohemian Rhapsody, for one, has none).
export const TRACK = process.env.LIVE_TRACK || 'spotify:track:7qiZfU4dY1lWllzX7mPBI3';

// Helpers defined inside the page, as window.__live.
function pageHelpers() {
    window.__live = {
        rgb(hex) { const n = parseInt(hex.slice(1), 16); return `rgb(${(n >> 16) & 255}, ${(n >> 8) & 255}, ${n & 255})`; },
        // A bottom bar button of an extension, found by a piece of its icon.
        barButton(marker) {
            return [...document.querySelectorAll('button')].find((b) => b.innerHTML.includes(marker)) || null;
        },
        lyricsButton() { return document.querySelector('[data-testid="lyrics-button"]'); },
        lyricsShowing() {
            const b = this.lyricsButton();
            return !!b && (b.getAttribute('aria-pressed') === 'true' || b.getAttribute('data-active') === 'true');
        },
        async showLyrics() {
            if (!this.lyricsShowing()) this.lyricsButton().click();
            for (let i = 0; i < 30 && !this.lines().length; i += 1) await new Promise((r) => setTimeout(r, 200));
        },
        lines() { return [...document.querySelectorAll('.lyrics-lyricsContent-text')]; },
        visibleLines() {
            return this.lines().filter((l) => { const r = l.getBoundingClientRect(); return r.top > 80 && r.bottom < innerHeight - 120 && r.width > 0; });
        },
        // Background actually painted behind the lyrics: first opaque layer under a point left of a line.
        background() {
            const line = this.visibleLines()[0];
            if (!line) return null;
            const r = line.getBoundingClientRect();
            for (const el of document.elementsFromPoint(Math.max(2, r.left - 20), r.top + 4)) {
                const c = getComputedStyle(el).backgroundColor;
                // Translucent layers (the dark sheet behind a panel) are skipped.
                if (c && c.startsWith('rgb(')) return c;
            }
            return null;
        },
        // Colors of the lines on screen (lines far off screen may not have finished fading).
        lineColors() { return [...new Set(this.visibleLines().map((l) => getComputedStyle(l).color))]; },
        allLineColors() { return [...new Set(this.lines().map((l) => getComputedStyle(l).color))]; },
        // What Spotify knows about a line (its text and start time), from its React props.
        props(node) {
            const key = Object.keys(node).find((k) => k.startsWith('__reactFiber$'));
            let f = key ? node[key] : null;
            for (let d = 0; f && d < 8; d += 1, f = f.return) {
                const p = f.memoizedProps;
                if (p && typeof p.text === 'string' && typeof p.start === 'number') return p;
            }
            return null;
        },
        modal() { return Spicetify.PopupModal && Spicetify.PopupModal.isConnected ? Spicetify.PopupModal : document.querySelector('.GenericModal'); },
        closeModal() { const m = this.modal(); if (m && m.isConnected) { try { Spicetify.PopupModal.hide(); } catch (e) { /* */ } if (m.isConnected) m.remove(); } },
    };
}

/**
 * sections: [{ name, storage: [keys], prepare?: async (t) => {}, run: async (t) => {} }]
 */
export async function runLive(sections) {
    const shots = process.argv[2] || join(process.cwd(), 'live-shots');
    mkdirSync(shots, { recursive: true });

    const page = await connect();
    const js = (fn, ...args) => page.evaluate(`(${fn})(${args.map((a) => JSON.stringify(a)).join(',')})`);
    const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
    const results = [];
    const t = {
        page, js, wait, TRACK,
        check(name, ok, detail = '') {
            results.push({ name, ok: !!ok, detail });
            console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? `  (${detail})` : ''}`);
        },
        info(name, detail) {
            results.push({ name, ok: null, detail });
            console.log(`INFO  ${name}  (${detail})`);
        },
        async shot(name) { await page.screenshot(join(shots, `${name}.png`)); },
        async mouse(type, x, y) {
            await page.send('Input.dispatchMouseEvent', { type, x, y, button: type === 'mouseMoved' ? 'none' : 'left', clickCount: type === 'mouseMoved' ? 0 : 1 });
        },
        async click(x, y) { await t.mouse('mouseMoved', x, y); await t.mouse('mousePressed', x, y); await t.mouse('mouseReleased', x, y); },
    };

    async function waitReady() {
        for (let i = 0; i < 60; i += 1) {
            const ready = await page.evaluate('!!(window.Spicetify && Spicetify.Player && Spicetify.LocalStorage && Spicetify.Platform && Spicetify.Platform.PlayerAPI && document.querySelector(\'[data-testid="lyrics-button"]\'))').catch(() => false);
            if (ready) { await wait(2000); return; } // let the extensions start
            await wait(500);
        }
        throw new Error('Spotify did not finish loading');
    }
    await waitReady();

    const keys = sections.flatMap((s) => s.storage || []);
    const before = await js((list) => ({
        saved: Object.fromEntries(list.map((k) => [k, Spicetify.LocalStorage.get(k)])),
        track: Spicetify.Player.data?.item?.uri || '',
        position: (() => { try { return Spicetify.Player.getProgress(); } catch (e) { return 0; } })(),
    }), keys);
    t.saved = before.saved;

    try {
        // Settings read only when Spotify loads: each section sets them, then one reload.
        const preparing = sections.filter((s) => s.prepare);
        for (const section of preparing) await section.prepare(t);
        if (preparing.length) {
            await js(() => { setTimeout(() => location.reload(), 100); return true; });
            await wait(2000);
            await waitReady();
        }
        await js(pageHelpers);

        const env = await js(() => ({ version: Spicetify.Platform?.version || '', locale: Spicetify.Locale?.getLocale?.() || '' }));
        t.info('Spotify version', env.version);
        t.locale = env.locale;

        await js(async (uri) => { await Spicetify.Player.playUri(uri); }, TRACK);
        await wait(3500);
        await js(() => { if (window.__live.lyricsShowing()) window.__live.lyricsButton().click(); Spicetify.Player.seek(60000); });
        await wait(1500);
        const playing = await js(() => ({ name: Spicetify.Player.data?.item?.name, playing: Spicetify.Player.isPlaying(), lyrics: !window.__live.lyricsButton()?.disabled }));
        t.check('Test track plays and has lyrics', playing.playing && playing.lyrics, playing.name);

        for (const section of sections) {
            console.log(`\n-- ${section.name}`);
            try {
                await section.run(t);
            } catch (err) {
                t.check(`${section.name}: ran to the end`, false, err.message);
            }
            await js(() => window.__live.closeModal()).catch(() => {});
            await js(async () => {
                Spicetify.Player.play();
                for (let i = 0; i < 30 && !Spicetify.Player.isPlaying(); i += 1) await new Promise((r) => setTimeout(r, 200));
            }).catch(() => {});
        }
    } catch (err) {
        t.check('Test ran to the end', false, err.message);
    } finally {
        await js((saved) => {
            for (const [key, value] of Object.entries(saved)) {
                if (value === null || value === undefined) Spicetify.LocalStorage.remove(key);
                else Spicetify.LocalStorage.set(key, value);
            }
        }, before.saved).catch(() => {});
        if (before.track) {
            await js(async (b) => { await Spicetify.Player.playUri(b.track); await new Promise((r) => setTimeout(r, 2000)); Spicetify.Player.seek(b.position); Spicetify.Player.pause(); }, before).catch(() => {});
        }
        await js(() => { setTimeout(() => location.reload(), 100); return true; }).catch(() => {});
        page.close();
    }

    const failed = results.filter((r) => r.ok === false);
    console.log(`\n${results.filter((r) => r.ok).length} passed, ${failed.length} failed. Screenshots: ${shots}`);
    process.exit(failed.length ? 1 : 0);
}
