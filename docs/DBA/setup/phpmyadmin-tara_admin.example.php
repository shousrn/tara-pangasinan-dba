<?php
/*
 * phpMyAdmin login as tara_admin (catalog management account, see
 * docs/DBA/04-SECURITY.md). XAMPP's phpMyAdmin logs in as root automatically
 * ('config' auth); this adds a second server choice that asks for a user name
 * and password instead, limited to the project database.
 *
 * How to use (on any XAMPP machine):
 *  1. Back up C:\xampp\phpMyAdmin\config.inc.php.
 *  2. Paste the block below into it, just above the line
 *     "End of servers configuration".
 *  3. Set 'port' to the port MariaDB listens on (3306 is XAMPP's default;
 *     3307 on the development PC, see docs/DBA/INSTALL.md section 4).
 *  4. Cookie login needs a 32-character $cfg['blowfish_secret'] at the top of
 *     config.inc.php (XAMPP ships 'xampp', which phpMyAdmin warns about).
 *     Any random 32 characters will do, e.g. from PowerShell:
 *       -join ((48..57) + (97..122) | Get-Random -Count 32 | % {[char]$_})
 *  5. Open http://localhost/phpmyadmin, choose "tara_pangasinan (tara_admin)"
 *     in the Server list, log in as tara_admin / CHANGE_ME_admin (the
 *     placeholder password from sql/09_security.sql).
 */

/* Second server: tara_admin with a login form */
$i++;
$cfg['Servers'][$i]['verbose']      = 'tara_pangasinan (tara_admin)';
$cfg['Servers'][$i]['auth_type']    = 'cookie';
$cfg['Servers'][$i]['host']         = '127.0.0.1';
$cfg['Servers'][$i]['port']         = '3306';
$cfg['Servers'][$i]['connect_type'] = 'tcp';
$cfg['Servers'][$i]['extension']    = 'mysqli';
$cfg['Servers'][$i]['only_db']      = 'tara_pangasinan';
$cfg['Servers'][$i]['AllowNoPassword'] = false;
