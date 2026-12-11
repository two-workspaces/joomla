# The official Joomla image (PHP 8.4, Apache), pinned to a release. Its entrypoint copies
# Joomla onto the empty volume and installs the site from the CLI with the JOOMLA_* variables
# before Apache starts, so the web installer is never reachable. The wrapper adds what
# Railway needs: Apache on $PORT behind Railway's TLS proxy, a page that says what to fix
# instead of a crash loop, database settings kept in step with the variables, and Apache
# sized from the plan's memory.
FROM joomla:6.2.2-php8.4-apache

# Uploads up to 64 MB (extension packages, media) and room for Joomla's own updater.
RUN printf '%s\n' 'memory_limit = 256M' 'upload_max_filesize = 64M' 'post_max_size = 64M' \
		'max_execution_time = 120' \
	> /usr/local/etc/php/conf.d/railway.ini

# The image's opt-in PHP hardening (secure, httponly, strict session cookies) is on.
ENV JOOMLA_SECURITY_HARDENED=true

# Apache on Railway's $PORT, IPv6 and IPv4. Errors go to stdout: Railway paints all of
# stderr red, including Apache's startup notices. The image's remoteip.conf trusts
# X-Forwarded-For from private ranges; the vhost trusts Railway's edge instead.
ENV PORT=8080
RUN set -eux; \
	printf 'Listen [::]:${PORT}\nListen 0.0.0.0:${PORT}\n' > /etc/apache2/ports.conf; \
	ln -sfT /dev/stdout /var/log/apache2/error.log; \
	sed -i 's/^ServerTokens OS/ServerTokens Prod/; s/^ServerSignature On/ServerSignature Off/' /etc/apache2/conf-available/security.conf; \
	a2disconf remoteip >/dev/null; \
	a2enmod remoteip headers >/dev/null; \
	mkdir -p /usr/local/share/railway; \
	echo ok > /usr/local/share/railway/healthz
COPY joomla.conf /etc/apache2/sites-available/000-default.conf

COPY railway-db.php railway-notice.php /usr/local/share/railway/
COPY --chmod=0755 railway-notice /usr/local/bin/railway-notice
COPY --chmod=0755 apache2-railway /usr/local/bin/apache2-railway
COPY --chmod=0755 railway-entrypoint.sh /railway-entrypoint.sh
ENTRYPOINT ["/railway-entrypoint.sh"]
CMD []
# The PHP image stops Apache with SIGWINCH; the entrypoint handles SIGTERM, which is also
# what Railway sends.
STOPSIGNAL SIGTERM
