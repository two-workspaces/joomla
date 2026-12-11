#!/bin/bash
# Railway entrypoint for Joomla: checks the variables and the database, then hands over to
# the official image's entrypoint, which copies Joomla onto an empty volume and installs it
# from the CLI with the JOOMLA_* variables before Apache opens (so nobody else can claim the
# installer). Anything that would crash-loop or run unprotected shows a page saying what to
# fix instead, and the deploy stays up.
set -uo pipefail
log() { echo "railway: $*"; }
notice() { exec railway-notice "$@"; }
# Values shown on the page are escaped for HTML.
esc() { printf '%s' "$1" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'; }

# Railway flattens the image layers, which brings back the mpm_event links the PHP image
# deleted, and Apache then refuses to start: "AH00534: More than one MPM loaded".
rm -f /etc/apache2/mods-enabled/mpm_event.* /etc/apache2/mods-enabled/mpm_worker.*
# The same brings back the image's remoteip.conf (X-Forwarded-For from private ranges),
# which the Dockerfile disabled: the vhost trusts Railway's edge and X-Real-IP instead.
rm -f /etc/apache2/conf-enabled/remoteip.conf

case "${PORT:-}" in
'' | *[!0-9]*) export PORT=8080 ;;
esac

web=/var/www/html
if [ -n "${RAILWAY_ENVIRONMENT:-}" ] && [ "${VOLUME_CHECK:-true}" != false ] \
	&& ! awk -v d="$web" '$2 == d { found = 1 } END { exit !found }' /proc/self/mounts; then
	notice "Attach a volume at $web" "Joomla keeps its code, extensions, templates, media uploads and <code>configuration.php</code> in <code>$web</code>, and this service has no volume there, so the site would be lost at the next redeploy. Right-click the service on the Railway canvas, choose <b>Attach volume</b>, set the mount path to <code>$web</code>, and redeploy. (<code>VOLUME_CHECK=false</code> skips this check.)"
fi
cd "$web"

for v in JOOMLA_DB_HOST JOOMLA_DB_USER JOOMLA_DB_PASSWORD JOOMLA_DB_NAME; do
	if [ -z "${!v:-}" ]; then
		notice "Connect the database" "The service variable <b>$v</b> is empty. The template wires <code>JOOMLA_DB_HOST</code>, <code>JOOMLA_DB_USER</code>, <code>JOOMLA_DB_PASSWORD</code> and <code>JOOMLA_DB_NAME</code> to its MariaDB service (<code>\${{MariaDB.MARIADB_PASSWORD}}</code> and so on). Set them back and redeploy."
	fi
done
export JOOMLA_DB_TYPE=mysqli

installed=false
[ -s configuration.php ] && installed=true

# A first boot that was cut short (a redeploy during the install) leaves the image's
# marker, and the image then refuses to start for good. If the installer had finished,
# keep the site; otherwise set its configuration aside and install again (Joomla's
# installer renames any tables it finds to bak_*, so nothing is dropped).
if [ -e .joomla-initializing ]; then
	if [ "$installed" = true ] && [ ! -e installation ]; then
		log "an earlier first boot stopped after the install finished; keeping the site"
	else
		log "an earlier first boot did not finish; installing again"
		[ -e configuration.php ] && mv configuration.php "configuration.php.unfinished-$(date +%s)"
		installed=false
	fi
	rm -rf .joomla-initializing
fi

if [ "$installed" = false ]; then
	for v in JOOMLA_SITE_NAME JOOMLA_ADMIN_USER JOOMLA_ADMIN_USERNAME JOOMLA_ADMIN_EMAIL; do
		if [ -z "${!v:-}" ]; then
			notice "Set $v" "The service variable <b>$v</b> is empty. The site is installed on the first boot with the administrator from <code>JOOMLA_ADMIN_USERNAME</code>, <code>JOOMLA_ADMIN_PASSWORD</code>, <code>JOOMLA_ADMIN_USER</code> (the display name) and <code>JOOMLA_ADMIN_EMAIL</code>, and the site name from <code>JOOMLA_SITE_NAME</code>. Set it and redeploy."
		fi
	done
	pass="${JOOMLA_ADMIN_PASSWORD:-}"
	if [ ${#pass} -lt 12 ]; then
		notice "Set JOOMLA_ADMIN_PASSWORD" "The service variable <b>JOOMLA_ADMIN_PASSWORD</b> is empty or shorter than 12 characters, Joomla's minimum. It becomes the password of the first administrator when the site is installed. Set a long one (the template generates one) and redeploy."
	fi
	email="${JOOMLA_ADMIN_EMAIL}"
	if ! [[ $email =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ ]]; then
		notice "Fix JOOMLA_ADMIN_EMAIL" "The service variable <b>JOOMLA_ADMIN_EMAIL</b> (<code>$(esc "$email")</code>) is not an email address. Joomla needs one for the first administrator. Set it and redeploy."
	fi
fi

# On a fresh deploy MariaDB may still be initializing: show a page meanwhile. Credentials
# the server refuses get a page that stays until the variables are fixed.
pid=
for i in $(seq 100000); do
	out=$(php /usr/local/share/railway/railway-db.php check 2>&1)
	rc=$?
	[ $rc = 0 ] && break
	if [ $rc = 2 ]; then
		[ -n "$pid" ] && kill "$pid" 2>/dev/null && wait "$pid" 2>/dev/null
		notice "The database refused the credentials" "MariaDB at <code>$(esc "$JOOMLA_DB_HOST")</code> answered: <code>$(esc "$out")</code>. Check <b>JOOMLA_DB_USER</b>, <b>JOOMLA_DB_PASSWORD</b> and <b>JOOMLA_DB_NAME</b> against the MariaDB service's variables (the template wires them as <code>\${{MariaDB.MARIADB_PASSWORD}}</code> and so on), then redeploy."
	fi
	if [ "$i" = 1 ] || [ $((i % 20)) = 0 ]; then log "waiting for the database at $JOOMLA_DB_HOST: $out"; fi
	if [ -z "$pid" ] && [ "$i" -ge 3 ]; then
		railway-notice "Waiting for the database" "Joomla is waiting for MariaDB at <code>$(esc "$JOOMLA_DB_HOST")</code> (<code>$(esc "$out")</code>). On a first deploy this takes a minute; if it lasts, check that the MariaDB service is running. This page reloads itself.<script>setTimeout(()=>location.reload(),15000)</script>" &
		pid=$!
	fi
	if [ "$i" -lt 60 ]; then sleep 5; else sleep 30; fi
done
if [ -n "$pid" ]; then
	kill "$pid" 2>/dev/null
	wait "$pid" 2>/dev/null
fi

if [ "$installed" = true ]; then
	php /usr/local/share/railway/railway-db.php sync
else
	log "first boot: installing Joomla ${JOOMLA_VERSION} (about a minute)"
fi

# The image's entrypoint installs on the first boot, then starts apache2-railway, which
# becomes Apache. It runs as a child so a failed install shows a page instead of exiting.
child=
trap '[ -n "$child" ] && kill -TERM "$child" 2>/dev/null; wait "$child"; exit 0' TERM INT
/entrypoint.sh apache2-railway "$@" &
child=$!
wait "$child"
rc=$?
if [ -e /tmp/railway-serving ]; then
	log "Apache stopped (exit $rc)"
	exit 1
fi
notice "The install did not finish" "Joomla's installer stopped with exit code $rc before the site opened; the deploy logs show why (a refused administrator name, email or password, or the database). Fix the variable it names and redeploy: an unfinished install is cleared first, and the web installer stays closed."
