---
layout: "layouts/post-with-toc.njk"
title: "A Publishing Identity Rehearsal: Building a Presence Step by Step"
description: "I use my existing identity to rehearse publishing under a pen name and give readers one place to find my work if a website or profile disappears."
seodescription: "Set up Nostr and Hive profiles, publish a website through IPFS and conventional hosting, and give readers a stable identity card on Arweave."
creationdate: 2026-12-10
keywords: pen name, pseudonymity, independent publishing, Nostr, Hive, IPFS, IPNS, ENS, DNSLink, Namefi, Arweave, ArNS
date: 2026-12-10
tags: ['post']
---

## Rationale

In [Identity Revisited](../identity-revisited/), I explored what establishing and maintaining a publishing presence involves.
Here I will work through the actual tasks, using `weisser-zwerg.dev` as if I were setting it up today.
This existing presence is readily connected to me; the rehearsal will also help me clean up and extend it.

We will start with [Nostr](../publishing-nostr-basics/), without payments, a cryptocurrency wallet, or a blockchain.
From there, we will add a website, publish it through conventional hosting and as a CAR archive on IPFS, and connect the profiles and names through which readers can find me.
A public persona YAML file and a small [linktr.ee](https://linktr.ee/)-style identity directory will bring those presences together and lay the groundwork for a future [POSSE](https://indieweb.org/POSSE) workflow.

Each step will focus on what to do and how to check the result.
I will link to the earlier articles for detailed explanations and introduce more involved tools and services as we need them.

## Before We Start: What a Serious Setup Would Require

**This walkthrough is a toy example for learning the publishing workflow.**
A persona that needs stronger separation from its author's everyday identity should establish that separation before creating accounts, funding wallets, or registering names.

1. **Separate the working environment.**
   Use the [dedicated workstation described in Identity Revisited](../identity-revisited/#a-workstation-that-makes-separation-practical), with its own browser state, credentials, recovery arrangements, and backups.
   Always use the chosen privacy route for browsing, wallet connections, DNS, and publishing commands, and use a VPN kill switch or similar mechanism to block direct internet access if that route fails.
2. **Separate browser state and wallet credentials.** Create a dedicated Brave profile and use its Tor windows for browsing and account registration from the outset.
   Brave blocks wallet access in Tor windows, so use an ordinary window in that profile for wallet operations only after verifying that both browser and wallet traffic follow the external privacy route described below.
   Create a fresh wallet for the persona with its own recovery phrase and a [shielded ZEC account](../bip39-bip32-key-derivation/#a-positive-surprise:-cake's-shielded-zcash-in-brave).
   Keep everyday logins and browsing in the everyday profile to limit [correlation between logged-in sessions and other private activity](../digital-civil-rights-networking-i/#a-word-of-caution).
   This is also why I favour [separate network routes for individual tabs, as supported by Orivon](../digital-civil-rights-nextcloud-i/#orivon:-a-web3-browser-with-integrated-nym-mixnet-routing).
3. **Choose a funding route.** Buy ZEC through a KYC exchange and withdraw to your everyday wallet's shielded account; if only transparent withdrawals are available, receive and shield the funds there first.
   Then make a fully shielded transfer within the same shielded pool to the persona wallet, operated through its protected environment.

   > Earning cryptocurrency, for example [NYM node rewards](../digital-civil-rights-networking-i/#nym-mixnet:-operating-your-own-nym-node), provides another funding route, with hosting payments and reward addresses to account for.

4. **Convert funds for the chosen services.** [Brave Wallet's NEAR Intents integration](https://brave.com/blog/near-intents/) supports swaps from shielded ZEC into ETH and SOL.

   * Use ETH on Ethereum for the [ENS App](https://support.ens.domains/en/articles/17133064-which-tokens-and-networks-can-i-pay-with), which swaps it to USDC for registration, and retain some ETH for later record changes.
   * The [ar.io Console](https://docs.ar.io/build/guides/working-with-arns/buy-manage-arns-console) can use SOL on Solana to buy credits for an ArNS name; SOL also pays fees for managing it. My [cross-chain swaps article](../cross-chain-swaps/) explains the underlying mechanisms.

> **Caveat: Brave Wallet in Tor windows.** Brave [explicitly blocks wallet access in Tor windows](https://github.com/brave/brave-core/blob/v1.100.62/browser/brave_wallet/brave_wallet_context_utils.cc), even when wallet access is enabled for ordinary private windows.
> Its [review warns about linking private and ordinary sessions by reusing a wallet address](https://github.com/brave/brave-core/pull/21756#discussion_r1479095836).
> With a fresh persona wallet used **only through Tor**, I find that blanket restriction unhelpful; it should be configurable.
>
> An alternative is to use ordinary windows in the dedicated profile and route browser and wallet traffic through an external SOCKS5 proxy, such as my [docker-nymvpn-socks5 project](https://github.com/cs224/docker-nymvpn-socks5).
> This uses NymVPN in place of Tor, with the same rule of using the chosen route consistently.
> The proxy is opt-in: verify that DNS, wallet, and swap requests use it too, and block direct fallback separately.

> [Shielded transfers](https://zips.z.cash/zip-0315) reduce the public transaction trail, but may not make [backward cross-correlation](../digital-civil-rights-networking-i/#a-word-of-caution) impossible.
> The complete arrangement needs validation before relying on it for anonymity.

**For this rehearsal, I will use my everyday wallet.**
The links it creates to me are part of this toy example.

## Setting Up our Publishing Identity

### Nostr

We will start by setting up a Nostr identity and public profile.
The [Nostr walkthrough](../publishing-nostr-basics/) provides the background and detailed commands; here we will apply them to this persona.

> Nostr alone may cover your publishing needs. You can publish both short notes and long-form articles through free public relays, without running a website or paying for hosting.

#### Install the Command-Line Tools

This rehearsal uses [nak v0.22.3](https://github.com/fiatjaf/nak/releases/tag/v0.22.3) for the Nostr operations.
We will keep its executable in `~/tmp/identity-rehearsal/nostr/bin/`, with separate `bin/` directories for other platforms as we introduce them.
The examples assume that `curl` and `jq` are available as shared system tools.

On **Linux x86-64**, download the release binary, verify its checksum, and install it:

```bash
(
  set -e -o pipefail
  install -d -m 700 "$HOME/tmp/identity-rehearsal"
  install -d -m 755 "$HOME/tmp/identity-rehearsal/nostr/bin"
  nak_download="$(mktemp)"
  trap 'rm -f "$nak_download"' EXIT

  curl -fL https://github.com/fiatjaf/nak/releases/download/v0.22.3/nak-v0.22.3-linux-amd64 -o "$nak_download"
  printf '2eb9a16f86c865275983459b2c705d22d5dfbcf527026a279449cbf204d164fe  %s\n' "$nak_download" | sha256sum --check
  install -m 755 "$nak_download" "$HOME/tmp/identity-rehearsal/nostr/bin/nak"
)
```

Add the directory to the front of your `PATH` and check which executable is selected:

```bash
export PATH="$HOME/tmp/identity-rehearsal/nostr/bin:$PATH"
command -v nak
nak --version
```

The path should point into the rehearsal directory, and the version should be `v0.22.3`.
For Bash, add the same `export PATH=...` line to `~/.bashrc` to make it available in future terminals.
Add the other platforms' `bin/` directories in the same way as we introduce their tools.

#### Create a Nostr Identity

A [Nostr identity](../publishing-nostr-basics/#create-a-key-pair-and-derive-its-public-identity) starts with a key pair.
The secret key authorizes publication; the public key identifies the author.
Generate the key locally and save it in a private directory alongside `bin/`:

```bash
nostr_key_dir="$HOME/tmp/identity-rehearsal/nostr/keys"
(
  set -e -o pipefail
  set -o noclobber
  umask 077
  install -d -m 700 "$nostr_key_dir"

  nak key generate > "$nostr_key_dir/identity.hex"
  nak key public < "$nostr_key_dir/identity.hex" > "$nostr_key_dir/identity.pubkey.hex"
  nak encode npub < "$nostr_key_dir/identity.pubkey.hex" > "$nostr_key_dir/identity.npub"
  cat "$nostr_key_dir/identity.npub"
)
```

The output is your public identifier, beginning with `npub1`.

> `identity.pubkey.hex` contains the same public key in hexadecimal; both forms can be shared.

The `noclobber` setting makes the block refuse to overwrite existing files.

**`identity.hex` contains the unencrypted secret key.**
Keep it private and out of Git, and back it up securely before publishing.
These commands run locally.

For one-off tasks such as completing a profile, I recommend using graphical interfaces in this rehearsal.
The nos2x browser signer holds the secret key in the extension; web clients request your public key and signatures.

1. **Install nos2x.** Open your persona's Brave or Chrome browser profile and install [nos2x from the Chrome Web Store](https://chromewebstore.google.com/detail/nos2x/kpgefcfmnafjgpblomihpgmejjdanjjp).
2. **Import the identity you just created.** Right-click the extension icon and open **Options**. Open `~/tmp/identity-rehearsal/nostr/keys/identity.hex` in a local text editor, copy its 64 hexadecimal characters into nos2x's **private key** field, and click **save**.
3. **Connect to Primal.** Visit [Primal](https://primal.net/), choose the browser-extension login option, and approve the connection request in nos2x. We will use Primal for short notes and conversations: microblogging.
4. **Connect to YakiHonne.** Visit [YakiHonne](https://yakihonne.com/) in the same browser profile, choose extension login, and approve its request in nos2x. We will use YakiHonne for long-form articles.
5. **Choose your relays.** In YakiHonne's settings, open the content-relay configuration. Add these addresses with both **reading and writing** enabled, save the list, and approve the signing request in nos2x:

   * `wss://relay.damus.io`
   * `wss://nos.lol`
   * `wss://nostr.mom`

   This is the starter set from the [longer walkthrough](../publishing-nostr-basics/#select-a-few-relays); `nos.lol` and `nostr.mom` currently advertise the same operator key.
   Check Primal's **Settings → Network** and add any missing addresses there too, then check both clients' relay connection indicators.
6. **Complete your public profile.** Use either client's profile editor to set your name, display name, picture, and biography, plus your website if you already have one. Save the changes and approve the signing request in nos2x. Check that both clients use the `npub` saved in `identity.npub`.

Both clients use the same Nostr identity, and the profile information is published through Nostr.

> You can open my public profile on
> [Primal](https://primal.net/p/npub1aetd7ckmj9ptefjqkgc4sanss06dqezwmttd7vcxeekd8r3fmg5s94m4ac),
> [YakiHonne](https://yakihonne.com/profile/nprofile1qqswu4klvtdezs4u5eqtyv2cwecg8axsv38d44klxvrvumxn3c5a52gat2dlt), or
> [Nosta](https://nosta.me/npub1aetd7ckmj9ptefjqkgc4sanss06dqezwmttd7vcxeekd8r3fmg5s94m4ac).
>
> `npub1aetd7ckmj9ptefjqkgc4sanss06dqezwmttd7vcxeekd8r3fmg5s94m4ac`

The [earlier walkthrough](../publishing-nostr-basics/#publish-the-profile-settings) provides the equivalent profile setup with `nak` for readers who want the command-line details.

### Hive

Hive requires an existing account to [register a new account on the blockchain](../publishing-hive-basics/#an-account-must-be-created-by-another-account).
For this rehearsal, I recommend [HiveDex signup](https://hivedex.io/signup), the service I used successfully to create `@cs224`.
The signup currently quotes **US$0.49**, payable in cryptocurrencies including ETH, USDC, USDT, and SOL.
This step therefore needs the funded wallet described above, with enough funds for the purchase and the payment network's fees.

1. **Register an account.** Follow the HiveDex signup wizard, choose an available account name, and pay from your wallet. Use the exact currency, network, and amount specified at checkout.
2. **Back up your credentials.** Save the master password and the owner, active, posting, and memo keys securely before leaving the wizard.The [key roles explained in the Hive walkthrough](../publishing-hive-basics/#several-authorities-instead-of-one-all-powerful-key) describe what each one permits.
3. **Set up Hive Keychain.** Install the browser extension through the [official Hive Keychain website](https://hive-keychain.com/) in your persona's browser profile. Set a local unlock password, add your Hive account name, and import its **posting private key** for publishing. Add the active key only when a financial or account-management operation requires it.
4. **Connect to the applications.** Open [PeakD](https://peakd.com/) and [Hive Blog](https://new.hive.blog/), choose their Keychain login options, and approve the requests in the extension. Use the same Hive account name in both.
5. **Complete your public profile.** Use the graphical profile settings to add your display name, picture, biography, and website if you have one. Review and approve the requested updates through Keychain.

PeakD and Hive Blog are two interfaces to the same Hive account and publications.
You can see my account as [@cs224 on PeakD](https://peakd.com/@cs224) or [@cs224 on Hive Blog](https://new.hive.blog/@cs224).
The [full Hive walkthrough](../publishing-hive-basics/) covers account creation, keys, Resource Credits, and command-line publishing in more detail.

### E-mail

A dedicated mailbox gives your persona its own contact address.
[Proton Mail offers a free plan](https://proton.me/mail/pricing) with a normal `@proton.me` address.
To set one up through its [Tor onion service](https://proton.me/blog/tor-encrypted-email):

1. **Open the official onion site.** In your persona's Brave profile, open a **Private Window with Tor** and use the onion link in [Proton's Tor setup instructions](https://proton.me/support/tor-setup).
2. **Create a free account.** Stay on the onion service, select the **Free** plan, and choose a username for your persona and a unique password. [Proton's account-creation guide](https://proton.me/support/create-a-free-email-account-address) explains the signup steps.
3. **Preserve access.** Save the Recovery Kit securely and set your persona's display name. Continue using the mailbox through Brave's Tor windows and keep its login and recovery arrangements separate from your everyday accounts.

> Proton may require [human verification](https://proton.me/support/human-verification), and Tor users are more likely to be offered only email or SMS verification.

I have not created a separate Proton account for this rehearsal; I will use my existing **`cs224@weisser-zwerg.dev`** address.

### Publish the Website via IPFS

We can publish the site to IPFS and share it through a gateway by CID or IPNS name before setting up a DNS domain of our own.

With ENS, we can even give the same site a memorable name such as `weisser-zwerg.eth` and share it at [weisser-zwerg.eth.limo](https://weisser-zwerg.eth.limo/).

#### Filebase

We will use [Filebase's free plan](https://filebase.com/free/) as the IPFS storage and pinning service for our website releases.
In your persona's Brave profile, open the [signup page](https://console.filebase.com/signup), enter your persona's details, the email address chosen above, and a unique password, then choose **Sign up with Email**.
Follow the confirmation link Filebase sends to that address to open the Filebase Console.
No credit card is required; [Filebase's signup guide](https://filebase.com/docs/get-started/sign-up) covers the details.

I already have a Filebase account and will reuse it for this rehearsal.

##### API Access and CAR Upload

We will use the [S3 CAR import already tested in the Flux/IPFS article](../publishing-flux-basics/#car-upload).
In the Filebase Console, create or select an **IPFS bucket**; when creating one, leave **Import Source** at **None**.
Then open [Access Keys → S3 API](https://console.filebase.com/keys) and copy the **Access token** and **Secret key**.
These are the credential pair used by the upload below.

Prepare a private curl configuration outside Git, then open it in a local text editor:

```bash
install -d -m 700 "$HOME/.config/filebase"
touch "$HOME/.config/filebase/ipfs.curl"
chmod 600 "$HOME/.config/filebase/ipfs.curl"
```

Enter your credentials and optional proxy settings in that file.

```text
aws-sigv4 = "aws:amz:us-east-1:s3"
user = "YOUR_FILEBASE_ACCESS_TOKEN:YOUR_FILEBASE_SECRET_KEY"
proxy = "socks5h://127.0.0.1:1090"
noproxy = ""
```

These lines use the [NymVPN SOCKS5 proxy described earlier](https://github.com/cs224/docker-nymvpn-socks5).
The `socks5h` scheme sends hostname resolution through the proxy, and `noproxy = ""` overrides any proxy exclusions from the environment.
If you want to skip this proxy, put a `#` at the start of both the `proxy` and `noproxy` lines.

Once we have built a CAR containing the website directory, including `index.html` and its assets, the upload will look like this.
Run it from the directory containing `site-v1.car` and replace the bucket name below with your own.
Use a new CAR filename for each release, such as `site-v1.car`, then `site-v2.car`, so earlier uploads remain available:

```bash
filebase_bucket="YOUR_IPFS_BUCKET"
filebase_car="site-v1.car"
filebase_sha256=$(sha256sum "$filebase_car" | cut -d ' ' -f 1)

curl --disable --config "$HOME/.config/filebase/ipfs.curl" \
  --fail-with-body --silent --show-error \
  --header "x-amz-content-sha256: $filebase_sha256" \
  --header 'Content-Type: application/vnd.ipld.car' \
  --header 'x-amz-meta-import: car' \
  --upload-file "$filebase_car" \
  --dump-header site-upload.headers \
  "https://s3.filebase.com/$filebase_bucket/$filebase_car"
```

The **`x-amz-meta-import: car`** header is essential: it imports the archive's blocks and exposes the website directory.
The returned **`x-amz-meta-cid`** header, saved in `site-upload.headers`, should match the CAR's directory root.
Open that CID through a gateway, for example `https://ipfs.filebase.io/ipfs/ROOT_CID/`.
For this gateway path, the site's asset and navigation links must resolve relative to that directory; the earlier article contains the complete working example and verification steps.

#### Adding IPFS to our Website Deployment

We extended our existing website's build and deployment commands.
From the [project](https://github.com/cs224/weisser-zwerg-dev-indie-web-sources)'s `site/` directory, we can now build, create a CAR, and upload it to Filebase:

```bash
npm run build
npm run car
FILEBASE_IPNS_LABEL= npm run deploy:ipfs
```

`npm run car` packages `dist/` into `.build/releases/site-vYYYYMMDDTHHMMSS.car`, using a UTC timestamp.
This directory is ignored by Git.
`npm run deploy:ipfs` uploads the latest CAR using the credentials prepared above and checks that Filebase returns its root CID.
The empty label skips the IPNS update while we set up the name.

For the complete workflow, use:

```bash
npm run deploy
```

This builds once, creates the CAR, deploys to Firebase, and uploads to Filebase.

> Once we set up the IPNS name and credentials in the next section, `npm run deploy` will also point the name at the new CID.

In `deploy.config.sh`, `DEPLOY_WEBSITE` and `DEPLOY_IPFS` independently enable the two targets.
Both default to `true` for this rehearsal; set either to `false` to skip that target.
The [project README](https://github.com/cs224/weisser-zwerg-dev-indie-web-sources/blob/master/site/README.md#deploy-to-firebase-and-filebase) covers configuration, credentials, and the individual commands.

> **Browse the release before setting up ENS.** Filebase's `/ipfs/<CID>/` path gateway puts the site in a subdirectory, so links like `/css/main.css` and `/posts/identity-rehearsal/` go to the gateway's root.
>
> Open [our release by CID on inbrowser.link](https://bafybeid5mklzksz4cv6prjvttfejrwdlt2gxdvsvm3gulyu7ap53cin5ti.ipfs.inbrowser.link/) (`https://bafybeid5mklzksz4cv6prjvttfejrwdlt2gxdvsvm3gulyu7ap53cin5ti.ipfs.inbrowser.link/`) instead. The CID is part of the hostname, so the site opens at `/` and those links resolve within it. The [Flux article explains how the service worker retrieves the files in your browser](../publishing-flux-basics/#why-ipfs.io-and-dweb.link-now-use-the-browser).

#### IPNS: A Stable Address for our Website

A changed website build has a new IPFS CID.
[IPNS (InterPlanetary Name System)](https://docs.ipfs.tech/concepts/ipns/) gives us a stable name whose target we can update.

The CAR contains one website snapshot. A separate signed IPNS record points to that snapshot's CID and includes a sequence number and an expiry.
The IPNS name comes from the signing key's public key, so each release can have its own CID while the name stays the same.

For this rehearsal we will use [Filebase's managed IPNS service](https://filebase.com/docs/ipfs/ipns-names), which includes one name on the free plan.
Filebase creates the signing key for our name. Once the name exists, each release takes two steps:

1. **Upload the CAR.** Filebase imports and pins the website. Check that the returned root CID matches the one from our local build.
2. **Update the IPNS name.** Send the verified CID to the Filebase Names API. Filebase signs a new record pointing to `/ipfs/NEW_CID` and publishes it to the [IPFS distributed hash table (DHT)](https://docs.ipfs.tech/concepts/dht/#ipns-records), where gateways can look it up.

With our own key we could sign the record as soon as we knew the CID. We publish it after the upload so readers can retrieve the new release as soon as the name points to it.

We will set our ENS name's content hash to `ipns://IPNS_NAME` once. That record can stay the same across releases.

```text
weisser-zwerg.eth → IPNS name → current IPFS CID → website files
```

> **Alternative: point ENS directly to IPFS.** We could set the [ENS content hash](https://support.ens.domains/en/articles/17452873-add-a-decentralised-website-to-your-name) to `ipfs://CID`. Each release with a new CID would then require another ENS transaction, signed by our wallet and paid for with gas.
> In our setup, the ENS record keeps pointing to the same IPNS name. The deploy script can update that name's target with a Filebase API call, so routine releases need neither a wallet interaction nor a gas fee.

Filebase [renews and republishes the record](https://filebase.com/blog/unveiling-names-a-dive-into-ipns-on-filebase/) between releases.
Caches can briefly continue to resolve the name to the previous CID.

##### Set Up an IPNS Name in Filebase

Have the `IPFS root CID` printed by the upload-only command above ready. Filebase's Names API accepts the same access key and secret we use for the CAR upload. It takes the pair as a Base64-encoded Bearer credential. See the [Platform API authentication docs](https://filebase.com/docs/platform-api/overview#authentication).

**In the console**, open **Names → Create Name**. Enter a label such as `weisser-zwerg` and paste the uploaded root CID. Let Filebase generate the key, then save the name. If you already have a name for the site, use that entry. See the [Filebase console walkthrough](https://filebase.com/blog/unveiling-names-a-dive-into-ipns-on-filebase/#creating-a-new-ipns-name).

Save the label for API updates and the public IPNS name (usually starting with `k51`) for ENS. To check that the name resolves, open `https://ipfs.filebase.io/ipns/IPNS_NAME/index.html` with your public name substituted and confirm you get the expected homepage. Allow a little time for the first record to propagate.

> **Browse the current release by IPNS.** [Open our IPNS name on inbrowser.link](https://k51qzi5uqu5djn5fjj8jnitaddicz2jj92z3jmejmm1mmwkj39055qjoa5jj9h.ipns.inbrowser.link/) (`https://k51qzi5uqu5djn5fjj8jnitaddicz2jj92z3jmejmm1mmwkj39055qjoa5jj9h.ipns.inbrowser.link/`). The name is part of the hostname, so root-relative links work here too. This URL stays the same as we point the name at new releases, even before we connect it to ENS.

**Generate `ipns.curl` from `ipfs.curl`.** Run this in Bash on Linux to derive the Bearer header and copy the `proxy` and `noproxy` lines, including commented-out lines.

```bash
(
  set +x
  set -e -o pipefail
  umask 077
  filebase_config="$HOME/.config/filebase/ipfs.curl"
  filebase_bearer=$(
    awk -F '"' '/^[[:blank:]]*user[[:blank:]]*=/ && $2 ~ /^[^:]+:.+$/ { printf "%s", $2; exit }' "$filebase_config" | base64 -w 0
  )
  if [[ -z "$filebase_bearer" ]]; then
    echo 'Expected user = "ACCESS_KEY:SECRET_KEY" in ipfs.curl.' >&2
    exit 1
  fi
  filebase_proxy_settings=$(awk '/^[[:blank:]]*(#[[:blank:]]*)?(proxy|noproxy)[[:blank:]]*=/' "$filebase_config")
  printf 'header = "Authorization: Bearer %s"\n%s\n' "$filebase_bearer" "$filebase_proxy_settings" >| "$HOME/.config/filebase/ipns.curl"
)
```

Keep `ipns.curl` private and outside Git. Its Base64 value contains the same credentials as `ipfs.curl`.
Make credential and proxy changes in `ipfs.curl`, then rerun the command to regenerate `ipns.curl`.

**Check the API credentials.** This read-only request verifies that `ipns.curl` works. The `network_key` in the response should match the public IPNS name shown in the console.

```bash
curl --disable --config "$HOME/.config/filebase/ipns.curl" --fail-with-body --silent --show-error https://api.filebase.io/v1/names
```

##### Point the IPNS Name at a New Release

To try the update manually, upload the new CAR with `FILEBASE_IPNS_LABEL= npm run deploy:ipfs` and use the verified `IPFS root CID` it prints. Set `filebase_label` to the label saved in the Filebase console and replace `YOUR_NEW_ROOT_CID` with that CID.

```bash
filebase_label=weisser-zwerg
filebase_cid=YOUR_NEW_ROOT_CID

(
  set -e
  filebase_payload=$(jq -nc --arg cid "$filebase_cid" '{cid: $cid}')
  curl --disable --config "$HOME/.config/filebase/ipns.curl" --fail-with-body --silent --show-error \
    --request PUT --header 'Content-Type: application/json' --data "$filebase_payload" \
    --write-out 'HTTP %{http_code}\n' "https://api.filebase.io/v1/names/$filebase_label"
)
```

A successful [Filebase update](https://filebase.com/docs/ipfs/ipns-names#update-a-name) returns `HTTP 204` with an empty body. Use the read-only request above to check the new `cid`. The `network_key` stays the same, and gateways may briefly serve the previous release from cache.

##### Automate the IPNS Update

Set `FILEBASE_IPNS_LABEL` in `deploy.config.sh` to the label from the Filebase console. `npm run deploy` and `npm run deploy:ipfs` then use `ipns.curl` to update the IPNS name once Filebase confirms the uploaded CAR's root CID.

For a release already uploaded to Filebase, use `npm run deploy:ipns -- UPLOADED_ROOT_CID` to update the name directly. See the [project README](https://github.com/cs224/weisser-zwerg-dev-indie-web-sources/blob/master/site/README.md#update-the-filebase-ipns-name) for configuration details.

#### Connect the ENS Name

In the [ENS App](https://app.ens.domains/), connect the wallet that should own the name, search for an available `.eth` name, choose a registration term, and approve the payment in your wallet. I reused `weisser-zwerg.eth` from the [Flux article's ENS walkthrough](../publishing-flux-basics/#ens-names), which covers the record change and gateway checks in more detail.

Open the name and choose **Edit Profile → Advanced → Edit records here → Content hash**. Enter `ipns://` followed by the public IPNS name from Filebase. For `weisser-zwerg.eth`, I used this value.

```text
ipns://k51qzi5uqu5djn5fjj8jnitaddicz2jj92z3jmejmm1mmwkj39055qjoa5jj9h
```

Preview and publish the change, then approve the Ethereum transaction in your wallet. After it confirms, check [weisser-zwerg.eth.limo](https://weisser-zwerg.eth.limo/).

> **Allow about five minutes.** [eth.limo caches ENS lookups](https://eth-limo.gitbook.io/documentation/introduction/what-is-eth.limo/gateway-basics#caching), so it may keep serving the previous release briefly after the transaction confirms.

The site now displays and navigates as it does on Firebase. `eth.limo` serves it at the hostname's root, so paths starting with `/` resolve within the site.

#### Your Website Is Live

Congratulations! You now have a public website for your publishing persona.
Readers can find your work under your chosen pen name through conventional hosting or through ENS and IPFS.
You can keep sharing the same ENS address as you publish new releases.

### Add a DNS Name

#### Namefi

We used [Namefi](https://namefi.io/) to register `weisser-zwerg.net` as a conventional DNS domain and hold it as an NFT. The [Flux article](../publishing-flux-basics/#namefi) explains how Namefi combines the two.

##### Register the Domain and Receive the NFT

Sign in with the persona's wallet, add an available domain to the cart, and choose the wallet and network that should receive the NFT. I chose **Base**, an Ethereum layer 2 that uses ETH for gas.

> **NFSC (Namefi Service Credits)** works like [Turbo credits in the Arweave walkthrough](../publishing-arweave-ario-basics/#turbo). You top up a prepaid balance and spend it on Namefi services such as domain registration and renewal. **Add NFSC** lets you top up with crypto. Namefi also documents [charging a saved credit card for a registration order](https://docs.namefi.io/docs/openapi/orders/registerDomain).

My NFSC balance was zero. In **Add NFSC**, I used ETH on Ethereum mainnet to buy $13 in credits, then paid the $12.52 registration order with those credits. The checkout let me choose the top-up network separately from the NFT's receiving network.

Once the order showed **Completed**, **Manage → General → Ownership** displayed the token ID and a link to the [NFT on BaseScan](https://basescan.org/nft/0x0000000000cf80E7Cf8Fa4480907f692177f8e06/55572852188261673770965641403204602226444121542064273125314710632774156460239). I selected **Base** in MetaMask and used **NFTs → Import NFT** with the contract address and token ID from BaseScan.

##### Verify an Email Address to Manage DNS

I was able to register the domain with my wallet identity alone.
To edit DNS records, nameservers, or DNSSEC, though, Namefi asked me to provide and verify an email address.
I used `cs224@weisser-zwerg.dev`.

> You could use the persona's `@proton.me` address from the [email setup](#e-mail) section earlier.

Namefi's nameservers were already authoritative for the domain.
Its DNS editor supports the usual website and mail records, so we can use its hosted DNS for this rehearsal.

##### Add DNSLink

Under **Manage → DNS records → + → TXT Record**, create a record named `_dnslink`.
Leave the TTL at its default and enter `dnslink=/ipns/IPNS_NAME` as the value, substituting the same public IPNS name we used for ENS.
Check the record through a public resolver.

```bash
dig @1.1.1.1 +short TXT _dnslink.weisser-zwerg.net
```

I opened [weisser--zwerg-net.ipns.inbrowser.link](https://weisser--zwerg-net.ipns.inbrowser.link/) and confirmed that the site loads.
The gateway gives the site its own hostname, so root-relative paths such as `/posts/` resolve within the site.
[DNSLink](https://docs.ipfs.tech/concepts/dnslink/) and ENS both follow the same IPNS name, so a single IPNS update publishes each release through both routes.

##### Add an A Record for the Website

Add `weisser-zwerg.net` as a custom domain at your web host so it can serve the site with an HTTPS certificate for that name.
In Namefi, open **Manage → DNS records** and replace the parking `A` record at `@` with the IPv4 address your host provides.

I used [Firebase Hosting's custom-domain setup](https://firebase.google.com/docs/hosting/custom-domain) to connect `.net` to the site that already serves `weisser-zwerg.dev`.
[weisser-zwerg.net](https://weisser-zwerg.net/) now works over HTTPS.
Namefi serves both the `A` record for the web host and the `_dnslink` TXT record for IPFS.

#### Unstoppable Domains as an Alternative

I used Unstoppable Domains for [a `.brave` name in the Flux article](../publishing-flux-basics/#unstoppable-domains:-.brave).

> The **Manage Website** screen for my `.brave` name only accepts an IPFS hash. To make `weisser-zwerg.brave` follow new releases, I used [Unstoppable Domains' documented method for editing records on-chain](https://docs.unstoppabledomains.com/web3/smart-contracts/quick-start/manage-domain-records).
> In [PolygonScan → Contract → Write as Proxy](https://polygonscan.com/address/0xa9a6A3626993D487d2Dbda3173cf58cA1a9D9e9f#writeProxyContract), I used `setMany` to clear the two IPFS fields (`dweb.ipfs.hash` and `ipfs.html.value`) and set `browser.redirect_url` to [weisser-zwerg.eth.limo](https://weisser-zwerg.eth.limo/) in one transaction.
>
> These are the three fields I entered in `setMany`.
>
> ```text
> keys:    ["browser.redirect_url","dweb.ipfs.hash","ipfs.html.value"]
> values:  ["https://weisser-zwerg.eth.limo/","",""]
> tokenId: 91294366195932053140318495695589293207052397514256652138511155194498426680911
> ```
>
> For your own `.brave` name, use its token ID and replace the first value with your destination URL. The two empty strings clear the IPFS records.
>
> The redirect works in Brave. The destination already follows our IPNS name, so the usual IPNS update is enough for future releases.

The interface suggested that you could use Unstoppable Domains for conventional `.com` or `.net` domains much as we used Namefi.
I left that setup untested in this rehearsal.

Its [DNS editor](https://support.unstoppabledomains.com/support/solutions/articles/48001248014-how-to-update-dns-records) supports `A` and `TXT` records, so the same web-hosting and `_dnslink` setup should work with its default nameservers.
You can also [delegate to your own or another provider's nameservers](https://support.unstoppabledomains.com/support/solutions/articles/48001255156).

These reports may help if you want to give it a try.

* [Andrew Allemann's test drive](https://domainnamewire.com/2025/08/19/test-driving-unstoppable-domains-as-a-domain-registrar/) covers registering `.com` names.
* [NameMaxi's partner walkthrough](https://blog.namemaxi.com/blog/transfer-unstoppable-domains-to-own-wallet) covers moving a tokenized DNS name to a wallet you control.

#### FreeDNS

I used [FreeDNS](https://freedns.afraid.org/) to set up a hostname for my [Nym node](<../digital-civil-rights-networking-nym-node-operator-guide-2026/#research-and-select-a-virtual-private-server-(vps)-provider>).
The [free signup](https://freedns.afraid.org/signup/?step=2) asks for a name and an email address. You activate the account by email, with no KYC check.

For this rehearsal, you could pick a free subdomain from the [shared registry](https://freedns.afraid.org/domain/registry/). A shared hostname depends on its parent domain's owner keeping the domain available.
If you already own a domain, you can also delegate its DNS to FreeDNS and add the `A` and `_dnslink` TXT records there.

#### Managed Reverse Proxy

A managed reverse proxy can give us a public HTTPS hostname such as `penname.provider.example` and forward requests to a web host or an IPFS gateway.
The provider handles DNS and HTTPS for that name. Readers keep the same address in their browser even if we change the upstream.

A managed proxy fits this rehearsal if the persona can sign up for and operate it pseudonymously, for example with a wallet login or a dedicated email address.
I left these services untested in this rehearsal and include them here as options to explore.

For readers, [Encrypted Client Hello (ECH)](https://www.rfc-editor.org/rfc/rfc9849.html) encrypts the requested hostname in the TLS handshake.
On a shared proxy, an outside observer sees the proxy's IP address and a common public name. The proxy still knows which site to serve.
This requires ECH support at both ends and encrypted DNS to keep the lookup private.
The [shared-gateway example in the Reverse Nextcloud article](<../censorship-resistant-reverse-nextcloud-for-identity-free-publishing/#extensions-(optional)>) explores that idea in more detail.

* [Cloudflare Workers](https://developers.cloudflare.com/workers/examples/respond-with-another-site/) can fetch an upstream site and serve it on a [`workers.dev` hostname](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/). Cloudflare also documents [ECH for its proxied DNS zones](https://developers.cloudflare.com/ssl/edge-certificates/ech/).
* [Vercel](https://vercel.com/kb/guide/can-i-use-a-proxy-on-top-of-my-vercel-deployment) provides a `vercel.app` hostname and proxies external origins through rewrites. It [enables ECH selectively](https://vercel.com/changelog/encrypted-client-hello-now-supported-on-vercel-cdn) for domains managed by Vercel DNS.
* [Netlify](https://docs.netlify.com/manage/routing/redirects/rewrites-proxies/#proxy-to-another-service) can proxy an upstream with a `200` rewrite on its [included HTTPS hostname](https://docs.netlify.com/manage/domains/secure-domains-with-https/https-ssl/). ECH support for that hostname remains unverified.

For ECH, check the `HTTPS` DNS record for the exact hostname you plan to share. An `ech=` parameter advertises the configuration to browsers.

### Publish the Website via Hosting

Conventional hosting comes later in this walkthrough because serving the site under our own hostname takes some DNS setup.
We first need a DNS name we can manage, then we need to point its records to the web host and configure HTTPS for that hostname.

In this rehearsal, I used the existing Firebase Hosting site and [connected `weisser-zwerg.net`](#add-an-a-record-for-the-website) through Namefi DNS.
With `DEPLOY_WEBSITE=true`, `npm run deploy` publishes the build to Firebase.

The [FluxCloud walkthrough](../publishing-flux-basics/#learning-flux-nginx-by-foot) shows how I served a static website with nginx.
You can also run nginx on a VPS rented through one of the [hosting intermediaries described in that article](../publishing-flux-basics/#privacy-through-intermediaries).

## Publish an Identity Card (LinkTree)

The identity card gives readers one stable address for the persona.
It lists where I publish and how to reach me.
If a website, profile, or contact address changes or stops working, readers can return to the card to find the current links.

Both the homepage and the card read from `site/identity.yaml`.
Under `references`, each entry can have a copyable `value` and a list of browser links. For example, Nostr has one public key and links to Primal, YakiHonne, and Nosta.
`homepage.identities` selects the short **My Web Identities** list. Each entry uses its first link.
`identity_card.sections` groups the references on the card and sets their display order.

From the `site` directory, run `npm run identity:card` and open `.build/identity-card/index.html` to preview the card. The HTML file includes its CSS and logo.

1. Open the [upload page in the AR.IO Console](https://console.ar.io/upload) and sign in. Drop `.build/identity-card/index.html` onto the page and upload it. When it finishes, click **Copy TX ID**. At 18.1 KiB, the card fits within Turbo's [105 KiB free-upload limit](../publishing-arweave-ario-basics/#check-whether-the-free-allowance-covers-the-uploads) if you have allowance left.
2. In the same console, [set the ArNS undername](../publishing-arweave-ario-basics/#prepare-the-record-in-the-console). Under `weisser-zwerg`, I entered `linktree` as the undername, selected **Arweave**, and pasted the copied ID into **Target**.

The homepage's **All identities** link now opens the live card at [`linktree_weisser-zwerg.ar.io`](https://linktree_weisser-zwerg.ar.io/). When the contact details change, upload the rebuilt card and point the same undername to its new ID. Readers keep their bookmark.

## Conclusion

A Nostr profile is enough to start publishing notes and articles under a pen name.
For readers who prefer an ordinary HTML website, we can publish the same pages through an IPFS gateway, a conventional web host, or both.

On IPFS, ENS gives readers a name they can remember, [`weisser-zwerg.eth`](https://weisser-zwerg.eth.limo/), and IPNS lets us update the site behind it with each release.
I used a wallet for ENS and an email address for Filebase. The [wallet-based Filecoin setup from the earlier walkthrough](../publishing-flux-basics/#filecoin) at [pin.filecoin.cloud](https://pin.filecoin.cloud/) could let us pin the site without giving the storage provider an email address.

For conventional hosting under our own domain, we need DNS records that point readers to the web host.
I registered `weisser-zwerg.net` through Namefi with my wallet. To edit its DNS records, the only additional detail Namefi asked me for was a verified email address. I could have used one belonging to the pen name.

The [identity card on Arweave](https://linktree_weisser-zwerg.ar.io/) gives readers one address to bookmark for all of these routes. If a host goes away or I move to a different social platform, I can update the card and readers can still find me.

I used an identity already linked to me. If your pen name needs to stay separate from your everyday identity, set up its own working environment before you create the first key or account.

## Appendix

### IPFS Site QA

While testing the `inbrowser.link` gateway, I sometimes saw the homepage load while links to articles returned errors.
[IPFS Site QA](https://github.com/cs224/ipfs-site-qa) opens the published site in a fresh Chrome session, tries a direct link to a deep page and a click from the homepage, and checks that the local stylesheets load.
It also retrieves every HTML file and image through the browser gateway and checks that the bytes match the local build.

With Node.js 22 or later and Google Chrome installed, clone the QA project beside the website checkout and run it after deploying.

```bash
cd ~/workspaces
git clone https://github.com/cs224/ipfs-site-qa.git
cd ipfs-site-qa
npm ci
npm run qa
```

By default, the command uses `../weisser-zwerg-dev-indie-web-sources/site/dist/` and reads the IPNS name from the sibling site's `identity.yaml` to form the `.ipns.inbrowser.link` URL.
Use the `dist/` from the release you published. To check another site or a specific CID, pass the build directory and gateway URL with `--dist` and `--url`.
The report gives separate totals for HTML and images, lists any failing URLs, and exits with a nonzero status if a check fails.

### Bootstrapping E-Mail

Namefi asks for a verified email address before we can edit DNS.
If we want our permanent mailbox to use that same domain, we need a separate inbox to receive the first verification message.
For a pen name separate from our everyday identity, the sequence could look like this.

1. **Get a private starter inbox.** Try the [Proton signup through Tor](#e-mail).
   If verification would require using our everyday email or phone number, we could arrange a receive-only mailbox through a [privacy-focused intermediary](../publishing-flux-basics/#privacy-through-intermediaries).
   The service needs a way to sign up without the inbox we are trying to obtain.
2. **Set up mail on our own domain.** Use the starter inbox to verify the Namefi account.
   Then run a mail server such as [Mailu](../digital-civil-rights-mailu/) on a VPS that permits SMTP and point the domain's `MX` record in Namefi DNS at that server.
3. **Move the account email.**
   Test sending and receiving at the new address before switching the verified Namefi email.
   Keep access to the starter inbox until the switch is confirmed.
   Keep a recovery route outside the new domain so that we can still reach the registrar if our own DNS or mail server goes down.

### Pinner

After getting the Filebase setup working, I tried Pinner as a second place to pin the same CAR.

[Pinner](https://pinner.xyz/) is an IPFS pinning and static website hosting service from [Lume Web](https://lumeweb.com/).
Its [IPFS pins are backed by Sia](https://pinner.xyz/pin/), a decentralized storage network.

> [Filebase also used Sia for its IPFS pins](https://filebase.com/blog/introducing-support-for-ipfs-backed-by-decentralized-storage/) before retiring the integration in 2023.

I use Pinner alongside Filebase to pin the same CAR. Each release keeps the same IPFS CID across both services, and readers can retrieve it from either provider.

#### Wallet Sign-In Without KYC

I opened the [Pinner dashboard](https://account.pinner.xyz/) and signed in with MetaMask.
I got 10 GB of free storage using just my wallet, without providing an email address or going through an identity check (KYC).

> **MetaMask session expiry.** In my test, the dashboard session expired about 30 seconds after sign-in.
> See [the bug report](https://github.com/LumeWeb/portal-plugin-dashboard/issues/357) for the reproduction steps and timing.

#### Pin the Same CAR on Pinner

Start with the CAR already uploaded to Filebase. A second pin gives that release another provider while keeping its CID.
In the dashboard, open [My Account → API Keys](https://account.pinner.xyz/account/api-keys) and create a key. Prepare a private curl file for it.

```bash
install -d -m 700 "$HOME/.config/pinner"
(umask 077; touch "$HOME/.config/pinner/ipfs.curl")
chmod 600 "$HOME/.config/pinner/ipfs.curl"
```

Add these lines to the file and replace `YOUR_PINNER_API_KEY` with your key.

```text
header = "Authorization: Bearer YOUR_PINNER_API_KEY"
proxy = "socks5h://127.0.0.1:1090"
noproxy = ""
```

Put a `#` at the start of both proxy lines if you want to skip this proxy.

> I used curl to control the SOCKS5 proxy and hostname resolution through this file.
> The [HTTP API](https://ipfs.pinner.xyz/swagger/) covers these steps directly, so **the Pinner CLI and SDK are optional**.

The [website project's README](https://github.com/cs224/weisser-zwerg-dev-indie-web-sources/blob/master/site/README.md#deploy-a-car-to-pinner) covers the implementation and deployment switches.

Run the examples from the project's `site/` directory in the same Bash session. Replace the CAR filename with yours. The upload should return the same root CID that `npm run car` printed.

```bash
set -o pipefail
pinner_api=https://ipfs.pinner.xyz
pinner_curl() {
  curl --disable --config "$HOME/.config/pinner/ipfs.curl" --silent --show-error --fail-with-body "$@"
}

car=.build/releases/YOUR_RELEASE.car
cid=$(pinner_curl --form "file=@$car;type=application/vnd.ipld.car" "$pinner_api/api/upload" | jq -er '.CID')
printf '%s\n' "$cid"

pinner_curl --get --data-urlencode "cid=$cid" --data-urlencode 'status=queued,pinning,pinned,failed' "$pinner_api/pins" | jq '.results[] | {cid: .pin.cid, status}'
```

Wait for the status to be `pinned`. For redundancy alone, you can stop here.

The project's `npm run pinner:car:upload -- CAR_FILE` checks the root CID and waits for pinning.
To add Pinner to regular deployments for pinning only, set `DEPLOY_PINNER=true` and `PINNER_IPNS_LABEL=`.

#### Create an IPNS Name from a Local Key

Generate the signing key locally and keep a private backup.
Import a copy into Pinner so it can publish updates.
The `.pub` file holds the public IPNS name.
I used a separate name from the one Filebase manages.

```bash
ipns_label=weisser-zwerg
npm run ipns:create -- "$ipns_label"
key_base="${XDG_CONFIG_HOME:-$HOME/.config}/ipns/$ipns_label"
ipns_name=$(cat "$key_base.pub")

base64 -w 0 "$key_base.key" |
  jq -Rs --arg name "$ipns_label" '{name: $name, key: .}' |
  pinner_curl --json @- "$pinner_api/api/ipns/keys" |
  jq '{id, ipns_name}'
```

Check that the returned `ipns_name` matches the `.pub` file. Copy the numeric `id` and publish the CID Pinner has pinned.

```bash
key_id=YOUR_PINNER_KEY_ID
jq -n --argjson key_id "$key_id" --arg cid "$cid" '{key_id: $key_id, cid: $cid}' |
  pinner_curl --json @- "$pinner_api/api/ipns/publish"
```

The response's `value` should be `/ipfs/` followed by the CID.
For each release, pin the new CAR and publish its new CID with the same key.
The project's `pinner:ipns:import` and `pinner:ipns:update` commands implement these calls.
Set `PINNER_IPNS_LABEL` to the local label to have `npm run deploy` update the name after pinning.

#### Create a Site on `pinned.site`

Create a site record with an available label on Pinner's shared domain.
Point it at the public IPNS name so each future release can use the same HTTPS address.

```bash
site_label=weisser-zwerg
jq -n --arg label "$site_label" --arg ipns "$ipns_name" '{
  platform_domain: "pinned.site",
  platform_namespace: "icann",
  label: $label,
  target_type: "ipns",
  target_hash: $ipns
}' | pinner_curl --json @- "$pinner_api/api/websites" |
  jq '{id, domain, status}'
```

This puts the [managed reverse proxy idea](#managed-reverse-proxy) from earlier into practice.
Pinner handles DNS and HTTPS for the hostname and serves the content behind the IPNS name.
I used [weisser-zwerg.pinned.site](https://weisser-zwerg.pinned.site/).
To serve a fixed release directly, use `target_type: "ipfs"` and set `target_hash` to the CAR's root CID.

#### Use Your Own DNS Name

Create a second site record with the full hostname you control and the same IPNS target. I kept DNS with my existing provider.

```bash
site_domain=pinner.weisser-zwerg.dev
jq -n --arg domain "$site_domain" --arg ipns "$ipns_name" '{
  domain: $domain,
  namespace: "icann",
  target_type: "ipns",
  target_hash: $ipns,
  dns_hosting_enabled: false
}' | pinner_curl --json @- "$pinner_api/api/websites" |
  jq '{id, domain, gateway_domain, target_hash, validation_record_host, validation_token}'
```

Use the response to add three DNS records. These example names are relative to the `weisser-zwerg.dev` zone.

| Type | Name | Value |
| --- | --- | --- |
| CNAME | `pinner` | The returned `gateway_domain`, which was `ipfs.pub` in my setup |
| TXT | `_dnslink.pinner` | `dnslink=/ipns/` followed by the returned `target_hash` |
| TXT | `pinner-verify.pinner` | The full `validation_token` string, at the hostname in `validation_record_host` |

<br>

> **What is `ipfs.pub`?** It is [Pinner's website gateway](https://ipfs.pub/), part of Lume Web's Pinner service.
> The CNAME resolves `pinner.weisser-zwerg.dev` to the gateway's address. The browser keeps my hostname in the address bar, and Pinner provides its HTTPS certificate.
> The `_dnslink.pinner` TXT record tells the gateway which IPNS name to serve.

The returned `target_hash` can start with `12D3`. That is the same IPNS name in a different encoding. In Cloudflare, I set the CNAME to **DNS only** so Pinner could serve HTTPS.
Once the records resolve, replace `YOUR_WEBSITE_ID` with the `id` from the create response and trigger [DNS validation](https://docs.pinner.xyz/hosting/how-to/custom-domains/).

```bash
site_id=YOUR_WEBSITE_ID
pinner_curl --request POST "$pinner_api/api/websites/$site_id/validate" |
  jq '{valid, message}'
```

When validation returns `valid: true` and HTTPS is ready, open the hostname. I can now reach the same site at [pinner.weisser-zwerg.dev](https://pinner.weisser-zwerg.dev/) and at the `pinned.site` address. One IPNS update advances both.

#### Summary

I went looking for a second place to pin my CAR and **found the all-in-one service I wanted for publishing a website under a pen name**.

- **Wallet-only signup.** I signed in with just my wallet, without an email address or KYC.
- **10 GB of free storage.** That was enough to publish on Pinner without paying for hosting or funding the wallet.
- **A memorable HTTPS address.** [weisser-zwerg.pinned.site](https://weisser-zwerg.pinned.site/) is as easy to share as [weisser-zwerg.eth.limo](https://weisser-zwerg.eth.limo/), and Pinner handles DNS and HTTPS for the shared hostname.
- **A custom hostname.** I also set up [pinner.weisser-zwerg.dev](https://pinner.weisser-zwerg.dev/). The same setup could serve a `www` subdomain under a domain I control.
  If I wanted a separate domain for the pen name, I could register it through [Namefi](#namefi) and use a dedicated email address to verify access to its DNS settings.
- **A portable IPNS name.** One IPNS update moves both Pinner addresses to the new release.
  I keep a copy of the signing key so I can publish under the same IPNS name with another compatible service.
- **A second pin on Filebase.** I can pin the same CAR with both providers and keep the same CID.
- **curl over SOCKS5.** Once I have an API key, I can manage sites and publish releases with curl through the same SOCKS5 proxy.

> **I could imagine using Pinner just as a [managed reverse proxy](#managed-reverse-proxy).**
> I could keep the files pinned with another provider or on my own IPFS node and point a Pinner site at their CID or IPNS name.
> Pinner would handle the public HTTPS address and [fetch the site from IPFS](https://docs.pinner.xyz/hosting/concepts/how-hosting-works/).
> I used both pinning services in this rehearsal, and I'd like to try this with the CAR pinned only on Filebase.

If I were setting up a pen-name website from scratch again, I'd start with Pinner.

### Handshake

[Handshake](../publishing-flux-basics/#handshake) gives us another DNS root for reaching the same site.
For this test, I picked `weisser-zwerg.hns` through [Namebase](https://namebase.io/search?q=weisser-zwerg&tld=hns).

#### Before We Start

Handshake is a Bitcoin-style UTXO blockchain with its own coin, HNS.
Its smart contract-like features come from [covenants](https://hsd-dev.org/protocol/summary.html), rules built into the protocol that constrain how transaction outputs can be spent.
They handle a fixed set of operations such as auctions, transfers, renewals, and DNS delegation, so the chain can manage a DNS root as well as payments.

- **The name.** The top-level name `.hns` and its DNS delegation live on Handshake. A one-year registration of `weisser-zwerg.hns` is a record in [Namebase's registry](https://namebase.io/faq) under that parent. To acquire a top-level name directly, use a [Handshake auction](https://hsd-dev.org/guides/auctions.html).
- **The account.** [Namebase signup](https://namebase.io/register) uses an email address and password, followed by a verification code sent to the inbox. I can use an address dedicated to the pen name and manage the domain's DNS from that account.
- **The payment.** The quote for this name offered HNS on Handshake or BTC on Bitcoin. Paying in HNS takes a Handshake wallet such as [Namebase Wallet](https://namebase.io/wallet). For BTC, I can use [MetaMask's Bitcoin account](https://support.metamask.com/configure/networks/bitcoin/).

#### Register the Name

1. Sign in to Namebase, search for `weisser-zwerg`, choose `.hns`, and select one year. The [quote I checked](https://namebase.io/api/quote?cart=weisser-zwerg.hns) showed a $0.30 first-year promotion and a $3 annual renewal. Check the amounts displayed at checkout.
2. To pay with MetaMask, select **BTC** before placing the order and send the invoice amount from its Bitcoin account.
3. Once the payment confirms, open **Domains** to manage the name's DNS records.

> My BTC quote was valid for about two hours, and Namebase said it would issue the name after three on-chain confirmations.
> That's roughly half an hour if the transaction makes the next block.
> [Handshake](https://hns.dev/protocol/summary.html) and [Bitcoin](https://developer.bitcoin.org/devguide/payment_processing.html) both target ten minutes per block, so paying in HNS would take about as long at the same confirmation count.
>
> At the locked rate of $47,412 per BTC, I sent 633 sats ($0.30) for the registration and paid another 703 sats ($0.33) in Bitcoin network fees. The fee alone was slightly higher than the price of the name.
> Paying in HNS could save on network fees if you already have HNS. If you need to buy it first, include any exchange and withdrawal fees in the comparison.

After the payment confirmed, Namebase issued `weisser-zwerg.hns` for one year, expiring on December 12, 2027. The dashboard calls this the renewal date. Extending the registration is a [separate purchase](https://namebase.io/faq) at the renewal price.

#### Quick Test in OBIAN

For a quick test, reuse an IPFS release you've already published. [OBIAN's Handshake setup guide](https://obian.ai/domain-setup.html) uses a DNSLink TXT record at the name itself.

1. In Namebase, open **Domains**, select `weisser-zwerg.hns`, and add a **TXT** record. Use `@` as the host to place the record at `weisser-zwerg.hns` itself.
2. Find the release's root CID in the `X-Ipfs-Roots` header on the Pinner homepage.

   ```bash
   curl -fsSI https://weisser-zwerg.pinned.site/ | rg -i '^x-ipfs-roots:'
   ```

   Use that CID in the TXT value. This is the record I used.

   ```text
   dnslink=/ipfs/bafybeiakgiirllom7p5u7lgew4w7bhkxg46lc2yhgytxd2wimu24fvmndm
   ```

3. Enter `hns://weisser-zwerg.hns` in [OBIAN](https://obian.ai/docs.html). The prefix tells OBIAN to use Handshake. With the IPFS CID in the record, the site loaded with its styling and images, and the links worked.

> [Standard IPFS DNSLink](https://docs.ipfs.tech/concepts/dnslink/) looks for the TXT record under `_dnslink`, as in `_dnslink.weisser-zwerg.dev`. For this test, OBIAN looks at `weisser-zwerg.hns` itself, so use `@` in Namebase. Handshake DNS can serve the record at either location. The client determines where to look and the TXT value uses the same format in both cases.

Before adding a record, I got **Resolution Failed** in OBIAN. Namebase confirmed that the DNS zone existed and had no address or alias for a parking page. After saving the TXT record, use `dig @a.ns.yeil.org +short TXT weisser-zwerg.hns` to check that Namebase is serving it.

> I first used `dnslink=/ipns/<IPNS-name>` so the name would follow future releases automatically.
> OBIAN found the homepage, but the styles and profile image were missing and clicking the links did nothing.
> Opening the IPNS URL directly had the same result.
>
> Opening the same release by its IPFS CID worked.
> [OBIAN renders IPNS in a sandboxed frame](https://obian.ai/docs.html#known-limitations) and uses a regular browser view for IPFS.
> Switching the TXT record to the CID gave me that same working view through `weisser-zwerg.hns`.
> To serve a new release at this address, update the TXT record to its new root CID.

> OBIAN keeps its browser source private and uses a [public GitHub repository](https://github.com/ds1/obian) for bug reports and its roadmap.
> As of now, the latest [public release](https://obian.ai/docs.html#release-notes) was v0.1.22, released on September 25 after several builds in August and September.
> The tracker has a [closed Linux report about links failing in the sandboxed view](https://github.com/ds1/obian/issues/1), similar to what I saw with IPNS.

#### Try the Name in a Regular Browser

For this test I reused the running nginx container from the [FluxCloud walkthrough](../publishing-flux-basics/#publish-and-verify-the-files). It already serves the demo page over HTTP on port `31080` of each hosting node, so the only change was a DNS record.

1. In Namebase, add an **A** record with host `@` and the public IPv4 address of a running instance. I used `87.62.121.33` from the FluxCloud **Instances** tab. Keep the TXT record for OBIAN.
2. Set `https://dns.easyhns.com/dns-query` as the browser's custom DNS provider.
   - In [Chrome](https://easyhns.com/setup/chrome/), open `chrome://settings/security`, enable **Use secure DNS**, and select **Custom** under **Select DNS provider**. [Brave](https://easyhns.com/setup/brave/) has the same setting at `brave://settings/security`.
   - In [Firefox](https://support.mozilla.org/en-US/kb/dns-over-https), open **Settings → Privacy & Security → DNS over HTTPS** and enter the URL as a custom resolver.
3. Check that Easy HNS returns the new address.

   ```bash
   dig @51.24.7.1 +short A weisser-zwerg.hns
   ```

4. Open [http://weisser-zwerg.hns:31080/](http://weisser-zwerg.hns:31080/). Include `http://` and `:31080` to reach the container directly. I got **Hello from Flux** in both Chrome and Firefox.

> The resolver URL uses **DNS over HTTPS (DoH)**. DNS over TLS (DoT) sends DNS messages directly over TLS, and DNS over QUIC (DoQ) sends them over QUIC. DoH encrypts the lookup to Easy HNS. The request to the Flux test page uses plain HTTP.

> The A record points to one Flux node. If Flux moves the container, update the record with a current instance address. I also tried sending the Handshake hostname to my Firebase and Pinner endpoints. Both redirected to HTTPS on the Handshake hostname, which would need its own certificate. A DNS alias leaves that hostname in the browser's request.

#### Resolve Handshake Names with Pi-hole

I switched from browser-specific settings to [split DNS](../home-server-infrastructure/#split-dns-for-incus-with-systemd-resolved) on my home network. Queries for `.hns` go to [Easy HNS](https://easyhns.com/setup/), and other queries follow the usual DNS path.

1. Add a forwarding rule for the `hns` suffix wherever you manage per-domain DNS routing. My Pi-hole uses dnscrypt-proxy upstream, so I added this to its `forwarding-rules.txt`.

   ```text
   hns 51.24.7.1:53
   ```

2. Restart the service that reads the rule and query Pi-hole directly with `dig`. Then repeat the lookup through your usual DNS server. My MikroTik router still returned a cached **NXDOMAIN**, so I cleared the router and workstation DNS caches before retrying.

I removed the custom DNS provider from Chrome. Applications that use my system resolver can now look up `.hns` names with their usual settings.

#### HTTPS for Handshake Names

The Flux demo above uses plain HTTP.
[Public certificate authorities](https://cabforum.org/working-groups/server/baseline-requirements/requirements/) such as Let's Encrypt require names like ours to resolve through the public DNS root.
The `.hns` delegation lives in the Handshake root, so both HTTP-01 and DNS-01 run into the same limit.

Handshake sites can use [DANE](https://datatracker.ietf.org/doc/html/rfc6698), short for **DNS-based Authentication of Named Entities**.
The server presents a self-signed certificate, and a DNSSEC-signed `TLSA` record publishes a fingerprint of its public key.
For HTTPS on port 443, the record would go at `_443._tcp.weisser-zwerg.hns`.
A DANE-aware client verifies the signed DNS record and checks that the server presents the matching key.
My zone is already signed with DNSSEC, and [Namebase supports TLSA records](https://namebase.io/faq).

> The extra setup is on the reader's side.
> Chrome and Firefox can use a local proxy such as [Fingertip](https://impervious.com/fingertip).
> The proxy checks DANE, and the browser trusts a CA installed on the reader's device.
>
> [Shakescape](https://github.com/handshake-rs/hns-dane-browser-mobile) does the check inside its Android and iOS browser.
>
> Its [Chromium extension](https://github.com/handshake-rs/hns-dane-browser-extension/blob/main/docs/setup-application.md) comes with an installer for the desktop helper and its local CA.

The Flux demo shows that the name resolves and the site loads over HTTP.
For readers using their usual browser settings, the same blog is available over HTTPS at [pinner.weisser-zwerg.dev](https://pinner.weisser-zwerg.dev/).

#### Mint Forever

Namebase offered to mint `weisser-zwerg.hns` as an ERC-721 NFT on Ethereum mainnet that I would hold in my own wallet.
The `.hns` operator receives a one-time $10 payment in HNS or BTC.
After payment, you sign the mint under **Minted**, then publish your DNS records in a second Ethereum transaction.
Both transactions cost gas. Minting is irreversible.

A [HIP-5-aware resolver](https://hsd-dev.org/HIPs/proposals/0005/) looks up the minted name in two hops.

1. On Handshake, the resolver looks up `.hns` and finds its delegation to an Ethereum contract.
2. On Ethereum, it reads the DNS records for `weisser-zwerg.hns` and returns the answer to the browser.

Minting ends yearly renewals for `weisser-zwerg.hns`.
Under the [Namebase registry agreement](https://namebase.io/agreement), the `.hns` operator must continue to renew the parent name on Handshake and maintain its delegation to the Ethereum contract.
If the parent name expires or the delegation is removed, the NFT still exists and the name stops resolving.

The Namebase chat identity follows the NFT and works through a verified wallet that holds it.

#### Handshake Summary

What interests me about Handshake and DANE together is the chance to break our dependence on a single DNS hierarchy.
Handshake gives us another root for naming sites, and DANE lets those sites authenticate HTTPS through signed DNS records.

If mainstream browsers could validate DANE for Handshake names, choosing a resolver such as Easy HNS could open up an extended internet in the browser people already use.
They could visit the sites they know alongside sites whose naming and HTTPS trust are anchored in the Handshake root, independently of ICANN.

A community could go further and govern its own top-level domain through a decentralized autonomous organization (DAO).
The community could set registration rules, choose who operates the registry and nameservers, and fund renewals, with the top-level name and its delegation anchored on the Handshake blockchain.

##### Yggdrasil

[Yggdrasil](https://yggdrasilnetwork.org/implementation) is an IPv6 mesh that runs over existing network connections.
It routes traffic between nodes and encrypts it end to end.
A site can listen on a Yggdrasil address, and readers need a route into the mesh to reach it.
Yggdrasil leaves DNS to other projects.

[ALFIS](https://github.com/Revertron/Alfis) is one such project.
It maintains its own DNS zones on a blockchain without a currency.
For example, its `.ygg` zone has [AAAA records for `start.ygg`](https://viewer.alfis.name/domain/start.ygg) that point to Yggdrasil addresses.
An ALFIS resolver looks up the name, then Yggdrasil carries the connection to the returned address.
With split DNS, the same device can send `.hns` and `.ygg` queries to their respective resolvers and keep using its usual DNS for other names.

A public DNS name can give the same site a second address.
Suppose `mesh.example.org` and `start.ygg` both point to the same Yggdrasil IPv6 address.
Let's Encrypt can issue a certificate for `mesh.example.org` using [DNS-01](https://letsencrypt.org/docs/challenge-types/#dns-01-challenge), which checks a TXT record in public DNS even when the server is reachable only over the mesh.
The browser [checks the name in the URL](https://datatracker.ietf.org/doc/html/rfc9525#section-6.1.2), so opening `https://start.ygg/` still requires authenticating `start.ygg` itself.

There are two ways to authenticate HTTPS on an alternative name.

- **DANE.** If the naming system can provide a DNSSEC-validated TLSA record, as Handshake can, a DANE-aware client can verify the server's key against that record.
- **A certificate authority for that namespace.** [ALFIS offers its own CA](https://ca.alfis.name/) for names in its zones. Readers need to trust its root certificate in their browser or operating system. A private CA can even use the [usual ACME challenges](https://smallstep.com/docs/step-ca/acme-basics/) if its validator can query that namespace's DNS or reach the site at that name.

> The same private-CA approach could work for `.hns`. A CA could verify control of a name through Handshake and issue a certificate that browsers accept once readers trust its root.
> The [ALFIS root certificate](https://ca.alfis.name/roots.pem) limits its scope to ALFIS zones and `.alfis.name`, so a Handshake deployment would need a CA whose scope includes `.hns`.

##### Layer 2 Internet Galaxies

Borrowing the term from blockchains, I picture today's internet as layer 1.
Its ordinary web uses the ICANN-coordinated DNS root and public certificate authorities.
The same network connections could carry traffic to other galaxies, each with its own rules for naming sites and deciding how readers can trust them.
Some could use ordinary IP routing, while others could run on an overlay such as Yggdrasil.

To open a link into one of these galaxies, the browser and operating system would need to handle three things.

- **Resolve the name.** Send the query to the right resolver, such as a Handshake resolver for `.hns` or an ALFIS resolver for `.ygg`.
- **Reach the site.** Use the device's ordinary internet connection or an overlay route, depending on where the site is hosted.
- **Authenticate the site.** Use the trust mechanism for that namespace, such as DANE or a certificate authority the browser or reader trusts.

Tor already shows how this can work.
The [Proton example above](#e-mail) uses a `.onion` link you can open in Tor Browser or [Brave's Private Window with Tor](https://support.brave.app/hc/en-us/articles/360018121491-What-is-a-Private-Window-with-Tor-Connectivity).
Tor finds and reaches the service over its own overlay network.
The [onion address encodes the service's public key](https://community.torproject.org/onion-services/overview/), which Tor uses to authenticate the service and establish an end-to-end encrypted connection.

I'd like readers to be able to opt in once and then follow links between these galaxies and the ordinary web in the browser they already use.

### Publish a Website with Nostr

The static files we built for IPFS could also be published as an `nsite`.
I looked at the protocol and existing gateways for this rehearsal.
Publishing and updating a site this way would make a good follow-up experiment.

#### nsite Defines the Site

An [nsite manifest](https://github.com/nostr-protocol/nips/blob/master/5A.md) is a signed Nostr event that maps website paths such as `/index.html` to file hashes.
The author publishes it to relays using their Nostr key.
A new release can replace the manifest under the same key, so the address based on the author's `npub` can stay the same.

#### Blossom Stores the Files

[Blossom](https://github.com/hzrd149/blossom) is an HTTP protocol for storing and retrieving files by the SHA-256 hash of their contents.
A Nostr app can upload a photo or video to a Blossom server and include its URL in a post.
When a server requires authorization, the app can sign an [upload authorization event](https://github.com/hzrd149/blossom/blob/master/buds/11.md) with the user's Nostr key.

An nsite uses the same storage for the individual files in the static build, including HTML, CSS, scripts, and images.
The relays carry the signed manifest, and the gateway uses the hashes in it to fetch the files from Blossom.
The same bytes have the same hash on every server, so several Blossom servers can hold copies of a file without changing the manifest's path-to-hash mapping.
The gateway needs a reachable copy of the manifest and of each file it serves.

#### Gateways and npanel Serve the Site

A gateway turns the manifest and files into an ordinary HTTPS website.
[nsite.lol](https://nsite.lol/) is a public gateway and a directory of examples.
It can look up a site by its `npub`, fetch the files from Blossom, and verify their hashes before serving them.

> One example site you can open there is [Lens](https://npub1uylsmy308k63fed4ecq45yynyd5a76uhs80kcxp2dlvmnchdad0svtx0uj.nsite.lol/).

Soapbox's [npanel](https://soapbox.pub/npanel) is a gateway you can run on your own server.
An operator maps a hostname to an nsite in the dashboard and points the domain's DNS at the server.
npanel follows the signed manifest, downloads the files to its own disk, and serves them over HTTPS.
This is close to the [managed reverse proxy](#managed-reverse-proxy) idea above.

The [Shakespeare npanel instance](https://npanel.shakespeare.to/) is an example of someone else running that software.
The operator decides which hostnames can be mapped there.

#### A Follow-Up Experiment

I'd like to publish the same static build through more than one Blossom server and relay, then see whether two independent gateways can serve it and pick up the next release.

### Other Ideas

I looked for other services that could give a pen-name website a stable HTTPS address.
I tried Filebase Sites. The remaining options here are based on the providers' documentation.

#### Filebase Sites

In the Filebase console, open **Sites → Create Site**, choose a name, and enter the root CID of a build already pinned in your Filebase account.
That gave me [weisser-zwerg.myfilebase.site](https://weisser-zwerg.myfilebase.site/).

The form asks for a Filebase-hosted CID. Pasting the existing `k51…` IPNS name produced an error, and pasting the pinned CAR's root CID worked.

> The optional key import takes an IPNS private key you already hold.
> I left it blank, so Filebase created a separate IPNS name for the Site.

This indicates to me that the Site needs its own [API update](https://filebase.com/docs/ipfs/sites/managing-sites) for each release.
[Custom domains](https://filebase.com/docs/ipfs/sites/custom-domains) require a paid plan.

#### More Services to Explore

- [statichost.eu](https://www.statichost.eu/docs/git/) builds from a Git repository, including one you host yourself. Its [free plan](https://www.statichost.eu/pricing/) includes HTTPS and a custom domain. A [webhook](https://www.statichost.eu/docs/integrations/webhooks/) can trigger rebuilds.
- [Neocities](https://neocities.org/) hosts uploaded static files on a `neocities.org` subdomain and has an [upload API](https://neocities.org/api).
- [Render](https://render.com/docs/redirects-rewrites) supports static-site rewrites to an external URL, which is another way to serve upstream content under a managed hostname.
- [Arlink](https://docs.ar.io/build/guides/hosting-decentralised-apps/deploying-with-arlink/) builds a Git project and publishes it to Arweave. It can give the site an ArNS undername, with later deploys triggered by Git pushes.
- [4EVERLAND](https://docs.4everland.org/hositng/hosting-cli) documents deployment from an existing CID or IPNS name. [API access](https://docs.4everland.org/get-started/quick-start-guide/registration) requires on-chain account activation after the trial. I haven't verified a new deployment there.
- [Pinata](https://docs.pinata.cloud/account-management/limits) can pin HTML on IPFS. Serving it as a website requires a dedicated gateway with a custom domain.

For a Nostr backend, see the [hosted npanel example above](#gateways-and-npanel-serve-the-site). I'd still like to test whether I can bring my own nsite and claim a short hostname there.

#### Shortest Path to a Shareable Link

##### From an Existing HTTP Origin with Bunny

In [Bunny's dashboard](https://bunny.net/docs/cdn/quickstart), create a **Pull Zone**, choose a name, and enter the existing website's URL as the origin.
Bunny fetches and caches the site and serves it at a URL such as `https://penname.b-cdn.net/`.
The origin can be [changed via API](https://bunny.net/docs/api-reference/core/pull-zone/update-pull-zone) while readers keep the same URL.

> Continued use requires [billing details](https://bunny.net/privacy/) and has a [monthly minimum](https://bunny.net/pricing/cdn/).

##### From a Local Static Build with Surge

[Surge](https://surge.sh/docs/cli/publishing) can publish the built `dist` directory to a chosen `surge.sh` subdomain on its [free plan](https://surge.sh/pricing).
The first publish walks you through creating an account. Verify the email address and use the same hostname for future releases.

```bash
npx surge ./dist penname.surge.sh
```

Once published, share `https://penname.surge.sh/`. Surge also documents an [HTTP upload API](https://surge.sh/docs/api/deploys) for automation.
