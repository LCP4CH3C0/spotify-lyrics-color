// Minimal Chrome DevTools Protocol client for the Spotify desktop app.
//
// Spotify must be running with --remote-debugging-port=9222 (see run-live.ps1).
// Node 22+ is needed for the built-in WebSocket.
//
//   node cdp.mjs eval "<expression>"     evaluates in the Spotify page, awaits promises, prints JSON
//   node cdp.mjs shot <file.png>         saves a screenshot of the Spotify window
//
// Also imported by live.test.mjs.

import { writeFileSync } from 'node:fs';

const PORT = Number(process.env.SPOTIFY_DEBUG_PORT || 9222);

export async function connect() {
    const list = await (await fetch(`http://127.0.0.1:${PORT}/json`)).json();
    const page = list.find((t) => t.type === 'page' && t.url.includes('xpui'));
    if (!page) throw new Error('Spotify page not found on the debugging port');
    const ws = new WebSocket(page.webSocketDebuggerUrl);
    await new Promise((resolve, reject) => { ws.onopen = resolve; ws.onerror = reject; });
    let id = 0;
    const pending = new Map();
    ws.onmessage = (event) => {
        const message = JSON.parse(event.data);
        if (message.id && pending.has(message.id)) {
            const { resolve, reject } = pending.get(message.id);
            pending.delete(message.id);
            if (message.error) reject(new Error(message.error.message)); else resolve(message.result);
        }
    };
    const send = (method, params = {}) => new Promise((resolve, reject) => {
        id += 1;
        pending.set(id, { resolve, reject });
        ws.send(JSON.stringify({ id, method, params }));
    });
    async function evaluate(expression) {
        const result = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true, userGesture: true });
        if (result.exceptionDetails) {
            const text = result.exceptionDetails.exception?.description || result.exceptionDetails.text;
            throw new Error(`in page: ${text}`);
        }
        return result.result.value;
    }
    async function screenshot(file) {
        const { data } = await send('Page.captureScreenshot', { format: 'png' });
        writeFileSync(file, Buffer.from(data, 'base64'));
        return file;
    }
    return { send, evaluate, screenshot, close: () => ws.close() };
}

if (process.argv[1]?.endsWith('cdp.mjs')) {
    const [command, argument] = process.argv.slice(2);
    if (command) {
        const page = await connect();
        try {
            if (command === 'eval') console.log(JSON.stringify(await page.evaluate(argument), null, 2));
            else if (command === 'shot') console.log(await page.screenshot(argument));
            else throw new Error(`unknown command ${command}`);
        } finally { page.close(); }
    }
}
