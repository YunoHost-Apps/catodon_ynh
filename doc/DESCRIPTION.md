Catodon is a federated social platform that combines microblogging, forums,
blogs, events, reviews and more in one place, and speaks ActivityPub with
Mastodon, Misskey, Lemmy, PeerTube, BookWyrm and other platforms.

It is a fork of Sharkey, itself a fork of Misskey, so it keeps the Misskey
ecosystem's apps and API compatibility while adding forums, long-form blogs,
events, a themes catalog and a Mastodon-compatible API.

This package installs Catodon from source: it downloads the upstream release,
builds the backend and frontend, runs the database migrations and sets up
nginx, systemd and PostgreSQL. On a 2 vCPU server the installation takes about
3 minutes, with a peak of about 3 GB of RAM while building; 4 GB is a safe
minimum.
