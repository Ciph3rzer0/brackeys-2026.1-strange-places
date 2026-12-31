// Compiles the game's shaders in parallel while it loads. See README.md beside the
// original in addons/shader_precompile/.
//
// Godot asks "did that compile?" right after every shader, so the browser has to
// finish each one before it starts the next. This submits a recorded list of them all
// at once, in the game's own WebGL context (compiled programs can't move between
// contexts), and hands each finished program over when Godot links the same source.
// Anything not on the list compiles as it always did.
(() => {
	'use strict';
	const LIST = 'shader_programs.bin';
	const CONTEXT_KEYS = ['alpha', 'depth', 'stencil', 'antialias', 'premultipliedAlpha',
		'preserveDrawingBuffer', 'powerPreference', 'failIfMajorPerformanceCaveat', 'desynchronized'];
	if (typeof WebGL2RenderingContext === 'undefined') {
		return;
	}

	// Read by autoloads/shader_warmup.gd and by record.mjs.
	const state = window.shaderPrecompile = {
		active: false, // The list was submitted.
		done: false, // Everything on it has compiled.
		ready: 0,
		total: 0,
		hits: 0, // Programs handed to the game...
		misses: 0, // ...and those it had to compile itself.
		recording: new URLSearchParams(location.search).has('shader-record'),
		levelReached: false,
		lastLink: 0,
	};

	// The warm-up calls this when the real level is added.
	state.reachLevel = () => {
		state.lastLink = performance.now();
		state.levelReached = true;
	};

	const proto = WebGL2RenderingContext.prototype;
	const gl = {}; // The browser's own functions.
	for (const name of ['createShader', 'shaderSource', 'compileShader', 'getShaderParameter', 'attachShader',
		'bindAttribLocation', 'transformFeedbackVaryings', 'linkProgram', 'getProgramParameter']) {
		gl[name] = proto[name];
	}

	const shaderInfo = new WeakMap(); // Shader -> {type, source}
	const programInfo = new WeakMap(); // Program -> {shaders, feedback, attribs}
	const standIns = new WeakMap(); // The game's program -> the precompiled one.
	const pool = new Map(); // Program key -> precompiled programs not handed out yet.
	const listed = new Set(); // Sources on the list: no need to compile them again.
	const sourceIds = new Map();
	const recorded = [];
	let contextAttributes = null;
	let completionStatus = 0;

	function sourceId(source) {
		if (!sourceIds.has(source)) {
			sourceIds.set(source, sourceIds.size);
		}
		return sourceIds.get(source);
	}

	function programKey(info) {
		return JSON.stringify([
			info.shaders.map((s) => [s.type, sourceId(s.source)]).sort((a, b) => a[0] - b[0]),
			info.feedback, info.attribs]);
	}

	function infoOf(program) {
		if (!programInfo.has(program)) {
			programInfo.set(program, { shaders: [], objects: [], feedback: null, attribs: [] });
		}
		return programInfo.get(program);
	}

	proto.createShader = function (type) {
		const shader = gl.createShader.call(this, type);
		if (shader) {
			shaderInfo.set(shader, { type, source: '' });
		}
		return shader;
	};
	proto.shaderSource = function (shader, source) {
		if (shaderInfo.has(shader)) {
			shaderInfo.get(shader).source = source;
		}
		gl.shaderSource.call(this, shader, source);
	};
	const isListed = (shader) => shaderInfo.has(shader) && listed.has(shaderInfo.get(shader).source);
	proto.compileShader = function (shader) {
		if (!isListed(shader)) {
			gl.compileShader.call(this, shader);
		}
	};
	proto.getShaderParameter = function (shader, name) {
		if (name === this.COMPILE_STATUS && isListed(shader)) {
			return true;
		}
		return gl.getShaderParameter.call(this, shader, name);
	};
	proto.attachShader = function (program, shader) {
		if (shaderInfo.has(shader)) {
			const info = infoOf(program);
			info.shaders.push(shaderInfo.get(shader));
			info.objects.push(shader);
		}
		gl.attachShader.call(this, program, shader);
	};
	proto.bindAttribLocation = function (program, index, name) {
		infoOf(program).attribs.push([index, name]);
		gl.bindAttribLocation.call(this, program, index, name);
	};
	proto.transformFeedbackVaryings = function (program, varyings, mode) {
		infoOf(program).feedback = [[...varyings], mode];
		gl.transformFeedbackVaryings.call(this, program, varyings, mode);
	};
	proto.linkProgram = function (program) {
		const info = infoOf(program);
		state.lastLink = performance.now();
		if (state.recording) {
			recorded.push({ shaders: info.shaders.map((s) => ({ ...s })), feedback: info.feedback, attribs: info.attribs });
		}
		const spares = pool.get(programKey(info));
		if (spares && spares.length) {
			standIns.set(program, spares.shift());
			state.hits++;
			return;
		}
		if (state.active) {
			state.misses++;
		}
		// Listed shaders were skipped above, but this combination isn't on the list.
		info.objects.filter(isListed).forEach((shader) => gl.compileShader.call(this, shader));
		gl.linkProgram.call(this, program);
	};
	// Everything else that takes a program gets the precompiled one.
	for (const name of ['useProgram', 'deleteProgram', 'validateProgram', 'getProgramParameter', 'getProgramInfoLog',
		'getUniformLocation', 'getUniform', 'getUniformIndices', 'getUniformBlockIndex', 'uniformBlockBinding',
		'getActiveUniform', 'getActiveUniforms', 'getActiveUniformBlockName', 'getActiveUniformBlockParameter',
		'getActiveAttrib', 'getAttribLocation', 'getFragDataLocation', 'getTransformFeedbackVarying']) {
		const original = proto[name];
		proto[name] = function (program, ...rest) {
			return original.call(this, (program && standIns.get(program)) || program, ...rest);
		};
	}

	const getContext = HTMLCanvasElement.prototype.getContext;
	HTMLCanvasElement.prototype.getContext = function (type, attributes) {
		if (type === 'webgl2' && this.id === 'canvas' && attributes) {
			const asked = {};
			CONTEXT_KEYS.filter((key) => key in attributes).forEach((key) => {
				asked[key] = attributes[key];
			});
			if (state.active && JSON.stringify(asked) !== JSON.stringify(contextAttributes)) {
				console.warn('Shader precompile: the game asked for different WebGL settings than recorded; record the list again.');
			}
			contextAttributes = asked;
		}
		return getContext.call(this, type, attributes);
	};

	async function unpack(response) {
		const bytes = new Uint8Array(await response.arrayBuffer());
		// Some hosts unzip it on the way.
		if (bytes[0] !== 0x1f || bytes[1] !== 0x8b) {
			return JSON.parse(new TextDecoder().decode(bytes));
		}
		return new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).json();
	}

	async function submit() {
		const response = await fetch(LIST);
		if (!response.ok) {
			throw new Error(`${LIST}: ${response.status}`);
		}
		const list = await unpack(response);
		if (contextAttributes) {
			throw new Error('the game started before the list arrived');
		}
		const canvas = document.getElementById('canvas');
		const context = canvas && getContext.call(canvas, 'webgl2', list.context);
		const extension = context && context.getExtension('KHR_parallel_shader_compile');
		if (!extension) {
			throw new Error('this browser has no parallel shader compiling');
		}
		contextAttributes = list.context;
		completionStatus = extension.COMPLETION_STATUS_KHR;

		const sources = list.sources.map((lines) => lines.map((i) => list.lines[i]).join('\n'));
		const programs = list.programs.map(({ shaders, feedback, attribs }) => {
			const program = context.createProgram();
			const info = { shaders: shaders.map(([type, i]) => ({ type, source: sources[i] })), feedback, attribs };
			for (const { type, source } of info.shaders) {
				const shader = gl.createShader.call(context, type);
				gl.shaderSource.call(context, shader, source);
				gl.compileShader.call(context, shader);
				gl.attachShader.call(context, program, shader);
				context.deleteShader(shader); // Goes when its program does.
				listed.add(source);
			}
			attribs.forEach(([index, name]) => gl.bindAttribLocation.call(context, program, index, name));
			if (feedback) {
				gl.transformFeedbackVaryings.call(context, program, feedback[0], feedback[1]);
			}
			gl.linkProgram.call(context, program);
			const key = programKey(info);
			pool.set(key, [...(pool.get(key) || []), program]);
			return program;
		});
		state.total = programs.length;
		state.active = true;

		(function poll() {
			while (state.ready < programs.length && (context.isContextLost()
				|| gl.getProgramParameter.call(context, programs[state.ready], completionStatus))) {
				state.ready++;
			}
			if (state.ready < programs.length) {
				setTimeout(poll, 50);
				return;
			}
			state.done = true;
			console.log(`Shader precompile: ${programs.length} programs ready after ${(performance.now() / 1000).toFixed(1)} s`);
		}());
	}

	// For record.mjs: every program linked so far, repeats included, gzipped, as base64.
	state.exportList = async () => {
		const lines = new Map();
		const index = (map, key) => {
			if (!map.has(key)) {
				map.set(key, map.size);
			}
			return map.get(key);
		};
		const sources = new Map();
		const programs = recorded.map(({ shaders, feedback, attribs }) => (
			{ shaders: shaders.map((s) => [s.type, index(sources, s.source)]), feedback, attribs }));
		const packed = [...sources.keys()].map((source) => source.split('\n').map((line) => index(lines, line)));
		const json = JSON.stringify({ context: contextAttributes, lines: [...lines.keys()], sources: packed, programs });
		const zipped = await new Response(new Blob([json]).stream().pipeThrough(new CompressionStream('gzip'))).arrayBuffer();
		let binary = '';
		new Uint8Array(zipped).forEach((byte) => {
			binary += String.fromCharCode(byte);
		});
		return btoa(binary);
	};

	// The script sits in <head>, before the canvas exists.
	document.addEventListener('DOMContentLoaded', () => {
		submit().catch((error) => console.log(`Shader precompile: off (${error.message})`));
	});
})();
