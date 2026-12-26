	// (0.41.84, web_seo.py) A browser that can't run the game: say so, and stop the "getting ready" strip.
	function bloxovNotLoading() {
		const wait = document.getElementById('bloxov-wait');
		if (wait) wait.remove();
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

