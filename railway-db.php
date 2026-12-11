<?php
// Checks the database variables, and keeps an installed site's configuration.php in step
// with them (the image only writes it at install, so a rotated MariaDB password would
// otherwise take the site down).
//   php railway-db.php check  -> exit 0 connected, 2 refused credentials, 3 unreachable
//   php railway-db.php sync   -> rewrites host/user/password/db in configuration.php
mysqli_report(MYSQLI_REPORT_OFF);
$host = getenv('JOOMLA_DB_HOST') ?: '';
$port = 3306;
if (preg_match('/^(.+):(\d+)$/', $host, $m) && strpos($m[1], ':') === false) {
	[$host, $port] = [$m[1], (int) $m[2]];
}
$user = getenv('JOOMLA_DB_USER') ?: '';
$pass = getenv('JOOMLA_DB_PASSWORD') ?: '';
$name = getenv('JOOMLA_DB_NAME') ?: '';

if (($argv[1] ?? '') === 'check') {
	$db = @new mysqli($host, $user, $pass, '', $port);
	if (!$db->connect_errno) {
		$db->close();
		exit(0);
	}
	fwrite(STDOUT, "{$db->connect_errno} {$db->connect_error}\n");
	// 1044/1045: the server answered and refused these credentials; 1049: no such database.
	exit(in_array($db->connect_errno, [1044, 1045, 1049, 1698], true) ? 2 : 3);
}

if (($argv[1] ?? '') === 'sync') {
	$file = 'configuration.php';
	$src = file_get_contents($file);
	$want = ['host' => getenv('JOOMLA_DB_HOST') ?: '', 'user' => $user, 'password' => $pass, 'db' => $name];
	$out = $src;
	foreach ($want as $key => $value) {
		$out = preg_replace_callback(
			'/^(\s*public \$' . $key . ' = )(\'(?:[^\'\\\\]|\\\\.)*\');/m',
			fn ($m) => $m[1] . var_export((string) $value, true) . ';',
			$out, 1
		);
	}
	if ($out !== $src) {
		$mode = fileperms($file) & 0777;
		chmod($file, 0644);
		file_put_contents($file, $out);
		chmod($file, $mode);
		fwrite(STDOUT, "railway: database settings in configuration.php updated from the variables\n");
	}
	exit(0);
}
exit(64);
