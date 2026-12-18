/**
 * Map helpers for Home, Map and the spot page. Load right after
 * assets/vendor/leaflet/leaflet.js (before the page scripts).
 *
 * Leaflet itself is served from the project, so it works offline; only the
 * OpenStreetMap tiles need internet. When they can't load, the map box says
 * so instead of looking broken.
 */
var TaraMaps = (function () {
    var TILE_URL = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    var ATTRIBUTION = '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors';
    var NOTE = 'Map tiles need an internet connection. The places on this page still work.';

    function showNote(container) {
        if (!container || container.querySelector('.map-offline-note')) return;
        var note = document.createElement('p');
        note.className = 'map-offline-note';
        note.setAttribute('role', 'status');
        note.textContent = NOTE;
        container.appendChild(note);
    }

    function hideNote(container) {
        var note = container && container.querySelector('.map-offline-note');
        if (note) note.remove();
    }

    // Adds the OpenStreetMap layer; shows the note after failed tiles and
    // removes it again if the connection comes back.
    function addTiles(map) {
        var layer = L.tileLayer(TILE_URL, { attribution: ATTRIBUTION });
        var failed = 0;
        layer.on('tileerror', function () {
            failed += 1;
            if (failed >= 2) showNote(map.getContainer());
        });
        // 'tileload' fires only for tiles that arrived ('load' also fires
        // when every tile failed, so it can't be used here).
        layer.on('tileload', function () { failed = 0; hideNote(map.getContainer()); });
        return layer.addTo(map);
    }

    // False (and a note in the box) if Leaflet did not load at all.
    function available(containerId) {
        if (window.L) return true;
        showNote(document.getElementById(containerId));
        return false;
    }

    return { addTiles: addTiles, available: available };
})();
