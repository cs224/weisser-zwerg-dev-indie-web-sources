# weisser-zwerg.dev site

This repository contains the Eleventy-based source for `weisser-zwerg.dev`.

## Stack

- Node.js with npm
- Eleventy (`@11ty/eleventy`)
- Nunjucks, Markdown, HTML
- Sass and Bootstrap
- Firebase Hosting

## Local workflow

Install dependencies:

```bash
npm install
```

Start local development:

```bash
npm run serve
```

Build the production site:

```bash
npm run build
```

Serve the built output:

```bash
npm run serveht
```

### Create a CAR archive

After building, package the current `dist/` for IPFS:

```bash
npm run build
npm run car
```

`npm run car` uses the pinned `ipfs-car` 3.1.0 CLI and writes
`.build/releases/site-vYYYYMMDDTHHMMSS.car`, with the timestamp in UTC.
It prints the website's root CID. The CAR contains the
contents of `dist/` at its root, including hidden files and directories such as
`.well-known/`.

The command packages the existing build without rebuilding or uploading it.
Build first whenever the sources change. Releases are ignored by Git and kept
outside `dist/`, so subsequent builds preserve them. Filenames have one-second
precision. If a filename already exists, rerun the command a second later.
An unchanged build produces the same root CID even when the CAR filename changes.

### Choose deployment targets

Configure Firebase hosting, Filebase, and Pinner independently in
`deploy.config.sh`. The defaults enable Firebase and leave both IPFS services off.
Environment variables override those defaults for an individual run.

| Setting | Deploys to |
| --- | --- |
| `DEPLOY_WEBSITE` | Firebase Hosting |
| `DEPLOY_FILEBASE` | Filebase IPFS |
| `DEPLOY_PINNER` | Pinner IPFS |

```bash
# Firebase and both IPFS services
DEPLOY_FILEBASE=true DEPLOY_PINNER=true npm run deploy

# Pinner only
DEPLOY_WEBSITE=false DEPLOY_FILEBASE=false DEPLOY_PINNER=true npm run deploy
```

`DEPLOY_IPFS` still sets the Filebase switch if `DEPLOY_FILEBASE` is unset.

`npm run deploy` checks the selected tools and credential files and builds
`dist/` once. When either IPFS service is enabled, it creates one fresh CAR and
uploads that same file to each selected service. Once those uploads succeed, it
updates the configured IPNS names. With both IPFS services off, it skips CAR
creation. With all three targets off, it skips the build and deployment. A failed
step stops the command. Any earlier successful deployment remains published.

To deploy the existing `dist/` to Firebase directly, use `npm run deploy:website`.
The standalone deployment commands run independently of the switches for
`npm run deploy`.

### Deploy a CAR to Filebase

Filebase uses the existing IPFS bucket named by `FILEBASE_BUCKET` in
`deploy.config.sh`. Its private curl
configuration defaults to `$HOME/.config/filebase/ipfs.curl` and contains:

```text
aws-sigv4 = "aws:amz:us-east-1:s3"
user = "YOUR_FILEBASE_ACCESS_TOKEN:YOUR_FILEBASE_SECRET_KEY"
```

Keep this file outside Git with permissions `600`. Set `FILEBASE_CURL_CONFIG`
to use another path. See the [tested Filebase setup](src/posts/publishing-flux-basics.md#car-upload)
for account, bucket and credential instructions.

The upload uses the CAR filename in the bucket and `x-amz-meta-import: car` to
import the website directory. It checks that Filebase returns the CAR's root CID
and saves response headers and body next to the archive under `.build/releases/`.
The latest archive is selected by its UTC filename, rather than modification time.

To upload the latest existing CAR and update IPNS without rebuilding or deploying
to Firebase:

```bash
npm run deploy:ipfs
```

Pass `-- CAR_FILE` to upload a specific archive.

### Update the Filebase IPNS name

Create the name once in the Filebase console with a CID already uploaded to
your IPFS bucket. Set `FILEBASE_IPNS_LABEL` to its Filebase label. This site's
default is `weisser-zwerg`. The update uses `$HOME/.config/filebase/ipns.curl`,
with a Bearer header derived from the same access key pair as `ipfs.curl`.
See the [IPNS setup instructions](src/posts/identity-rehearsal.md#set-up-an-ipns-name-in-filebase).
Keep that file outside Git. Set `FILEBASE_IPNS_CURL_CONFIG` to use a different path.

The IPNS update uses the CID just verified by the CAR upload. For the initial
upload before creating the name, or for a release that should leave the name
alone, set an empty label:

```bash
FILEBASE_IPNS_LABEL= npm run deploy:ipfs
```

To point the configured name at a CID already pinned in Filebase, including
when retrying an IPNS update after a successful CAR upload, pass that CID directly:

```bash
npm run deploy:ipns -- UPLOADED_ROOT_CID
```

### Deploy a CAR to Pinner

Save your Pinner API token in `$HOME/.config/pinner/ipfs.curl` with permissions
`600`. Set `PINNER_CURL_CONFIG` to use another path.

```text
header = "Authorization: Bearer YOUR_PINNER_API_TOKEN"
```

The deploy checks that Pinner has pinned the CAR's root CID. To upload an
existing archive directly, run `npm run pinner:car:upload -- CAR_FILE`.

Pinner deployments update the IPNS name for the local key label
`weisser-zwerg` by default. Import the key once with
`npm run pinner:ipns:import -- weisser-zwerg`. The update uses the
corresponding public `.pub` file and the Pinner API token. Set
`PINNER_IPNS_LABEL` to use another imported key, or set `PINNER_IPNS_LABEL=`
for pinning only.

### Route deployment through a SOCKS5 proxy

To use the [NymVPN SOCKS5 proxy](https://github.com/cs224/docker-nymvpn-socks5),
add these lines to the `ipfs.curl` file for each IPFS service you use.

```text
proxy = "socks5h://127.0.0.1:1090"
noproxy = ""
```

Put a `#` at the start of both lines to skip this proxy. For Filebase, edit
`$HOME/.config/filebase/ipfs.curl` and [regenerate `ipns.curl`](src/posts/identity-rehearsal.md#set-up-an-ipns-name-in-filebase)
to apply the same settings to name updates. Pinner reads
`$HOME/.config/pinner/ipfs.curl` for both operations.

## Dependency and security updates

This project is npm-managed. The update workflow should distinguish between:

1. routine updates within the semver ranges already declared in `package.json`
2. security remediations
3. deliberate major-version upgrades

### Inspect what is outdated

```bash
npm outdated
npm audit
```

Use:

- `npm outdated` to compare installed, wanted, and latest versions
- `npm audit` to inspect known vulnerabilities

### Apply safe updates first

```bash
npm update
npm audit fix
npm install
```

Use:

- `npm update` to move dependencies to the highest version allowed by the existing ranges
- `npm audit fix` to apply semver-compatible security remediations
- `npm install` to refresh `node_modules` and `package-lock.json`

### Review broader upgrades

This repository already includes `npm-check-updates` helper scripts:

```bash
npm run ncu
npm run ncua
npm run ncu-u
npm install
```

Use:

- `npm run ncu` to inspect minor upgrades
- `npm run ncua` to inspect all available upgrades, including major versions
- `npm run ncu-u` to rewrite `package.json` with newer allowed versions
- `npm install` afterwards to regenerate the lockfile

Do not treat major upgrades or `npm audit fix --force` as routine maintenance. Those can change runtime behavior and should be reviewed as intentional dependency changes.

### Dependabot policy

Dependabot alerts and automated updates are intentionally disabled for this repository. The project currently has no CI pipeline that could validate automatically generated dependency pull requests, so dependency and security maintenance remains a manual process.

Use `npm run ncu` and `npm run ncua` to review available updates, `npm audit` to identify known vulnerabilities in the resolved dependency tree, and the clean-install and build checks below before accepting dependency changes. Reconsider enabling Dependabot if CI coverage is added in the future.

## What to watch out for

- Commit `package.json` and `package-lock.json` together.
- `npm update` does not cross the version ranges declared in `package.json`.
- `npm audit fix --force` may introduce breaking changes.
- Transitive dependency changes can still affect runtime behavior.
- Eleventy 3.x requires Node.js 18 or newer.
- `npm test` is currently a placeholder and does not validate the site.
- Markdown math is rendered by `@vscode/markdown-it-katex`; malformed formulas fail the production build.
- `npm run build` sets `NODE_ENV=production`, which can trigger webmention fetch logic if `WEBMENTION_IO_TOKEN` is configured.
- Firebase deploy commands require the Firebase CLI and project access.

## What to verify after updates

Run a clean install and rebuild:

```bash
npm ci
npm run build
```

Then verify:

- Eleventy still builds without template or plugin errors
- Sass still compiles
- pages render correctly in `dist/`
- feed generation still works
- syntax highlighting still works
- TOC generation still works
- custom filters and shortcodes still behave correctly

Optional local verification:

```bash
npm run check-links
npm run check-links:external
```

Both link checks use Linkinator and report only errors. Run the production build first. `check-links` is the fast, deterministic check for generated pages, URL fragments, and CSS resources; it skips external HTTP(S) URLs. `check-links:external` performs the slower network-dependent scan and excludes protocol endpoints that do not accept an unauthenticated `GET` request. External results can still depend on network availability and remote-site bot protection.

## Current LiquidJS security status

Security advisories have reported path traversal, arbitrary file-read, remote-code-execution, and resource-exhaustion vulnerabilities in older `liquidjs` releases.

Repo-specific status:

- Eleventy depends on `liquidjs` transitively.
- The lockfile previously resolved vulnerable `liquidjs` releases through Eleventy.
- Eleventy 3.1.6 declares `liquidjs` `^10.27.0`, which allows npm to resolve patched 10.x releases without a repository override.
- Verification on 2026-09-16: the lockfile resolves `liquidjs` to `10.29.0`, and `npm audit` no longer reports a `liquidjs` advisory.
- `@remy/webmention` was replaced with `@aciccarello/webmention` 2.0.0 to remove its obsolete dependency chain. The scoped npm override keeps this package on Yargs 17.7.2 because its current CommonJS CLI still uses the singleton API removed in Yargs 18.
- Verification on 2026-09-16: `npm audit` reports zero vulnerabilities.

To verify this status after dependency updates:

```bash
npm install
npm ci
npm run build
```

After that, confirm the lockfile resolves `liquidjs` to `10.29.0` or newer.
