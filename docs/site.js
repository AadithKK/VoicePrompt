const byId = id => document.getElementById(id)
const video = byId('film')
const play = byId('play')
const fallback = byId('fallback')
function showPoster() {
  video.controls = false
  play.hidden = false
}
function onError() {
  play.hidden = true
  fallback.hidden = false
  video.controls = true
}
video.addEventListener('error', onError)
video.querySelector('source').addEventListener('error', onError)
video.addEventListener('ended', () => { video.load(); showPoster() })
play.addEventListener('click', async () => {
  play.hidden = true
  video.controls = true
  video.focus()
  try { await video.play() }
  catch { onError() }
})
if (video.error || !video.canPlayType('video/mp4')) onError()
else showPoster()

const platforms = byId('platforms')
const command = byId('command')
const feedback = byId('feedback')
function selectPlatform(name) {
  for (const option of platforms.querySelectorAll('button')) {
    const selected = option.dataset.platform === name
    option.setAttribute('aria-pressed', String(selected))
    byId(option.dataset.platform).hidden = !selected
  }
  const windows = name === 'windows'
  byId('terminal').textContent = (windows ? 'PowerShell' : 'Terminal') + ' · Node.js 20+'
  command.textContent = (windows ? 'npx.cmd' : 'npx') + ' --yes https://github.com/AadithKK/VoicePrompt/releases/download/v0.1.1/setup-r2.tgz'
  feedback.textContent = ''
}
platforms.hidden = byId('cli').hidden = false
selectPlatform(location.hash === '#windows' ? 'windows' : 'mac')
for (const option of platforms.querySelectorAll('button')) {
  option.onclick = () => selectPlatform(option.dataset.platform)
}
byId('copy').onclick = async () => {
  try {
    await navigator.clipboard.writeText(command.textContent)
    feedback.textContent = 'Copied'
  } catch {
    const range = document.createRange()
    range.selectNodeContents(command)
    const selection = getSelection()
    selection.removeAllRanges()
    selection.addRange(range)
    feedback.textContent = 'Selected. Use Copy to save the command.'
  }
}
