-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Catalog additions (2026-12-18)
-- Hand-written, unlike 03_seed_catalog.sql (which is generated from data/spots.json).
--
-- 19 items picked from docs/DBA/data/content_candidates.csv (verification =
-- page-text), about three per district, so every district has tourist spots,
-- delicacies or festivals: 11 spots, 3 delicacies, 5 festivals.
--
-- Rules followed (CLAUDE.md §3, handoff §5.2):
--   * Facts come from the source page named above each row; descriptions are
--     paraphrased, never copied. Nothing is invented: hours, fees, phone
--     numbers and coordinates stay NULL unless a source gives them.
--   * Photos are free-licensed Wikimedia Commons files in assets/images/added/,
--     credited in CREDITS.md and js/credits.js. Where no free photo of the item
--     itself exists, a close stand-in is used and CREDITS.md says so (e.g. lemang
--     for binungey, the same bamboo-tube rice dish).
-- Runs after 03_seed_catalog.sql (needs its activities) and before the views.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ─── Tourist spots ───────────────────────────────────────────────────────────
INSERT INTO tourist_spots
    (municipality_id, category_id, slug, name, spot_type, short_desc, description, image,
     lat, lng, address_line, year_established)
VALUES
    -- 1st District · https://en.wikipedia.org/wiki/Agno,_Pangasinan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'agno'), (SELECT category_id FROM categories WHERE name = 'Nature'),
     'umbrella-rocks', 'Umbrella Rocks', 'Coastal rock formations',
     'Rock formations on the coast of Barangay Sabangan, one of Agno''s natural attractions.',
     'The Umbrella Rocks are rock formations in Barangay Sabangan, Agno. The town lists them among its natural attractions, together with the Mabini River and its beaches, of which Agno Beach is the longest and best known.',
     'assets/images/added/umbrella-rocks.jpg', NULL, NULL, 'Sabangan, Agno', NULL),

    -- 2nd District · https://en.wikipedia.org/wiki/Manleluag_Spring_Protected_Landscape
    ((SELECT municipality_id FROM municipalities WHERE slug = 'mangatarem'), (SELECT category_id FROM categories WHERE name = 'Nature'),
     'manleluag-hot-spring', 'Manleluag Hot Spring Protected Landscape', 'Protected landscape, hot springs',
     'A protected area around natural hot springs near Mangatarem''s southern boundary.',
     'The Manleluag Spring Protected Landscape surrounds natural hot springs in Barangay Malabobo, near the southern boundary of Mangatarem. It is one of the 34 protected landscapes of the Philippines.',
     'assets/images/added/manleluag-hot-spring.jpg', 15.703056, 120.282500, 'Malabobo, Mangatarem', NULL),

    -- 2nd District · https://en.wikipedia.org/wiki/Binmaley
    ((SELECT municipality_id FROM municipalities WHERE slug = 'binmaley'), (SELECT category_id FROM categories WHERE name = 'Religious'),
     'binmaley-church', 'Binmaley Church', 'Parish church',
     'A neoclassical church in the town center whose history goes back to the 17th century.',
     'Binmaley Church stands in the town center and, with the Municipal Hall, is one of the historical structures that show how Binmaley developed. The neoclassical church traces its history to the 17th century.',
     'assets/images/added/binmaley-church.jpg', NULL, NULL, 'Poblacion, Binmaley', NULL),

    -- 2nd District · https://en.wikipedia.org/wiki/Lingayen
    ((SELECT municipality_id FROM municipalities WHERE slug = 'lingayen'), (SELECT category_id FROM categories WHERE name = 'Historical'),
     'urduja-house', 'Urduja House', 'Historic residence',
     'Also called the Princess Urduja Palace, on the Capitol Grounds in Lingayen.',
     'Urduja House, also called the Princess Urduja Palace, stands within the Capitol Grounds in Lingayen, near the Provincial Capitol. It is named after the legendary warrior Princess Urduja.',
     'assets/images/added/urduja-house.jpg', NULL, NULL, 'Capitol Grounds, Lingayen', NULL),

    -- 3rd District · https://en.wikipedia.org/wiki/Calasiao_Church
    ((SELECT municipality_id FROM municipalities WHERE slug = 'calasiao'), (SELECT category_id FROM categories WHERE name = 'Religious'),
     'calasiao-church', 'Calasiao Church', 'Baroque church',
     'A Spanish-era Baroque church declared a National Cultural Treasure.',
     'Saints Peter and Paul Parish Church, known as Calasiao Church, is a Baroque church in Poblacion West, Calasiao. The Spanish colonial-era church has been declared a National Cultural Treasure by the National Museum of the Philippines and the National Commission for Culture and the Arts.',
     'assets/images/added/calasiao-church.jpg', NULL, NULL, 'Poblacion West, Calasiao', NULL),  -- the article's coordinates (16.036, 120.2125) fall near Lingayen, about 15 km west of Calasiao: left out

    -- 4th District · https://en.wikipedia.org/wiki/Dagupan_Cathedral
    ((SELECT municipality_id FROM municipalities WHERE slug = 'dagupan-city'), (SELECT category_id FROM categories WHERE name = 'Religious'),
     'dagupan-cathedral', 'Dagupan Cathedral', 'Cathedral',
     'The Metropolitan Cathedral of St. John the Evangelist on Burgos Street.',
     'The Metropolitan Cathedral Parish of St. John the Evangelist, commonly called Dagupan Cathedral, stands along Burgos Street in Dagupan. It is the cathedral of the Roman Catholic Archdiocese of Lingayen-Dagupan.',
     'assets/images/added/dagupan-cathedral.jpg', 16.042251, 120.334412, 'Burgos Street, Dagupan City', NULL),

    -- 4th District · https://en.wikipedia.org/wiki/Dagupan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'dagupan-city'), (SELECT category_id FROM categories WHERE name = 'Beach'),
     'tondaligan-beach', 'Tondaligan Beach', 'Urban beach park',
     'An urban beach park in Bonuan, next to the MacArthur Landing Park.',
     'Tondaligan Beach is an urban beach park in Bonuan with a baywalk and other amenities. The MacArthur Landing Park stands by its shore, beside the Filipino-Japanese Peace Park, and the Tondaligan Food Hub serves native dishes in the open air by the beach.',
     'assets/images/added/tondaligan-beach.jpg', NULL, NULL, 'Bonuan, Dagupan City', NULL),

    -- 5th District · https://en.wikipedia.org/wiki/Alcala,_Pangasinan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'alcala'), (SELECT category_id FROM categories WHERE name = 'Religious'),
     'alcala-holy-cross-church', 'Holy Cross Parish Church', 'Parish church',
     'Alcala''s parish church; the parish was created by a Spanish royal decree in 1881.',
     'The Holy Cross Parish of Alcala was created by a Spanish royal decree of January 4, 1881, and taken over by the Dominicans the same year. The church has been rebuilt after damage over the years, including the 1967 and 1968 Casiguran earthquakes. Its feast days are May 3 and September 14.',
     'assets/images/added/alcala-holy-cross-church.jpg', NULL, NULL, 'Poblacion, Alcala', 1881),

    -- 5th District · https://en.wikipedia.org/wiki/Villasis
    ((SELECT municipality_id FROM municipalities WHERE slug = 'villasis'), (SELECT category_id FROM categories WHERE name = 'Religious'),
     'villasis-saint-anthony-church', 'Saint Anthony the Abbot Parish Church', 'Heritage church',
     'A heritage church built in 1763 for the town''s patron saint.',
     'The heritage Saint Anthony the Abbot Parish Church in Villasis was built in 1763 and belongs to the Roman Catholic Diocese of Urdaneta. The town holds its yearly fiesta in honor of its patron, Saint Anthony the Abbot (San Antonio de Abad).',
     'assets/images/added/villasis-saint-anthony-church.jpg', NULL, NULL, 'Poblacion, Villasis', 1763),

    -- 6th District · https://en.wikipedia.org/wiki/San_Roque_Dam_(Philippines)
    ((SELECT municipality_id FROM municipalities WHERE slug = 'san-manuel'), (SELECT category_id FROM categories WHERE name = 'Nature'),
     'san-roque-dam', 'San Roque Dam', 'Embankment dam',
     'The largest dam in the Philippines, on the Agno River.',
     'The San Roque Dam is a 200-meter-tall, 1.2-kilometer-long embankment dam on the Agno River, run under the San Roque Multipurpose Project. It is the largest dam in the Philippines and spans the municipalities of San Manuel and San Nicolas.',
     'assets/images/added/san-roque-dam.jpg', 16.145701, 120.683784, 'San Manuel and San Nicolas', NULL),

    -- 6th District · https://en.wikipedia.org/wiki/Balungao
    ((SELECT municipality_id FROM municipalities WHERE slug = 'balungao'), (SELECT category_id FROM categories WHERE name = 'Nature'),
     'mount-balungao', 'Mount Balungao', 'Extinct volcano',
     'An extinct volcano 382 meters above sea level, with an adventure park at its foot.',
     'Mount Balungao is an extinct volcano, 382 meters above sea level, which PHIVOLCS lists as inactive. At its foot is the Balungao Hilltop Adventure, opened by the municipal government in 2011, with a 600-meter zip-line, ATV rides, and hot and cold spring pools.',
     'assets/images/added/mount-balungao.jpg', 15.862472, 120.682694, 'Balungao', NULL);

-- Each spot's gallery starts with its card photo (verify.sql: every spot has an image)
INSERT INTO spot_images (spot_id, image_url, sort_order)
SELECT spot_id, image, 0 FROM tourist_spots
WHERE slug IN ('umbrella-rocks', 'manleluag-hot-spring', 'binmaley-church', 'urduja-house', 'calasiao-church',
               'dagupan-cathedral', 'tondaligan-beach', 'alcala-holy-cross-church', 'villasis-saint-anthony-church',
               'san-roque-dam', 'mount-balungao');

-- Things to do, using the existing activity list only
INSERT INTO spot_activities (spot_id, activity_id)
SELECT s.spot_id, a.activity_id
FROM (
    SELECT 'umbrella-rocks' AS slug, 'Sightseeing' AS act UNION ALL SELECT 'umbrella-rocks', 'Photography'
    UNION ALL SELECT 'manleluag-hot-spring', 'Sightseeing' UNION ALL SELECT 'manleluag-hot-spring', 'Photography'
    UNION ALL SELECT 'binmaley-church', 'Church Visit' UNION ALL SELECT 'binmaley-church', 'Architecture Tour'
    UNION ALL SELECT 'urduja-house', 'History Tour' UNION ALL SELECT 'urduja-house', 'Photography'
    UNION ALL SELECT 'calasiao-church', 'Church Visit' UNION ALL SELECT 'calasiao-church', 'Architecture Tour'
    UNION ALL SELECT 'dagupan-cathedral', 'Church Visit' UNION ALL SELECT 'dagupan-cathedral', 'Attending Mass'
    UNION ALL SELECT 'tondaligan-beach', 'Swimming' UNION ALL SELECT 'tondaligan-beach', 'Beach Walking'
    UNION ALL SELECT 'tondaligan-beach', 'Street Food Dining'
    UNION ALL SELECT 'alcala-holy-cross-church', 'Church Visit'
    UNION ALL SELECT 'villasis-saint-anthony-church', 'Church Visit' UNION ALL SELECT 'villasis-saint-anthony-church', 'Architecture Tour'
    UNION ALL SELECT 'san-roque-dam', 'Sightseeing'
    UNION ALL SELECT 'mount-balungao', 'Hiking' UNION ALL SELECT 'mount-balungao', 'Zipline'
    UNION ALL SELECT 'mount-balungao', 'Swimming'
) x
JOIN tourist_spots s ON s.slug = x.slug
JOIN activities a ON a.name = x.act;

-- ─── Delicacies ──────────────────────────────────────────────────────────────
INSERT INTO delicacies (municipality_id, slug, name, delicacy_type, short_desc, description, image, price_note, where_to_buy) VALUES
    -- 1st District · https://en.wikipedia.org/wiki/Bolinao
    ((SELECT municipality_id FROM municipalities WHERE slug = 'bolinao'), 'binungey', 'Binungey', 'Rice delicacy',
     'Glutinous rice cooked with coconut milk inside a hollow bamboo tube.',
     'Binungey is Bolinao''s rice delicacy: glutinous rice cooked with coconut milk inside a hollow bamboo tube.',
     'assets/images/added/binungey.jpg', NULL, NULL),
    -- 4th District · https://en.wikipedia.org/wiki/Mangaldan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'mangaldan'), 'mangaldan-pindang', 'Mangaldan Pindang', 'Cured meat',
     'Carabeef tapa, Mangaldan''s One Town One Product.',
     'Pindang is a Filipino-style dried carabeef (carabao meat) tapa and Mangaldan''s One Town One Product (OTOP). The town celebrates it every year with the Pindang Festival.',
     'assets/images/added/mangaldan-pindang.jpg', NULL, NULL),
    -- 6th District · https://en.wikipedia.org/wiki/Asingan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'asingan'), 'kankanen', 'Kankanen', 'Rice cake',
     'Rice cakes made from glutinous rice, the star of Asingan''s Kankanen Festival.',
     'Kankanen are rice cakes made from glutinous rice. Asingan celebrates them every year with the Kankanen Festival, where the town''s barangays serve them on bilao (round woven trays).',
     'assets/images/added/kankanen.jpg', NULL, NULL);

-- ─── Festivals ───────────────────────────────────────────────────────────────
INSERT INTO festivals (municipality_id, featured_delicacy_id, slug, name, short_desc, description, image, month_start, month_end, fixed_day, schedule_note) VALUES
    -- 1st District · https://en.wikipedia.org/wiki/Alaminos,_Pangasinan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'alaminos-city'), NULL,
     'galila-hundred-islands-festival', 'Galila Hundred Islands Festival',
     'Alaminos City''s yearly festival from March 16 to 21, with the 100 Islands Adventure Race.',
     'The Galila Hundred Islands Festival is held in Alaminos City every year from March 16 to 21. Galila means "come" in the local language, and the festival includes the 100 Islands Adventure Race.',
     'assets/images/added/galila-hundred-islands-festival.jpg', 3, NULL, 16, 'March 16 to 21'),
    -- 3rd District · https://en.wikipedia.org/wiki/Bayambang
    ((SELECT municipality_id FROM municipalities WHERE slug = 'bayambang'), NULL,
     'malangsi-fishtival', 'Malangsi Fishtival',
     'Bayambang''s fish festival in the first week of April, with grilling in the streets.',
     'Bayambang celebrates the Malangsi Fishtival during the first week of April; locally it is called "Kalutan tan Gayaga ed Dalan" and includes street grilling. The town also holds the Guinness World Record for the longest barbecue grill, set on April 5, 2014 for its 400th anniversary.',
     'assets/images/added/malangsi-fishtival.jpg', 4, NULL, NULL, 'First week of April'),
    -- 4th District · https://en.wikipedia.org/wiki/Mangaldan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'mangaldan'), (SELECT delicacy_id FROM delicacies WHERE slug = 'mangaldan-pindang'),
     'pindang-festival', 'Pindang Festival',
     'Mangaldan''s festival for its carabeef tapa, held with the town fiesta.',
     'Mangaldan celebrates its annual Pindang Festival together with the town fiesta during the first week of March, honoring pindang, the carabeef tapa that is the town''s One Town One Product.',
     'assets/images/added/pindang-festival.jpg', 3, NULL, NULL, 'First week of March'),
    -- 5th District · https://en.wikipedia.org/wiki/Sison,_Pangasinan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'sison'), NULL,
     'begnas-festival', 'Begnas Festival',
     'Sison''s October thanksgiving festival at the New Public Market.',
     'Sison celebrates the Begnas festival every October at the New Public Market; begnas is a Sagada word for thanksgiving. Foreign residents and indigenous communities, including Kankanaeys, Ibalois and visitors from Baguio, join the yearly event.',
     'assets/images/added/begnas-festival.jpg', 10, NULL, NULL, NULL),
    -- 6th District · https://en.wikipedia.org/wiki/Asingan
    ((SELECT municipality_id FROM municipalities WHERE slug = 'asingan'), (SELECT delicacy_id FROM delicacies WHERE slug = 'kankanen'),
     'kankanen-festival', 'Kankanen Festival',
     'Asingan''s yearly festival of glutinous rice cakes.',
     'Asingan''s annual Kankanen Festival celebrates kankanen, the town''s glutinous rice cakes. At the April 13, 2024 edition, the town''s 21 barangays served 464 bilao (trays) of rice cakes.',
     'assets/images/added/kankanen-festival.jpg', 4, NULL, NULL, 'April (April 13 in 2024)');

INSERT INTO festival_activities (festival_id, activity_id)
SELECT f.festival_id, a.activity_id
FROM (
    -- only what the source describes: street grilling, and rice cakes served to the public
    SELECT 'malangsi-fishtival' AS slug, 'Street Food Dining' AS act
    UNION ALL SELECT 'kankanen-festival', 'Food Tasting'
) x
JOIN festivals f ON f.slug = x.slug
JOIN activities a ON a.name = x.act;
