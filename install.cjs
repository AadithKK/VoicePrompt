#!/usr/bin/env node
'use strict'
const { createHash } = require('node:crypto')
const { spawnSync, execFileSync } = require('node:child_process')
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')
const { pipeline } = require('node:stream/promises')
const { version } = require('./package.json')
const windows = {
  file: 'VoicePrompt-win-Setup.exe',
  sha256: 'cb50e00ec562628a2b84ffed0ecaebcc7587817a9d4051d461c4b5e792117aff'
}
const mac = {
  file: 'VoicePrompt-Mac-r2.pkg',
  sha256: '873569bbd4ba1d8eefd74a9ce87a9cabab18bd543a607db34773d1544ed3a2aa'
}
function target(platform, arch, release, appleSilicon) {
  const [major, , build] = release.split('.').map(Number)
  if (platform === 'win32' && arch === 'x64' && major >= 10 && build >= 19041) return windows
  if (platform === 'darwin' && major >= 23 && (arch === 'arm64' || appleSilicon)) return mac
  throw Error('Requires Windows x64 (build 19041+) or macOS 14+ on Apple silicon.')
}
function run(program, args) {
  const child = spawnSync(program, args, {stdio:'inherit', cwd: __dirname})
  if (child.error) throw child.error
  if (child.status !== 0) throw Error('Setup did not complete. Exit code ' + child.status)
}
async function download(asset, dir) {
  const url = 'https://github.com/AadithKK/VoicePrompt/releases/download/v' + version + '/' + asset.file
  const file = path.join(dir, asset.file)
  const response = await fetch(url, {signal: AbortSignal.timeout(600000)})
  if (!response.ok || !response.body) throw Error('GitHub returned HTTP ' + response.status)
  await pipeline(response.body, fs.createWriteStream(file, {flags:'wx'}))
  const hash = createHash('sha256')
  for await (const block of fs.createReadStream(file)) hash.update(block)
  if (hash.digest('hex') !== asset.sha256) throw Error('Installer checksum mismatch. Stopping.')
  console.log('Verified SHA-256 for ' + asset.file)
  return {file,url}
}
async function main() {
  if (Number(process.versions.node.split('.')[0]) < 20) throw Error('Please use Node.js 20 or newer.')
  const arm = process.platform === 'darwin' && execFileSync('/usr/sbin/sysctl',['-n','hw.optional.arm64'],{encoding:'utf8'}).trim()==='1'
  const choice = target(process.platform,os.arch(),os.release(),arm)
  console.log('VoicePrompt ' + version + ' • ' + process.platform + ' ' + os.arch())
  const dir = fs.mkdtempSync(path.join(os.tmpdir(),'voiceprompt-'))
  try {
    const {file,url} = await download(choice,dir)
    if (process.argv.includes('--verify-only')) return
    if (choice === mac) {
      // Retain the normal macOS checks for a downloaded installer.
      const stamp = Math.floor(Date.now()/1000).toString(16)
      run('/usr/bin/xattr',['-w','com.apple.quarantine','0083;'+stamp+';VoicePrompt;',file])
      run('/usr/bin/open',['-W',file])
      return
    }
    fs.writeFileSync(file + ':Zone.Identifier','[ZoneTransfer]\r\nZoneId=3\r\nHostUrl='+url+'\r\n')
    run(file,[])
  } finally {
    fs.rmSync(dir,{recursive:true,force:true,maxRetries:3})
  }
}
module.exports = { target, download }
if (require.main === module) main().catch(e=>{console.error(e.message);process.exitCode=1})
