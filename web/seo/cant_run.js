	// (0.41.84, web_seo.py) A browser that can't run the game: say so, and stop the "getting ready" strip.
	function bloxovNotLoading() {
		const wait = document.getElementById('bloxov-wait');
		if (wait) wait.remove();
	}
	// (0.41.96) The card in place of Godot's error box: what the game is waiting for and what to press.
	// The page's own text and its links to the guide, maps and guns stay above it.
	function bloxovCard(title, text, retry) {
		const add = (parent, tag, words) => {
			const made = document.createElement(tag);
			made.textContent = words;
			parent.appendChild(made);
			return made;
		};
		statusNotice.textContent = '';
		add(statusNotice, 'h2', title);
		add(statusNotice, 'p', text);
		if (retry) add(statusNotice, 'button', 'TRY AGAIN').addEventListener('click', () => location.reload());
		// (the big painted title sits right behind the card)
		const painted = document.getElementById('status-title');
		if (painted) painted.remove();
	}
	// (0.41.92) The game's files didn't arrive or it didn't start. Google's crawler lands here too: robots.txt keeps the files
	// from it. Everyone gets the same card; the exact reason is in the console, and on the card when it isn't the download.
	function bloxovDidntLoad(err) {
		const why = (err instanceof Error ? err.message : typeof err === 'string' ? err : '').replace(/^error:?\s*/i, '');
		if (!why || /failed loading file|fetch|network|load failed/i.test(why)) {
			bloxovCard('Play free in your browser', "The game starts here by itself once its files are in. They haven't come through yet: "
				+ 'check your connection and try again.', true);
		} else {
			bloxovCard("The game couldn't start", 'Try again. If it keeps happening, write to contact@bloxov.com and include this: ' + why, true);
		}
	}
	function bloxovCantRun(missing) {
		console.warn('Bloxov needs: ' + missing.join('; '));
		bloxovNotLoading();
		bloxovCard('Your browser needs a hand', 'Bloxov needs ' + missing.map((m) => m.split(' - ')[0]).join(', ')
			+ ', which is off or missing here. Update your browser, turn on hardware acceleration in its settings, or use another browser.', false);
		setStatusMode('notice');
		initializing = false;
	}
