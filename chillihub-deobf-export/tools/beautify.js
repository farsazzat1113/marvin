// Beautify deobfuscated chunks with luamin (lua-format npm package)
// Usage: npm install lua-format && node beautify.js
const luamin = require('./node_modules/lua-format/src/luamin');
const fs = require('fs');
const jobs = [
  ['loading', '/tmp/inner27.lua', '/tmp/deobf_loading.lua'],
  ['ui',      '/tmp/inner62.lua', '/tmp/deobf_ui.lua'],
  ['main',    '/tmp/inner5.lua',  '/tmp/deobf_main.lua'],
];
for (const [name, input, output] of jobs) {
  const src = fs.readFileSync(input, 'utf8');
  let out = luamin.Beautify(src, {RenameVariables:false, RenameGlobals:false, SolveMath:false, Indentation:'    '});
  out = out.replace(/^--\[\[\n\tCode generated using[^\]]*\]\]\n+/, '');
  fs.writeFileSync(output, out);
  console.log(name, src.length, '->', out.length);
}
