// シャボン玉消しゲーム の README の絵: node docs/readme/gen/gen.mjs（リポジトリの一番上で流す）
// npm i --no-save opentype.js @expo-google-fonts/zen-maru-gothic
// シャボン玉は、アプリの BubbleBackground.swift と同じ作り（虹のふち・うすい色・光）で描く。文は DATA だけを直す
import { Motion, build, circ, line, pick, r1, rr, steps, storeButton, svg, typeset } from './kit.mjs'
const { W, text, mid } = typeset({ 9: ['zen-maru-gothic', 'ZenMaruGothic', '900Black'], 7: ['zen-maru-gothic', 'ZenMaruGothic', '700Bold'] })

// ---- 中身（出どころ: docs/app-store-metadata.md、ja.lproj の画面の文）
const DATA = {
  name: ['シャボン玉', '消しゲーム'], en: 'Bubble Pop',
  modes: [['のんびり', ['時間なし。割った数', 'だけが増えていく']], ['チャレンジ', ['30〜180 秒で、', '割ってスコアを競う']], ['数字順', ['1 から順番に割る。', '正しい順なら 2 倍']]],
}
const T = {
  light: { sky: ['#a9d7fb', '#e6f8fb'], ink: '#0b4a8f', sub: '#2b5f93', card: '#eef8fe', line: '#c3e0f4', hi: .85, num: '#0b4a8f' },
  dark: { sky: ['#15181f', '#22344a'], ink: '#eaf6ff', sub: '#b5cde2', card: '#17212d', line: '#33485e', hi: .7, num: '#ffffff' },
}
const HUE = { aqua: '#39bdf0', blue: '#4b7df0', violet: '#8a63e8', rose: '#f07ba6', lemon: '#f2dc55', mint: '#4fd6ae', peach: '#f5a860' }
const defs = th => `<defs><linearGradient id="rim" x1=".1" y1="0" x2=".9" y2="1"><stop stop-color="#f25757"/><stop offset=".2" stop-color="#f7a03c"/><stop offset=".38" stop-color="#f5e04a"/><stop offset=".56" stop-color="#4fd67e"/><stop offset=".76" stop-color="#3f86f2"/><stop offset="1" stop-color="#a04fe0"/></linearGradient><radialGradient id="hi" cx=".34" cy=".3" r=".42"><stop stop-color="#fff" stop-opacity="${T[th].hi}"/><stop offset=".45" stop-color="#fff" stop-opacity=".28"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>${Object.entries(HUE).map(([k, c]) => `<radialGradient id="${k}" cx=".35" cy=".3" r=".85"><stop stop-color="${c}" stop-opacity=".05"/><stop offset=".6" stop-color="${c}" stop-opacity=".22"/><stop offset="1" stop-color="${c}" stop-opacity=".5"/></radialGradient>`).join('')}</defs>\n`
const bubble = (x, y, r, hue, n) => circ(x, y, r - 1, `url(#${hue})`, ` stroke="url(#rim)" stroke-width="${r1(Math.max(1.8, r * .055))}"`) + circ(x, y, r * .94, 'url(#hi)') + circ(x + r * .42, y + r * .45, r * .1, '#fff', ' opacity=".5"') + (n ? text(n, x, y + r * .26, r * .74, '#ffffff', 9, 'm', ` stroke="#0b2f5c" stroke-width="${r1(r * .13)}" paint-order="stroke" stroke-linejoin="round"`) : '')
// 割れたしぶき。割れてから .5 秒で外へ広がって消える
const burst = (m, x, y, r, a) => { let d = ''; const cs = ['#f25757', '#f7a03c', '#e9cf2f', '#3ecb70', '#3f86f2', '#a04fe0', '#35c3e8', '#f07ba6']; cs.forEach((c, i) => { const q = i / 8 * 2 * Math.PI + .3; d += circ(x + Math.cos(q) * r * .95, y + Math.sin(q) * r * .95, Math.max(2, r * .09), c) })
  return m.g([[0, { o: 0, s: .55 }], [a, { o: 0, s: .55 }], [a + .05, { s: .75 }], [a + .5, { o: 0, s: 1.5 }], [m.loop, { o: 0, s: .55 }]], d, x, y, true) }
// 割れて、少しあとにまたふくらむ玉
const popper = (m, x, y, r, hue, a, back, n, dy = 5) => m.g([[0, {}], [a * .5, { y: -dy }], [a, {}], [a + .1, { s: 1.15 }], [a + .22, { o: 0, s: 1.22 }], [back, { o: 0, s: .2 }], [back + .5, { s: 1.06 }], [back + .8, {}]], bubble(x, y, r, hue, n), x, y) + burst(m, x, y, r, a + .1)

// ---- 冒頭の絵: シャボン玉がただよい、順に割れる
function hero(w, th, stop) {
  const t = T[th], m = new Motion(14, stop), side = w >= 600, H = pick(w, 330, 262, 430, 360), P = pick(w, 44, 30, 30, 22)
  let b = defs(th) + `<defs><linearGradient id="sk" x1="0" y1="0" x2="0" y2="1"><stop stop-color="${t.sky[0]}"/><stop offset="1" stop-color="${t.sky[1]}"/></linearGradient><clipPath id="c"><rect width="${w}" height="${H}" rx="18"/></clipPath></defs><g clip-path="url(#c)">\n` + rr(0, 0, w, H, 0, 'url(#sk)')
  // うしろを下から上へのぼる玉
  const up = side ? [[.06, .09, 'aqua', 0], [.465, .06, 'rose', .55], [.52, .1, 'lemon', .25], [.97, .08, 'violet', .7]] : [[.08, .07, 'aqua', 0], [.8, .06, 'rose', .55], [.95, .08, 'lemon', .3]]
  for (const [a, q, hue, ph] of up) { const r = H * q, x = w * a, span = H + r * 2 + 20, y0 = H + r + 10 - span * ph, t0 = 14 * (1 - ph)
    b += m.g(ph ? [[0, {}], [t0, { x: 14, y: -span * (1 - ph) }], [t0 + .01, { x: 0, y: span * ph }], [14, {}]] : [[0, {}], [14, { x: 14, y: -span }]], bubble(x, y0, r, hue)).replace('class="m', 'style="animation-timing-function:linear" class="m') }
  // 名前
  const nz = pick(w, 62, 47, 56, 43), ny = pick(w, 132, 106, 96, 76)
  DATA.name.forEach((q, i) => b += text(q, P - 3, ny + i * nz * 1.18, nz, t.ink, 9))
  b += text(DATA.en, P, ny + nz * 1.18 + pick(w, 42, 32, 36, 29), pick(w, 22, 17, 20, 17), t.sub, 9)
  // 順に割れる玉
  const list = side ? [[.72, .36, .255, 'aqua', 2.2, 7.6], [.875, .62, .2, 'blue', 3.3, 8.4], [.6, .74, .165, 'mint', 4.2, 9], [.74, .82, .12, 'lemon', 4.9, 9.5], [.9, .2, .115, 'rose', 5.5, 10], [.565, .2, .09, 'violet', 6, 10.4]]
    : [[.3, .7, .2, 'aqua', 2.2, 7.6], [.66, .62, .17, 'blue', 3.3, 8.4], [.86, .8, .12, 'mint', 4.2, 9], [.55, .88, .09, 'lemon', 4.9, 9.5], [.9, .5, .07, 'rose', 5.5, 10], [.1, .58, .065, 'violet', 6, 10.4]]
  for (const [a, c, q, hue, s, e] of list) b += popper(m, w * a, H * c, H * q, hue, s, e)
  return svg(w, H, m, b + '</g>\n')
}

// ---- 3 つの遊び方
function modes(w, th, stop) {
  const t = T[th], m = new Motion(9, stop)
  const count = (x, y, z, list) => list.map(([a, e, s]) => m.show([[a, e]], text(s, x, y, z, t.num, 9, 'm'), a <= 0, .05)).join('')
  const art = [
    (x, y, k) => popper(m, x - 44 * k, y - 4 * k, 26 * k, 'aqua', 1.4, 5.5) + popper(m, x + 8 * k, y + 20 * k, 18 * k, 'rose', 2.8, 6.1) + popper(m, x + 2 * k, y - 32 * k, 15 * k, 'lemon', 4, 6.7) + text('こ', x + 60 * k, y + 8 * k, 15 * k, t.num, 7) + count(x + 41 * k, y + 8 * k, 27 * k, [[0, 1.45, '5'], [1.55, 2.85, '6'], [2.95, 4.05, '7'], [4.15, 7.6, '8'], [7.7, 9, '5']]),
    (x, y, k) => { const R = 36 * k, L = 2 * Math.PI * R, id = Math.round(x) + '' + Math.round(y)
      // 残り時間の輪。輪を 12 に分け、1 つずつ消す
      let s = circ(x, y, R, 'none', ` stroke="${t.line}" stroke-width="${r1(9 * k)}"`)
      for (let i = 0; i < 12; i++) { const p = j => { const q = -Math.PI / 2 + j / 12 * 2 * Math.PI; return `${r1(x + Math.cos(q) * R)} ${r1(y + Math.sin(q) * R)}` }, seg = `<path d="M${p(i)}A${r1(R)} ${r1(R)} 0 0 1 ${p(i + 1)}" fill="none" stroke="#1aaee8" stroke-width="${r1(9 * k)}"/>\n`, a = .8 + (11 - i) * .5; s += m.g([[0, {}], [a, {}], [a + .12, { o: 0 }], [7.8 + i * .05, { o: 0 }], [7.9 + i * .05, {}]], seg) }
      return s + count(x, y + 9 * k, 26 * k, [[0, 2.3, '30'], [2.4, 4.3, '20'], [4.4, 6.3, '10'], [6.4, 7.7, '0'], [7.8, 9, '30']]) + popper(m, x + 62 * k, y - 22 * k, 17 * k, 'violet', 1.9, 7.2) + popper(m, x - 60 * k, y + 20 * k, 20 * k, 'mint', 3.6, 7.5) },
    (x, y, k) => [['1', -56, -18, 21, 'lemon'], ['2', -8, 12, 24, 'aqua'], ['3', 34, -26, 19, 'rose'], ['4', 58, 20, 17, 'violet']].map(([n, a, c, r, hue], i) => popper(m, x + a * k, y + c * k, r * k, hue, 1.2 + i * 1.1, 6.6 + i * .35, n, 3)).join(''),
  ]
  const [b, H] = steps(w, m, { text, mid }, DATA.modes.map(([n, d], i) => ({ t: n, d, art: art[i] })), { card: t.card, line: t.line, ink: t.ink, sub: t.sub, w1: 9, w2: 7, r: 24 })
  return svg(w, H, m, defs(th) + b)
}

// ---- 見出し: 玉の数が章の番号
export const heads = [['modes', '3 つの遊び方'], ['care', 'だれでも遊べるように']]
export function head(i, th, stop) {
  const t = T[th], m = new Motion(5, stop), z = 22, s = heads[i][1], bw = 34 + i * 20
  let b = defs(th) + bubble(20, 26, 16, 'aqua') + (i ? popper(m, 42, 17, 11, 'rose', 2, 3.4, null, 2) : popper(m, 33, 10, 7, 'lemon', 2, 3.4, null, 2))
  return svg(Math.ceil(bw + 14 + W(s, z, 9) + 2), 46, m, b + text(s, bw + 12, 33, z, t.ink, 9))
}
export const store = th => storeButton({ text, W }, 'App Store でシャボン玉を割る', th === 'light' ? '#0b5bab' : '#8fd0ff', th === 'light' ? '#ffffff' : '#0c2136', 9)
export const FIGS = { hero: [hero, 14], modes: [modes, 9] }

if (process.argv[1]?.endsWith('gen.mjs')) build({ figs: FIGS, heads, head, store, storeText: 'App Store でシャボン玉消しゲームを見る / View Bubble Pop on the App Store',
  alt: { hero: 'シャボン玉消しゲーム / Bubble Pop。虹色のシャボン玉がただよい、順に割れる', modes: DATA.modes.map(([n, d], i) => `${i + 1}. ${n}: ${d.join('')}`).join('。') } })
