import {build} from 'esbuild'
import fs from 'node:fs'
import {createRequire} from 'node:module'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('../',import.meta.url)))
const lucide=createRequire(import.meta.url)('lucide')
const read=p=>fs.readFileSync(p,'utf8')
let page=read('src/index.html')
let names=new Set([...page.matchAll(/data-ic="(\w+)"/g)].map(v=>v[1]))
for(let x of 'search armchair chartNoAxesCombined doorOpen panelsTopLeft squareSplitHorizontal bath cookingPot archive briefcaseMedical packageOpen wrench sofa shoppingCart construction squaresUnite lockKeyhole lockKeyholeOpen trash2 copyPlus copy focus chevronRight check checkCheck chevronDown chevronUp chevronsUpDown circleCheck circleAlert triangleAlert rotateCw rotateCcw ruler panelRightOpen plane plus import fileJson fileBox image fileCode2 fileDown folderOpen save history settings2 circleDot arrowsUpFromLine arrowRightLeft move3d squareDashedMousePointer maximize scanText mousePointerClick boxes layers3 eye eyeOff gripVertical info scanEye circleCheckBig arrowDownToLine bookOpen mousePointerBan externalLink replace downloadCloud compass footPrints clipboardCopy'.split(' '))names.add(x)
const icons={}
for(let name of names){
 let k=name[0].toUpperCase()+name.slice(1)
 let svg=lucide[k]||({cloudCheck:lucide.HardDrive,squaresUnite:lucide.SquareStack,footPrints:lucide.Footprints})[name]
 if(svg)icons[name]=svg
 else console.log('missing',name)
}
const notices=[
 ['THREE','node_modules/three/LICENSE'],['lucide','node_modules/lucide/LICENSE'],['polygon-clipping','node_modules/polygon-clipping/LICENSE.md'],['splaytree','node_modules/splaytree/Readme.md'],['robust-predicates','node_modules/robust-predicates/LICENSE'],['amvlab A380_nologo, modified and recoloured, CC BY 4.0. https://github.com/amvlab/aircraft-models','reference/LICENSE']
].map(([t,f])=>t+'\n'+(t==='splaytree'?read(f).slice(read(f).lastIndexOf('The MIT License')):read(f))).join('\n\n')
const bundle=await build({entryPoints:['src/app.js'],bundle:true,loader:{'.svg':'text'},write:false,format:'iife',target:'es2021',legalComments:'inline',minify:!process.argv.includes('--debug'),define:{__ICONS__:JSON.stringify(icons),__NOTICES__:JSON.stringify(notices)}})
page=page.replace('/*STYLE*/',()=>read('src/style.css')).replace('/*APP*/',()=>bundle.outputFiles[0].text.replaceAll('</script','<\\/script'))
fs.writeFileSync(process.argv.includes('--test')?'qa/beta.html':'index.html',page)
for(const id of ['06','07'])if(process.argv.includes('--'+id)){
 fs.mkdirSync('../out/'+id,{recursive:true})
 fs.writeFileSync('../out/'+id+'/A380-Studio-'+id+'.html',page.replace('<html lang="zh-CN">','<html lang="zh-CN" data-layout="'+id+'">'))
}
console.log('CabinLab · offline',Buffer.byteLength(page),'bytes')

