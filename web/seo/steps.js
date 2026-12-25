// Visitor steps (0.41.50, owner: how many visitors actually play?): the game calls bloxovStep("2-raid-offline") when a
// visitor gets somewhere (scripts/visit_steps.gd), and Cloudflare Web Analytics, already on the page, counts it as a
// view of /step/2-raid-offline, next to the visits. Only a count: nothing about the player, nothing stored.
// How: its script counts every address change, so the address changes and is put straight back. The way back must not
// count (it would add a visit-page view per step), so this listens first and hides that change from it. That is why
// tools/web_seo.py puts this in the page's head, before Cloudflare's script. bloxov.com only; once per page load each.
(function () {
  var nav = window.navigation, hiding = false, seen = {};
  if (nav) nav.addEventListener("navigate", function (e) { if (hiding) e.stopImmediatePropagation(); });
  window.bloxovStep = function (step) {
    if (seen[step] || !/^(www\.)?bloxov\.com$/.test(location.hostname)) return;
    seen[step] = true;
    var back = location.href, state = history.state;
    try {
      // (older browsers: Cloudflare's script only sees pushState there, and never the replaceState back)
      if (nav) history.replaceState(state, "", "/step/" + step);
      else history.pushState(state, "", "/step/" + step);
    } finally {
      hiding = true;
      try { history.replaceState(state, "", back); } finally { hiding = false; }
    }
  };
})();
