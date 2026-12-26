	// (0.41.84, web_seo.py) A browser that can't run the game: say so, and stop the "getting ready" strip.
	function bloxovNotLoading() {
		const wait = document.getElementById('bloxov-wait');
		if (wait) wait.remove();
	}
	// (0.41.92) The game's files didn't arrive or it didn't start. Crawlers land here too: robots.txt keeps the files from them.
	function bloxovDidntLoad(err) {
		const why = err instanceof Error ? err.message : typeof err === 'string' ? err : '';
		setStatusNotice("The game didn't load.\nCheck your connection, then reload the page."
			+ (why ? '\n(' + why.replace(/^error:?\s*/i, '') + ')' : ''));
	}
	function bloxovCantRun(missing) {
		console.warn('Bloxov needs: ' + missing.join('; '));
		bloxovNotLoading();
		setStatusNotice("This browser can't run the game.\nBloxov needs " + missing.map((m) => m.split(' - ')[0]).join(', ')
			+ ". Try updating your browser, turning on hardware acceleration in its settings, or using another browser.\n"
			+ 'The guide, maps and guns pages at the top work everywhere.');
		setStatusMode('notice');
		initializing = false;
	}

