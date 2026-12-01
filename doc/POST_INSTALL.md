Catodon is installed and running.

{% if migration == 'none' %}
## Fresh install: create the administrator account

Open <https://__DOMAIN__/> and use this one-time setup password on the welcome
page:

    {{ setup_password }}

The first account you create becomes the administrator. The setup password is
ignored afterwards.
{% else %}
## If you imported an existing Sharkey or Misskey instance

The database already contains your accounts: sign in with your existing
account instead of creating a new one.
{% endif %}
