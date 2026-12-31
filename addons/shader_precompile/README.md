# Shader Precompile

Stops the web build freezing while it compiles shaders. Browsers can compile them in
parallel, but Godot waits for each one before starting the next, and on Windows (where
browsers translate them to Direct3D 11) that froze the page for over a minute.

- `shader_precompile.js` runs in the exported page. It gives the browser every shader on
  a recorded list at once, while the game loads, and hands the finished ones to Godot.
- `shader_programs.bin` is that list (gzipped JSON, about 100 KB). Commit it.
- `export_plugin.gd` adds both to each web export, then runs `record.mjs`.
- `record.mjs` records the list again from the new build, in a hidden Chrome or Edge.
  It needs Node 22 or newer. In the editor it takes about a minute in the background:
  wait for "recorded ... programs" in the Output panel before uploading.

A shader that isn't on the list still works. It just compiles the slow way, so an
out-of-date list costs time and nothing else. If the recording fails, the export keeps
the old list and shows a warning.

`autoloads/shader_warmup.gd` waits for the parallel compile, then draws each material
once. When recording, it also goes straight on to the level.

- See how it did: run `shaderPrecompile` in the browser console. `misses` counts the
  shaders that weren't on the list.
- Export without recording: set the environment variable `SHADER_PRECOMPILE_RECORD=0`.
- Record by hand: `node addons/shader_precompile/record.mjs web/index.html addons/shader_precompile/shader_programs.bin`
