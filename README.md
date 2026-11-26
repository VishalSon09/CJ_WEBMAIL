# Webmail, stage 1: web login and inbox list

Not compiled, Docker-built or deployed yet.

## 1. Paste the links
In `Dockerfile`, fill `CANGJIE_SDK_URL` and `STDX_URL`. They must be direct
file links that work without a browser login and do not expire. Use matching
versions, and set `cjc-version` in `cjpm.toml` to the SDK version.
Do not commit private or signed links to a public repository.

## 2. Push to GitHub
Put these files at the root of the repository (Dockerfile at the top level).

## 3. Connect Cloud Run
1. Cloud Run > create a service > continuously deploy from a repository.
2. Choose the repository and branch; build type: Dockerfile, path `/Dockerfile`.
3. Region `asia-south1`; allow public (unauthenticated) access.
4. Container port 8080; memory 1 GiB; maximum instances 1.
5. Variables:
   - `APP_ACCESS_CODE`: random, 16+ characters (`openssl rand -hex 24`).
     Preferably reference it from Secret Manager.
   - `ALLOWED_IMAP_HOSTS`: comma-separated, no spaces,
     e.g. `imap.gmail.com,mail.example.com`
6. Create. Pushes to that branch then redeploy.

If the build times out, raise the timeout on the Cloud Build trigger.

## Open it
Visit the service URL and enter the access code, mail server, address and
app password.

## Limits
No user accounts or rate limiting yet. Keep the access code private.
Whether mail4cj verifies the mail server's TLS certificate is unchecked.
