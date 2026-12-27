// The loading screen: a baby blob hopping up and fluttering until the game says it's ready.
// It's part of the page, not of the game, and only moves one picture about, which the browser
// can do by itself, so it keeps moving even while the game is too busy to draw. (That's why
// the dino is a film of the real 3D one, played like a flip book.) Keep it this light: one
// small picture and nothing going by, so it's all there at once and leaves the phone to the
// game. The game shows and hides it (scripts/loading.gd); its picture comes from
// tools/make_loading.py.
(() => {
	// (Filled in by make_loading.py: how many pictures, and how big one is in meters.)
	const FILM = {"shots": 12, "across": 4, "w": 1.93, "h": 1.817, "feet": 0.1};
	const TICK_S = .042;
	const [STAND, CROUCH, PUSH, FLUTTER, LAND] = [0, 1, 2, 3, 11];   // (its poses, in film_loading.gd's order; the flutter is 8 of them)
	const flutter = Array.from({ length: 24 }, (_, i) => [FLUTTER + i % 8, 1]);   // three beats of its wings
	const HOP = [[STAND, 6], [CROUCH, 4], [PUSH, 3], ...flutter, [LAND, 3], [CROUCH, 2]];   // [pose, how many ticks]
	const TICKS = HOP.reduce((sum, [, n]) => sum + n, 0);   // 42
	// Where it is: [tick, how high (m), how wide, how tall, how it eases on to the next].
	const MOVES = [
		[0, 0, 1, 1, 'ease-in-out'], [5, 0, 1, 1, 'ease-in-out'], [9.5, 0, 1.09, .86, 'ease-in'], [11, .1, .95, 1.07, 'ease-out'],
		[18, .92, .99, 1.02, 'ease-in-out'], [22, .84, 1, 1, 'ease-in-out'], [26, .96, 1, 1, 'ease-in-out'], [30, .86, 1, 1, 'ease-in-out'],
		[33, .9, 1, 1, 'ease-in'], [39, 0, .97, 1.05, 'ease-out'], [40.5, 0, 1.1, .84, 'ease-in-out'], [42, 0, 1, 1, 'linear'],
	];
	const m = (x) => `calc(var(--m) * ${+x.toFixed(4)})`;
	const at = (tick) => `${(100 * tick / TICKS).toFixed(3)}%`;
	const hops = MOVES.map(([t, up, w, h, ease]) => `${at(t)} { transform: translate3d(0, ${m(-up)}, 0) scale(${w}, ${h}); animation-timing-function: ${ease}; }`).join(' ');
	const shades = MOVES.map(([t, up, w, , ease]) => `${at(t)} { transform: scale(${(w * (1 - up * .38)).toFixed(3)}); opacity: ${(.45 - up * .2).toFixed(3)}; animation-timing-function: ${ease}; }`).join(' ');
	// The flip book: every pose is held, then the sheet jumps on to the next. (Written out one by
	// one: iPhones only run it by themselves without `steps()`.)
	const down = Math.ceil(FILM.shots / FILM.across);
	let tick = 0;
	const flips = HOP.map(([pose, n]) => {
		const from = tick;
		tick += n;
		return `${at(from)}, ${(100 * tick / TICKS - (tick < TICKS ? .002 : 0)).toFixed(3)}% { transform: translate3d(${-100 * (pose % FILM.across) / FILM.across}%, ${-100 * Math.floor(pose / FILM.across) / down}%, 0); }`;
	}).join(' ');
	const css = `
	#status { background: none !important; }
	#status-splash, #status-progress { display: none !important; }
	#status-notice { z-index: 30; }
	#fdw-loading { --m: min(26vw, 15vh, 125px); --ground: 58%; position: fixed; inset: 0; z-index: 20; overflow: hidden; touch-action: none; user-select: none; -webkit-user-select: none;
		background: linear-gradient(#6fc0f2, #d3f0ff 58%); opacity: 1; transition: opacity .15s linear; }
	#fdw-loading.away { opacity: 0; pointer-events: none; transition: opacity .35s linear; }
	#fdw-loading.gone { display: none; }
	#fdw-loading > div { position: absolute; }
	#fdw-loading .lawn { left: -20%; right: -20%; bottom: 0; top: calc(var(--ground) - var(--m) * .6); border-radius: 50% 50% 0 0 / ${m(.7)}; background: linear-gradient(#a3dc78, #7fc45d); }
	#fdw-loading .shade { left: calc(50% - var(--m) * .72); width: ${m(1.44)}; top: calc(var(--ground) - var(--m) * .17); height: ${m(.3)}; border-radius: 50%; background: #3f7d3a; opacity: 0; }
	#fdw-loading .hop { left: calc(50% - var(--m) * ${FILM.w / 2}); top: calc(var(--ground) - var(--m) * ${+(FILM.h - FILM.feet).toFixed(3)}); width: ${m(FILM.w)}; height: ${m(FILM.h)};
		transform-origin: 50% ${(100 * (1 - FILM.feet / FILM.h)).toFixed(2)}%; opacity: 0; transition: opacity .2s linear; }
	#fdw-loading.ready .hop { opacity: 1; animation: fdw-hop ${(TICKS * TICK_S).toFixed(3)}s linear infinite; will-change: transform; }
	#fdw-loading.ready .shade { opacity: .45; animation: fdw-shade ${(TICKS * TICK_S).toFixed(3)}s linear infinite; }
	#fdw-loading .dino { position: absolute; inset: 0; overflow: hidden; }
	#fdw-loading .dino img { position: absolute; left: 0; top: 0; width: ${100 * FILM.across}%; height: ${100 * down}%; max-width: none; }
	#fdw-loading.ready .dino img { animation: fdw-flip ${(TICKS * TICK_S).toFixed(3)}s linear infinite; will-change: transform; }
	#fdw-loading .foot { left: 0; right: 0; top: calc(var(--ground) + var(--m) * 1.3); text-align: center; }
	#fdw-loading .words { font: 400 clamp(24px, 7.4vmin, 44px)/1.15 'FDW Title', system-ui, sans-serif; color: #fff; padding: 0 16px; letter-spacing: .02em;
		text-shadow: 3px 0 #17121f, -3px 0 #17121f, 0 3px #17121f, 0 -3px #17121f, 2px 2px #17121f, -2px 2px #17121f, 2px -2px #17121f, -2px -2px #17121f, 0 6px #17121f; }
	#fdw-loading .bar { width: min(64vw, 320px); height: 20px; margin: 22px auto 0; border: 5px solid #17121f; border-radius: 14px; background: #fff; overflow: hidden; transform: skewX(-14deg); }
	#fdw-loading .fill { height: 100%; background: #f4989a; transform-origin: 0 50%; transform: scaleX(0); transition: transform .3s linear; }
	#fdw-loading.trip .bar { display: none; }
	@media (max-height: 460px) { #fdw-loading .bar { margin-top: 10px; height: 16px; } }
	@keyframes fdw-hop { ${hops} }
	@keyframes fdw-shade { ${shades} }
	@keyframes fdw-flip { ${flips} }
	@media (prefers-reduced-motion: reduce) { #fdw-loading * { animation: none !important; } }`;
	const style = document.createElement('style');
	style.textContent = `@font-face { font-family: 'FDW Title'; src: url(loading/title.woff2) format('woff2'); font-display: swap; }` + css;
	document.head.append(style);

	const box = document.createElement('div');
	box.id = 'fdw-loading';
	box.innerHTML = `<div class="lawn"></div><div class="shade"></div><div class="hop"><div class="dino"><img alt=""></div></div>
		<div class="foot"><div class="words" role="status">Loading</div><div class="bar"><div class="fill"></div></div></div>`;
	// The dino comes in once its whole picture is here, never in pieces; on a bad connection it asks again.
	const film = box.querySelector('img');
	const fetchFilm = (tries) => {
		film.src = 'loading/hop.webp' + (tries ? `?${tries}` : '');
		film.decode().then(() => box.classList.add('ready'), () => { if (tries < 3) setTimeout(fetchFilm, 1000, tries + 1); });
	};
	film.fetchPriority = 'high';
	fetchFilm(0);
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
