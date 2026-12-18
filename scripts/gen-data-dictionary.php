<?php
/**
 * Generates docs/DBA/02-DATA-DICTIONARY.md and docs/DBA/ERD.md from the live
 * database's information_schema, so both always match the schema that
 * actually builds. Column meanings are the COMMENTs in sql/01_schema.sql.
 *
 * Run after scripts/build-db.ps1 (row counts are those of the seeded data):
 *   C:\xampp\php\php.exe scripts\gen-data-dictionary.php
 *
 * Connects as root (read-only queries) on the port from config/database.php.
 * Root password: environment variable TARA_ROOT_PASSWORD (XAMPP default: empty).
 * Exits 1 if any table or column has no comment.
 */

$repo = dirname(__DIR__);
$cfg  = is_file("$repo/config/database.php") ? require "$repo/config/database.php" : [];
$db   = 'tara_pangasinan';
$pdo  = new PDO(
    sprintf('mysql:host=127.0.0.1;port=%d;charset=utf8mb4', (int) ($cfg['port'] ?? 3306)),
    'root', getenv('TARA_ROOT_PASSWORD') ?: '',
    [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]
);

function rows(PDO $pdo, string $sql, array $args = []): array {
    $s = $pdo->prepare($sql);
    $s->execute($args);
    return $s->fetchAll();
}
function md(?string $s): string {          // escape for a Markdown table cell
    return str_replace(['|', "\n"], ['\|', ' '], (string) $s);
}

// ── Read the schema ──────────────────────────────────────────────────────────
$tables = rows($pdo, "SELECT table_name, table_comment FROM information_schema.tables
                      WHERE table_schema = ? AND table_type = 'BASE TABLE' ORDER BY table_name", [$db]);
$cols = [];
foreach (rows($pdo, "SELECT table_name, column_name, column_type, is_nullable, column_default, extra,
                            column_comment, data_type, column_key
                     FROM information_schema.columns WHERE table_schema = ?
                     ORDER BY table_name, ordinal_position", [$db]) as $c) {
    $cols[$c['table_name']][] = $c;
}
$fks = [];      // table => column => [ref_table, ref_column, constraint, on_delete, nullable]
foreach (rows($pdo, "SELECT k.table_name, k.column_name, k.referenced_table_name, k.referenced_column_name,
                            k.constraint_name, r.delete_rule, r.update_rule
                     FROM information_schema.key_column_usage k
                     JOIN information_schema.referential_constraints r
                       ON r.constraint_schema = k.constraint_schema AND r.constraint_name = k.constraint_name
                     WHERE k.table_schema = ? AND k.referenced_table_name IS NOT NULL
                     ORDER BY k.table_name, k.constraint_name", [$db]) as $f) {
    $fks[$f['table_name']][$f['column_name']] = $f;
}
$idx = [];      // table => index => [unique, columns, type]
foreach (rows($pdo, "SELECT table_name, index_name, non_unique, index_type,
                            GROUP_CONCAT(column_name ORDER BY seq_in_index SEPARATOR ', ') AS cols
                     FROM information_schema.statistics WHERE table_schema = ?
                     GROUP BY table_name, index_name, non_unique, index_type
                     ORDER BY table_name, index_name = 'PRIMARY' DESC, index_name", [$db]) as $i) {
    $idx[$i['table_name']][] = $i;
}
$checks = [];
foreach (rows($pdo, "SELECT table_name, constraint_name, check_clause FROM information_schema.check_constraints
                     WHERE constraint_schema = ? ORDER BY table_name, constraint_name", [$db]) as $c) {
    $checks[$c['table_name']][] = $c;
}
$counts = [];
foreach ($tables as $t) {
    $counts[$t['table_name']] = (int) $pdo->query("SELECT COUNT(*) FROM `$db`.`{$t['table_name']}`")->fetchColumn();
}
$views = rows($pdo, "SELECT table_name FROM information_schema.views WHERE table_schema = ? ORDER BY table_name", [$db]);
$routines = rows($pdo, "SELECT routine_name, routine_type, dtd_identifier FROM information_schema.routines
                        WHERE routine_schema = ? ORDER BY routine_type, routine_name", [$db]);
$params = [];
foreach (rows($pdo, "SELECT specific_name, parameter_mode, parameter_name, dtd_identifier
                     FROM information_schema.parameters
                     WHERE specific_schema = ? AND ordinal_position > 0
                     ORDER BY specific_name, ordinal_position", [$db]) as $p) {
    $params[$p['specific_name']][] = trim(($p['parameter_mode'] ? $p['parameter_mode'] . ' ' : '') . $p['parameter_name'] . ' ' . $p['dtd_identifier']);
}
$triggers = rows($pdo, "SELECT trigger_name, event_object_table, action_timing, event_manipulation
                        FROM information_schema.triggers WHERE trigger_schema = ?
                        ORDER BY event_object_table, FIELD(action_timing, 'BEFORE', 'AFTER'),
                                 FIELD(event_manipulation, 'INSERT', 'UPDATE', 'DELETE')", [$db]);

// Completeness: every table and column must be documented.
$missing = [];
foreach ($tables as $t) {
    if ($t['table_comment'] === '') $missing[] = $t['table_name'];
    foreach ($cols[$t['table_name']] as $c) if ($c['column_comment'] === '') $missing[] = "{$t['table_name']}.{$c['column_name']}";
}

// Groups follow sql/01_schema.sql.
$groups = [
    'Geography'           => ['provinces', 'districts', 'municipalities', 'municipality_populations'],
    'Catalog'             => ['categories', 'tourist_spots', 'spot_fees', 'spot_images', 'spot_tips', 'activities',
                              'spot_activities', 'delicacies', 'festivals', 'festival_activities'],
    'Users & engagement'  => ['users', 'reviews', 'saved_spots'],
    'Tours & bookings'    => ['tour_badges', 'tours', 'tour_spots', 'tour_inclusions', 'time_slots', 'addons',
                              'promos', 'bookings', 'booking_addons'],
    'Other'               => ['contact_messages', 'audit_log', 'login_attempts'],
];
$byName = array_column($tables, 'table_comment', 'table_name');
$grouped = array_merge(...array_values($groups));
foreach (array_keys($byName) as $t) if (!in_array($t, $grouped, true)) $groups['Other'][] = $t;

// ── 02-DATA-DICTIONARY.md ────────────────────────────────────────────────────
$o = [];
$o[] = '# 02 — Data Dictionary';
$o[] = '';
$o[] = '> **Generated** by `scripts/gen-data-dictionary.php` from the live database\'s `information_schema`';
$o[] = '> (do not edit by hand). Meanings are the `COMMENT`s in `sql/01_schema.sql`; row counts are the';
$o[] = '> seeded database right after `scripts/build-db.ps1`. Diagram: [ERD.md](ERD.md).';
$o[] = '';
$o[] = sprintf('Database `%s`: **%d tables, %d columns, %d foreign keys, %d CHECK constraints, %d views, %d routines, %d triggers.** Engine InnoDB, character set `utf8mb4`, collation `utf8mb4_unicode_ci` on every table.',
    $db, count($tables), array_sum(array_map('count', $cols)) - array_sum(array_map(fn($v) => count($cols[$v['table_name']] ?? []), $views)),
    array_sum(array_map('count', $fks)), array_sum(array_map('count', $checks)), count($views), count($routines), count($triggers));
$o[] = '';
$o[] = '**Conventions.** Plural snake_case table names; `<entity>_id` integer surrogate keys (`AUTO_INCREMENT`) plus a unique `slug` where the API needs a stable public key; one natural key on purpose (`promos.code`). Constraints are named `fk_<table>_<target>`, `uq_…`, `chk_…`, `idx_…`. Key column: **PK** primary key, **FK** foreign key (target and ON DELETE rule in the meaning), **UQ** member of a unique constraint, **IX** first column of a plain index.';
$o[] = '';
$o[] = '**Data sources.** Districts, the 48 municipalities and the 144 census rows come from the sourced CSVs in [data/](data/README.md) (PSA census figures via PhilAtlas/Wikipedia; area, barangays, income class, ZIP codes). Catalog text (spots, delicacies, festivals, tours) comes from `data/spots.json` and the v1 lookup seeds; users, reviews and bookings are fixed demo data (`sql/05_seed_demo.sql`). Nothing is invented: a figure with no source stays `NULL`.';
$o[] = '';
$o[] = '## Tables';
$o[] = '';
$o[] = '| Group | Table | Rows (seeded) | Purpose |';
$o[] = '|---|---|---:|---|';
foreach ($groups as $g => $ts) foreach ($ts as $t) {
    $o[] = sprintf('| %s | [`%s`](#%s) | %d | %s |', $g, $t, str_replace('_', '_', $t), $counts[$t], md($byName[$t]));
}
foreach ($groups as $g => $ts) {
    $o[] = '';
    $o[] = "## $g";
    foreach ($ts as $t) {
        $o[] = '';
        $o[] = "### $t";
        $o[] = '';
        $o[] = md($byName[$t]) . sprintf(' *(%d %s)*', $counts[$t], $counts[$t] === 1 ? 'row' : 'rows');
        $o[] = '';
        $o[] = '| Column | Type | Null | Key | Default | Meaning |';
        $o[] = '|---|---|---|---|---|---|';
        $uq = []; $ix = [];
        foreach ($idx[$t] ?? [] as $i) {
            $first = explode(', ', $i['cols'])[0];
            if ($i['index_name'] !== 'PRIMARY' && !$i['non_unique']) foreach (explode(', ', $i['cols']) as $c) $uq[$c] = true;
            if ($i['non_unique'] && $i['index_type'] === 'BTREE') $ix[$first] = true;
        }
        foreach ($cols[$t] as $c) {
            $keys = [];
            if ($c['column_key'] === 'PRI') $keys[] = 'PK';
            if (isset($fks[$t][$c['column_name']])) $keys[] = 'FK';
            if (isset($uq[$c['column_name']])) $keys[] = 'UQ';
            if (!$keys && isset($ix[$c['column_name']])) $keys[] = 'IX';
            $def = $c['column_default'];
            if ($def === null || $def === 'NULL') $def = '';
            $extra = trim(str_replace('DEFAULT_GENERATED', '', $c['extra']));
            if ($extra !== '') $def = trim($def . ' ' . $extra);
            $meaning = $c['column_comment'];
            if (isset($fks[$t][$c['column_name']])) {
                $f = $fks[$t][$c['column_name']];
                $meaning .= sprintf(' → `%s.%s`', $f['referenced_table_name'], $f['referenced_column_name']);
            }
            $o[] = sprintf('| `%s` | %s | %s | %s | %s | %s |', $c['column_name'], md($c['column_type']),
                $c['is_nullable'] === 'YES' ? 'yes' : 'no', implode(', ', $keys), md($def), md($meaning));
        }
        $con = [];
        foreach ($fks[$t] ?? [] as $col => $f) {
            $con[] = sprintf('- `%s`: FOREIGN KEY (`%s`) → `%s` (`%s`) ON DELETE %s ON UPDATE %s', $f['constraint_name'],
                $col, $f['referenced_table_name'], $f['referenced_column_name'], $f['delete_rule'], $f['update_rule']);
        }
        foreach ($checks[$t] ?? [] as $c) $con[] = sprintf('- `%s`: CHECK (%s)', $c['constraint_name'], md($c['check_clause']));
        foreach ($idx[$t] ?? [] as $i) {
            $kind = $i['index_name'] === 'PRIMARY' ? 'PRIMARY KEY' : ($i['index_type'] === 'FULLTEXT' ? 'FULLTEXT index' : ($i['non_unique'] ? 'index' : 'UNIQUE'));
            $con[] = sprintf('- `%s`: %s (%s)', $i['index_name'], $kind, $i['cols']);
        }
        if ($con) { $o[] = ''; $o[] = '**Constraints and indexes**'; $o[] = ''; array_push($o, ...$con); }
    }
}
$o[] = '';
$o[] = '## Views';
$o[] = '';
$o[] = 'Defined in `sql/06_views.sql`. Columns as the database reports them:';
$o[] = '';
$o[] = '| View | Columns |';
$o[] = '|---|---|';
foreach ($views as $v) {
    $o[] = sprintf('| `%s` | %s |', $v['table_name'], implode(', ', array_map(fn($c) => '`' . $c['column_name'] . '`', $cols[$v['table_name']])));
}
$o[] = '';
$o[] = '## Stored routines';
$o[] = '';
$o[] = 'Defined in `sql/07_routines.sql`.';
$o[] = '';
$o[] = '| Routine | Type | Parameters | Returns |';
$o[] = '|---|---|---|---|';
foreach ($routines as $r) {
    $o[] = sprintf('| `%s` | %s | %s | %s |', $r['routine_name'], $r['routine_type'],
        md(implode(', ', $params[$r['routine_name']] ?? [])) ?: '—', $r['dtd_identifier'] ?: '—');
}
$o[] = '';
$o[] = '## Triggers';
$o[] = '';
$o[] = 'Defined in `sql/08_triggers.sql` (created after the seeds).';
$o[] = '';
$o[] = '| Trigger | Table | Timing | Event |';
$o[] = '|---|---|---|---|';
foreach ($triggers as $tr) {
    $o[] = sprintf('| `%s` | `%s` | %s | %s |', $tr['trigger_name'], $tr['event_object_table'], $tr['action_timing'], $tr['event_manipulation']);
}
$o[] = '';
file_put_contents("$repo/docs/DBA/02-DATA-DICTIONARY.md", implode("\n", $o));

// ── ERD.md (Mermaid) ─────────────────────────────────────────────────────────
$rel = [];
foreach ($fks as $t => $byCol) foreach ($byCol as $col => $f) {
    $nullable = false;
    foreach ($cols[$t] as $c) if ($c['column_name'] === $col) $nullable = $c['is_nullable'] === 'YES';
    // child }o (zero or many) to parent: || exactly one when the FK is NOT NULL, o| zero or one when nullable
    $rel[] = [$t, $f['referenced_table_name'], sprintf('    %s }o--%s %s : "%s"', $t, $nullable ? 'o|' : '||', $f['referenced_table_name'], $col)];
}
$entity = function (string $t, bool $keysOnly) use ($cols, $fks, $idx): array {
    $uq = [];
    foreach ($idx[$t] ?? [] as $i) if ($i['index_name'] !== 'PRIMARY' && !$i['non_unique'] && strpos($i['cols'], ',') === false) $uq[$i['cols']] = true;
    $lines = ["    $t {"];
    foreach ($cols[$t] as $c) {
        $k = [];
        if ($c['column_key'] === 'PRI') $k[] = 'PK';
        if (isset($fks[$t][$c['column_name']])) $k[] = 'FK';
        if (isset($uq[$c['column_name']])) $k[] = 'UK';
        if ($keysOnly && !$k && $c['column_name'] !== 'name' && $c['column_name'] !== 'slug') continue;
        $lines[] = sprintf('        %s %s%s', preg_replace('/[^a-z]/', '', strtolower($c['data_type'])), $c['column_name'], $k ? ' ' . implode(', ', $k) : '');
    }
    $lines[] = '    }';
    return $lines;
};
$e = [];
$e[] = '# Entity-Relationship Diagram';
$e[] = '';
$e[] = '> **Generated** by `scripts/gen-data-dictionary.php` from the live database (do not edit by hand).';
$e[] = '> Every entity, attribute and relationship below is read from `information_schema`; column meanings';
$e[] = '> are in [02-DATA-DICTIONARY.md](02-DATA-DICTIONARY.md). Rendered images: `erd/erd-overview.png` and one `erd/erd-<area>.png` per area below.';
$e[] = '';
$e[] = sprintf('**%d entities, %d relationships** (one per foreign key). Notation (crow\'s foot): `||` exactly one, `o|` zero or one, `}o` zero or many. Every relationship is one-to-many from the referenced table; many-to-many relationships are resolved through junction tables (`spot_activities`, `festival_activities`, `saved_spots`, `tour_spots`, `booking_addons`). Labels name the foreign-key column.', count($tables), count($rel));
$e[] = '';
$e[] = 'The location hierarchy runs `provinces` → `districts` → `municipalities` → `tourist_spots` / `delicacies` / `festivals` / `tours`. `provinces.capital_municipality_id` points back down to `municipalities` (a circular reference, filled after the towns exist).';
$e[] = '';
$e[] = '## Overview (keys, names and slugs)';
$e[] = '';
$e[] = '```mermaid';
$e[] = 'erDiagram';
foreach ($tables as $t) array_push($e, ...$entity($t['table_name'], true));
array_push($e, ...array_column($rel, 2));
$e[] = '```';
$e[] = '';
// One diagram per area: its own tables with every attribute, linked tables from other areas as key-only stubs.
$e[] = '## Diagrams by area (every attribute)';
$e[] = '';
$e[] = 'Tables from another area appear with their keys only, so each relationship that crosses areas is still shown.';
$e[] = '';
foreach ($groups as $g => $ts) {
    $stubs = [];
    $lines = [];
    foreach ($rel as [$child, $parent, $line]) {
        $in = in_array($child, $ts, true) || in_array($parent, $ts, true);
        if (!$in) continue;
        $lines[] = $line;
        foreach ([$child, $parent] as $x) if (!in_array($x, $ts, true)) $stubs[$x] = true;
    }
    $e[] = '### ' . $g;
    $e[] = '';
    $e[] = '```mermaid';
    $e[] = 'erDiagram';
    foreach ($ts as $t) array_push($e, ...$entity($t, false));
    foreach (array_keys($stubs) as $t) array_push($e, ...$entity($t, true));
    array_push($e, ...$lines);
    $e[] = '```';
    $e[] = '';
}
file_put_contents("$repo/docs/DBA/ERD.md", implode("\n", $e));

echo sprintf("Wrote docs/DBA/02-DATA-DICTIONARY.md and docs/DBA/ERD.md (%d tables, %d relationships)\n", count($tables), count($rel));
if ($missing) {
    fwrite(STDERR, "Missing COMMENT on: " . implode(', ', $missing) . "\n");
    exit(1);
}
