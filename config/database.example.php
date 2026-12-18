<?php
/**
 * Database credentials template.
 *
 * Copy this file to database.php and fill in your local values.
 * database.php is git-ignored so each developer keeps their own copy.
 *
 * The app connects as the least-privilege account tara_app (sql/09_security.sql),
 * never as root. Pick any password here: scripts/build-db.ps1 applies it to the
 * tara_app account at the end of every rebuild.
 *
 * port: 3306 is XAMPP's default. Use 3307 (or whatever you set in
 * C:\xampp\mysql\bin\my.ini) if another MySQL server already owns 3306.
 */
return [
    'host'     => 'localhost',
    'port'     => 3306,
    'dbname'   => 'tara_pangasinan',
    'user'     => 'tara_app',
    'password' => 'choose-a-long-random-password',
    'charset'  => 'utf8mb4',
];
