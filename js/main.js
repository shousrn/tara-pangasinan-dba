// ── GLOBAL HELPERS (called by inline onclick handlers) ────────────

function escapeHTML(s) {
    return String(s).replace(/[&<>"']/g, function (c) {
        return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
}

// Saved spot ids of the signed-in user. Loaded from saved/list.php and kept in
// memory only: the server is the source of truth, and tara_session is the only
// localStorage key the app may use (CLAUDE.md §9.3). Guests have no saved spots.
var savedIdsCache = [];
function getSavedIds() { return savedIdsCache.slice(); }
function setSavedIds(s) { savedIdsCache = s.slice(); }
// v1 also stored guest saves and a copy of the user (name, e-mail) here;
// clear what old browsers still hold.
localStorage.removeItem('tara_saved');
localStorage.removeItem('tara_user');

function isLoggedIn() { return !!localStorage.getItem('tara_session'); }

/**
 * Load the signed-in user's saved ids from the server.
 * Call once per page load; guests and failures leave the list empty.
 */
function syncSavedFromServer() {
    if (!isLoggedIn() || typeof Api === 'undefined') return Promise.resolve();
    return Api.get('saved/list.php')
        .then(function (data) { setSavedIds(data.saved_ids || []); })
        .catch(function () { setSavedIds([]); });
}

/**
 * Repaint every heart button on the page for a given spot id.
 */
function paintHeartButtons(id, isSaved) {
    document.querySelectorAll('[data-save-id="' + id + '"]').forEach(function (btn) {
        btn.classList.toggle('saved', isSaved);
        btn.title = isSaved ? 'Remove from saved' : 'Save to list';
        if (btn.hasAttribute('aria-pressed')) {
            btn.setAttribute('aria-pressed', isSaved ? 'true' : 'false');
            var name = btn.getAttribute('aria-label') || '';
            name = name.replace(/^(Save|Remove) /, '').replace(/ (to your list|from saved)$/, '');
            if (name) btn.setAttribute('aria-label', (isSaved ? 'Remove ' : 'Save ') + name + (isSaved ? ' from saved' : ' to your list'));
        }
        var svg = btn.querySelector('svg');
        if (svg) {
            svg.setAttribute('fill', isSaved ? '#e63946' : 'none');
            svg.setAttribute('stroke', isSaved ? '#e63946' : 'currentColor');
        }
    });
}

// Success/info toasts close themselves; errors stay until dismissed
// (docs/DESIGN.md §6). Use this instead of alert().
function showToast(msg, type) {
    type = type || 'success';
    var old = document.querySelector('.tara-toast');
    if (old) old.remove();
    var t = document.createElement('div');
    t.className = 'tara-toast tara-toast-' + type;
    t.setAttribute('role', type === 'error' ? 'alert' : 'status');
    var text = document.createElement('span');
    text.textContent = msg;
    t.appendChild(text);
    function close() {
        t.classList.remove('visible');
        setTimeout(function () { if (t.parentNode) t.remove(); }, 300);
    }
    if (type === 'error') {
        var x = document.createElement('button');
        x.type = 'button';
        x.className = 'tara-toast-close';
        x.setAttribute('aria-label', 'Dismiss');
        x.textContent = '\u00d7';
        x.addEventListener('click', close);
        t.appendChild(x);
    } else {
        setTimeout(close, 3000);
    }
    document.body.appendChild(t);
    requestAnimationFrame(function () { t.classList.add('visible'); });
}

function toggleCardSave(e, id) {
    e.preventDefault();
    e.stopPropagation();

    // Saved spots belong to an account (saved_spots table): guests sign in first.
    if (!isLoggedIn() || typeof Api === 'undefined') {
        showToast('Sign in to save spots to your list.', 'info');
        setTimeout(function () { window.location.href = 'login.html'; }, 1200);
        return;
    }

    var s = getSavedIds();
    var idx = s.indexOf(id);
    var removing = idx > -1;

    // Optimistic UI: flip immediately so the click feels instant
    if (removing) s.splice(idx, 1); else s.push(id);
    setSavedIds(s);
    paintHeartButtons(id, !removing);
    showToast(removing ? 'Removed from saved' : 'Saved to your list!', removing ? 'info' : 'success');

    // Persist; roll the UI back if the server rejects (e.g. the session expired)
    Api.post('saved/toggle.php', {
        spot_id: id,
        force: removing ? 'remove' : 'save'
    }).catch(function (err) {
        var rolled = getSavedIds();
        var i = rolled.indexOf(id);
        if (removing && i === -1) { rolled.push(id); setSavedIds(rolled); }
        else if (!removing && i !== -1) { rolled.splice(i, 1); setSavedIds(rolled); }
        paintHeartButtons(id, removing);
        showToast('Could not save: ' + err.message, 'info');
    });
}

// UI icons (docs/DESIGN.md: icons are drawn as SVG, never emoji). 24×24,
// stroked in currentColor so they take the text colour; decorative only
// (aria-hidden), the text next to them carries the meaning.
var UI_ICON_PATHS = {
    star:      '<path fill="currentColor" stroke="currentColor" stroke-width="1" d="M12 2.8l2.85 5.8 6.4.93-4.63 4.5 1.09 6.37L12 17.4l-5.71 3l1.09-6.37-4.63-4.5 6.4-.93z"/>',
    pin:       '<path d="M12 21.2s-6.8-5.9-6.8-11.1a6.8 6.8 0 0 1 13.6 0c0 5.2-6.8 11.1-6.8 11.1z"/><circle cx="12" cy="10" r="2.5"/>',
    check:     '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    x:         '<path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/>',
    sunrise:   '<path d="M2.5 18.5h19M6 21.5h12"/><path d="M7 18.5a5 5 0 0 1 10 0"/><path d="M12 2.5v6M9.3 5.2 12 2.5l2.7 2.7"/><path d="M3.8 12.3l1.6 1.3M20.2 12.3l-1.6 1.3"/>',
    sun:       '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2.2M12 19.3v2.2M2.5 12h2.2M19.3 12h2.2M5.3 5.3l1.6 1.6M17.1 17.1l1.6 1.6M5.3 18.7l1.6-1.6M17.1 6.9l1.6-1.6"/>',
    'sun-cloud': '<circle cx="9" cy="8.5" r="3.2"/><path d="M9 2.3v1.4M2.8 8.5h1.4M4.6 4.1l1 1M13.4 4.1l-1 1"/><path d="M8.6 20.5h9.2a3.6 3.6 0 0 0 .3-7.2 5.2 5.2 0 0 0-9.9 1.3 3 3 0 0 0 .4 5.9z"/>'
};
function uiIcon(name, extraClass) {
    var paths = UI_ICON_PATHS[name];
    if (!paths) return '';
    return '<svg class="ui-icon' + (extraClass ? ' ' + extraClass : '') + '" viewBox="0 0 24 24" fill="none" stroke="currentColor"' +
        ' stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">' + paths + '</svg>';
}

// Star rating picker (review form and review edit form): click, or arrow
// keys on the focused star. Writes the value to the hidden input.
function wireRatingPicker(picker, hidden) {
    var stars = Array.prototype.slice.call(picker.querySelectorAll('[data-val]'));
    stars.forEach(function (star) { if (!star.querySelector('svg')) star.innerHTML = uiIcon('star'); });
    function paint(val) {
        stars.forEach(function (star, i) {
            var on = i < val, current = i === val - 1;
            star.classList.toggle('on', on);
            star.setAttribute('role', 'radio');
            star.setAttribute('aria-checked', current ? 'true' : 'false');
            star.tabIndex = current ? 0 : -1;
            if (!star.hasAttribute('aria-label')) star.setAttribute('aria-label', (i + 1) + (i ? ' stars' : ' star'));
        });
    }
    function set(val, focus) {
        val = Math.max(1, Math.min(5, val));
        hidden.value = val;
        paint(val);
        if (focus) stars[val - 1].focus();
    }
    picker.setAttribute('role', 'radiogroup');
    paint(parseInt(hidden.value, 10) || 5);
    picker.addEventListener('click', function (e) {
        var star = e.target.closest('[data-val]');
        if (star) set(parseInt(star.dataset.val, 10), false);
    });
    picker.addEventListener('keydown', function (e) {
        var val = parseInt(hidden.value, 10) || 5;
        if (e.key === 'ArrowRight' || e.key === 'ArrowUp') { e.preventDefault(); set(val + 1, true); }
        else if (e.key === 'ArrowLeft' || e.key === 'ArrowDown') { e.preventDefault(); set(val - 1, true); }
        else if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); var star = e.target.closest('[data-val]'); if (star) set(parseInt(star.dataset.val, 10), true); }
    });
}

// Drag-and-drop highlight for a photo field (.photo-drop wraps label + input).
function wirePhotoDrop(dropZone, input) {
    ['dragenter', 'dragover', 'dragleave', 'drop'].forEach(function (name) {
        dropZone.addEventListener(name, function (e) { e.preventDefault(); e.stopPropagation(); }, false);
    });
    ['dragenter', 'dragover'].forEach(function (name) {
        dropZone.addEventListener(name, function () { dropZone.classList.add('is-dragover'); }, false);
    });
    ['dragleave', 'drop'].forEach(function (name) {
        dropZone.addEventListener(name, function () { dropZone.classList.remove('is-dragover'); }, false);
    });
    dropZone.addEventListener('drop', function (e) {
        if (e.dataTransfer.files.length > 0) {
            input.files = e.dataTransfer.files;
            input.dispatchEvent(new Event('change')); // runs the preview
        }
    }, false);
}

// Escape closes an open dialog (profile: log out, edit booking).
document.addEventListener('keydown', function (e) {
    if (e.key !== 'Escape') return;
    document.querySelectorAll('.logout-modal-overlay').forEach(function (m) {
        if (m.style.display && m.style.display !== 'none') m.style.display = 'none';
    });
});

// ─────────────────────────────────────────────────────────────────

document.addEventListener('DOMContentLoaded', function () {

    // ─── NAVBAR ──────────────────────────────────────────────
    window.initNavbar = function () {
        var navbar = document.querySelector('.navbar');
        if (!navbar) return;

        window.addEventListener('scroll', function () {
            navbar.classList.toggle('scrolled', window.scrollY > 50);
        });
        var hamburger = document.querySelector('.hamburger');
        var navLinks = document.querySelector('.nav-links');
        if (hamburger && navLinks) {
            var setMenu = function (open) {
                hamburger.classList.toggle('active', open);
                navLinks.classList.toggle('active', open);
                hamburger.setAttribute('aria-expanded', open ? 'true' : 'false');
                hamburger.setAttribute('aria-label', open ? 'Close menu' : 'Open menu');
            };
            hamburger.addEventListener('click', function () {
                setMenu(!navLinks.classList.contains('active'));
            });
            navLinks.querySelectorAll('a').forEach(function (a) {
                a.addEventListener('click', function () { setMenu(false); });
            });
            document.addEventListener('keydown', function (e) {
                if (e.key === 'Escape' && navLinks.classList.contains('active')) { setMenu(false); hamburger.focus(); }
            });
        }

        // Active nav link detection
        var currentFile = window.location.pathname.split('/').pop() || 'home.html';
        document.querySelectorAll('.nav-links a').forEach(function (a) {
            var href = a.getAttribute('href');
            if (href && href !== '#' && href === currentFile) a.classList.add('active');
        });

        // Session-aware profile icon: redirect to login if not logged in
        var isLoggedInLocal = !!localStorage.getItem('tara_session');
        document.querySelectorAll('.nav-profile-icon').forEach(function (icon) {
            if (!isLoggedInLocal) {
                icon.href = 'login.html';
                icon.title = 'Sign In';
            }
        });

        // ─── SESSION SYNC (server is source of truth) ─────────────────
        if (typeof Api !== 'undefined') {
            Api.get('auth/session.php').then(function (data) {
                if (data.logged_in) {
                    localStorage.setItem('tara_session', '1');
                } else {
                    localStorage.removeItem('tara_session');
                }
                var loggedIn = data.logged_in;
                document.querySelectorAll('.nav-profile-icon').forEach(function (icon) {
                    icon.href = loggedIn ? 'profile.html' : 'login.html';
                    icon.title = loggedIn ? 'My Profile' : 'Sign In';
                });
            }).catch(function () { /* offline / first run — leave UI as-is */ });

            // ─── SAVED SPOTS HYDRATE ────────────────────────────────
            syncSavedFromServer().then(function () {
                var savedSet = getSavedIds();
                savedSet.forEach(function (id) { paintHeartButtons(id, true); });
            });
        }
    };

    // Initialize navbar if already in DOM (e.g., fallback mode without JS components)
    window.initNavbar();

    // ─── SCROLL-TO-TOP BUTTON ────────────────────────────────
    var scrollBtn = document.createElement('button');
    scrollBtn.className = 'scroll-top-btn';
    scrollBtn.title = 'Back to top';
    scrollBtn.setAttribute('aria-label', 'Scroll to top');
    scrollBtn.innerHTML = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5"><polyline points="18 15 12 9 6 15"/></svg>';
    scrollBtn.addEventListener('click', function () { window.scrollTo({ top: 0, behavior: 'smooth' }); });
    document.body.appendChild(scrollBtn);
    window.addEventListener('scroll', function () {
        scrollBtn.classList.toggle('visible', window.scrollY > 300);
    });

    // ─── SHARED HELPERS ──────────────────────────────────────
    // Category colours are design tokens (css/global/variables.css); one map for
    // badges, chips and map pins on every page.
    var CAT_COLORS = {
        Nature: 'var(--cat-nature)',
        Beach: 'var(--cat-beach)',
        Historical: 'var(--cat-historical)',
        Religious: 'var(--cat-religious)',
        Festival: 'var(--cat-festival)',
        Food: 'var(--cat-food)'
    };
    function categoryColor(name) { return CAT_COLORS[name] || 'var(--brand)'; }

    // Ratings come from the reviews table now: a spot with no reviews has
    // rating 0, which must read "No reviews yet", not zero stars.
    function ratingHTML(spot, size) {
        if (!spot.reviews) {
            return '<span class="rating-none">No reviews yet</span>';
        }
        return starsHTML(spot.rating, size || 13) +
            '<span class="rating-value">' + spot.rating.toFixed(1) + '</span>';
    }

    function starsHTML(rating, size) {
        size = size || 14;
        var html = '<div class="stars-row" role="img" aria-label="Rated ' + (Math.round(rating * 10) / 10) + ' out of 5">';
        for (var i = 1; i <= 5; i++) {
            if (rating >= i - 0.25) {
                html += '<img src="assets/icons/staryellow.svg" width="' + size + '" height="' + size + '" alt="">';
            } else if (rating >= i - 0.75) {
                html += '<img src="assets/icons/halfstaryellow.svg" width="' + size + '" height="' + size + '" alt="">';
            } else {
                html += '<svg width="' + size + '" height="' + size + '" viewBox="0 0 24 24" fill="none" stroke="#d1d5db" stroke-width="1.5" aria-hidden="true"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>';
            }
        }
        html += '</div>';
        return html;
    }

    function cardHTML(spot) {
        var isSaved = getSavedIds().includes(spot.id);
        var heartFill = isSaved ? '#e63946' : 'none';
        var heartStroke = isSaved ? '#e63946' : 'currentColor';
        return '<a href="details.html?id=' + spot.id + '" class="explore-card">' +
            '<div class="explore-card-img">' +
            '<img src="' + spot.image + '" alt="' + escapeHTML(spot.title) + '" loading="lazy" onerror="this.onerror=null;this.src=\'assets/icons/image-fallback.svg\';">' +
            '<span class="explore-card-badge" style="background:' + categoryColor(spot.category) + '">' + escapeHTML(spot.category) + '</span>' +
            '<button class="card-heart-btn' + (isSaved ? ' saved' : '') + '" data-save-id="' + spot.id + '"' +
            ' onclick="toggleCardSave(event,\'' + spot.id + '\')"' +
            ' title="' + (isSaved ? 'Remove from saved' : 'Save to list') + '" aria-label="' + (isSaved ? 'Remove ' : 'Save ') + escapeHTML(spot.title) + (isSaved ? ' from saved' : ' to your list') + '" aria-pressed="' + isSaved + '">' +
            '<svg width="16" height="16" viewBox="0 0 24 24" fill="' + heartFill + '" stroke="' + heartStroke + '" stroke-width="2">' +
            '<path d="M20.84 4.61a5.5 5.5 0 0 0-7.78 0L12 5.67l-1.06-1.06a5.5 5.5 0 0 0-7.78 7.78l1.06 1.06L12 21.23l7.78-7.78 1.06-1.06a5.5 5.5 0 0 0 0-7.78z"/>' +
            '</svg></button></div>' +
            '<div class="explore-card-body">' +
            '<div class="explore-card-title">' + escapeHTML(spot.title) + '</div>' +
            '<div class="explore-card-loc">' +
            '<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">' +
            '<path d="M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0 1 18 0z"/><circle cx="12" cy="10" r="3"/></svg>' +
            escapeHTML(spot.location) + '</div>' +
            '<div class="explore-card-footer">' +
            '<div class="explore-card-rating">' + ratingHTML(spot, 13) + '</div>' +
            '<span class="explore-card-link">View Details' +
            '<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">' +
            '<line x1="5" y1="12" x2="19" y2="12"/><polyline points="12 5 19 12 12 19"/></svg>' +
            '</span></div></div></a>';
    }

    // Shared with js/towns.js (Towns pages render the same spot cards).
    window.TaraUI = { cardHTML: cardHTML, starsHTML: starsHTML, ratingHTML: ratingHTML, CAT_COLORS: CAT_COLORS, categoryColor: categoryColor, icon: uiIcon };

    // ─── DATA FETCH ───────────────────────────────────────────────────
    var spotsData = [];
    var needsSpots = ['exploreGrid', 'details-content', 'destinationsGrid'].some(function (id) {
        return document.getElementById(id);
    });

    if (needsSpots) Api.get('spots/list.php')
        .then(function (data) { spotsData = data; initPage(); })
        .catch(function (err) {
            console.error('Error loading spots:', err);
            // API fetch failed, but we keep the hardcoded fallback cards in both explore.html and home.html.
            initPageFallback();
        });

    function initPageFallback() {
        // For home.html
        var homeFilters = document.querySelectorAll('#categoryFilters .map-pill');
        if (homeFilters.length) {
            var cards = document.querySelectorAll('#destinationsGrid .category-card');
            homeFilters.forEach(function (pill) {
                pill.addEventListener('click', function () {
                    homeFilters.forEach(function (p) { p.classList.remove('active'); });
                    pill.classList.add('active');
                    var cat = pill.dataset.category;
                    cards.forEach(function (card) {
                        if (cat === 'All' || card.dataset.category === cat) {
                            card.style.display = '';
                        } else {
                            card.style.display = 'none';
                        }
                    });
                });
            });
        }

        // For explore.html
        var exploreCats = document.querySelectorAll('#exploreCats .explore-cat-btn');
        if (exploreCats.length) {
            var expCards = document.querySelectorAll('#exploreGrid .explore-card');
            var expGrid = document.getElementById('exploreGrid');
            if (!expCards.length && expGrid) {
                expGrid.innerHTML = '<div class="state state-error" role="alert"><p class="state-title">Could not load destinations</p>' +
                    '<p>Check your connection, then reload the page.</p>' +
                    '<button type="button" class="btn-secondary" onclick="location.reload()">Reload</button></div>';
            }
            var countEl = document.getElementById('exploreCount');
            exploreCats.forEach(function (btn) {
                btn.addEventListener('click', function () {
                    exploreCats.forEach(function (x) { x.classList.remove('active'); });
                    btn.classList.add('active');
                    var cat = btn.dataset.cat;
                    var visible = 0;
                    expCards.forEach(function (card) {
                        if (cat === 'All' || card.dataset.category === cat) {
                            card.style.display = '';
                            visible++;
                        } else {
                            card.style.display = 'none';
                        }
                    });
                    if (countEl) countEl.textContent = visible;
                });
            });
        }
    }

    function initPage() {
        if (document.getElementById('exploreGrid')) initExplorePage();
        else if (document.getElementById('details-content')) initDetailsPage();
        else if (document.getElementById('destinationsGrid')) initHomePage();
    }

    // ─── HOME PAGE ────────────────────────────────────────────
    function initHomePage() {
        var grid = document.getElementById('destinationsGrid');
        var filters = document.querySelectorAll('#categoryFilters .map-pill');
        var currentCat = 'All';

        function render() {
            var filtered = currentCat === 'All'
                ? spotsData
                : spotsData.filter(function (s) { return s.category === currentCat; });

            grid.innerHTML = filtered.slice(0, 4).map(function (spot) {
                return '<a href="details.html?id=' + spot.id + '" class="category-card">' +
                    '<div class="category-img"><img src="' + spot.image + '" alt="" loading="lazy" onerror="this.onerror=null;this.src=\'assets/icons/image-fallback.svg\';"></div>' +
                    '<div class="category-info">' +
                    '<span class="category-name">' + escapeHTML(spot.title) + '</span>' +
                    '<span class="category-text">' + escapeHTML(spot.location) + '</span>' +
                    '</div></a>';
            }).join('');
        }

        filters.forEach(function (pill) {
            pill.addEventListener('click', function () {
                filters.forEach(function (p) { p.classList.remove('active'); });
                pill.classList.add('active');
                currentCat = pill.dataset.category;
                render();
            });
        });

        render();
    }

    // ─── EXPLORE PAGE ─────────────────────────────────────────
    function initExplorePage() {
        var grid = document.getElementById('exploreGrid');
        var searchEl = document.getElementById('exploreSearch');
        var sortEl = document.getElementById('exploreSort');
        var countEl = document.getElementById('exploreCount');
        var paginEl = document.getElementById('explorePagination');
        var catBtns = document.querySelectorAll('#exploreCats .explore-cat-btn');
        var gridBtn = document.getElementById('gridViewBtn');
        var listBtn = document.getElementById('listViewBtn');

        var districtEl = document.getElementById('exploreDistrict');
        var townEl = document.getElementById('exploreTown');
        var catsEl = document.getElementById('exploreCats');

        var PER_PAGE = 8;
        var params = new URLSearchParams(window.location.search);
        var cat = 'All';
        var query = '';
        var sort = 'popular';
        var page = 1;
        var isGrid = true;
        var district = params.get('district') || '';
        var town = params.get('municipality') || '';

        // Category chips from the data (the categories table), not a fixed list
        var cats = [];
        spotsData.forEach(function (s) { if (cats.indexOf(s.category) === -1) cats.push(s.category); });
        cats.sort().forEach(function (c) {
            var b = document.createElement('button');
            b.className = 'explore-cat-btn';
            b.dataset.cat = c;
            b.textContent = c;
            catsEl.appendChild(b);
        });
        var wantCat = (params.get('category') || '').toLowerCase();
        spotsData.forEach(function (s) {
            if (wantCat && (s.categorySlug === wantCat || s.category.toLowerCase() === wantCat)) cat = s.category;
        });
        catBtns = document.querySelectorAll('#exploreCats .explore-cat-btn');
        catBtns.forEach(function (b) { b.classList.toggle('active', b.dataset.cat === cat); });

        // District → town dropdowns (only places that have spots)
        var districts = {}, towns = {};
        spotsData.forEach(function (s) {
            districts[s.district.no] = s.district.name;
            towns[s.municipality.slug] = { name: s.municipality.name, district: String(s.district.no) };
        });
        Object.keys(districts).sort(function (a, b) { return a - b; }).forEach(function (no) {
            districtEl.add(new Option(districts[no], no));
        });
        if (town && towns[town] && !district) district = towns[town].district;
        districtEl.value = district;

        function fillTowns() {
            townEl.length = 1;   // keep "All towns"
            Object.keys(towns)
                .filter(function (slug) { return !district || towns[slug].district === district; })
                .sort(function (a, b) { return towns[a].name.localeCompare(towns[b].name); })
                .forEach(function (slug) { townEl.add(new Option(towns[slug].name, slug)); });
            if (town && !townEl.querySelector('option[value="' + town + '"]')) town = '';
            townEl.value = town;
        }
        fillTowns();

        function filtered() {
            var d = spotsData.filter(function (s) {
                var matchCat = cat === 'All' || s.category === cat;
                var matchQ = !query || s.title.toLowerCase().includes(query) || s.location.toLowerCase().includes(query);
                var matchDistrict = !district || String(s.district.no) === district;
                var matchTown = !town || s.municipality.slug === town;
                return matchCat && matchQ && matchDistrict && matchTown;
            });
            if (sort === 'rating') d = d.slice().sort(function (a, b) { return b.rating - a.rating; });
            if (sort === 'name') d = d.slice().sort(function (a, b) { return a.title.localeCompare(b.title); });
            return d;
        }

        function render() {
            var all = filtered();
            var pages = Math.ceil(all.length / PER_PAGE) || 1;
            if (page > pages) page = 1;
            var slice = all.slice((page - 1) * PER_PAGE, page * PER_PAGE);

            countEl.textContent = all.length;
            grid.className = 'explore-grid' + (isGrid ? '' : ' list-view');

            if (!slice.length) {
                grid.innerHTML = '<div class="state"><p class="state-title">No destinations match</p><p>Try another word, or pick "All" in the categories.</p></div>';
                paginEl.innerHTML = '';
                return;
            }

            grid.innerHTML = slice.map(cardHTML).join('');
            renderPagination(pages);
        }

        function renderPagination(total) {
            if (total <= 1) { paginEl.innerHTML = ''; return; }
            var html = '<button class="page-btn" id="pprev"' + (page === 1 ? ' disabled' : '') + '>&#8592;</button>';
            for (var i = 1; i <= total; i++)
                html += '<button class="page-btn' + (i === page ? ' active' : '') + '" data-p="' + i + '">' + i + '</button>';
            html += '<button class="page-btn" id="pnext"' + (page === total ? ' disabled' : '') + '>&#8594;</button>';
            paginEl.innerHTML = html;

            paginEl.querySelectorAll('[data-p]').forEach(function (b) {
                b.addEventListener('click', function () { page = +b.dataset.p; render(); window.scrollTo({ top: 0, behavior: 'smooth' }); });
            });
            document.getElementById('pprev').addEventListener('click', function () { if (page > 1) { page--; render(); } });
            document.getElementById('pnext').addEventListener('click', function () { if (page < total) { page++; render(); } });
        }

        searchEl.addEventListener('input', function (e) { query = e.target.value.toLowerCase(); page = 1; render(); });
        sortEl.addEventListener('change', function (e) { sort = e.target.value; page = 1; render(); });
        districtEl.addEventListener('change', function () { district = districtEl.value; town = ''; fillTowns(); page = 1; render(); });
        townEl.addEventListener('change', function () { town = townEl.value; page = 1; render(); });
        catBtns.forEach(function (b) {
            b.addEventListener('click', function () {
                catBtns.forEach(function (x) { x.classList.remove('active'); });
                b.classList.add('active');
                cat = b.dataset.cat; page = 1; render();
            });
        });
        gridBtn.addEventListener('click', function () { isGrid = true; gridBtn.classList.add('active'); listBtn.classList.remove('active'); render(); });
        listBtn.addEventListener('click', function () { isGrid = false; listBtn.classList.add('active'); gridBtn.classList.remove('active'); render(); });

        render();
    }

    // ─── DETAILS PAGE ─────────────────────────────────────────
    function initDetailsPage() {
        var id = new URLSearchParams(window.location.search).get('id') || 'hundred-islands';
        var spot = spotsData.find(function (s) { return s.id === id; });

        if (!spot) {
            var nf = document.getElementById('details-loading');
            nf.removeAttribute('aria-busy');
            nf.innerHTML = '<h1 class="state-title">Destination not found</h1>' +
                '<p>There is no spot at this address. Browse every spot on Explore.</p>' +
                '<a href="explore.html">Explore all spots</a>';
            document.title = 'Destination not found | Tara Pangasinan';
            return;
        }

        document.getElementById('details-loading').style.display = 'none';
        document.getElementById('details-content').style.display = 'block';

        document.title = spot.title + ' | Tara Pangasinan';

        // Hero
        document.getElementById('dh-hero').style.backgroundImage = "url('" + spot.image.replace(/ /g, '%20') + "')";
        var badge = document.getElementById('dh-category-badge');
        badge.textContent = spot.category;
        badge.style.background = categoryColor(spot.category);
        document.getElementById('dh-title').textContent = spot.title;
        document.getElementById('dh-location-text').textContent = spot.location + ', Pangasinan · ' + spot.category;
        document.getElementById('bc-spot-name').textContent = spot.title;

        // Breadcrumb follows the hierarchy: Pangasinan › District › Town › Spot
        var bcDistrict = document.getElementById('bc-district');
        bcDistrict.textContent = spot.district.name;
        bcDistrict.href = 'municipalities.html?district=' + spot.district.no;
        var bcTown = document.getElementById('bc-town');
        bcTown.textContent = spot.municipality.name;
        bcTown.href = 'municipality.html?slug=' + encodeURIComponent(spot.municipality.slug);

        // Overview
        document.getElementById('overview-text').innerHTML =
            spot.description.split('\n\n').map(function (p) { return '<p>' + escapeHTML(p) + '</p>'; }).join('');

        // Stats
        var statsEl = document.getElementById('stats-grid');
        if (spot.stats) {
            statsEl.innerHTML = spot.stats.map(function (s) {
                return '<div class="stat-box"><span class="stat-label">' + s.label + '</span><span class="stat-value">' + s.value + '</span></div>';
            }).join('');
        }

        // Activities
        var actEl = document.getElementById('activities-grid');
        if (spot.activities) {
            actEl.innerHTML = spot.activities.map(function (act) {
                return '<div class="activity-card"><div class="activity-icon">' +
                    '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">' +
                    '<path d="M12 2L2 7l10 5 10-5-10-5z"/><path d="M2 17l10 5 10-5"/><path d="M2 12l10 5 10-5"/></svg>' +
                    '</div><div class="activity-info"><h3>' + escapeHTML(act) + '</h3><p>Popular experience</p></div></div>';
            }).join('');
        }

        // Gallery with lightbox
        var galleryEl = document.getElementById('gallery-grid');
        if (spot.gallery && spot.gallery.length) {
            var imgs = spot.gallery;
            var SHOW = Math.min(5, imgs.length);
            var extra = imgs.length - SHOW;

            galleryEl.innerHTML = imgs.slice(0, SHOW).map(function (img, i) {
                var isLast = i === SHOW - 1 && extra > 0;
                return '<div class="gallery-item" onclick="openLightbox(' + i + ')">' +
                    '<div class="gallery-img" style="background-image:url(\'' + img + '\')"></div>' +
                    '<div class="gallery-hover">' +
                    '<svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" style="filter:drop-shadow(0 1px 4px rgba(0,0,0,0.5))">' +
                    '<polyline points="15 3 21 3 21 9"/><polyline points="9 21 3 21 3 15"/>' +
                    '<line x1="21" y1="3" x2="14" y2="10"/><line x1="3" y1="21" x2="10" y2="14"/></svg>' +
                    '</div>' +
                    (isLast
                        ? '<div class="gallery-more-overlay"><span class="gallery-more-count">+' + extra + '</span>' +
                        '<span class="gallery-more-label">more photos</span></div>'
                        : '') +
                    '</div>';
            }).join('');

            // "See all photos" row below grid
            var footer = document.createElement('div');
            footer.className = 'gallery-footer';
            footer.innerHTML =
                '<span class="gallery-photo-count">' + imgs.length + ' photos</span>' +
                '<button class="gallery-see-all" onclick="openLightbox(0)">' +
                '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" style="flex-shrink:0">' +
                '<rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5"/>' +
                '<polyline points="21 15 16 10 5 21"/></svg>' +
                'See all photos</button>';
            galleryEl.parentNode.insertBefore(footer, galleryEl.nextSibling);

            if (!document.getElementById('gallery-lightbox')) {
                var lb = document.createElement('div');
                lb.id = 'gallery-lightbox';
                lb.innerHTML =
                    '<div class="lightbox-overlay" id="lb-overlay">' +
                    '<div class="lb-header">' +
                    '<span class="lb-counter" id="lb-counter">1 / ' + imgs.length + '</span>' +
                    '<button class="lightbox-close" onclick="closeLightbox()" aria-label="Close">' +
                    '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5">' +
                    '<line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg></button>' +
                    '</div>' +
                    '<button class="lightbox-prev" id="lb-prev" aria-label="Previous">&#8249;</button>' +
                    '<img class="lightbox-img" id="lightbox-img" src="" alt="Gallery photo">' +
                    '<button class="lightbox-next" id="lb-next" aria-label="Next">&#8250;</button>' +
                    '<div class="lb-thumbs" id="lb-thumbs">' +
                    imgs.map(function (img, i) {
                        return '<button class="lb-thumb" data-idx="' + i + '" style="background-image:url(\'' + img + '\')" onclick="jumpLightbox(' + i + ')"></button>';
                    }).join('') +
                    '</div>' +
                    '</div>';
                document.body.appendChild(lb);
                document.getElementById('lb-overlay').addEventListener('click', function (e) {
                    if (e.target === this) closeLightbox();
                });
            }

            var lbIdx = 0;

            function syncLb(idx) {
                document.getElementById('lightbox-img').src = imgs[idx];
                document.getElementById('lb-counter').textContent = (idx + 1) + ' / ' + imgs.length;
                document.querySelectorAll('.lb-thumb').forEach(function (t, i) {
                    t.classList.toggle('active', i === idx);
                });
                var active = document.querySelector('.lb-thumb.active');
                if (active) active.scrollIntoView({ block: 'nearest', inline: 'center', behavior: 'smooth' });
            }

            window.openLightbox = function (idx) {
                lbIdx = idx;
                syncLb(lbIdx);
                document.getElementById('gallery-lightbox').style.display = 'block';
                document.body.style.overflow = 'hidden';
            };
            window.closeLightbox = function () {
                document.getElementById('gallery-lightbox').style.display = 'none';
                document.body.style.overflow = '';
            };
            window.jumpLightbox = function (idx) {
                lbIdx = idx;
                syncLb(lbIdx);
            };
            document.getElementById('lb-prev').onclick = function () {
                lbIdx = (lbIdx - 1 + imgs.length) % imgs.length;
                syncLb(lbIdx);
            };
            document.getElementById('lb-next').onclick = function () {
                lbIdx = (lbIdx + 1) % imgs.length;
                syncLb(lbIdx);
            };
            document.addEventListener('keydown', function (e) {
                var lb2 = document.getElementById('gallery-lightbox');
                if (!lb2 || lb2.style.display !== 'block') return;
                if (e.key === 'Escape') closeLightbox();
                if (e.key === 'ArrowLeft') { lbIdx = (lbIdx - 1 + imgs.length) % imgs.length; syncLb(lbIdx); }
                if (e.key === 'ArrowRight') { lbIdx = (lbIdx + 1) % imgs.length; syncLb(lbIdx); }
            });
        }

        // Map
        // A missing map must never stop the rest of the page (Nearby, reviews)
        if (spot.lat && spot.lng && window.TaraMaps && TaraMaps.available('details-map')) {
            var dMap = L.map('details-map', { scrollWheelZoom: false })
                .setView([spot.lat, spot.lng], 13);
            TaraMaps.addTiles(dMap);
            L.marker([spot.lat, spot.lng]).addTo(dMap)
                .bindPopup('<strong>' + spot.title + '</strong><br>' + spot.location + ', Pangasinan<br>' +
                    '<a href="details.html?id=' + spot.id + '" class="popup-link">View Details →</a>')
                .openPopup();
            document.getElementById('map-caption').innerHTML = uiIcon('pin') + ' ' + escapeHTML(spot.location + ', Pangasinan, Philippines');
            var dirBtn = document.getElementById('directions-btn');
            if (dirBtn) dirBtn.href = 'https://www.google.com/maps?q=' + spot.lat + ',' + spot.lng;
        }

        // Tips
        var tipsEl = document.getElementById('tips-list');
        if (spot.tips) {
            tipsEl.innerHTML = spot.tips.map(function (t) { return '<li>' + t + '</li>'; }).join('');
        }

        // Sidebar info
        setText('sidebar-hours', spot.hours || 'Contact for hours');
        setText('sidebar-entrance', spot.entrance || 'Not listed');
        setText('sidebar-contact', spot.contact || 'N/A');
        setText('sidebar-address', spot.location + ', Pangasinan, Philippines');
        if (spot.website) {
            var ws = document.getElementById('sidebar-website');
            ws.textContent = spot.website;
            ws.href = 'https://' + spot.website;
        }

        // Rating (computed by the database view; 0 reviews → "No reviews yet")
        setRatingSummary(spot.rating, spot.reviews);

        // Nearby: real distances from the stored procedure sp_nearby_spots
        var nearbyEl = document.getElementById('nearby-list');
        nearbyEl.innerHTML = '<li class="nearby-note">Finding spots nearby…</li>';
        Api.get('spots/nearby.php', { id: spot.id, km: 50 })
            .then(function (near) {
                if (!near.length) {
                    nearbyEl.innerHTML = '<li class="nearby-note">No other spots within 50 km yet.</li>';
                    return;
                }
                nearbyEl.innerHTML = near.slice(0, 4).map(function (s) {
                    return '<li>' +
                        '<div class="nearby-img" style="background-image:url(\'' + s.image.replace(/ /g, '%20') + '\');"></div>' +
                        '<div class="nearby-info"><h4>' + escapeHTML(s.title) + '</h4><span>' + escapeHTML(s.location) + ' · ' + s.distance_km.toFixed(1) + ' km</span></div>' +
                        '<a href="details.html?id=' + s.id + '" class="nearby-go" aria-label="View ' + escapeHTML(s.title) + '">' +
                        '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">' +
                        '<line x1="5" y1="12" x2="19" y2="12"/><polyline points="12 5 19 12 12 19"/></svg></a></li>';
                }).join('');
            })
            .catch(function () {
                nearbyEl.innerHTML = '<li class="nearby-note">Could not load nearby spots.</li>';
            });

        // More in {town}: same municipality first, then the same district, then the rest
        var likeEl = document.getElementById('you-might-like-grid');
        document.getElementById('you-might-like-title').textContent = 'More in ' + spot.municipality.name + ' and nearby';
        var rank = function (s) {
            return s.municipality.slug === spot.municipality.slug ? 0 : (s.district.no === spot.district.no ? 1 : 2);
        };
        var likeSpots = spotsData.filter(function (s) { return s.id !== spot.id; })
            .sort(function (a, b) { return rank(a) - rank(b); })
            .slice(0, 4);
        likeEl.innerHTML = likeSpots.map(cardHTML).join('');

        // ── Reviews ──────────────────────────────────────────────
        var reviewsState = { offset: 0, limit: 10, total: 0, ratingFilter: 0 };

        function renderReviewCard(r) {


            // Tiny avatar from initials (no external service)
            var initials = r.user_name.split(' ').map(function (p) { return p.charAt(0); }).join('').slice(0, 2).toUpperCase();

            // Owner controls — only show on reviews authored by current user
            var ownerControls = r.is_owner
                ? '<div class="review-owner-controls">' +
                '<button type="button" class="btn-chip" onclick="startEditReview(' + r.id + ', ' + r.rating + ', this)" data-review-id="' + r.id + '"><svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M12 20h9"/><path d="M16.5 3.5a2.121 2.121 0 0 1 3 3L7 19l-4 1 1-4L16.5 3.5z"/></svg> Edit</button>' +
                '<button type="button" class="btn-chip btn-chip-danger" onclick="deleteReview(' + r.id + ')"><svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/></svg> Delete</button>' +
                '</div>'
                : '';

            var photoHTML = r.photo_url
                ? '<div class="review-photo"><img src="' + r.photo_url + '" alt="Review Photo" loading="lazy" onerror="this.onerror=null;this.src=\'assets/icons/image-fallback.svg\';"></div>'
                : '';

            return '<div class="review-card" id="review-' + r.id + '">' +
                '<div class="reviewer-info">' +
                '<div class="avatar" aria-hidden="true">' + escapeHTML(initials) + '</div>' +
                '<div><strong>' + escapeHTML(r.user_name) + '</strong><span class="date">' + escapeHTML(r.date_label) + '</span></div>' +
                ownerControls +
                '</div>' +
                '<div class="review-stars">' + starsHTML(r.rating, 14) + '</div>' +
                '<p class="review-body-text">' + escapeHTML(r.body) + '</p>' +
                photoHTML +
                '</div>';
        }



        function loadReviews(append) {
            var url = 'reviews/list.php?spot_id=' + encodeURIComponent(spot.id) +
                '&limit=' + reviewsState.limit + '&offset=' + reviewsState.offset;
            if (reviewsState.ratingFilter > 0) {
                url += '&rating=' + reviewsState.ratingFilter;
            }
            document.getElementById('review-cards-container').innerHTML = '<div class="state state-compact" aria-busy="true"><span class="spinner" aria-hidden="true"></span><p>Loading reviews…</p></div>';

            Api.get(url)
                .then(function (data) {
                    var container = document.getElementById('review-cards-container');
                    var html = data.reviews.map(renderReviewCard).join('');

                    if (append) {
                        container.insertAdjacentHTML('beforeend', html);
                    } else if (data.reviews.length === 0) {
                        container.innerHTML = '<div class="state state-compact"><p class="state-title">No reviews yet</p><p>Visited this spot? Your review will be the first.</p></div>';
                    } else {
                        container.innerHTML = html;
                    }

                    reviewsState.total = data.total;
                    reviewsState.offset += data.reviews.length;
                    document.getElementById('load-more-wrapper').style.display = data.has_more ? 'block' : 'none';
                })
                .catch(function (err) {
                    console.error('Failed to load reviews:', err);
                    document.getElementById('review-cards-container').innerHTML =
                        '<div class="state state-error state-compact" role="alert"><p class="state-title">Could not load reviews</p><p>Check your connection, then reload the page.</p></div>';
                });
        }

        function setupReviewForm() {
            var session = localStorage.getItem('tara_session');
            if (session) {
                var formCard = document.getElementById('review-form-card');
                formCard.style.display = 'block';
                // Arriving from Profile → "Leave a Review": bring the form into view.
                if (location.hash === '#review-form-card') {
                    formCard.scrollIntoView({ block: 'center' });
                    var body = document.getElementById('review-body');
                    if (body) body.focus({ preventScroll: true });
                }
            } else {
                document.getElementById('review-login-prompt').style.display = 'block';
                return;
            }

            // Rating picker (click or arrow keys)
            var picker = document.getElementById('rating-picker');
            var hidden = document.getElementById('review-rating');
            wireRatingPicker(picker, hidden);

            // Submit
            document.getElementById('review-form').addEventListener('submit', function (e) {
                e.preventDefault();
                var msgEl = document.getElementById('review-form-msg');
                var btn = e.target.querySelector('button[type="submit"]');
                var payload = new FormData();
                payload.append('spot_id', spot.id);
                payload.append('rating', parseInt(hidden.value, 10));
                payload.append('body', document.getElementById('review-body').value.trim());

                var fileInput = document.getElementById('review-photo');
                if (fileInput && fileInput.files.length > 0) {
                    payload.append('photo', fileInput.files[0]);
                }

                btn.disabled = true;
                msgEl.textContent = 'Posting…';
                msgEl.className = 'review-form-msg';

                Api.post('reviews/create.php', payload)
                    .then(function (data) {
                        msgEl.innerHTML = uiIcon('check') + ' Review posted!';
                        msgEl.className = 'review-form-msg is-success';
                        document.getElementById('review-body').value = '';
                        clearReviewPhoto('review-photo', 'review-photo-preview');

                        // Update visible rating + count without full reload
                        setRatingSummary(data.new_rating, data.reviews_count);

                        // Hide form (user already reviewed; one-per-user rule)
                        setTimeout(function () {
                            document.getElementById('review-form-card').style.display = 'none';
                        }, 1500);

                        // Refresh the reviews list with the new review at top
                        // Refresh the reviews list with the new review at top
                        reviewsState.offset = 0;
                        loadReviews(false);
                    })
                    .catch(function (err) {
                        btn.disabled = false;
                        msgEl.textContent = err.message;
                        msgEl.className = 'review-form-msg is-error';
                        showToast('Failed to post review: ' + err.message, 'error');
                    });
            });

            // Drag and Drop Upload UI
            wirePhotoDrop(document.querySelector('label[for="review-photo"]').parentNode, document.getElementById('review-photo'));
        }

        // ── Edit review (in-place) ───────────────────────────────
        window.startEditReview = function (reviewId, currentRating, btnEl) {
            var card = document.getElementById('review-' + reviewId);
            if (!card || card.dataset.editing === '1') return;
            card.dataset.editing = '1';

            var bodyEl = card.querySelector('.review-body-text');
            var currentBody = bodyEl.textContent;

            var photoEl = card.querySelector('img[alt="Review Photo"]');
            var hasPhoto = photoEl ? true : false;
            if (photoEl) photoEl.parentNode.style.display = 'none';

            var controlsEl = card.querySelector('.review-owner-controls');
            if (controlsEl) controlsEl.style.display = 'none';

            // Replace body with editable controls; preserve original for cancel
            var editorHTML =
                '<div class="review-edit-form">' +
                '<div class="rating-picker rating-picker-sm" id="edit-rating-picker-' + reviewId + '" aria-label="Your rating">' +
                [1, 2, 3, 4, 5].map(function (n) { return '<span data-val="' + n + '">' + uiIcon('star') + '</span>'; }).join('') +
                '</div>' +
                '<input type="hidden" id="edit-rating-' + reviewId + '" value="' + currentRating + '">' +
                '<label for="edit-body-' + reviewId + '" class="sr-only">Your review</label>' +
                '<textarea id="edit-body-' + reviewId + '" class="form-control" rows="3" minlength="10" maxlength="1000">' + escapeHTML(currentBody) + '</textarea>' +

                '<div class="photo-drop photo-drop-sm">' +
                '<label for="edit-photo-' + reviewId + '" class="photo-drop-label">' +
                '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect x="3" y="3" width="18" height="18" rx="2" ry="2"/><circle cx="8.5" cy="8.5" r="1.5"/><polyline points="21 15 16 10 5 21"/></svg>' +
                (hasPhoto ? 'Replace Photo' : 'Add Photo') +
                '</label>' +
                '<input type="file" id="edit-photo-' + reviewId + '" class="sr-only" accept="image/jpeg, image/png, image/webp" onchange="previewReviewPhoto(event, \'edit-photo-preview-' + reviewId + '\')">' +
                (hasPhoto ? '<div class="remove-photo-option"><input type="checkbox" id="remove-photo-' + reviewId + '"> <label for="remove-photo-' + reviewId + '">Remove existing photo</label></div>' : '') +
                '<div id="edit-photo-preview-' + reviewId + '" class="photo-preview" style="display:none;">' +
                '<img src="" alt="Selected photo preview">' +
                '<button type="button" class="link-danger" onclick="clearReviewPhoto(\'edit-photo-' + reviewId + '\', \'edit-photo-preview-' + reviewId + '\')">Cancel new photo</button>' +
                '</div>' +
                '</div>' +

                '<div class="review-edit-actions">' +
                '<button type="button" class="btn-primary btn-sm" onclick="submitEditReview(' + reviewId + ')">Save</button>' +
                '<button type="button" class="btn-outline btn-sm" onclick="cancelEditReview(' + reviewId + ')" data-original-body="' + encodeURIComponent(currentBody) + '" data-original-rating="' + currentRating + '">Cancel</button>' +
                '</div>' +
                '</div>';

            bodyEl.style.display = 'none';
            bodyEl.insertAdjacentHTML('afterend', editorHTML);

            // Wire up the star picker and the photo drop zone
            wireRatingPicker(document.getElementById('edit-rating-picker-' + reviewId), document.getElementById('edit-rating-' + reviewId));
            wirePhotoDrop(document.querySelector('label[for="edit-photo-' + reviewId + '"]').parentNode, document.getElementById('edit-photo-' + reviewId));
        };

        window.cancelEditReview = function (reviewId) {
            var card = document.getElementById('review-' + reviewId);
            if (!card) return;
            var editor = card.querySelector('.review-edit-form');
            if (editor) editor.remove();
            var bodyEl = card.querySelector('.review-body-text');
            if (bodyEl) bodyEl.style.display = '';
            var photoEl = card.querySelector('img[alt="Review Photo"]');
            if (photoEl) photoEl.parentNode.style.display = '';

            var controlsEl = card.querySelector('.review-owner-controls');
            if (controlsEl) controlsEl.style.display = 'flex';

            card.dataset.editing = '';
        };

        window.submitEditReview = function (reviewId) {
            var newRating = parseInt(document.getElementById('edit-rating-' + reviewId).value, 10);
            var newBody = document.getElementById('edit-body-' + reviewId).value.trim();

            if (newBody.length < 10) {
                showToast('Review must be at least 10 characters.', 'error');
                return;
            }

            var payload = new FormData();
            payload.append('review_id', reviewId);
            payload.append('rating', newRating);
            payload.append('body', newBody);

            var removePhoto = document.getElementById('remove-photo-' + reviewId);
            if (removePhoto && removePhoto.checked) {
                payload.append('remove_photo', '1');
            }

            var fileInput = document.getElementById('edit-photo-' + reviewId);
            if (fileInput && fileInput.files.length > 0) {
                payload.append('photo', fileInput.files[0]);
            }

            Api.post('reviews/update.php', payload)
                .then(function (data) {
                    // Update the sidebar rating in case the average changed
                    setRatingSummary(data.new_rating, data.reviews_count);

                    // Refresh the list to reflect the edit
                    reviewsState.offset = 0;
                    loadReviews(false);
                })
                .catch(function (err) {
                    showToast('Could not save: ' + err.message, 'error');
                });
        };

        // ── Delete review ────────────────────────────────────────
        window.deleteReview = function (reviewId) {
            if (!confirm('Delete this review? This cannot be undone.')) return;

            Api.post('reviews/delete.php', { review_id: reviewId })
                .then(function (data) {
                    // Update sidebar (deletion changes the average)
                    setRatingSummary(data.new_rating, data.reviews_count);

                    // Show the review form again — user no longer has a review on this spot
                    var formCard = document.getElementById('review-form-card');
                    if (formCard) formCard.style.display = localStorage.getItem('tara_session') ? 'block' : 'none';

                    // Refresh list
                    reviewsState.offset = 0;
                    loadReviews(false);
                })
                .catch(function (err) {
                    showToast('Could not delete: ' + err.message, 'error');
                });
        };

        // Load more button
        var loadMoreBtn = document.getElementById('btn-load-more-reviews');
        if (loadMoreBtn) {
            loadMoreBtn.addEventListener('click', function () {
                loadReviews(true);
            });
        }

        // Review Filtering
        var filterBtns = document.querySelectorAll('.filter-btn');
        filterBtns.forEach(function (btn) {
            btn.addEventListener('click', function () {
                filterBtns.forEach(function (b) {
                    b.classList.remove('active');
                    b.setAttribute('aria-pressed', 'false');
                });
                btn.classList.add('active');
                btn.setAttribute('aria-pressed', 'true');

                reviewsState.ratingFilter = parseInt(btn.dataset.rating, 10);
                reviewsState.offset = 0;
                loadReviews(false);
            });
        });

        // Kick off
        loadReviews(false);
        setupReviewForm();
    }

    function setText(id, val) {
        var el = document.getElementById(id);
        if (el) el.textContent = val;
    }

    // Details page rating block: average + count, or "No reviews yet".
    function setRatingSummary(rating, count) {
        var stars = document.getElementById('review-stars-row');
        if (!count) {
            setText('sidebar-rating', '–');
            setText('sidebar-reviews', 'No reviews yet');
            if (stars) stars.innerHTML = '';
            return;
        }
        setText('sidebar-rating', Number(rating).toFixed(1));
        setText('sidebar-reviews', '(' + count + (count === 1 ? ' review)' : ' reviews)'));
        if (stars) stars.innerHTML = starsHTML(rating, 16);
    }

});

// Global Photo Preview Helpers
window.previewReviewPhoto = function (event, previewContainerId) {
    var file = event.target.files[0];
    var container = document.getElementById(previewContainerId);
    if (!container) return;

    if (file) {
        var reader = new FileReader();
        reader.onload = function (e) {
            container.querySelector('img').src = e.target.result;
            container.style.display = 'block';
        };
        reader.readAsDataURL(file);
    } else {
        container.style.display = 'none';
    }
};

window.clearReviewPhoto = function (inputId, previewContainerId) {
    var input = document.getElementById(inputId);
    var container = document.getElementById(previewContainerId);
    if (input) input.value = '';
    if (container) {
        container.querySelector('img').src = '';
        container.style.display = 'none';
    }
};
