// Records the list of shader programs the web build compiles: runs the exported game
// in a hidden Chrome or Edge, through the shader warm-up and into the level.
//
//   node record.mjs <exported .html> <list to update> [log file]
//
// export_plugin.gd runs this after each web export. Needs Node 22 and Chrome or Edge
// (or set CHROME to a Chromium browser). The old list is kept if anything goes wrong.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';

const TIMEOUT_S = 240;
const QUIET_MS = 5000; // No new shader for this long after the level appears: done.
const [page, listPath, logPath] = process.argv.slice(2).map((p) => path.resolve(p));
const root = path.dirname(page);
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

function report(message) {
	console.log(message);
	if (logPath) {
		fs.writeFileSync(logPath, message);
	}
}

function findBrowser() {
	const env = process.env;
	const found = [
		env.CHROME,
		...[env.ProgramFiles, env['ProgramFiles(x86)'], env.LOCALAPPDATA].filter(Boolean).flatMap((dir) => [
			path.join(dir, 'Google/Chrome/Application/chrome.exe'),
			path.join(dir, 'Microsoft/Edge/Application/msedge.exe')]),
		'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
		'/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser',
	].find((p) => p && fs.existsSync(p));
	if (!found) {
		throw new Error('no Chrome or Edge found (set CHROME to its path)');
	}
	return found;
}

function serve() {
	const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm' };
	const server = http.createServer((request, response) => {
		const file = path.join(root, decodeURIComponent(new URL(request.url, 'http://x').pathname));
		if (!file.startsWith(root) || !fs.existsSync(file) || !fs.statSync(file).isFile()) {
			response.writeHead(404).end();
			return;
		}
		response.writeHead(200, {
			'Content-Type': types[path.extname(file)] || 'application/octet-stream',
			'Content-Length': fs.statSync(file).size,
			// For builds with thread support.
			'Cross-Origin-Opener-Policy': 'same-origin',
			'Cross-Origin-Embedder-Policy': 'require-corp',
		});
		fs.createReadStream(file).pipe(response);
	});
	return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve(server)));
}

/** A DevTools connection to the browser's page: evaluate(expression) -> value. */
async function connect(profile, browser) {
	const portFile = path.join(profile, 'DevToolsActivePort');
	for (let i = 0; !(fs.existsSync(portFile) && fs.readFileSync(portFile, 'utf8').includes('\n')); i++) {
		if (i > 100 || browser.exitCode !== null) {
			throw new Error('the browser did not start');
		}
		await sleep(200);
	}
	const port = fs.readFileSync(portFile, 'utf8').split('\n')[0];
	const targets = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
	const socket = new WebSocket(targets.find((t) => t.type === 'page').webSocketDebuggerUrl);
	await new Promise((resolve, reject) => {
		socket.onopen = resolve;
		socket.onerror = () => reject(new Error('could not connect to the browser'));
	});
	const waiting = new Map();
	socket.onmessage = ({ data }) => {
		const message = JSON.parse(data);
		waiting.get(message.id)?.(message);
		waiting.delete(message.id);
	};
	socket.onclose = () => waiting.forEach((resolve) => resolve({ error: { message: 'the browser closed' } }));
	let id = 0;
	const send = async (method, params) => {
		const reply = await new Promise((resolve) => {
			waiting.set(++id, resolve);
			socket.send(JSON.stringify({ id, method, params }));
		});
		if (reply.error || reply.result.exceptionDetails) {
			throw new Error(reply.error?.message ?? reply.result.exceptionDetails.exception?.description);
		}
		return reply.result;
	};
	return {
		send,
		evaluate: async (expression) => (await send('Runtime.evaluate',
			{ expression, awaitPromise: true, returnByValue: true })).result.value,
	};
}

async function record(server, profile, browser) {
	const { send, evaluate } = await connect(profile, browser);
	const url = `http://127.0.0.1:${server.address().port}/${encodeURIComponent(path.basename(page))}?shader-record`;
	await send('Page.navigate', { url });
	const started = Date.now();
	let state;
	do {
		if (Date.now() - started > TIMEOUT_S * 1000) {
			throw new Error(`the level did not appear within ${TIMEOUT_S} s`);
		}
		await sleep(1000);
		state = await evaluate(`(() => { const s = window.shaderPrecompile; return s && {
			finished: s.levelReached && performance.now() - s.lastLink > ${QUIET_MS}, active: s.active, misses: s.misses } })()`);
	} while (!state?.finished);
	const gpu = await evaluate(`(() => { const gl = document.createElement('canvas').getContext('webgl2');
		return gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL) })()`);
	if (/swiftshader/i.test(gpu)) {
		throw new Error('the browser is not using the graphics card, so its shaders may differ from players\'');
	}
	const list = Buffer.from(await evaluate('window.shaderPrecompile.exportList()'), 'base64');
	const { programs } = JSON.parse((await import('node:zlib')).gunzipSync(list));
	if (!programs.length) {
		throw new Error('nothing was recorded');
	}
	for (const target of [listPath, path.join(root, 'shader_programs.bin')]) {
		fs.writeFileSync(`${target}.tmp`, list);
		fs.renameSync(`${target}.tmp`, target);
	}
	const seconds = Math.round((Date.now() - started) / 1000);
	report(`recorded ${programs.length} programs in ${seconds} s (${state.active ? `${state.misses} were not on the old list` : 'no old list'})`);
}

let server;
let browser;
let profile;
try {
	if (typeof WebSocket === 'undefined') {
		throw new Error('needs Node 22 or newer');
	}
	const executable = findBrowser();
	server = await serve();
	profile = fs.mkdtempSync(path.join(os.tmpdir(), 'shader-record-'));
	browser = spawn(executable, [`--user-data-dir=${profile}`, '--remote-debugging-port=0', '--headless=new',
		'--no-first-run', '--no-default-browser-check', '--mute-audio', '--window-size=1280,720',
		'--enable-gpu', '--ignore-gpu-blocklist', ...(process.platform === 'win32' ? ['--use-angle=d3d11'] : []),
		'about:blank'], { stdio: 'ignore' });
	await record(server, profile, browser);
} catch (error) {
	report(`kept the old list: ${error.message}`);
	process.exitCode = 1;
} finally {
	if (browser && browser.exitCode === null) {
		const gone = new Promise((resolve) => browser.once('exit', resolve));
		browser.kill();
		await Promise.race([gone, sleep(5000)]);
	}
	server?.close();
	server?.closeAllConnections();
	if (profile) {
		fs.rmSync(profile, { recursive: true, force: true, maxRetries: 20, retryDelay: 250 });
	}
}
