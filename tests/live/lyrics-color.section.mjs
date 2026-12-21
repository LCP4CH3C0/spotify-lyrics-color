// Live checks of Lyrics Color, run by harness.mjs (see live.test.mjs).

const DROPLET = 'M8 .6C5';

export default {
    name: 'Lyrics Color',
    storage: ['lyrics-color:settings'],
    async run(t) {
        const { js, wait, check } = t;
        const loaded = await js((m) => !!document.getElementById('lyrics-color-style') && !!window.__live.barButton(m), DROPLET);
        check('Lyrics Color loaded (stylesheet + droplet button)', loaded);
        if (!loaded) return;
        if (!/^en/.test(t.locale)) t.info('Spotify language', `${t.locale}: the preset names checked below are the English ones`);

        // The droplet, with the lyrics closed, opens the lyrics first and then the panel.
        await js(() => { if (window.__live.lyricsShowing()) window.__live.lyricsButton().click(); });
        await wait(1000);
        await js((m) => window.__live.barButton(m).click(), DROPLET);
        await wait(3000);
        const opened = await js(() => ({ showing: window.__live.lyricsShowing(), modal: !!window.__live.modal(), lines: window.__live.lines().length }));
        check('Droplet opens the lyrics and then the panel', opened.showing && opened.modal && opened.lines > 0, `${opened.lines} lines`);

        const presets = [
            { name: 'Gray', background: '#1e1e1e', active: '#ffffff', inactive: '#858585' },
            { name: 'Black', background: '#000000', active: '#ffffff', inactive: '#6e6e6e' },
            { name: 'White', background: '#ffffff', active: '#000000', inactive: '#9a9a9a' },
        ];
        for (const preset of presets) {
            const clicked = await js((name) => {
                const b = [...window.__live.modal().querySelectorAll('button')].find((x) => x.textContent.trim() === name);
                if (b) b.click();
                return !!b;
            }, preset.name);
            // Spotify fades the colors: wait up to 6 seconds for them to settle.
            const want = await js((p) => ({ background: window.__live.rgb(p.background), active: window.__live.rgb(p.active), inactive: window.__live.rgb(p.inactive) }), preset);
            const seen = await js(async (w) => {
                let now = null;
                for (let i = 0; i < 30; i += 1) {
                    await new Promise((r) => setTimeout(r, 200));
                    now = { background: window.__live.background(), colors: window.__live.lineColors() };
                    if (now.background === w.background && now.colors.every((c) => c === w.active || c === w.inactive)) break;
                }
                return now;
            }, want);
            const okColors = seen.colors.includes(want.inactive) && seen.colors.every((c) => c === want.active || c === want.inactive);
            check(`Preset ${preset.name}: background and line colors applied`, clicked && seen.background === want.background && okColors,
                `background ${seen.background}, lines ${seen.colors.join(' / ')}`);
            await js(() => window.__live.closeModal());
            await wait(600);
            await t.shot(`lyrics-color-${preset.name.toLowerCase()}`);
            await js((m) => window.__live.barButton(m).click(), DROPLET);
            await wait(1200);
        }

        // The current line takes the "current line" color while the song plays.
        const activeSeen = await js(async (rgb) => {
            for (let i = 0; i < 30; i += 1) {
                if (window.__live.allLineColors().includes(rgb)) return true;
                await new Promise((r) => setTimeout(r, 200));
            }
            return false;
        }, 'rgb(0, 0, 0)');
        check('White preset: the current line is drawn in the "current line" color', activeSeen);

        // The switch off gives the album color back.
        await js(() => window.__live.modal().querySelector('button[role="switch"]').click());
        await wait(1200);
        const off = await js(() => ({ style: document.getElementById('lyrics-color-style')?.textContent || '', background: window.__live.background(), pressed: window.__live.modal().querySelector('button[role="switch"]').getAttribute('aria-checked') }));
        check('Switch off: override removed, album color back', off.style === '' && off.pressed === 'false' && off.background !== 'rgb(255, 255, 255)', `background ${off.background}`);
        await js(() => window.__live.closeModal());
        await wait(600);
        await t.shot('lyrics-color-off');
        await js((m) => window.__live.barButton(m).click(), DROPLET);
        await wait(1200);
        await js(() => window.__live.modal().querySelector('button[role="switch"]').click());
        await wait(800);

        // Restore defaults: two clicks, storage emptied, three presets, Gray applied.
        await js(() => { const r = window.__live.modal().querySelector('[data-action="reset"]'); r.click(); r.click(); });
        await wait(800);
        const reset = await js(() => ({
            stored: Spicetify.LocalStorage.get('lyrics-color:settings'),
            presets: [...window.__live.modal().querySelectorAll('button')].filter((b) => ['Gray', 'Black', 'White'].includes(b.textContent.trim())).length,
            background: window.__live.background(),
        }));
        check('Restore defaults: storage emptied, the three presets, Gray applied', !reset.stored && reset.presets === 3 && reset.background === 'rgb(30, 30, 30)', `background ${reset.background}`);
        await js(() => window.__live.closeModal());
        // The harness writes the saved settings back at the end; until the reload, the
        // extension keeps the defaults in memory, which the other sections do not mind.
    },
};
