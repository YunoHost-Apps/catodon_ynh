Catodon (upstream documentation: <https://codefloe.com/catodon/catodon>)

## First login

The first account created on the welcome page becomes the administrator. To
prevent anyone else from claiming that account, the install generates a
one-time setup password, shown after installation. It is stored as the
`setup_password` setting:

```bash
yunohost app setting catodon setup_password
```

Open the app's URL, enter that password on the welcome page and create the
administrator account. The password is ignored once an administrator exists.
Afterwards, remove it from the app setting and the configuration, then restart:

```bash
yunohost app setting catodon setup_password -d
```

Remove the `setupPassword` line from `__INSTALL_DIR__/.config/default.yml`, then
run:

```bash
yunohost service restart catodon
```

## Configuration

The configuration file is `__INSTALL_DIR__/.config/default.yml`. Edit it, then
restart the service:

```bash
yunohost service restart catodon
```

Do **not** change `url` or `id` once the instance has started: both are stored
throughout the database and in federation data.

`trustedProxies` is intentionally limited to loopback; widening it is not
supported by this package.

Uploads are stored in `__DATA_DIR__/files`, outside the install directory, so
that an upgrade replacing the sources cannot touch them.

## Updates

Use the webadmin or `yunohost app upgrade catodon`. Upgrades rebuild the
application and run the database migrations; on a large instance the
migration step can take ten minutes or more. **Do not interrupt it.** Take a
backup first: the upstream instructions are in
<https://codefloe.com/catodon/catodon/src/branch/stable/docs/backup-before-upgrade.md>.

Upgrades preserve `__INSTALL_DIR__/.config/default.yml`. When upgrading from an
older package release, compare it with the current package's `conf/default.yml`
and add any new required keys before restarting.

Notifications, custom feeds and pending federation deliveries are kept in
Redis, which YunoHost does not include in app backups. After a restore those
are lost and are rebuilt only as new activity arrives.

## Backup and restore

Restoring a backup on a different CPU architecture requires rebuilding
`node_modules`: it contains native modules (`sharp`, `re2`, `argon2`) built for
the architecture that made the backup. The restore script starts the restored
application without rebuilding, so restore on the same architecture or rebuild
those dependencies before starting it.

## Redis and Valkey

This package uses the distribution's Redis service (`redis-server`), not
Valkey: Redis 7 on Debian 12 and Redis 8 on Debian 13. Upstream develops and
tests Catodon with Valkey 9, and its Docker image ships that store. A source
install supports Redis; the `redis` and `redisFor*` configuration keys and the
client protocol are the same. Redis 8 is newer than the version upstream
documents as the compatibility path, so test it on Debian 13 before relying
on it.

Migrations from Sharkey or Misskey keep the existing Redis service and
database number; they do not convert the store to Valkey.

If you want Valkey, follow upstream's
<https://codefloe.com/catodon/catodon/src/branch/stable/docs/upgrading-to-valkey.md>.
Treat it as a system-wide change, not an app change: the store is shared with
other applications, the queue must be drained first, and Valkey can only reuse
a data file written by Redis 2.x–7.2.x. Redis 7.4, Redis 8 and Valkey dumps are
not interchangeable. The package does not perform this conversion
automatically.

## Single sign-on

YunoHost's own SSO is not used by Catodon. Catodon can instead connect to an
OpenID Connect provider; see
<https://codefloe.com/catodon/catodon/src/branch/stable/docs/single-sign-on.md>
and the `sso` section of the configuration file.

## Coming from Sharkey or Misskey

Catodon can import an existing Sharkey or Misskey database and uploads, on the
same domain, while keeping accounts, posts, follows and files. It is not an
in-place upgrade: the old app is removed and Catodon is installed on its
domain. The exact steps, version limits and the settings that are not carried
over are in the **Migrating from Sharkey or Misskey** page of this app's
documentation (`doc/MIGRATING.md`).

## Migration status

The package's install, upgrade and backup/restore paths have been tested on
YunoHost 12. The Sharkey → Catodon migration has been rehearsed on a test
instance (accounts, posts, uploads, a pending follow, Redis reuse and ID
preservation), but not on a production-scale instance; the Misskey → Catodon
path has not been run. Take a complete backup and rehearse the migration on a
copy before doing it on a live server. No guarantee is made for a migration on
an untested instance.

## Search

The default full-text search uses PostgreSQL (`sqlLike`). Meilisearch and
PGroonga are optional and must be installed and configured separately.
