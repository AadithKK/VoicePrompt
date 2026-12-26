const test = require('node:test')
const assert = require('node:assert/strict')
const {target, download} = require('./install.cjs')
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')
const {createHash} = require('node:crypto')

test('routes Windows 10 and 11 x64 to the EXE', () => {
  for (const os of ['10.0.19041','10.0.26100']) {
    assert.equal(target('win32','x64',os).file,'VoicePrompt-win-Setup.exe')
  }
})
test('routes Apple silicon including Rosetta to the Mac package', () => {
  assert.equal(target('darwin','arm64','23.0.0').file,'VoicePrompt-Mac-r2.pkg')
  assert.equal(target('darwin','x64','25.0.0',true).file,'VoicePrompt-Mac-r2.pkg')
})
test('rejects unsupported platforms before downloading', () => {
  for (const system of [['win32','x64','10.0.18362'],['win32','ia32','10.0.26100'],
      ['darwin','x64','25.0.0',false],['darwin','arm64','22.0.0'],['linux','x64','6.8.0']]) {
    assert.throws(()=>target(...system), /Requires/)
  }
})
test('verifies content and rejects changed or missing assets', async t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(),'voiceprompt-test-'))
  t.after(()=>fs.rmSync(dir,{recursive:true,force:true}))
  const asset = {file:'fixture',sha256:createHash('sha256').update('fixture').digest('hex')}
  const f = t.mock.method(global,'fetch',async()=>new Response('fixture'))
  assert.equal((await download(asset,dir)).file,path.join(dir,asset.file))
  f.mock.mockImplementation(async()=>new Response('different'))
  await assert.rejects(download({...asset,file:'other'},dir),/checksum/)
  f.mock.mockImplementation(async()=>new Response('',{status:404}))
  await assert.rejects(download(asset,dir),/HTTP 404/)
})
