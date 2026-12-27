// The loading screen: a baby blob running past the Orchard until the game says it's ready.
// It's part of the page, not of the game, and only slides pictures about, which the browser
// can do by itself, so it keeps moving even while the game is too busy to draw. (That's why
// the dino is a film of the real 3D one, played like a flip book.) The game shows and hides
// it (scripts/loading.gd); its pictures come from tools/make_loading.py.
(() => {
	// (Filled in by make_loading.py: how many pictures, and how big one is in meters.)
	const FILM = {"shots": 20, "across": 5, "w": 2.328, "h": 2.007, "feet": 0.123};
	const STRIDE_S = .62;     // one whole stride: two steps
	const SPEED = 3.3;        // how fast the ground goes by (m/s)
	// Each strip that slides past: how long it is (m), how tall, its size, how far above (+) or below the
	// dino's feet its bottom edge is (m), and how fast it goes next to the ground.
	const STRIPS = {
		clouds: [14, 2.2, 1, 3.6, .05], hills: [16, 2.6, 1, .75, .14], trees: [12, 5.3, .72, .62, .5],
		patches: [10, 2.6, 1, -1.95, 1], back: [9, 1.2, .8, .12, .92], front: [9, 1.2, 1.25, -1.25, 1.22],
	};
	const svg = (w, h, body) => `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" preserveAspectRatio="none">${body}</svg>`)}")`;
	const oval = (x, y, rx, ry, c) => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${c}"/>`;
	const cloud = (x, y, k) => oval(x, y, 95 * k, 30 * k, '#fff') + oval(x - 30 * k, y - 22 * k, 42 * k, 34 * k, '#fff') + oval(x + 26 * k, y - 30 * k, 50 * k, 42 * k, '#fff');
	const PICTURES = {
		clouds: svg(1400, 220, cloud(180, 150, 1) + cloud(640, 95, .7) + cloud(1080, 170, 1.15)),
		hills: svg(1600, 260, '<path d="M0 130C130 30 290 30 420 120S700,190,830,110,1120,0,1270,90s240 90 330 40V260H0z" fill="#a9dc8e"/><path d="M0 200c160-70 300-60 460-10s330 50 480 0 260-70 400-20 180 50 260 30v60H0z" fill="#97d27a"/>'),
		patches: svg(1000, 260, [[120, 60, 110, 15], [420, 120, 150, 18], [760, 45, 120, 13], [860, 190, 120, 20], [240, 215, 130, 20]].map(([x, y, w, h]) => oval(x, y, w, h, '#a3dc78')).join('')
			+ [[590, 70, 90, 11], [60, 150, 55, 11], [610, 225, 110, 14]].map(([x, y, w, h]) => oval(x, y, w, h, '#7dc05c')).join('')),
		trees: 'url(loading/trees.webp)', back: 'url(loading/flowers.webp)', front: 'url(loading/flowers.webp)',
	};
	const m = (x) => `calc(var(--m) * ${+x.toFixed(4)})`;
	const strips = Object.entries(STRIPS).map(([id, [long, tall, k, up, fast]]) => `
	#fdw-loading .${id} { left: 0; top: calc(var(--ground) - var(--m) * ${+(up + tall * k).toFixed(3)}); height: ${m(tall * k)}; width: calc(100vw + var(--m) * ${+(long * k).toFixed(3)});
		background: ${PICTURES[id]} 0 0 / ${m(long * k)} 100% repeat-x; animation: fdw-${id} ${(long * k / (SPEED * fast)).toFixed(2)}s linear infinite; }
	@keyframes fdw-${id} { to { transform: translate3d(${m(-long * k)}, 0, 0); } }`).join('');
	// The flip book: every picture is held, then the sheet jumps on to the next. (Written out one by
	// one: iPhones only run it by themselves without `steps()`.)
	const flips = Array.from({ length: FILM.shots }, (_, i) => {
		const at = `translate3d(${-100 * (i % FILM.across) / FILM.across}%, ${-100 * Math.floor(i / FILM.across) / Math.ceil(FILM.shots / FILM.across)}%, 0)`;
		return `${100 * i / FILM.shots}%, ${(100 * (i + 1) / FILM.shots - .001).toFixed(3)}% { transform: ${at}; }`;
	}).join(' ');
	const css = `
	#status { background: none !important; }
	#status-splash, #status-progress { display: none !important; }
	#status-notice { z-index: 30; }
	#fdw-loading { --m: min(21vw, 13vh, 108px); --ground: 58%; position: fixed; inset: 0; z-index: 20; overflow: hidden; touch-action: none; user-select: none; -webkit-user-select: none;
		background: linear-gradient(#6fc0f2, #d3f0ff 58%); opacity: 1; transition: opacity .15s linear; }
	#fdw-loading.away { opacity: 0; pointer-events: none; transition: opacity .35s linear; }
	#fdw-loading.gone { display: none; }
	#fdw-loading > div { position: absolute; }
	#fdw-loading .strip { will-change: transform; }
	#fdw-loading .clouds { top: 5% !important; }
	#fdw-loading .lawn { left: 0; right: 0; bottom: 0; top: calc(var(--ground) - var(--m) * .85); background: linear-gradient(#97d27a, #8fce6b 30%, #7fc45d); }${strips}
	#fdw-loading .shade { left: calc(50% - var(--m) * .85); width: ${m(1.6)}; top: calc(var(--ground) - var(--m) * .13); height: ${m(.26)}; border-radius: 50%; background: #3f7d3a; opacity: .45; animation: fdw-shade ${STRIDE_S / 2}s ease-in-out infinite alternate; }
	#fdw-loading .dino { left: calc(50% - var(--m) * ${FILM.w / 2}); top: calc(var(--ground) - var(--m) * ${+(FILM.h - FILM.feet).toFixed(3)}); width: ${m(FILM.w)}; height: ${m(FILM.h)}; overflow: hidden; }
	#fdw-loading .dino img { position: absolute; left: 0; top: 0; width: ${100 * FILM.across}%; height: ${100 * Math.ceil(FILM.shots / FILM.across)}%; max-width: none; animation: fdw-run ${STRIDE_S}s linear infinite; will-change: transform; }
	#fdw-loading .dust { left: calc(50% - var(--m) * .75); top: calc(var(--ground) - var(--m) * .2); width: ${m(.3)}; height: ${m(.24)}; border-radius: 50%; background: #f3f9dc; opacity: 0; animation: fdw-dust ${STRIDE_S}s ease-out infinite; }
	#fdw-loading .dust + .dust { animation-delay: ${-STRIDE_S / 2}s; margin-left: ${m(.22)}; }
	#fdw-loading .foot { left: 0; right: 0; top: calc(var(--ground) + var(--m) * 1.3); text-align: center; }
	#fdw-loading .words { font: 400 clamp(24px, 7.4vmin, 44px)/1.15 'FDW Title', system-ui, sans-serif; color: #fff; padding: 0 16px; letter-spacing: .02em;
		text-shadow: 3px 0 #17121f, -3px 0 #17121f, 0 3px #17121f, 0 -3px #17121f, 2px 2px #17121f, -2px 2px #17121f, 2px -2px #17121f, -2px -2px #17121f, 0 6px #17121f; }
	#fdw-loading .bar { width: min(64vw, 320px); height: 20px; margin: 22px auto 0; border: 5px solid #17121f; border-radius: 14px; background: #fff; overflow: hidden; transform: skewX(-14deg); }
	#fdw-loading .fill { height: 100%; background: #f4989a; transform-origin: 0 50%; transform: scaleX(0); transition: transform .3s linear; }
	#fdw-loading.trip .bar { display: none; }
	@media (max-height: 460px) { #fdw-loading .bar { margin-top: 10px; height: 16px; } }
	@keyframes fdw-run { ${flips} }
	@keyframes fdw-shade { from { transform: scale(1); } to { transform: scale(.86); } }
	@keyframes fdw-dust { 0% { transform: scale(.4); opacity: .85; } 100% { transform: translate3d(${m(-1.3)}, ${m(-.22)}, 0) scale(1.5); opacity: 0; } }
	@media (prefers-reduced-motion: reduce) { #fdw-loading * { animation: none !important; } }`;
	const style = document.createElement('style');
	style.textContent = `@font-face { font-family: 'FDW Title'; src: url(loading/title.woff2) format('woff2'); font-display: block; }` + css;
	document.head.append(style);

	const box = document.createElement('div');
	box.id = 'fdw-loading';
	const strip = (id) => `<div class="strip ${id}"></div>`;
	box.innerHTML = `${strip('clouds')}${strip('hills')}<div class="lawn"></div>${strip('trees')}${strip('patches')}${strip('back')}
		<div class="shade"></div><div class="dust"></div><div class="dust"></div><div class="dino"><img src="loading/run.webp" alt=""></div>${strip('front')}
		<div class="foot"><div class="words" role="status">Loading</div><div class="bar"><div class="fill"></div></div></div>`;
	const words = box.querySelector('.words');
	const fill = box.querySelector('.fill');
	let timer = 0;

	const hide = () => {
		clearTimeout(timer);
		box.classList.add('away');
		timer = setTimeout(() => box.classList.add('gone'), 500);
	};
	const show = (say) => {
		clearTimeout(timer);
		words.textContent = say || 'Loading';
		box.classList.add('trip');   // (no bar: there's nothing to download)
		box.classList.remove('gone');
		void box.offsetWidth;   // (so it fades in)
		box.classList.remove('away');
		timer = setTimeout(hide, 30000);   // (should the game never say it's ready)
	};
	window.fdwLoading = { show, hide };

	// Over the page as soon as there is one, with the page's own progress on the bar.
	const follow = (page) => {
		const bar = page.querySelector('#status-progress');
		const note = page.querySelector('#status-notice');
		if (bar) {
			new MutationObserver(() => {
				if (!bar.max || !bar.hasAttribute('value')) return;
				const share = Math.min(1, bar.value / bar.max);
				if (share >= 1) {   // it's all here; now the garden's being built, which can't say how far it is
					fill.style.transition = 'transform 12s cubic-bezier(.1, .7, .3, 1)';
					fill.style.transform = 'scaleX(.98)';
				} else {
					fill.style.transform = `scaleX(${(share * .7).toFixed(3)})`;
				}
			}).observe(bar, { attributes: true });
		}
		if (note) {   // (something's wrong: let the page say so)
			new MutationObserver(hide).observe(note, { childList: true });
		}
	};
	const start = () => {
		document.body.append(box);
		if (document.readyState === 'loading') {
			new MutationObserver((_, me) => {
				if (document.querySelector('#status-notice')) { me.disconnect(); follow(document); }
			}).observe(document.body, { childList: true, subtree: true });
		} else {
			follow(document);
		}
	};
	if (document.body) {
		start();
	} else {
		new MutationObserver((_, me) => {
			if (document.body) { me.disconnect(); start(); }
		}).observe(document.documentElement, { childList: true });
	}
})();
