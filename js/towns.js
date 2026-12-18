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

    var districtUrl = function (no) { return 'municipalities.html?district=' + encodeURIComponent(no); };

    // ── Preview photos ─────────────────────────────────────────────────
    // Only images that are already in the project: a town's header photo
    // (js/credits.js), else its most-reviewed spot, else its festival or
    // delicacy. Districts prefer their most-reviewed spot.
    function previewPhotos(towns, spots, foods, fests) {
        var credit = {}, spotOf = {}, foodOf = {}, districtOf = {}, town = {}, district = {};
        (window.TaraCredits || []).forEach(function (c) { if (c.town && !credit[c.town]) credit[c.town] = c.file; });
        towns.forEach(function (m) { districtOf[m.slug] = m.district.no; });
        spots.forEach(function (s) {          // the API lists the most-reviewed first
            if (!spotOf[s.municipality.slug]) spotOf[s.municipality.slug] = s.image;
            if (!district[s.district.no]) district[s.district.no] = s.image;
        });
        fests.concat(foods).forEach(function (x) {
            if (!foodOf[x.municipality.slug]) foodOf[x.municipality.slug] = x.image;
        });
        towns.forEach(function (m) {
            town[m.slug] = credit[m.slug] || spotOf[m.slug] || foodOf[m.slug] || null;
        });
        // Districts without a spot: a city's photo first, then any town's
        towns.slice().sort(function (a, b) { return b.is_city - a.is_city; }).forEach(function (m) {
            var no = districtOf[m.slug];
            if (!district[no] && (credit[m.slug] || foodOf[m.slug])) district[no] = credit[m.slug] || foodOf[m.slug];
        });
        return { town: town, district: district };
    }

    // Photo area of a card; a branded green tile when there is no photo.
    // alt="" because the card's title, right below, already names the place.
    function cardPhoto(src, badge) {
        return '<div class="explore-card-img' + (src ? '' : ' card-ph') + '">' +
            (src
                ? '<img src="' + encodeURI(src) + '" alt="" loading="lazy" onerror="this.onerror=null;this.src=\'assets/icons/image-fallback.svg\';">'
                : '<span class="card-ph-icon">' + window.TaraUI.icon('pin') + '</span>') +
            (badge || '') + '</div>';
    }

    // "9 spots · 1 delicacy": only what exists, never a row of zeros.
    function highlights(x) {
        var parts = [];
        if (x.spot_count) parts.push(plural(x.spot_count, 'spot', 'spots'));
        if (x.delicacy_count) parts.push(plural(x.delicacy_count, 'delicacy', 'delicacies'));
        if (x.festival_count) parts.push(plural(x.festival_count, 'festival', 'festivals'));
        return parts.length ? '<span class="card-meta">' + parts.join(' · ') + '</span>'
                            : '<span class="card-meta muted">No listings yet</span>';
    }

    // Cities first, then the towns with the most to see, then the largest.
    function keyTowns(towns, no) {
        return towns.filter(function (m) { return m.district.no === no; }).sort(function (a, b) {
            return (b.is_city - a.is_city) || (b.spot_count - a.spot_count) || (b.population - a.population);
        });
    }

    function districtCard(d, ctx) {
        var list = keyTowns(ctx.towns, d.no);
        var names = list.slice(0, 3).map(function (m) { return esc(m.name); }).join(', ') +
            (list.length > 3 ? ' +' + (list.length - 3) + ' more' : '');
        return '<a class="explore-card district-card" href="' + districtUrl(d.no) + '">' +
            cardPhoto(ctx.photos.district[d.no],
                '<span class="explore-card-badge">' + plural(d.municipality_count, 'town', 'towns') + '</span>') +
            '<div class="explore-card-body">' +
            '<div class="explore-card-title">' + esc(d.name) + '</div>' +
            '<div class="explore-card-loc">' + window.TaraUI.icon('pin') + ' <span>' + names + '</span></div>' +
            (d.description ? '<p class="card-desc">' + esc(d.description) + '</p>' : '') +
            '<div class="explore-card-footer">' + highlights(d) +
            '<span class="explore-card-link">Explore ' + ARROW + '</span></div>' +
            '</div></a>';
    }

    function townCard(m, ctx) {
        var facts = [];
        if (m.population !== null) facts.push(num(m.population) + ' people');
        if (m.barangay_count !== null) facts.push(m.barangay_count + ' barangays');
        return '<a class="explore-card town-card" href="municipality.html?slug=' + encodeURIComponent(m.slug) + '">' +
            cardPhoto(ctx.photos.town[m.slug], m.is_city ? '<span class="explore-card-badge">City</span>' : '') +
            '<div class="explore-card-body">' +
            '<div class="explore-card-title">' + esc(m.name) + '</div>' +
            (facts.length ? '<div class="explore-card-loc">' + facts.join(' · ') + '</div>' : '') +
            (m.tagline ? '<p class="card-desc">' + esc(m.tagline) + '</p>' : '') +
            '<div class="explore-card-footer">' + highlights(m) +
            '<span class="explore-card-link">View town ' + ARROW + '</span></div>' +
            '</div></a>';
    }

    // Photo banner that opens each district on the Towns page.
    function districtBanner(d, ctx) {
        var img = ctx.photos.district[d.no];
        var stat = function (n, one, many) { return '<span><strong>' + num(n) + '</strong> ' + (n === 1 ? one : many) + '</span>'; };
        return '<div class="district-banner' + (img ? '' : ' no-photo') + '">' +
            (img ? '<img src="' + encodeURI(img) + '" alt="" loading="lazy">' : '') +
            '<div class="district-banner-text">' +
            '<h2>' + esc(d.name) + '</h2>' +
            (d.description ? '<p>' + esc(d.description) + '</p>' : '') +
            '<div class="district-banner-stats">' + stat(d.municipality_count, 'town', 'towns') +
            stat(d.population, 'person', 'people') + stat(d.barangays, 'barangay', 'barangays') +
            stat(d.spot_count, 'tourist spot', 'tourist spots') + '</div>' +
            '</div></div>';
    }

    // Everything the district and town cards need, in one round of requests.
    function loadCardData() {
        return Promise.all([
            Api.get('locations/districts.php'), Api.get('locations/municipalities.php'),
            Api.get('spots/list.php'), Api.get('delicacies/list.php'), Api.get('festivals/list.php')
        ]).then(function (r) {
            return {
                districts: r[0].districts, totals: r[0].province.totals, towns: r[1],
                photos: previewPhotos(r[1], r[2], r[3], r[4])
            };
        });
    }

    // ── home.html: Explore by District ─────────────────────────────────
    function initHomeDistricts(el) {
        loadCardData().then(function (ctx) {
            el.innerHTML = ctx.districts.map(function (d) { return districtCard(d, ctx); }).join('');
            document.getElementById('homeDistrictsIntro').textContent =
                num(ctx.totals.municipalities) + ' towns and cities in six districts, home to ' + num(ctx.totals.population) + ' people.';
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
        var ctx = null;

        function render() {
            var q = searchEl.value.trim().toLowerCase();
            var only = districtEl.value;
            var shown = 0;
            el.innerHTML = ctx.districts.filter(function (d) { return !only || String(d.no) === only; }).map(function (d) {
                var list = keyTowns(ctx.towns, d.no).filter(function (m) {
                    return !q || m.name.toLowerCase().indexOf(q) !== -1;
                });
                shown += list.length;
                if (!list.length) return '';
                return '<section class="district-block" id="district-' + d.no + '">' + districtBanner(d, ctx) +
                    '<div class="towns-grid">' + list.map(function (m) { return townCard(m, ctx); }).join('') + '</div></section>';
            }).join('') || '<div class="state"><p class="state-title">No town matches “' + esc(searchEl.value) + '”</p><p>Check the spelling, or clear the search to see all 48 towns.</p></div>';
            countEl.textContent = shown;
        }

        // The chosen district lives in the address (?district=3), so a link
        // from the home page or a breadcrumb opens just that district.
        function syncUrl() {
            var url = districtEl.value ? '?district=' + districtEl.value : window.location.pathname.split('/').pop();
            history.replaceState(null, '', url);
        }

        loadCardData()
            .then(function (data) {
                ctx = data;
                var t = ctx.totals;
                document.getElementById('provinceTotals').innerHTML =
                    '<div><strong>' + num(t.municipalities) + '</strong>towns &amp; cities</div>' +
                    '<div><strong>' + ctx.districts.length + '</strong>districts</div>' +
                    '<div><strong>' + num(t.population) + '</strong>people</div>' +
                    '<div><strong>' + num(t.barangays) + '</strong>barangays</div>' +
                    '<div><strong>' + num(t.spots) + '</strong>tourist spots</div>';
                ctx.districts.forEach(function (d) { districtEl.add(new Option(d.name, d.no)); });

                // ?district=3, or the older #district-3 links
                var wanted = new URLSearchParams(window.location.search).get('district') ||
                    (/^#district-(\d+)$/.exec(window.location.hash) || [])[1] || '';
                if (ctx.districts.some(function (d) { return String(d.no) === wanted; })) {
                    districtEl.value = wanted;
                    syncUrl();
                }
                render();
            })
            .catch(function (err) {
                el.innerHTML = '<div class="state state-error" role="alert"><p class="state-title">Towns could not be loaded</p><p>' + esc(err.message) + '</p><button type="button" class="btn-secondary" onclick="location.reload()">Reload</button></div>';
            });

        searchEl.addEventListener('input', function () { if (ctx) render(); });
        districtEl.addEventListener('change', function () {
            if (!ctx) return;
            syncUrl();
            render();
        });
    }

    // ── municipality.html?slug=… ───────────────────────────────────────
    function fact(label, value, note) {
        if (value === null || value === undefined || value === '') return '';
        return '<div class="town-fact"><span>' + label + '</span><strong>' + value + '</strong>' +
            (note ? '<small>' + note + '</small>' : '') + '</div>';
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
            document.getElementById('bcDistrict').href = districtUrl(m.district.no);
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

            var hide = function (id) { document.getElementById(id).style.display = 'none'; };
            var spotsEl = document.getElementById('townSpots');
            var moreEl = document.getElementById('townSpotsMore');
            if (data.spots.length) {
                spotsEl.innerHTML = data.spots.map(window.TaraUI.cardHTML).join('');
                moreEl.href = 'explore.html?municipality=' + encodeURIComponent(m.slug);
            } else {
                // No spot in this town yet: show what its district has instead of an empty box.
                Api.get('spots/list.php', { district: m.district.no }).then(function (near) {
                    if (!near.length) { hide('spots'); return; }
                    document.querySelector('#spots h2').textContent = 'Spots to see in the ' + m.district.name;
                    spotsEl.innerHTML = near.slice(0, 4).map(window.TaraUI.cardHTML).join('');
                    moreEl.href = districtUrl(m.district.no);
                    moreEl.textContent = 'See every town in the ' + m.district.name + ' →';
                    getSavedIds().forEach(function (id) { paintHeartButtons(id, true); });
                }).catch(function () { hide('spots'); });
            }

            if (data.delicacies.length) document.getElementById('townFood').innerHTML = data.delicacies.map(foodCard).join('');
            else hide('delicacies');
            if (data.festivals.length) document.getElementById('townFestivals').innerHTML = data.festivals.map(festivalCard).join('');
            else hide('festivals');

            // One short line says what isn't listed, instead of an empty box per section.
            var missing = [];
            if (!data.spots.length) missing.push('tourist spots');
            if (!data.delicacies.length) missing.push('delicacies');
            if (!data.festivals.length) missing.push('festivals');
            var note = document.getElementById('townNote');
            if (missing.length) {
                note.textContent = 'No ' + (missing.length > 1 ? missing.slice(0, -1).join(', ') + ' or ' + missing[missing.length - 1] : missing[0]) +
                    ' listed for ' + m.name + ' yet.';
                note.hidden = false;
            }

            if (data.activities.length) {
                document.getElementById('townActivities').innerHTML = '<div class="activity-chips">' + data.activities.map(function (a) {
                    return '<div class="activity-chip"><strong>' + esc(a.name) + '</strong><span>' +
                        a.where.map(function (w) { return esc(w.name); }).join(', ') + '</span></div>';
                }).join('') + '</div>';
            } else {
                hide('activities');
            }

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
