// Bundle the exact CabinLab geometry source, including its Three and AMV inputs.
const path=require('node:path'),fs=require('node:fs')
const studio=path.resolve(__dirname,'../../../A380-Studio')
const pkg=require('node:module').createRequire(path.join(studio,'package.json'))
const esbuild=pkg('esbuild')
const entry=path.join(__dirname,'airframe.mjs')
esbuild.buildSync({entryPoints:[entry],platform:'node',bundle:true,format:'cjs',target:'node20',charset:'utf8',outfile:process.argv[2],alias:{'cabinlab':path.join(studio,'src')},nodePaths:[path.join(studio,'node_modules')],logLevel:'warning'})

