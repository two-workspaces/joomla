# Deploy and Host Joomla on Railway

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/joomla-server?referralCode=sLjDXb&utm_medium=integration&utm_source=button&utm_campaign=joomla-server)

[Joomla](https://github.com/joomla/joomla-cms) is the open-source PHP content management system behind millions of websites: articles and categories, menus, templates, multilingual sites, user groups and access levels, and thousands of extensions. This template runs Joomla 6 (the official image, pinned) with its own MariaDB database. The site is installed for you on the first boot, and the whole site is kept on a volume.

## About Hosting Joomla

- **Installed and locked before it opens.** On the first boot the official image installs Joomla from the command line, before the web server starts, and deletes the installer. The first Super User gets the generated `JOOMLA_ADMIN_PASSWORD`. The web installer is never reachable, and visitor sign-up is off (Joomla's default) until you turn it on.
- **Two services.** Joomla on Apache with PHP 8.4, and MariaDB 11.8. Joomla's code, extensions, templates, media uploads and `configuration.php` live in `/var/www/html`, which is a Railway volume, and the database has its own volume.
- **Sized for the plan.** Apache's worker count follows the service's memory limit, so the site runs within the 0.5 GB Free plan limit.
- **A clear page instead of a crash loop.** If the volume is missing, the database refuses the credentials or an administrator variable is unusable, the service shows a page that says what to fix and touches nothing.

## Common Use Cases

- Company, school, club and association websites edited by several people
- Multilingual sites, with Joomla's built-in language associations
- Community and membership sites with user groups and access levels
- Catalogues, directories and shops built with Joomla extensions

## Dependencies for Joomla Hosting

- MariaDB (included)

### Deployment Dependencies

- [Joomla source on GitHub](https://github.com/joomla/joomla-cms)
- [Official Joomla Docker image](https://hub.docker.com/_/joomla)
- [Joomla documentation](https://docs.joomla.org/)
- [Template source on GitHub](https://github.com/two-workspaces/joomla)

### Implementation Details

**Sign in.** Wait for the first deploy to finish (the install takes about a minute), open the service's domain and go to `/administrator`. The username is `admin` (`JOOMLA_ADMIN_USERNAME`) and the password is `JOOMLA_ADMIN_PASSWORD` from the Joomla service's **Variables** tab. Change it in Joomla afterwards: editing the variable later has no effect.

**Updates.** The site's code lives on the volume, so Joomla updates itself: **System > Update > Joomla** installs new releases and **System > Update > Extensions** the rest. Back up first. A newer image in this template only matters for new deploys.

**Sign-up.** Visitors can't create accounts. To let them, turn on **Allow User Registration** under **Users > Manage > Options** and set up email first, since new accounts are confirmed by email.

**Email.** Joomla sends password resets and notifications through the mailer in **System > Global Configuration > Server**. The image has no local mail server, so choose SMTP and enter your provider's details. Railway opens outbound SMTP on the Pro plan only; on Free, Trial and Hobby, use an extension that sends through an email provider's HTTPS API.

**Custom domain.** Add it to the service in Railway; Joomla follows the address it is visited on, so nothing else changes.

**Database.** The template keeps `configuration.php` in step with the `JOOMLA_DB_*` variables on every boot, so the site follows a changed MariaDB password after a redeploy.

Notes and limits:

- Back up the MariaDB database and the volume before updates: Railway volumes aren't a portable backup. Akeeba Backup is a common Joomla extension for this.
- Scheduled tasks run through Joomla's lazy scheduler, on page visits.
- This template is independent of the Joomla! Project and Open Source Matters, which own the Joomla! name. Joomla is GPL-2.0-or-later; this template's wrapper files are MIT.

## Why Deploy Joomla on Railway?

Railway is a singular platform to deploy your infrastructure stack. Railway will host your infrastructure so you don't have to deal with configuration, while allowing you to vertically and horizontally scale it.

By deploying Joomla on Railway, you are one step closer to supporting a complete full-stack application with minimal burden. Host your servers, databases, AI agents, and more on Railway.
