# Migrating from Sharkey or Misskey

Catodon carries a Sharkey or Misskey database over in place: accounts, posts,
follows, uploads and settings stay, and Catodon's migrations bring the schema
up to date. This page is the YunoHost procedure. It is **not** an upgrade of
the `sharkey` or `misskey` app: YunoHost sees Catodon as a different app, so
the old app is removed and Catodon is installed on the same domain.

**WARNING: this procedure deletes the old app's database and uploads. A complete
backup is mandatory by default. Do not remove the old app until the backup has
been created and verified.**

**Check the old app's version first:**

```bash
OLD=misskey   # or: OLD=sharkey
sudo yunohost app info "$OLD" | grep -i version
```

Upstream limits and caveats:

- Misskey up to **2026.10.0** may be migrated. Do not migrate from a newer
  Misskey until upstream names it. At the time of writing the YunoHost Misskey
  package ships **2026.11.1**, which is newer than that; if you are on it, wait
  for upstream to support it, or restore an older Misskey backup first. The
  installer checks the staged `manifest.toml` and refuses a newer Misskey.
- Sharkey installations are migrated directly; there is no need to pass
  through Misskey. The YunoHost Sharkey package ships 2025.4.7.
- Drafts and scheduled posts, channels, chat, gallery, clips and play data do
  not come across. See
  <https://codefloe.com/catodon/catodon/src/branch/stable/docs/migrating-from-misskey.md>.
  Misskey 2025.7 and later keep drafts and scheduled posts in a `note_draft`
  table with the same name as Catodon's but a different layout. The package
  renames the old table to `note_draft_misskey` before the migrations run, so
  Catodon can create its own; the old rows stay in the database but Catodon
  does not read them, and you can drop `note_draft_misskey` once you no longer
  need them.

**The domain must stay the same.** Catodon's URL is part of every account and
federated object, and cannot be changed after the instance has started.

**This keeps the existing Redis store; it does not convert to Valkey.** Both
the old Sharkey/Misskey package and this Catodon package use YunoHost's
`redis-server`. See "Redis and Valkey" in the administration notes before
changing the store.

**The in-memory store needs one extra step.** Removing the old app runs its
remove script, which flushes its Redis database. The procedure below points
that script at an empty database first, and the Catodon installer then reuses
the old database number when it is not claimed by another installed app, so
notifications, custom-feed timelines and pending deliveries survive. If you
skip that step, or another app already claims the number, a free database is
allocated and those Redis contents are lost. Pending federation deliveries may
be stale either way; draining the queue before the move is safer.

The staging path is shared by all Catodon instances, so only one migration can
be staged at a time even though the package supports multiple instances.

## 1. Take a backup, stop the old app, protect Redis

```bash
OLD=sharkey   # or: OLD=misskey
DOMAIN=$(sudo yunohost app setting "$OLD" domain)
STAGE=/home/yunohost.app/catodon-migration

sudo mkdir -p "$STAGE"
sudo chmod 700 "$STAGE"
BACKUP_NAME="before-catodon-$(date +%Y%m%d-%H%M%S)"
sudo yunohost backup create --apps "$OLD" --name "$BACKUP_NAME"
test -f "/home/yunohost.backup/archives/$BACKUP_NAME.info.json" || {
    echo "Backup failed; stopping."; exit 1; }
echo "$BACKUP_NAME" | sudo tee "$STAGE/backup-ok" >/dev/null

sudo yunohost service stop "$OLD"
```

Stop here if the backup failed. The installer validates `backup-ok` against the
archive's `apps` list and refuses a marker that does not contain the old app.

Then move the old app's Redis database number out of the way, so that its
remove script flushes a harmless empty database instead:

```bash
OLD_REDIS_DB=$(sudo yunohost app setting "$OLD" redis_db 2>/dev/null || true)
printf '%s\n' "$OLD_REDIS_DB" | sudo tee "$STAGE/redis-db" >/dev/null
TMP_REDIS_DB=""
for i in 15 14 13 12 11 10 9 8 7 6 5 4 3 2 1 0; do
    if [ "$i" != "$OLD_REDIS_DB" ] && [ "$(redis-cli -n "$i" DBSIZE)" = "0" ]; then
        TMP_REDIS_DB="$i"
        break
    fi
done
if [ -z "$TMP_REDIS_DB" ]; then
    echo "No empty Redis database is available; stop here."
    exit 1
fi
sudo yunohost app setting "$OLD" redis_db -v "$TMP_REDIS_DB"
```

If you abort the migration before removing the old app, put the original
number back:

```bash
sudo yunohost app setting "$OLD" redis_db -v "$OLD_REDIS_DB"
```

### If you cannot take a backup

Prefer putting the complete YunoHost archive on an external disk. The final
archive can be written there with `--output-directory`, but YunoHost still uses
its local temporary directory (normally `/home/yunohost.backup/tmp`) while
creating it, so the local disk must have enough free space too:

```bash
EXT=/mnt/external/yunohost-backups
sudo mkdir -p "$EXT"
sudo yunohost backup create --apps "$OLD" --name "$BACKUP_NAME" \
    --output-directory "$EXT"
test -f "$EXT/$BACKUP_NAME.tar" || { echo "Backup failed; stopping."; exit 1; }
test -f "$EXT/$BACKUP_NAME.info.json" || { echo "Backup metadata missing; stopping."; exit 1; }
sudo ln -s "$EXT/$BACKUP_NAME.tar" "/home/yunohost.backup/archives/$BACKUP_NAME.tar"
sudo ln -s "$EXT/$BACKUP_NAME.info.json" "/home/yunohost.backup/archives/$BACKUP_NAME.info.json"
echo "$BACKUP_NAME" | sudo tee "$STAGE/backup-ok" >/dev/null
```

If even that is impossible, stream the database dump and upload archive directly
to external storage. This is **not** a YunoHost backup and has no automatic
restore path. Keep the streamed files and the staging directory until the new
instance has been verified:

```bash
umask 077
sudo chmod 700 "$STAGE"
# YunoHost administrators may only run commands as root, not as another user,
# so the dump goes through root and `su`.
sudo su - postgres -c \
    "pg_dump --no-owner --no-privileges $(sudo yunohost app setting "$OLD" db_name")" \
    | sudo tee "$STAGE/db.sql" >/dev/null
sudo mkdir -p "$STAGE/files"
sudo tar -C "/var/www/$OLD/files" -cf - . \
    | sudo tar -C "$STAGE/files" -xf -
sudo cp -a "/var/www/$OLD/.config/default.yml" "$STAGE/default.yml"
sudo chmod 600 "$STAGE/db.sql" "$STAGE/default.yml"
```

The staging directory itself may also live on an external disk. Create it there
and symlink it to the path the installer reads (only if that path does not
already exist):

```bash
sudo mkdir -p /mnt/external/catodon-migration
sudo rmdir /home/yunohost.app/catodon-migration 2>/dev/null || true
sudo ln -s /mnt/external/catodon-migration /home/yunohost.app/catodon-migration
```

To avoid keeping a second copy of a large upload directory, you may **move** the
stopped app's uploads into the stage **instead of the copy step in section 2**.
Do this only after the database dump and configuration have been staged and
checked; the old app can no longer serve those files:

```bash
test ! -e "$STAGE/files" || { echo "$STAGE/files already exists; stopping."; exit 1; }
sudo mv -T "/var/www/$OLD/files" "$STAGE/files"
```

If `mediaDirectory` points somewhere else, move that directory instead. A
staged-only migration has no YunoHost backup, no automatic restore and no
rollback other than the staged data. Keep the stage until the new instance is
verified, and opt in explicitly when installing:

```bash
sudo yunohost app install /path/to/catodon_ynh \
    -a "domain=$DOMAIN&init_main_permission=visitors&migration=sharkey&migration_backup=staged_only&migration_accept_risk=true" \
    --force
```

The installer refuses `staged_only` without `migration_accept_risk=true`. In
`complete` mode, selecting "Yes, complete backup" is your confirmation; a
missing `backup-ok` marker produces a warning, while a marker that does not
contain the old app is rejected.

## 2. Stage the database, uploads and configuration

```bash
umask 077
sudo mkdir -p "$STAGE/files"

# YunoHost administrators may only run commands as root, not as another user,
# so the dump goes through root and `su`.
sudo su - postgres -c \
    "pg_dump --no-owner --no-privileges $(sudo yunohost app setting "$OLD" db_name")" \
    | sudo tee "$STAGE/db.sql" >/dev/null

if [ -d "/var/www/$OLD/files" ]; then
    sudo cp -a "/var/www/$OLD/files/." "$STAGE/files/"
fi

sudo cp -a "/var/www/$OLD/.config/default.yml" "$STAGE/default.yml"

# Lets the installer check the Misskey version before importing.
sudo cp -a "/etc/yunohost/apps/$OLD/manifest.toml" "$STAGE/manifest.toml"

# The dump contains private posts and password hashes.
sudo chmod 700 "$STAGE"
sudo chmod 600 "$STAGE/db.sql" "$STAGE/default.yml"
```

Check that the URL in the old configuration is the domain you are about to
install Catodon on:

```bash
sudo grep -E '^(url|id):' "$STAGE/default.yml"
```

`id` is read by the installer and kept; changing it mid-instance would change
how new IDs sort against every existing row.

If the old configuration sets `mediaDirectory`, stage that directory instead of
`/var/www/$OLD/files`.

## 3. Remove the old app

```bash
sudo yunohost app remove "$OLD" --purge
```

`--purge` drops the old database and uploads. They are in `$STAGE`; with the
default complete-backup mode, the backup from step 1 is the way back if
anything goes wrong. With staged-only mode, the stage is the only rollback.
The domain itself is not removed.

## 4. Install Catodon on the same domain

Use the same `DOMAIN` value, and set `migration` to `sharkey` or `misskey`:

```bash
sudo yunohost app install /path/to/catodon_ynh \
    -a "domain=$DOMAIN&init_main_permission=visitors&migration=sharkey" \
    --force
```

Replace `/path/to/catodon_ynh` with the package repository URL, for example
`https://github.com/YunoHost-Apps/catodon_ynh`, if you are not installing from
a local checkout.

The installer validates the backup marker or staged-only confirmation before
importing `$STAGE/db.sql` into the new database. It copies `$STAGE/files` into
Catodon's data directory, keeps the old `id` setting, reuses the old Redis
database number when it is not claimed by another installed app, and then runs
Catodon's migrations. If the number is claimed, the installer allocates a free
database and says so in the log; the old Redis contents are not preserved.
Expect downtime for the whole build and migration.

If it refuses because the old URL and the new domain differ, stop: Catodon
must be installed on the domain the old instance used.

If the install fails after the import, the staged data is still intact.
Remove the half-installed app and retry the same command:

```bash
sudo yunohost app remove catodon --purge
```

## 5. Check, then clean up

Sign in with an existing account. Go through the Control Panel, especially
what signed-out visitors see. Then remove the staged data:

```bash
sudo rm -rf "$STAGE"
```

## Migration status

The package's install, upgrade and backup/restore paths have been tested on
YunoHost 12. The Sharkey → Catodon migration has been rehearsed on a test
instance (accounts, posts, uploads, a pending follow, Redis reuse and ID
preservation), but not on a production-scale instance; the Misskey → Catodon
path has not been run. Take a complete backup and rehearse the migration on a
copy before doing it on a live server. No guarantee is made for a migration on
an untested instance.

## Settings that are not carried over

Only `id` is carried over from the old configuration file (and the Redis
database number is reused when it is not claimed by another installed app).
Review these by hand and copy them into
`__INSTALL_DIR__/.config/default.yml` before starting the instance, then
`sudo yunohost service restart catodon`:

- `sso` (OpenID Connect providers and client secrets)
- `meilisearch`, if the old instance used it
- `sentryForBackend` / `sentryForFrontend`
- `maxFileSize`, if it was not the default
- `disableHsts`, `clusterLimit`, job concurrency and other tuning
- a `db.extra` SSL block, if the old database needed one

Misskey's `trustProxy` is not read by Catodon; the package sets
`trustedProxies` for nginx on the same host. Misskey-only keys are ignored.

## If the old database used PGroonga

Catodon's migrations create the trusted `pg_trgm` extension; the package does
not install PGroonga. The import runs as the app's database user, which owns the
database and can create `pg_trgm` but not PGroonga. If the old instance used `fulltextSearch.provider:
sqlPgroonga`, switch it to `sqlLike` before dumping, or migrate that database
by hand.
