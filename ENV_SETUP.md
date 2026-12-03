# Development enviornment set up

## `.env`
The config in example should be enough for development. Make a `.env` file at root level and copy the contents from `.env.example` in it.
- `SECRET_KEY_BASE` is empty, check in `credentials:rails` make sure it exists.
  - If it does, either remove this from `.env` or copy the contents. This is sensitive information
  - If it does not, generate a new one

## `settings.local.yml`
This overrides default env config for personal local development, and is not tracked by version control.
Create the file `config/settings.local.yml` if haven't already.

### Stripe
1. Login to Stripe dashboard
2. Create sandbox environment

```
# settings.local.yml
stripe:
  public_key: "get this from stripe testing sandbox"
  secret_key: "get this from stripe testing sandbox"
  payments_webhook_secret: "get this from running stripe cli"
```

### Customer Google Sign-In

Use the storefront's External Google Auth project. Create a web OAuth client
for development with these localhost URLs.

- Authorized JavaScript origin `http://localhost:3000`
- Authorized redirect URI `http://localhost:3000/auth/google_oauth2/callback`

Devise reads these keys from Rails encrypted credentials (`bin/rails credentials:edit`).

```yaml
oauth2:
  google:
    client_id: "storefront OAuth client ID"
    client_secret: "storefront OAuth client secret"
```

### Google Drive backups

Use a separate [Personal-mode project](https://console.cloud.google.com/auth/overview/personal)
created with the Google account that owns the backup Drive. Enable the Google
Drive API and create a web OAuth client with the authorized redirect URI
`https://developers.google.com/oauthplayground`.

In [OAuth Playground](https://developers.google.com/oauthplayground/), select
**Use your own OAuth credentials**, enter the backup client's credentials,
and select **Offline** access. Request
`https://www.googleapis.com/auth/drive.file`, authorize as the backup account,
and exchange the authorization code for a refresh token.

The backup branch reads these keys from `config/settings.local.yml` in local
development. In production, put the `google.api.oauth.backup` keys in Rails
encrypted credentials. Production folder IDs are set in `config/settings/production.yml`.

```yaml
google:
  api:
    oauth:
      backup:
        client_id: "backup OAuth client ID"
        client_secret: "backup OAuth client secret"
        google_drive_refresh_token: "backup refresh token"
backup:
  google_drive:
    folders:
      primary: "primary folder ID"
      queue: "queue folder ID"
      errors: "errors folder ID"
```

Development backs up `primary`, `queue`, and `errors`. Production also backs
up `cache` and `cable`. Use folders the backup client can access. If the new
client can't access an existing folder, create a backup folder through the
new client and use its ID.
