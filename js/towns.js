/**
 * towns.js — municipality-first browsing (Province → District → Town → Spot).
 *
 * Runs on three pages, whichever element it finds:
 *   #homeDistricts   home.html          district cards   (api/locations/districts.php)
 *   #homeTaste       home.html          food + festival cards (api/delicacies|festivals/list.php)
 *   #townsList       municipalities.html all 48 towns     (districts + municipalities)
 *   #townPage        municipality.html   one town         (api/locations/municipality.php)
 *
 * Needs api.js and main.js first (Api, escapeHTML, window.TaraUI).
 * Every database value goes through esc() before it reaches innerHTML.
 */
(function () {
    'use strict';

    var esc = function (v) { return v === null || v === undefined ? '' : escapeHTML(v); };
    var num = function (n) { return Number(n).toLocaleString('en-PH'); };
    var plural = function (n, one, many) { return num(n) + ' ' + (n === 1 ? one : many); };
    var ARROW = '<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="5" y1="12" x2="19" y2="12"/><polyline points="12 5 19 12 12 19"/></svg>';

    function chip(n, one, many) {
        return '<span class="content-chip' + (n > 0 ? ' has' : '') + '">' + plural(n, one, many) + '</span>';
    }

    function districtCard(d) {
        return '<a class="district-card" href="municipalities.html#district-' + d.no + '">' +
            '<div class="district-card-head">' +
            '<span class="district-card-title">' + esc(d.name) + '</span>' +
            '<span class="district-card-sub">' + plural(d.municipality_count, 'town', 'towns') +
            (d.city_count ? ' · ' + plural(d.city_count, 'city', 'cities') : '') + '</span>' +
            '</div>' +
            (d.description ? '<p class="district-card-desc">' + esc(d.description) + '</p>' : '') +
            '<div class="mini-stats"><span><strong>' + num(d.population) + '</strong> people</span>' +
            '<span><strong>' + num(d.barangays) + '</strong> barangays</span>' +
            '<span><strong>' + num(Math.round(d.land_area_km2)) + '</strong> km²</span></div>' +
            '<div class="content-chips">' + chip(d.spot_count, 'spot', 'spots') +
            chip(d.delicacy_count, 'delicacy', 'delicacies') + chip(d.festival_count, 'festival', 'festivals') + '</div>' +
            '<span class="district-card-link">See its towns ' + ARROW + '</span>' +
            '</a>';
    }

    function townCard(m) {
        return '<a class="town-card" href="municipality.html?slug=' + encodeURIComponent(m.slug) + '">' +
            '<div class="town-card-head"><span class="town-card-name">' + esc(m.name) + '</span>' +
            '<span class="lgu-badge' + (m.is_city ? ' city' : '') + '">' + (m.is_city ? 'City' : 'Municipality') + '</span></div>' +
            (m.tagline ? '<p class="town-card-tagline">' + esc(m.tagline) + '</p>' : '') +
            '<div class="mini-stats">' +
            (m.population !== null ? '<span><strong>' + num(m.population) + '</strong> people</span>' : '') +
            (m.barangay_count !== null ? '<span><strong>' + m.barangay_count + '</strong> barangays</span>' : '') +
            '</div>' +
            '<div class="content-chips">' + chip(m.spot_count, 'spot', 'spots') +
            chip(m.delicacy_count, 'delicacy', 'delicacies') + chip(m.festival_count, 'festival', 'festivals') + '</div>' +
            '</a>';
    }

    // ── home.html: Explore by District ─────────────────────────────────
    function initHomeDistricts(el) {
        Api.get('locations/districts.php').then(function (data) {
            el.innerHTML = data.districts.map(districtCard).join('');
            var t = data.province.totals;
            document.getElementById('homeDistrictsIntro').textContent =
                num(t.municipalities) + ' towns and cities in six districts, home to ' + num(t.population) + ' people.';
        }).catch(function () {
            el.innerHTML = '<p class="districts-loading">Districts could not be loaded right now.</p>';
        });
    }

    // ── home.html: three delicacies and three festivals ─────────────────
    function initHomeTaste(el) {
        Promise.all([Api.get('delicacies/list.php'), Api.get('festivals/list.php')]).then(function (r) {
            el.innerHTML = r[0].slice(0, 3).map(function (d) { return foodCard(d, true); }).join('') +
                r[1].slice(0, 3).map(function (f) { return festivalCard(f, true); }).join('');
        }).catch(function () {
            el.innerHTML = '<p class="districts-loading">Food and festivals could not be loaded right now.</p>';
        });
    }

    // ── municipalities.html: every town, grouped by district ──────────
    function initTownsList(el) {
        var searchEl = document.getElementById('townSearch');
        var districtEl = document.getElementById('townDistrict');
        var countEl = document.getElementById('townCount');
        var districts = [], towns = [];

        function render() {
            var q = searchEl.value.trim().toLowerCase();
            var only = districtEl.value;
            var shown = 0;
            el.innerHTML = districts.filter(function (d) { return !only || String(d.no) === only; }).map(function (d) {
                var list = towns.filter(function (m) {
                    return m.district.no === d.no && (!q || m.name.toLowerCase().indexOf(q) !== -1);
                });
                shown += list.length;
                if (!list.length) return '';
                return '<section class="district-block" id="district-' + d.no + '">' +
                    '<div class="district-block-head"><h2>' + esc(d.name) + '</h2>' +
                    '<p>' + plural(d.municipality_count, 'town', 'towns') + ' · ' + num(d.population) + ' people · ' +
                    plural(d.spot_count, 'tourist spot', 'tourist spots') + '</p></div>' +
                    '<div class="towns-grid">' + list.map(townCard).join('') + '</div></section>';
            }).join('') || '<div class="state"><p class="state-title">No town matches “' + esc(searchEl.value) + '”</p><p>Check the spelling, or clear the search to see all 48 towns.</p></div>';
            countEl.textContent = shown;
        }

        Promise.all([Api.get('locations/districts.php'), Api.get('locations/municipalities.php')])
            .then(function (res) {
                districts = res[0].districts;
                towns = res[1];
                var t = res[0].province.totals;
                document.getElementById('provinceTotals').innerHTML =
                    '<div><strong>' + num(t.municipalities) + '</strong>towns &amp; cities</div>' +
                    '<div><strong>' + districts.length + '</strong>districts</div>' +
                    '<div><strong>' + num(t.population) + '</strong>people</div>' +
                    '<div><strong>' + num(t.barangays) + '</strong>barangays</div>' +
                    '<div><strong>' + num(t.spots) + '</strong>tourist spots</div>';
                districts.forEach(function (d) { districtEl.add(new Option(d.name, d.no)); });

                // #district-3 from the home page or a breadcrumb
                var m = /^#district-(\d+)$/.exec(window.location.hash);
                render();
                if (m) {
                    var target = document.getElementById('district-' + m[1]);
                    if (target) target.scrollIntoView({ behavior: 'instant' });
                }
            })
            .catch(function (err) {
                el.innerHTML = '<div class="state state-error" role="alert"><p class="state-title">Towns could not be loaded</p><p>' + esc(err.message) + '</p><button type="button" class="btn-secondary" onclick="location.reload()">Reload</button></div>';
            });

        searchEl.addEventListener('input', render);
        districtEl.addEventListener('change', render);
    }

    // ── municipality.html?slug=… ───────────────────────────────────────
    function fact(label, value, note) {
        if (value === null || value === undefined || value === '') return '';
        return '<div class="town-fact"><span>' + label + '</span><strong>' + value + '</strong>' +
            (note ? '<small>' + note + '</small>' : '') + '</div>';
    }

    // Empty section: say what is missing and offer one way on (docs/DESIGN.md §6).
    function empty(text, href, label) {
        return '<div class="state state-compact"><p>' + text + '</p>' +
            (href ? '<a href="' + href + '">' + label + '</a>' : '') + '</div>';
    }

    // Food and festival cards. On the home page (linked = true) the card
    // links to its town's section and names the town; on a town page it is static.
    function cardOpen(item, section, linked) {
        return linked
            ? '<a class="explore-card" href="municipality.html?slug=' + encodeURIComponent(item.municipality.slug) + '#' + section + '">'
            : '<div class="explore-card">';
    }
    function cardTown(item, linked) {
        return linked
            ? '<div class="explore-card-loc">' + window.TaraUI.icon('pin') + ' ' + esc(item.municipality.name) + '</div>' : '';
    }

    function foodCard(d, linked) {
        linked = linked === true;
        return cardOpen(d, 'delicacies', linked) +
            '<div class="explore-card-img" style="background-image:url(\'' + encodeURI(d.image) + '\')">' +
            (d.type ? '<span class="explore-card-badge" style="background:var(--cat-food)">' + esc(d.type) + '</span>' : '') + '</div>' +
            '<div class="explore-card-body"><div class="explore-card-title">' + esc(d.name) + '</div>' + cardTown(d, linked) +
            '<p class="town-desc-card">' + esc(d.shortDesc) + '</p>' +
            (d.where_to_buy ? '<div class="explore-card-footer"><span class="mini-stats">Where: ' + esc(d.where_to_buy) + '</span></div>' : '') +
            '</div>' + (linked ? '</a>' : '</div>');
    }

    function festivalCard(f, linked) {
        linked = linked === true;
        return cardOpen(f, 'festivals', linked) +
            '<div class="explore-card-img" style="background-image:url(\'' + encodeURI(f.image) + '\')">' +
            '<span class="explore-card-badge" style="background:var(--cat-festival)">' + esc(f.when) + '</span></div>' +
            '<div class="explore-card-body"><div class="explore-card-title">' + esc(f.name) + '</div>' + cardTown(f, linked) +
            '<p class="town-desc-card">' + esc(f.shortDesc) + '</p>' +
            (f.featured_delicacy ? '<div class="explore-card-footer"><span class="mini-stats">Featured food: ' + esc(f.featured_delicacy.name) + '</span></div>' : '') +
            '</div>' + (linked ? '</a>' : '</div>');
    }

    function initTownPage(el) {
        var slug = new URLSearchParams(window.location.search).get('slug') || '';
        var loading = document.getElementById('townLoading');

        Api.get('locations/municipality.php', { slug: slug }).then(function (data) {
            var m = data.municipality;
            document.title = m.name + ' | Tara Pangasinan';

            // Hero + breadcrumb: Pangasinan › District › Town
            document.getElementById('bcDistrict').textContent = m.district.name;
            document.getElementById('bcDistrict').href = 'municipalities.html#district-' + m.district.no;
            document.getElementById('bcTown').textContent = m.name;
            document.getElementById('townLabel').textContent = m.district.name + ' · ' + m.lgu_type;
            document.getElementById('townName').textContent = m.name;
            document.getElementById('townTagline').textContent = m.tagline || 'A town of Pangasinan';

            // Header photo where one is listed in js/credits.js; otherwise the green stays
            var photo = (window.TaraCredits || []).filter(function (c) { return c.town === m.slug; })[0];
            if (photo) {
                var hero = document.querySelector('#townPage .page-hero');
                // absolute URL: a url() in a custom property resolves against the stylesheet, not the page
                hero.style.setProperty('--hero-photo', 'url("' + new URL(encodeURI(photo.file), document.baseURI).href + '")');
                hero.classList.add('has-photo');
            }

            document.getElementById('townFacts').innerHTML =
                fact('Population', m.population !== null ? num(m.population) : null, m.population_year ? 'Census ' + m.population_year : '') +
                fact('Land area', m.land_area_km2 !== null ? num(m.land_area_km2) + ' km²' : null) +
                fact('Density', m.density_per_km2 !== null ? num(m.density_per_km2) + '/km²' : null) +
                fact('Barangays', m.barangay_count) +
                fact('Income class', m.income_class !== null ? m.income_class + (['', 'st', 'nd', 'rd'][m.income_class] || 'th') + ' class' : null) +
                fact('ZIP code', m.zip_code ? esc(m.zip_code) : null);

            var about = document.getElementById('townAbout');
            if (m.description) {
                about.innerHTML = m.description.split(/\n\n+/).map(function (p) { return '<p class="town-desc">' + esc(p) + '</p>'; }).join('');
            } else {
                about.closest('section').style.display = 'none';
            }

            var spotsEl = document.getElementById('townSpots');
            spotsEl.innerHTML = data.spots.length
                ? data.spots.map(window.TaraUI.cardHTML).join('')
                : empty('No tourist spots listed for ' + esc(m.name) + ' yet.', 'explore.html', 'Browse spots in every town');
            document.getElementById('townSpotsMore').href = 'explore.html?municipality=' + encodeURIComponent(m.slug);
            document.getElementById('townSpotsMore').style.display = data.spots.length ? '' : 'none';

            document.getElementById('townFood').innerHTML = data.delicacies.length
                ? data.delicacies.map(foodCard).join('')
                : empty('No delicacies listed for ' + esc(m.name) + ' yet.', 'municipalities.html', 'See other towns');

            document.getElementById('townFestivals').innerHTML = data.festivals.length
                ? data.festivals.map(festivalCard).join('')
                : empty('No festivals listed for ' + esc(m.name) + ' yet.', 'municipalities.html', 'See other towns');

            document.getElementById('townActivities').innerHTML = data.activities.length
                ? '<div class="activity-chips">' + data.activities.map(function (a) {
                    return '<div class="activity-chip"><strong>' + esc(a.name) + '</strong><span>' +
                        a.where.map(function (w) { return esc(w.name); }).join(', ') + '</span></div>';
                }).join('') + '</div>'
                : empty('Nothing listed to do in ' + esc(m.name) + ' yet.', 'municipalities.html', 'See other towns');

            var toursEl = document.getElementById('townTours');
            if (data.tours.length) {
                toursEl.innerHTML = '<ul class="town-tours">' + data.tours.map(function (t) {
                    return '<li><a href="plan.html?tour=' + encodeURIComponent(t.id) + '">' +
                        '<img src="' + encodeURI(t.image) + '" alt="" onerror="this.onerror=null;this.src=\'assets/icons/image-fallback.svg\';">' +
                        '<span>' + esc(t.name) + '<small>₱' + num(t.price) + ' per guest</small></span></a></li>';
                }).join('') + '</ul>';
            } else {
                toursEl.closest('section').style.display = 'none';
            }

            loading.style.display = 'none';
            el.style.display = '';

            // Re-apply saved hearts on the spot cards, and honour #festivals etc.
            getSavedIds().forEach(function (id) { paintHeartButtons(id, true); });
            if (window.location.hash) {
                var target = document.getElementById(window.location.hash.slice(1));
                if (target) target.scrollIntoView({ behavior: 'instant' });
            }
        }).catch(function (err) {
            var missing = err.status === 404 || err.status === 422;
            loading.removeAttribute('aria-busy');
            if (!missing) loading.classList.add('state-error');
            loading.innerHTML = '<h1 class="state-title">' + (missing ? 'Town not found' : 'This town could not be loaded') + '</h1>' +
                '<p>' + (missing ? 'There is no town at this address. Pick one from the list of all 48 towns.' : 'Check your connection, then reload the page.') + '</p>' +
                '<a href="municipalities.html">All towns</a>';
        });
    }

    document.addEventListener('DOMContentLoaded', function () {
        var el;
        if ((el = document.getElementById('homeDistricts'))) initHomeDistricts(el);
        if ((el = document.getElementById('homeTaste'))) initHomeTaste(el);
        if ((el = document.getElementById('townsList'))) initTownsList(el);
        if ((el = document.getElementById('townPage'))) initTownPage(el);
    });
})();
