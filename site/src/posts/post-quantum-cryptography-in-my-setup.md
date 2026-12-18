---
layout: "layouts/post-with-toc.njk"
title: "Post-Quantum Cryptography in My Setup"
description: "Taking stock of my public-key cryptography and planning incremental upgrades, starting with SSH, TLS, hardware keys, and recovery access."
seodescription: "A practical post-quantum migration plan for SSH and TLS on Debian and Ubuntu, covering hybrid key exchange, signatures, hardware keys, and recovery access."
creationdate: 2026-12-14
keywords: post-quantum cryptography, PQC, SSH, OpenSSH, TLS, hybrid key exchange, ML-KEM, ML-DSA, harvest now decrypt later, man-in-the-middle attacks, hardware keys, HostKeyAlias, Debian, Ubuntu, recovery access, ttyd, GoTTY, WireGuard, FIDO2, passkeys, OpenPGP
date: 2026-12-14
tags: ['post']
---

## Rationale

On December 2, 2026, the [NSA urged operators of U.S. national security systems to speed up their post-quantum migration](https://www.nsa.gov/Press-Room/News-Highlights/Article/Article/4662430/nsa-advises-immediate-transition-to-post-quantum-cryptography-to-protect-nation/).
The [joint U.S. government statement](https://www.whitehouse.gov/wp-content/uploads/2026/12/Encryption-Statement.pdf) said the recent advances posed no immediate, widespread threat.
On December 5, [Anthropic and OpenAI confirmed that they had reported weaknesses privately](https://www.anthropic.com/news/joint-statement-cryptography).
Their public statement leaves the affected algorithms unspecified.

John D. Cook recently published his article [Cryptography rumors are getting more specific](https://www.johndcook.com/blog/2026/12/05/dlp-attack/).
Here are some excerpts:

> AES is the standard by which security is measured, so x bits of security means an attack would take as much computation as breaking AES with a key x bits long.
> Attacking a key with x + 1 bits takes twice as much effort as attacking a key with x bits, so bits of security is a logarithmic scale.
>
> What I'm hearing now is speculation that a new algorithm reduces the security of an N-bit elliptic curve key from N/2 bits to N/3 bits, and that nothing has changed regarding RSA.
>
> If the rumors are true, 256-bit ECC provides 85 bits of security rather than 128. This is a huge difference, but it wouldn't mean that ECC is "broken" in the colloquial sense.
> Eighty five bits of security is still a lot. Breaking it would require enough energy to bring a lake to a boil.
> The cost of that much energy might be around $100 million USD.
> I've done back-of-the-envelope calculations various ways and come up with numbers between $10 million and $1 billion.
>
> Bitcoin security researcher Justin Drake said in a post "If you hold less than $10M in assets, no action is currently required. Sit tight, and do not fall for scams. Small wallets are safe."

For Cook's full take, see [Cryptography rumors are getting more specific](https://www.johndcook.com/blog/2026/12/05/dlp-attack/).

That whole story made me go back through my own setup.
I use [SSH with hardware keys](../openssh-fido2-hardwarekey/) to log in, [WireGuard](../home-server-infrastructure/) to connect my servers, and [TLS for web and mail traffic](../digital-civil-rights-mailu/).
I also use [passkeys](../quick-tip-nugget-backup-ios-passwords-and-passkeys-to-keepassxc/) for web accounts and [OpenPGP](../openpgp-card-hardware-keys-remotely/) for encryption and signing.

Even when software and hardware use the same cryptographic algorithm, upgrading them can take different amounts of work and money.
A software update may be enough to add support for a new algorithm.
For my [Trezor](../openpgp-card-hardware-keys-remotely/#pgp-via-roman-zayde%E2%80%99s-trezor-agent), [YubiKey and Nitrokey](../openpgp-card-hardware-keys-remotely/#working-with-openpgp-card-devices-%28like-a-yubikey-or-nitrokey%29), I need to check whether a firmware update can add that support or whether I'll need to buy a replacement.
I also need to plan for registering new login credentials and keeping the old keys I still need to decrypt existing mail and files.

I'll start with an inventory of the mechanisms I use and have written about, then go through them one by one to see what I can upgrade now and what still needs support from the tools and services I use.
A second post will cover blockchains, wallets, and public signing identities.

## Inventory

In my earlier discussion of [symmetric encryption for recovery backups](../the-case-for-remembering-strong-passwords/#rationale), I noted that AES-256 retains a substantial security margin against known quantum attacks, even with the theoretical speedup from Grover's algorithm.
This inventory focuses on public-key cryptography.

- [SSH](../openssh-fido2-hardwarekey/) - key exchange, server host keys, software and hardware-backed login keys, and agent forwarding. This includes my jump hosts, the separate [Gitea SSH service](../digital-civil-rights-gitea/), and [backup transfers over SSH](../home-server-infrastructure/#mount-the-backup-target-over-ssh).
- [WireGuard](../digital-civil-rights-mailu/#private-link:-wireguard-%28networking-and-network-topology-overview%29) - tunnel keys and per-peer preshared-key settings for the VPS-to-home links and [provider-managed IPv6 tunnels](../home-server-incus-route64-ipv6/).
- [Web TLS](../identity-signers-and-remoting/#hybrid-post-quantum-key-exchange-in-tls-1.3) - key exchange and certificate chains for the blog, Nextcloud, Gitea, and groupware, plus the [private certificate authority](../incus-agent-jail-recursive-ii-1-concepts/#trust-anchor-and-certificate-flow) in my Incus lab.
- [Mail TLS](../digital-civil-rights-mailu/#check-ssl/tls-certificates) - Mailu's SMTP and IMAP connections and the transport to my [Chatmail relay](../teleporting-public-ipv6-from-vps-to-homeserver/#step-7:-setting-up-a-chatmail-relay).
- [DNS over HTTPS](../identity-rehearsal/#resolve-handshake-names-with-pi-hole) - my Pi-hole forwards ordinary lookups to Quad9 via dnscrypt-proxy. Check which of my domains use [DNSSEC](../digital-civil-rights-mailu/#domain-name-and-dns-service) and whether any use [DANE](../identity-rehearsal/#https-for-handshake-names).
- [DKIM](../digital-civil-rights-mailu/#configure-mailu-via-the-admin-web-interface) - the domain keys Mailu uses to sign outgoing mail.
- [FIDO2 and WebAuthn](../digital-civil-rights-nextcloud-i/) - security-key registrations on my [Trezor, YubiKey, and Nitrokey](../openssh-fido2-hardwarekey/), plus [passkeys in my password managers](../quick-tip-nugget-backup-ios-passwords-and-passkeys-to-keepassxc/).
- [OpenPGP](../openpgp-card-hardware-keys-remotely/) - software keys, OpenPGP cards, and the Trezor agent for mail, files, and signing. This includes [Web Key Directory](../digital-civil-rights-mailu/#setting-up-openpgp-web-key-directory) and [encrypted Git remotes](../digital-civil-rights-gitea/#git-remote-gcrypt).
- [Delta Chat](../teleporting-public-ipv6-from-vps-to-homeserver/) - end-to-end encryption keys on the clients, including how I back them up and restore them.
- [Git commit signing with OpenPGP](../openpgp-card-hardware-keys-remotely/) - the signing key configured in Git. I have also experimented with [RFC 3161 trusted timestamps](../trusted_timestamping/).
- [Keybase](https://keybase.io/) - encrypted Git repositories and the associated OpenPGP key I use to sign Git commits. Consider [PGPbase](https://github.com/pgpbase/server) and a self-hosted [FOKS](https://foks.pub/) instance as migration options.
- [OpenID Connect](../identity-signers-and-remoting/) - identity-provider token signatures in my sign-in experiments. Check which of my current services rely on them.
- [Tor](../digital-civil-rights-networking-i/#tor-browser:-simplified-privacy-and-censorship-resistance) and [Nym](../digital-civil-rights-networking-nym-node-operator-guide-2026/) - Tor client connections and the identity and transport keys on my Nym nodes.
- [GrapheneOS](../digital-civil-rights-privacy-ii/) - verified boot, firmware and app signing, and hardware-backed credentials on my phone. Check the attestation setup on the phone and UEFI Secure Boot and [TPM-backed keys](../identity-signers-and-remoting/) on my computers and servers.
- [APT repository signatures](../home-server-infrastructure/#kopia-backup) - the keys my Linux systems use to verify updates, including third-party repositories such as Kopia's.

## Migration Strategies

- **Add a preshared key.** A [WireGuard tunnel](../digital-civil-rights-mailu/#private-link:-wireguard-%28networking-and-network-topology-overview%29) normally uses public-key cryptography during its handshake to derive the symmetric keys that encrypt traffic.
  I can generate a random 256-bit secret and install the same value on both peers ahead of time.
  WireGuard [mixes that secret into the handshake](https://www.wireguard.com/protocol/#key-exchange-and-data-packets), combining asymmetric and symmetric cryptography in the key exchange itself.
  If someone records the tunnel traffic and later breaks the public-key exchange, they still need the shared secret to reconstruct the traffic keys.
  A random symmetric key of that size has a substantial security margin against known quantum attacks.

  The bootstrapping problem is getting the secret to both ends in the first place.
  If I generate the secret at home, I still have to get it onto my VPS. I could send it over [SSH](../openssh-fido2-hardwarekey/), which has a public-key exchange of its own.
  If someone records that transfer and later breaks SSH's key exchange, they can recover the secret I added to protect WireGuard.
  Before sending it, I would verify the VPS's host key and check that the SSH connection has actually negotiated a [hybrid post-quantum key exchange](https://www.openssh.org/pq.html).

- **Use a hybrid key exchange.** In [TLS 1.3](../identity-signers-and-remoting/#hybrid-post-quantum-key-exchange-in-tls-1.3), the client and server can combine two public-key mechanisms, classical X25519 and post-quantum ML-KEM-768.
  I first came across this combination as `X25519MLKEM768` [while setting up Traefik for Mailu](../digital-civil-rights-mailu/#traefik-reverse-proxy).
  Both contribute a shared secret to the traffic keys. The design aims to keep recorded traffic confidential as long as at least one of the mechanisms holds up.
  An older client may still negotiate X25519 alone, so I need to check what a real connection selects.
  A hybrid connection can still use a classical certificate for server authentication.

- **Upgrade server authentication separately.** With [Merkle Tree Certificates (MTCs)](https://datatracker.ietf.org/doc/html/draft-ietf-plants-merkle-tree-certs-09#section-3), a certificate authority records issued certificates in a log and signs a snapshot of the tree that covers them.
  A browser checks a short proof made of hashes to confirm that the site's certificate appears in the authenticated tree.
  When the browser already has the relevant tree hashes, the server can send that proof without resending the large signatures used to authenticate the tree.
  The server still signs the TLS handshake to prove it holds the private key for its certificate. [Let's Encrypt plans to use MTCs with ML-DSA](https://letsencrypt.org/2026/12/03/crypto-algorithms.html).

- **Switch to post-quantum algorithms where the tools support them.** [ML-KEM establishes shared secrets and ML-DSA provides signatures](../identity-signers-and-remoting/#the-math).
  Both ends of a connection need to support the new key exchange. For signatures, the signer and whoever verifies them both need to support the new format.
  For a [hardware-backed login](../openssh-fido2-hardwarekey/), I would check whether my device can create the new kind of credential, then register and test it before retiring the old one.

- **Buy time where an upgrade has to wait.** I can make a legacy service accessible only through a tunnel whose key exchange I have already upgraded.
  For certificates, [Let's Encrypt recommends P-384 or RSA-3072](https://letsencrypt.org/2026/12/03/crypto-algorithms.html) as interim choices. Those algorithms still need a post-quantum replacement.

- **Re-encrypt archives I still control.** I would start with [OpenPGP-encrypted backups](../openpgp-card-hardware-keys-remotely/#motivation) that need to stay confidential for years.
  I can encrypt a test copy with the new recipient key and make sure I can decrypt it from my recovery setup before replacing the other copies I control.
  I'll keep the old keys for archives I still need to read. Copies someone has already collected retain their original protection.

## Upgrading My Setup

### TLS and SSH Protection Against Harvest Now, Decrypt Later

Both [TLS](../identity-signers-and-remoting/#hybrid-post-quantum-key-exchange-in-tls-1.3) and [SSH](https://www.openssh.org/pq.html) can use hybrid post-quantum key exchange with the certificates and host keys I use today.
In my December 4 checks, Nextcloud's endpoint on the [Traefik setup I described in the Mailu post](../digital-civil-rights-mailu/#traefik-reverse-proxy) negotiated `X25519MLKEM768` and presented an RSA certificate.
The SSH paths I checked also negotiated a hybrid exchange and used classical host signatures.

> **The basic idea of an authenticated key exchange.**
>
> [Wong, §7.1.2, Authenticated key exchanges](https://livebook.manning.com/book/real-world-cryptography/chapter-7#34) explains how a signature lets the client check who supplied a temporary key-exchange public key. The server signs that key with its long-term signing key. Applied to a KEM, a straightforward sequence would be the following.
>
> 1. The client asks to connect.
> 2. The server generates a temporary KEM key pair. It signs the temporary public key with its long-term signing key and sends the public key, signature, and certificate to the client.
> 3. The client checks the certificate for the intended server name, obtains the server's public signing key from it, and verifies the signature on the temporary KEM public key.
> 4. The client uses that KEM public key to produce a shared secret and a ciphertext. It keeps the secret and sends the ciphertext to the server.
> 5. The server uses its temporary KEM private key to recover the same secret. Both sides can now derive symmetric encryption keys for their communication.

In this sequence, the server has to wait for the client's ciphertext before it knows the shared secret.
[TLS 1.3 encrypts the server's certificate and handshake signature](https://www.rfc-editor.org/rfc/rfc9846.html#section-2) using keys derived from the exchange. With the sequence above, sending those encrypted authentication messages would require another reply from the server.
Every additional round trip adds network delay.

TLS therefore puts the client's key-exchange public key in its initial request. The server can use it immediately, establish the secret, and send the information the client needs to obtain the same secret in its first reply.
For elliptic-curve Diffie-Hellman, each side can generate its public share independently and calculate the shared secret once it receives the other's share.
For a KEM, one side generates a public key and the other uses it to create a ciphertext. TLS assigns the public key to the client and ciphertext generation to the server so both can establish the secret in this request-reply exchange.

The hybrid handshake runs both mechanisms and uses both secrets to derive encryption keys.

1. **X25519 supplies the classical secret.** Each side generates a temporary private value and sends the corresponding public share.
   In the elliptic-curve picture from [Wong, §5.3.2, Elliptic Curve Diffie-Hellman](https://livebook.manning.com/book/real-world-cryptography/chapter-5#152), the public points are `aG` and `bG`, where `G` is a fixed point on the curve. Each side multiplies the other's public point by its own private value. Both arrive at the same point because `a(bG) = b(aG)`.
2. **A key encapsulation mechanism (KEM) supplies the post-quantum secret.**

   1. **The client sends its public key.** It generates a temporary ML-KEM-768 key pair, sends the encoded public key `pk` to the server, and keeps the private key.
   2. **The server derives a secret and an encryption seed.** It chooses 32 random bytes `m` and computes `h = SHA3-256(pk)`. It then appends the 32 bytes of `h` to `m` and hashes that 64-byte string with `d = SHA3-512(m || h)`. Here, `||` means byte concatenation in that order. The first 32 bytes of the 64-byte digest `d` become the shared secret `K`. The last 32 bytes become an encryption seed `r`.
   3. **The server encrypts `m` for the client.** It passes `pk`, `m`, and `r` to ML-KEM's public-key encryption operation. The public key determines which private key can decrypt the result. The seed `r` determines the temporary random values used inside encryption, so repeating the operation with the same three inputs produces the same ciphertext. The server sends this ciphertext `c` to the client and keeps `K`.
   4. **The client recovers `m` and derives the same secret.** It decrypts `c` with its private key. With the recovered `m` and its own public key `pk`, it can repeat both hash calculations from step 2 and obtain the same `K` and `r`.
   5. **The client checks the ciphertext.** It encrypts the recovered `m` using `pk` and the reconstructed `r`. If this reproduces the ciphertext it received, the client accepts `K`. Both sides now hold the same shared secret.

   A listener sees `pk` and `c` and can compute `h`. To repeat the calculation that produces `K`, the listener also needs `m`. Recovering `m` from the ciphertext requires defeating ML-KEM's encryption, which relies on lattice problems believed hard even for quantum computers. [FIPS 203, §§6.2-6.3](https://nvlpubs.nist.gov/nistpubs/FIPS/NIST.FIPS.203.pdf#page=42) specifies the procedure.
   Wong introduces [key encapsulation in §6.2.1](https://livebook.manning.com/book/real-world-cryptography/chapter-6#29) and explains [Kyber, the basis for ML-KEM, in §14.3.3](https://livebook.manning.com/book/real-world-cryptography/chapter-14#120).
   
   On my two SSH paths, the server uses the client's [Streamlined NTRU Prime public key](https://www.rfc-editor.org/rfc/rfc9941.html#section-3) to generate a secret and a ciphertext. It keeps the secret and sends the ciphertext. The client uses its matching private key to obtain the secret from the ciphertext.
3. **Key derivation turns both secrets into traffic keys.** [TLS joins the two 32-byte secrets](https://www.rfc-editor.org/rfc/rfc10024.html#section-4.3) and uses them as input to its [HKDF key schedule](https://www.rfc-editor.org/rfc/rfc9846.html#section-7.1).
   The SSH exchange I saw hashes the joined secrets with SHA-512 before SSH derives its keys.
   Each protocol derives a key for each direction and uses symmetric authenticated encryption such as AES-GCM to protect the data.
   See [Wong, §8.6, Key derivation with HKDF](https://livebook.manning.com/book/real-world-cryptography/chapter-8#102) and [§4.5, Authenticated encryption](https://livebook.manning.com/book/real-world-cryptography/chapter-4#85).

The server can now encrypt its certificate and handshake signature using keys derived for the handshake and include them in its first reply.
The signature covers the handshake so far, including the client's public shares and the server's response.
The client derives the same handshake keys, decrypts those messages, and verifies the signature with the public signing key from the server's validated certificate.

**A passive attacker records the connection.**
The recording contains the public shares, the KEM ciphertext, and the encrypted traffic.
Years later, a sufficiently capable quantum computer running [Shor's algorithm](https://livebook.manning.com/book/real-world-cryptography/chapter-14) could recover the X25519 secret from those shares.
The attacker would still need the KEM secret to reconstruct the traffic keys.

> Recovering the server's long-term signing key would let the attacker sign new handshakes, as in the active-attacker example below.
> The traffic keys for the recorded session came from the two exchange secrets.
> To decrypt that recording, the attacker would still need to reconstruct those traffic keys.
> As long as the KEM holds up, a connection I make today can therefore resist "harvest now, decrypt later" while the server still uses classical signatures.

**An active attacker interferes while I connect.**
The attacker can try to substitute their own key shares as a **man in the middle** and take part in the exchange.
The key exchange can establish a secret with whoever supplied the other side's shares.
To make sure it shares that secret with the server I meant to reach, my client verifies the **server's signature** over the handshake using the public key it trusts for that server.
The bank example below shows what the server signs.
[Wong, §7.1.2, Authenticated key exchanges](https://livebook.manning.com/book/real-world-cryptography/chapter-7#34) explains this use of signatures.

> **Alice connects to her bank.**
>
> 1. Alice opens `bank.example`.
     Her browser checks the name in the bank's certificate and verifies its chain back to a certificate authority it trusts.
     The certificate gives the browser the bank's public signing key.
     Mallory can copy the certificate.
     **As long as the signature scheme holds up, producing a signature that verifies with the bank's public key requires the bank's private key**.
> 2. Alice sends her temporary share `aG`, and the bank replies with `bG`.
     The bank uses its long-term signing key to **sign a hash of the handshake** so far, including both shares.
     We can **use the pair `(aG, bG)` to stand for that handshake** in this example.
> 3. Mallory replaces `bG` with her own share `mG`.
     Alice and Mallory could now compute the same Diffie-Hellman secret, since `a(mG) = m(aG)`.
    But Alice's browser checks the signature against **the exchange it took part in**, which now contains `(aG, mG)`.
    The bank's genuine signature for `(aG, bG)` fails that check.
    A signature from Mallory's own signing key also fails because Alice checks it with the bank's public key.
> 4. Suppose Mallory can forge the bank's classical signature while Alice is connecting.
     For example, she might already have used a quantum computer to recover the bank's private signing key.
     Alice's browser can now accept a signature for the substituted exchange.
     Even with a hybrid handshake, Mallory can take part in the post-quantum key exchange as Alice's peer and establish a second connection to the bank.
     She knows both sets of traffic keys because she is an endpoint of both connections.

The timing determines which protection I need. If Mallory only records a genuine connection today, a signature forgery years later gives her a way to impersonate the bank in a new connection. The old recording still faces the hybrid key exchange.
To protect new connections from active impersonation, I need to upgrade the authentication as well.

- For TLS, that means the certificate chain that vouches for the site's public key and the server's signature over the handshake.
- For [SSH](../openssh-fido2-hardwarekey/), the server signs a hash of the exchange with its long-term private host key.
  My client checks that the server's public host key matches the one I trust in `known_hosts`, then uses that public key to verify the signature.
  If Mallory recovers the server's private host key, she can sign a substituted exchange just as in the bank example.
  To protect against that, the server needs a new host key pair for post-quantum or hybrid signatures.

> **Bootstrapping trust with TOFU.**
>
> [Wong, §10.4.1, Trust but verify](https://livebook.manning.com/book/real-world-cryptography/chapter-10#92) describes the familiar SSH approach as *trust on first use* (TOFU). On the first connection, I accept the server's public host key and save it under the server's hostname in `known_hosts`. My client then expects that key on later connections and uses it to verify the server's handshake signatures.
>
> After creating a post-quantum host key, I have two ways to establish trust in its public key.
>
> 1. **Start from scratch.** I accept and save the new public key as I would on a first connection. This assumes that the first encounter really reaches my server. If I have access to the server's console, I can check that assumption by comparing the public-key fingerprint there with the one shown by my SSH client.
> 2. **Use the existing trusted connection.** While I still trust the old host key and its classical signature scheme, I can connect using that key, retrieve the new public key from the server, and add it to `known_hosts`. The old signature authenticates the connection over which I obtain the replacement key. This carries my existing trust forward, provided the old authentication is still secure when I make the transfer.

**Summary**

[TLS](../identity-signers-and-remoting/#hybrid-post-quantum-key-exchange-in-tls-1.3) and [SSH](../openssh-fido2-hardwarekey/) negotiate which key exchange to use, making an incremental upgrade practical.
A server can continue accepting classical key exchange from older clients while preferring a hybrid exchange when both sides support it.
Connections that negotiate the hybrid exchange gain protection against passive recording for later decryption, as long as the post-quantum component holds up.

If Mallory can forge the server's classical signatures, she can carry out a **man-in-the-middle (MITM) attack** during a hybrid exchange, impersonating the server and reading the traffic she relays between the two connections.
Protecting against that man-in-the-middle attack also requires upgrading server authentication to post-quantum or hybrid signatures.

### Interlude: StrictHostKeyChecking

Writing out the difference between key exchange and authentication made me reconsider a habit of my own.
I often connect with [SSH](../openssh-fido2-hardwarekey/) like this:

```bash
ssh -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no my-server
```

The reason is my combination of jump hosts and root access through localhost.
I use the [WireGuard star topology described in my Teleport post](../security-identity-goteleport/#virtualized-mesh-networks), with a public VPS as the hub and machines at home connected to it.
The [WireGuard section of my ODROID post](../odroid-m1-dockerized-homeassistant/#wireguard) also shows how I reach a home machine through the VPS using `ProxyJump`.
The following example uses generic names and a home server at the illustrative WireGuard address `10.77.0.2`.

On these machines, I disable root SSH login from outside but allow it through loopback.
I described this arrangement in the [ODROID setup](../odroid-m1-dockerized-homeassistant/#odroid-m1-basic-set-up).
The server-side policy can be written as follows:

```text
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no

Match Address 127.0.0.1,::1
    PermitRootLogin prohibit-password
```

A connection arriving from outside cannot log in as root.
A connection from `127.0.0.1` or `::1` can use root's authorized public keys.
On my workstation, the corresponding jump configuration looks like this:

```sshconfig
Host home-server-via-vps
    HostName 10.77.0.2
    User admin
    IdentityFile ~/.ssh/id_ed25519
    ProxyJump jumpuser@vps.example.org

Host home-server-root-via-vps
    HostName 127.0.0.1
    ProxyJump home-server-via-vps
    User root
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
```

Running `ssh home-server-root-via-vps` establishes three SSH connections:

1. My workstation connects to the VPS as `jumpuser`.
2. The VPS opens a TCP connection to `10.77.0.2:22` through WireGuard. My workstation uses that forwarded connection to authenticate to the home server as `admin`.
3. The home server opens a TCP connection to its own `127.0.0.1:22`. My workstation uses this second forwarded connection to authenticate as `root`. The SSH server sees a loopback connection, so the root-login exception applies.

All three SSH clients run on my workstation, and each connection has its own key exchange and authentication.
For local access, I use the same final step with `ProxyJump admin@home-server`, without the VPS.

The annoyance was host-key conflicts.
I use this localhost pattern on several machines, each with a different host key.
Without a separate name for host-key lookup, the final connections all appear under `127.0.0.1` in `known_hosts`.
A key saved for one machine then conflicts with the key presented by another.
Disabling strict checking and discarding the user host-key database removed those interruptions, and that became a habit.

**Why I felt reasonably comfortable with this.**
When provisioning a VPS, I install my login public key through a channel such as the provider's web console.
The account's `authorized_keys` file determines which public keys can authenticate.
As long as the server is uncompromised, the signature scheme remains secure, and Mallory has no authorized private key, she cannot log in as me.

That also prevents a particular man-in-the-middle attack.
Mallory cannot accept my public-key login on a fake server and simply forward the resulting signature to the genuine server.
My client signs data that includes the SSH session identifier.
Mallory's separate connection to the genuine server has a different identifier, so my signature does not authenticate her connection.
[RFC 4252, §7](https://www.rfc-editor.org/rfc/rfc4252.html#section-7) specifies what the client signs.
She therefore cannot use my login proof to maintain two separately encrypted connections and relay my actual server session between them.

There is still a way to impersonate the server without logging in to the real one.
Mallory can present her own host key, accept my login on her server, and display a fake shell.
If I then upload a private file, she receives it.
The genuine server's `authorized_keys` file never participates in that connection.

For my actual workflow, though, a convincing imitation would take considerably more than a familiar shell prompt.
My servers are **pets rather than cattle**.
I go there to work on particular [containers](../odroid-m1-dockerized-homeassistant/), maintain a [mail service](../digital-civil-rights-mailu/), or investigate a [network node](../digital-civil-rights-networking-nym-node-operator-guide-2026/).
I expect the relevant configuration, logs, running services, and application state to be there.
Since Mallory cannot log in to the real machine, she would have to imitate enough of that specific environment to support the maintenance work I came to do.
If I also observe the results through the website or the network the node participates in, her imitation has to survive those independent checks.
That is a substantial practical hurdle, although it does not establish the server's identity before I start working.

The jump connections can provide protection as well.
The `StrictHostKeyChecking no` setting for `home-server-root-via-vps` does not automatically disable checking for `home-server-via-vps` or the VPS.
If my workstation verifies the home server's host key on the connection as `admin`, the final root connection runs inside that authenticated SSH connection.
Assuming the home server is uncompromised and forwards to its own loopback SSH server, an outside man-in-the-middle cannot substitute a fake root server inside that channel.
Verifying the VPS's host key protects the first hop. The remaining path also needs protection, supplied here by the authenticated WireGuard tunnel and, when checked, the home server's own SSH host key.

**HostKeyAlias removes the original annoyance.**
[OpenSSH's `HostKeyAlias` option](https://man.openbsd.org/ssh_config.5#HostKeyAlias) gives the client a name to use when looking up or saving a server's host key, independently of the address it connects to.
I can keep `HostName 127.0.0.1` and associate its host key with `home-server`.
Root and the regular user connect to the same SSH server, so they normally see the same host keys.
The local and remote routes can share that identity too.

After removing the old `StrictHostKeyChecking no` and `UserKnownHostsFile /dev/null` overrides, I can apply a common block to all four names:

```sshconfig
Host home-server home-server-via-vps home-server-root home-server-root-via-vps
    HostKeyAlias home-server
    StrictHostKeyChecking ask
    UserKnownHostsFile ~/.ssh/known_hosts
```

A different machine gets its own alias, such as `another-server`, even though its root connection also uses `127.0.0.1`.
With `ask`, my client asks before recording an unknown key and refuses a changed key.
For the first connection under the alias, I can compare the fingerprint with the server's console or obtain the key through an already verified connection, as in the TOFU discussion above.
Once the trusted key is recorded, I can use `StrictHostKeyChecking yes` to require it from the outset.
This lets me keep the same jump routes and root-login policy while checking the server's identity before sending commands or files.

### SSH

[SSH](../openssh-fido2-hardwarekey/) is the mechanism I rely on to reach and maintain my remote servers.
If an upgrade breaks it, I may lose the access I need to repair the problem.
Before changing cryptographic algorithms, I therefore need to understand what the software supports, where its packages come from, how mature the changes are, and how I can recover if a deployment goes wrong.

**OpenSSH already supports post-quantum cryptography, with different deployment histories for key exchange and signatures.**

- **Hybrid key exchange has been preferred by default since OpenSSH 9.0, released in April 2022.** The initial choice combined Streamlined NTRU Prime with X25519.
  OpenSSH 9.9 added `mlkem768x25519-sha256`, and 10.0 made that the preferred exchange.
  These mechanisms address the harvest-now, decrypt-later problem explained above. The [OpenSSH post-quantum overview](https://www.openssh.org/pq.html) describes their availability.
- **Hybrid signatures became enabled in OpenSSH 10.6, released in October 2026.** The `ssh-mldsa44-ed25519` scheme combines ML-DSA-44 with Ed25519 and supports both host and user authentication.
  This gives me a native migration path for the server's handshake signature and my own login signatures.
  It requires supporting software on both ends and new keys. An update does not convert existing RSA or Ed25519 keys into hybrid keys.
  The [10.6 release notes](https://www.openssh.org/txt/release-10.6) describe the change.

That distinction affects the timing.
I can use an established hybrid key exchange to protect today's traffic against later decryption while preparing the signature migration.
The classical signatures still need replacing before I have to defend against a man-in-the-middle who can forge them during a connection.

**Upstream support and distribution packages are separate questions.**
I mostly use Debian and Ubuntu.
Here is the current package situation:

- **Debian 13 / Trixie:** the official [`trixie-backports` repository lists OpenSSH 10.6p2](https://packages.debian.org/trixie-backports/openssh-server). There is an official package route to the new signature support.
- **Ubuntu 24.04 / Noble:** my installed OpenSSH 9.6p1 supports the NTRU Prime/X25519 hybrid exchange, but does not support the new hybrid signatures.
  Canonical announced its [`canonical-foundations/noble-pq` testing PPA on December 11](https://discourse.ubuntu.com/t/early-preview-post-quantum-cryptography-ppa-for-ubuntu-24-04-lts-noble/93084).
  It currently supplies OpenSSL 3.5, with OpenSSH 10 planned for the following six months.
  The intended route is through `noble-backports` and later into the main Noble archive.
- **Ubuntu 26.04 / Resolute:** the release and its current security updates package OpenSSH 10.2p1.
  [Canonical's post-quantum overview](https://ubuntu.com/blog/ubuntu-post-quantum-cryptography) confirms that this LTS ships OpenSSH 10.2 and OpenSSL 3.5, with ML-KEM-768/X25519 hybrid key exchange enabled by default for compatible peers.
  Its OpenSSH packages do not yet provide the `ssh-mldsa44-ed25519` hybrid signatures enabled in 10.6.
  Moving from 24.04 to 26.04 therefore gives me the newer hybrid key exchange through the normal distribution packages, while the host and user signature migration still needs a later package update.

  > I could not find an equivalent Canonical testing PPA for 26.04, which already ships OpenSSL 3.5 and hybrid key exchange.
  > For hybrid SSH signatures, I found neither a Canonical testing repository nor an announced delivery date for Resolute.
  > The Noble PPA's six-month plan does not specify a Resolute schedule.

For upgrade planning, [Canonical's support calendar](https://ubuntu.com/about/release-cycle) lists standard security maintenance until **May 2029 for Ubuntu 24.04** and **May 2031 for Ubuntu 26.04**.
That leaves time to plan the operating-system upgrade alongside the SSH migration.

I also need to distinguish the operating system's OpenSSH server from other SSH endpoints.
For example, [Git hosting over SSH](../digital-civil-rights-gitea/) may use an implementation supplied with the application.
Its algorithm support needs checking separately.
Likewise, upgrading OpenSSH does not change the algorithms that an existing [hardware-backed login credential](../openssh-fido2-hardwarekey/) can sign with.

**Package provenance is a requirement of its own.**
For this component, I will use packages supplied by my distribution or an official package channel from the OpenSSH project itself, if one is offered.
A third-party PPA having a newer version is insufficient reason to trust it with the software that controls access to my servers.

Even official channels have different purposes.
Canonical explicitly labels its Noble PPA an early testing preview and asks for testing on non-production systems.
Debian's [Backports instructions](https://backports.debian.org/Instructions/) explain that backports receive less extensive testing than Stable and have best-effort support.
An official backport meets my provenance requirement, but I still need to assess its suitability for a particular server.

**Maturity matters alongside the mathematical security argument.**
The current attention to post-quantum cryptography creates pressure to deploy it.
I want to avoid letting that pressure turn my remote servers into test systems for recently introduced authentication code.
A hybrid construction provides resilience if one of its mathematical components turns out to be weak. It does not prevent implementation bugs or mistakes in packaging and service configuration.

The signature transition has already involved a compatibility change.
OpenSSH 10.6 removed the `@openssh.com` suffix used by its experimental predecessor and required those experimental keys to be regenerated or removed.
That is a concrete reason to examine the release history before adopting the feature.
It does not prove that the implementation was rushed, and the attention surrounding post-quantum cryptography does not establish that either.

I want a maintained version whose deployment and compatibility history give me confidence, without having to chase every new feature release.
That still includes applying necessary security updates.
No release or repository can promise freedom from emergency fixes, but I can avoid adding unnecessary feature churn to the maintenance of my servers.

**Preserving access is part of the upgrade decision.**
Before changing production [SSH](../openssh-fido2-hardwarekey/), I need a recovery route that works independently of it.
I want one self-hosted solution that I can deploy across my VPS providers and my own machines, with the same recovery procedure everywhere.
The provider's serial or VNC console, or a local console on my own hardware, would be the fallback of the fallback.
Keeping an existing SSH session open helps during a change, but that session cannot recover the machine after it disconnects or the server reboots.

I would first reproduce the relevant setup on a test system, including the [jump chain and localhost root access](#interlude:-stricthostkeychecking) and the login credentials I actually use.
A production migration would then proceed one server at a time, with a way to restore the previous package and configuration.
I would add new keys alongside working credentials and test fresh connections before retiring anything.

> Because my [multiplexing setup](../openssh-fido2-hardwarekey/#ssh-multiplexing-/-pre-authentication) can reuse an authenticated connection, a successful new terminal window alone would not demonstrate that the new authentication works.

My immediate priority is to verify the hybrid key exchange already available through supported distribution packages.
The newer host and user signatures need a separate migration decision that accounts for the package source, implementation maturity, hardware support, and continued access to each server.

**An independent emergency shell during the migration.**
Running a second [SSH](../openssh-fido2-hardwarekey/) server on port `22222` would help with a broken configuration on port `22`.
But if both services use the same executable and libraries, a package upgrade could break both.
I would prefer a separate implementation, with its own configuration, server identity, and login credentials.
My initial shortlist had two candidates:

- **[wolfSSHD](https://github.com/wolfSSL/wolfssh/blob/v1.6.0-stable/README.md):** a separate server that accepts ordinary OpenSSH clients when both support the chosen algorithms.
  I would build it with the wolfSSH and wolfSSL libraries linked into the executable and leave its post-quantum features disabled.
  Its job would be to provide a dependable classical emergency login while I work on the main service.
  Library security updates would require rebuilding and replacing that executable.
- **[ttyd](https://github.com/tsl0922/ttyd):** a browser terminal that can start a local shell directly.
  I would give it its own HTTPS endpoint and authentication, and run the shell as a recovery user with `sudo` access.
  It would run directly as a system service, independently of my normal reverse proxy, containers, and central login services.
  Upstream also offers static binaries, which I would evaluate to avoid sharing cryptographic libraries with the main service.

I began by checking their security history, update process, and behaviour on my distributions.
The [ttyd vs. GoTTY comparison below](#ttyd-vs.-gotty) records how that research changed my preference.
Either service would have separate keys and credentials on each server.
I would test a fresh login after a reboot, including whether I can obtain the privileges needed to repair it.

One option for additional protection is [Single Packet Authorization (SPA), for example with fwknop](https://www.cipherdyne.org/fwknop/docs/fwknop-tutorial.html).
A fixed port-knocking sequence can be observed and replayed.
With SPA in symmetric mode, the recovery client and server instead hold preshared encryption and HMAC keys:

1. The firewall normally blocks the emergency service's port.
2. The recovery client sends one encrypted, authenticated request naming its public IP address and the port it wants to reach.
3. The server verifies the HMAC, checks the request's age, and rejects previously used requests.
4. It temporarily permits connections from that IP address to the requested port.
5. I connect to the emergency service and complete its own authentication and server-identity checks.

This keeps the emergency service behind an additional symmetric authentication step.
The temporary firewall rule authorizes an IP address; it does not cryptographically authenticate each connection or replace protection against a man-in-the-middle attack.
The service still needs its own verified server identity and login authentication.
With this option, I would also keep the SPA secrets and instructions in my recovery setup, so I can unlock the port when my usual workstation is unavailable.

> **The recovery mechanism could itself lock me out.**
>
> The firewall changes needed for this SPA setup introduce another place where I could make a mistake.
> A bad rule could block the emergency service or even my working [SSH connection](../openssh-fido2-hardwarekey/).
> I see two options for limiting that risk:
>
> 1. **Confine SPA's firewall changes to the emergency port.** I could use a dedicated chain for TCP port `22222`, leaving port `22`, other services, and the existing firewall policies alone.
>    [fwknop's `OPEN_PORTS` setting](https://github.com/mrash/fwknop/blob/master/server/access.conf) can restrict authorization requests to that one port.
>    With correctly scoped rules, a failed unlock would leave only the emergency port closed.
>    fwknop would still have permission to change firewall rules beyond that port. A mistake in its configuration could therefore still affect other ports.
> 2. **Use ttyd's own HTTPS client-certificate authentication.** [ttyd can require a client certificate directly](https://github.com/tsl0922/ttyd/wiki/SSL-Usage), without a separate reverse proxy or SPA service.
>    My browser checks the server's certificate. The server checks that the browser's client certificate was issued by my recovery CA and requires proof that the browser holds the matching private key. Only then can the browser access the terminal.
>    If the chosen port is already permitted, the firewall needs no change. Otherwise, I would add one static allow rule for that port, with no firewall updates during individual logins.
>    The TLS listener would remain publicly reachable, with the certificate requirement protecting access to the terminal.
>
> At that stage, **ttyd with its own HTTPS and client-certificate authentication looked like the option with fewer moving parts**.
> One service would handle the encrypted connection, authenticate the browser, and start the shell.
> It also helps that ttyd is available in the standard Universe repositories for [Ubuntu 24.04](https://packages.ubuntu.com/en/noble/ttyd) and [Ubuntu 26.04](https://packages.ubuntu.com/en/resolute/ttyd), without an additional PPA.
> That advantage is release-specific: [Debian's archive currently lists ttyd](https://api.ftp-master.debian.org/madison?package=ttyd&text=on) in Testing and Unstable, but not Debian 13 Stable.
>
> This would be a temporary migration tool.
> Once the migration on a server is complete and I have tested normal access through fresh connections, including after a reboot, I could uninstall the emergency service again.
> I would also retire its dedicated credentials and remove any firewall exception added for it, along with the temporary SPA configuration if I had used that option.

**A reusable client connection and temporary passwordless sudo.**
For the [ttyd](https://github.com/tsl0922/ttyd) option, I want to combine a client connection that I unlock once with administrative access that I can enable for individual support sessions.
The two controls would work together:

1. **I unlock the client locally.** I would start a helper on my workstation and enter the passphrase for the private key associated with my recovery client certificate.
   The helper would verify the server's certificate and establish an authenticated TLS/WebSocket connection using [ttyd's client-certificate support](https://github.com/tsl0922/ttyd/wiki/SSL-Usage).
   It would keep the unlocked key in its process and maintain the terminal connection, much as my [SSH agent](../openssh-fido2-hardwarekey/#ssh-agent) keeps an unlocked signing key available.
   This helper would handle the TLS key itself; `ssh-add` would continue to handle my SSH keys.
2. **The connection opens a normal recovery shell.** The server would start `bash` directly as the dedicated `recovery` account, without running a Linux login prompt.
   I could let an assistant send commands and read output through the helper, using a local socket accessible only to my workstation user.
   Normally, `sudo` would require the recovery account's password.
3. **I enable administrative work when needed.** Using password-protected `sudo` myself, for example in my own browser session, I could create a temporary, root-owned file such as `/etc/sudoers.d/90-recovery-temporary`.
   A rule such as `recovery ALL=(ALL:ALL) NOPASSWD: ALL` would permit passwordless elevation for that account while the file is present.
   I would [validate the sudoers configuration with `visudo`](https://www.sudo.ws/docs/man/visudo.man/).
4. **The assistant reuses the existing connection.** Commands would continue through the same helper and terminal session without another client-key unlock.
   For administrative commands, it could use [`sudo -n`](https://www.sudo.ws/docs/man/sudo.man/), which fails instead of prompting if a password is required.
   The assistant would need neither my private-key passphrase nor the recovery account's password.

The temporary [sudoers rule](https://www.sudo.ws/docs/man/sudoers.man/) would apply to all sessions of the recovery account.
After the administrative work, I would remove it, clear that account's cached sudo authentication with `sudo -K`, and close any root shells opened for the repair.
Removing the rule would not terminate commands already running as root.
The client helper could remain connected for ordinary commands, and I could enable another period of passwordless sudo later without unlocking the client again.

The unlock would last for the helper's lifetime.
If the network connection dropped, the helper could establish a fresh authenticated connection using the key it already holds; restarting the helper would require another unlock.
This client helper still needs to be implemented and tested against [ttyd's terminal message protocol](https://github.com/tsl0922/ttyd/blob/1.7.7/src/protocol.c) before I rely on it during the migration.
The server would continue to need only ttyd and the recovery account's sudo policy.

**Longer classical signing keys as an interim measure.**
[Cook's reported speculation](https://www.johndcook.com/blog/2026/12/05/dlp-attack/) concerns a possible reduction from `N/2` to `N/3` bits of security for elliptic-curve keys.
Under that assumption, a 256-bit curve would offer roughly 85 bits of security, while a 384-bit curve would offer 128.
That makes moving to a larger curve an interim option to investigate while the post-quantum signature upgrade waits.
It is a response to an unconfirmed attack, not evidence that larger classical keys are post-quantum safe.

For software signing keys, [OpenSSH already supports RSA and ECDSA with 256-, 384-, and 521-bit curves](https://github.com/openssh/openssh-portable/blob/V_9_6_P1/ssh-keygen.1).
I could generate a new RSA-4096 or P-521 key pair, install its public key alongside a working login key, and test it before retiring the old credential.
The server's host signing key needs a separate change: a larger user login key does not strengthen the server's handshake signature, and neither change upgrades the key exchange.

My [Ed25519 and FIDO2 login keys](../openssh-fido2-hardwarekey/) cannot simply be made longer by changing a size option.
Ed25519 has a fixed size; changing to another algorithm requires a new key pair.

> That earlier discussion [Why must the private key be smaller than N?](../bip39-bip32-key-derivation/#from-the-seed-to-the-master-key-and-chain-code) explains the curve's fixed group order and private-key range checks using secp256k1 as the example.

> **Signature Schemes as Partial Applications of Higher-Order Functions**
>
> In a programming model, I can represent [ECDSA](https://www.rfc-editor.org/rfc/rfc5656.html#section-3) and [EdDSA](https://www.rfc-editor.org/rfc/rfc8032.html#section-3) as higher-order functions.
> They accept mathematical parameter objects and functions such as a hash function, then return the key-generation, signing, and verification functions for those choices.
> A named curve parameter set, such as `P384_parameters`, bundles the field, curve equation, generator point, and that point's order.
> Schematically:
>
> ```text
> ECDSA_P384 = ECDSA(P384_parameters, SHA384, ...)
> Ed25519    = EdDSA(edwards25519_parameters, SHA512, ...)
> Ed448      = EdDSA(edwards448_parameters, SHAKE256, ...)
> ```
>
> **ECDSA and EdDSA use different signing and verification procedures.**
> EdDSA has multiple standardized parameter sets: [Ed25519](https://www.rfc-editor.org/rfc/rfc8032.html#section-5.1) and the larger [Ed448](https://www.rfc-editor.org/rfc/rfc8032.html#section-5.2).
> Each fixes its own curve, hash function, and other parameters.
> The ellipses stand for the remaining standardized choices, including encoding rules.
>
> For ECDSA, P-256 (`secp256r1`), P-384 (`secp384r1`), and P-521 (`secp521r1`) supply three different sets of curve parameters; [RFC 5656, Appendix A](https://www.rfc-editor.org/rfc/rfc5656.html#appendix-A) lists these names.
> The [secp256k1 curve in my BIP-32 examples](../bip39-bip32-key-derivation/#the-public-key-primitive) supplies another set, used by Bitcoin with ECDSA and Schnorr signatures.
> Its parameters differ from P-256 even though both are 256-bit curves.
>
> **Partial application** expresses what happens when I fix those choices.
> Let `Ed25519_parameters` mean the complete fixed set: the edwards25519 curve parameters, SHA-512, encoding rules, and the other choices specified for Ed25519.
> For the signing operation:
>
> ```text
> Ed25519_sign(private_key, message)
>     = EdDSA_sign(Ed25519_parameters, private_key, message)
> ```
>
> The mathematical parameters are fixed; the private key and message remain arguments.
> The cryptographic term is a *parameterized signature scheme*.
>
> In OpenSSH, `ssh-keygen -t ecdsa -b 384` selects ECDSA with P-384, using SHA-384 as [specified for this SSH signature type](https://www.rfc-editor.org/rfc/rfc5656.html#section-6.2.1).
> It generates a new key pair on that curve.
>
> **OpenSSH exposes three curve choices for ECDSA, but only Ed25519 for EdDSA.**
> The SSH protocol [standardizes both `ssh-ed25519` and `ssh-ed448`](https://www.rfc-editor.org/rfc/rfc8709.html#section-3), while [OpenSSH's implementation supports only `ssh-ed25519`](https://www.openssh.org/specs.html).
> The missing choice is in the implementation; EdDSA already has a larger standardized instance.
>
> There is a documented historical reason for this choice.
> In January 2020, Damien Miller [rejected an Ed448 feature request](https://lists.mindrot.org/pipermail/openssh-bugs/2020-January/021043.html), arguing that a practical break of Ed25519 would likely involve a fundamental cryptanalytic advance or quantum computation and would probably threaten Ed448 too.
>
> For these SSH signature types, choosing a size selects a supported parameter set; it does not generate a new curve of an arbitrary size.
> Ed25519 has no 384-bit size option. Moving to Ed448 would keep the EdDSA signing procedure and select a different parameter set, if the software supported it.
> Moving from Ed25519 to ECDSA on P-384 instead changes both the signing algorithm and the curve.
>
> **More bits do not guarantee stronger cryptography.**
> In the function model, supplying larger numbers does not establish that the chosen parameters define a hard mathematical problem.
> Some valid elliptic curves have structures that let an attacker recover a private scalar efficiently from its public point.
> For example, an anomalous curve has a group order equal to the field prime; known attacks can [transfer its discrete-logarithm problem to an easy problem in another group](https://safecurves.cr.yp.to/transfer.html).
> A larger field does not remove that structural weakness.
>
> **NIST has a history of misleading implementers into trusting unsafe cryptography.**
> The concrete example is its standardization of [the NSA-developed Dual_EC_DRBG random-number generator](https://livebook.manning.com/book/real-world-cryptography/chapter-8) despite warnings about a possible backdoor.
> [Kostyuk and Landau's analysis of the Dual EC episode](https://journals.law.harvard.edu/nsj/2022/06/dueling-over-dual_ec_drgb-the-consequences-of-corrupting-a-cryptographic-standardization-process/) describes how NIST's approval encouraged wider trust and adoption.
> [NIST's own historical account](https://csrc.nist.gov/projects/random-bit-generation/rbg-archive/nist-sp-800-90-historical-information) acknowledges that cryptographers identified the potential weakness during development.
>
> With enough observed output from Dual EC, an attacker who knows a secret relationship between its two public points can predict subsequent output, as demonstrated in [research on its exploitation in TLS implementations](https://files.usenix.org/s3fs-public/cdn/sec14-paper-checkoway.pdf#page=2).
> The trapdoor concerns the generator's construction and parameters; exploiting it does not require recovering arbitrary private keys on the underlying curve.
> NIST recommended abandoning the generator in 2013 and [removed it from the final revised recommendation in 2015](https://www.nist.gov/news-events/news/2015/06/nist-revises-key-computer-security-publication-random-number-generation).
>
> > *Once a liar, always a liar.* After Dual EC, NIST's seal of approval alone no longer earns my trust.
> > I need transparent parameter generation and independent scrutiny before accepting its recommendations.
>
> There was also a separate concern about how the P-curves were generated.
> [SafeCurves criticizes P-256 and P-384](https://safecurves.cr.yp.to/rigid.html) because their coefficients were derived from seeds whose origins were unexplained.
> Publishing a seed lets me reproduce the coefficient calculation, but does not explain why that seed was selected.
> A designer who knew a secret attack affecting only some curves could search many seeds until the resulting curve was vulnerable.
> P-521 also has a [published seed](https://www.secg.org/sec2-v2.pdf#page=16); its absence from the SafeCurves table does not exempt it from that question.
>
> **The seed story changed in October 2026.** In [*Claude reveals ECDSA curve origins*, published on October 16](https://www.anthropic.com/research/ecdsa-curve-origins), Anthropic researchers describe using Claude to reconstruct the seeds for P-256, P-384, and P-521, among others.
> They reproduce them using the C pseudorandom-number generator `lrand48`, initialized with Unix timestamps, and publish code that anyone can run to check the results.
> For P-521, initializing the generator with the timestamp for August 8, 1997, at 01:12:04 UTC reproduces its published seed as candidate number 1,136.
> Their conclusion:
>
> > In fact, this makes us more confident the curves were chosen without any backdoors or intentional weaknesses.
>
> The researchers also identify remaining questions: why some viable candidate curves were skipped, and how the generator points for P-256, P-384, and P-521 were selected.
>
> I therefore cannot justify replacing Ed25519 with ECDSA on P-384 simply by comparing their bit counts.
> I also need confidence in the parameter-generation process, the signing implementation, and the hardware or software that holds the key.
> A larger curve remains an interim option to assess under the rumoured attack, with those additional trust decisions made explicit.
>
> **RSA-4096 is another classical option.** The move towards elliptic-curve signatures brought strong security with smaller keys and signatures, together with efficient signing.
> [Ed25519 has a 32-byte public key and a 64-byte signature](https://www.rfc-editor.org/rfc/rfc8032.html#section-1); an [RSA-4096 signature occupies 512 bytes](https://www.rfc-editor.org/rfc/rfc8332.html#section-3), before SSH's surrounding encoding.
> OpenSSH [made Ed25519 the default for newly generated keys in version 9.5](https://www.openssh.org/txt/release-9.5), highlighting its small public keys.
> That helps explain why RSA fell out of favour without implying that RSA itself had been broken.
>
> There is also a distinction between RSA keys and the old `ssh-rsa` signature algorithm.
> [OpenSSH 8.8 disabled RSA signatures using SHA-1 by default](https://www.openssh.org/txt/release-8.8).
> The same RSA keys can sign using `rsa-sha2-256` or `rsa-sha2-512`; replacing SHA-1 does not require replacing the key pair.
> An RSA public-key file can therefore still begin with `ssh-rsa` while the connection uses a SHA-2 signature, as [RFC 8332 explains](https://www.rfc-editor.org/rfc/rfc8332.html#section-3).
>
> **RSA also changes the mathematical problem.** Its public modulus is the product of two secret large primes.
> Factoring that modulus reveals the primes and lets an attacker reconstruct the private key.
> This differs from recovering a private scalar from an elliptic-curve public point.
> [Cook's reported `N/3` speculation concerns elliptic-curve cryptography and says nothing has changed for RSA](https://www.johndcook.com/blog/2026/12/05/dlp-attack/).
> If that description of the attack holds, RSA would avoid that particular reduction in security.
>
> The bit counts still need interpreting within each scheme.
> RSA-4096 offers roughly 150 bits of conventional classical security; [NIST's estimate is 152](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-56Br2.pdf#page=48).
> P-521 has a [conventional estimate of 256 bits](https://www.secg.org/sec2-v2.pdf#page=8).
> Applying the rumoured `N/3` rule to a 521-bit curve would instead give approximately 174 bits, if that rule applies as reported.
> These are security estimates, not comparisons of raw key lengths.
>
> Either signing choice can authenticate a hybrid post-quantum key exchange; choosing RSA does not require giving up that traffic protection.
> The host and login signatures would still need their eventual post-quantum upgrade.
>
> **My current preference:** I would favour Ed448 if OpenSSH implemented it.
> Since it does not, I am currently considering either **RSA-4096 with SHA-2 signatures** or **ECDSA with P-521**.

For a hardware-backed credential, the device and its firmware also have to support the replacement algorithm.
I would check that before trading the protection of a hardware key for a larger software key.

For server host-key rotation, compatible clients can use [OpenSSH's `UpdateHostKeys` mechanism](https://man.openbsd.org/ssh_config.5#UpdateHostKeys) to learn additional public keys through a connection authenticated with an already trusted host key.
This uses the existing trust to introduce its replacement, as in the TOFU discussion above, and needs to happen while I still trust the old signature scheme.
Adding a larger key alone does not ensure that clients select it; I need to check the negotiated signature and plan when to stop accepting the old key.

Cook's statement that RSA is unaffected refers to that particular rumour.
A sufficiently capable quantum computer running [Shor's algorithm](https://livebook.manning.com/book/real-world-cryptography/chapter-14) would still break both RSA and classical elliptic-curve cryptography.
Moving to P-521 could provide additional margin against the rumoured attack; neither it nor RSA-4096 would stop Shor's algorithm.

**OpenSSH has no native WireGuard-style preshared-key option.**
I cannot add a random secret to both ends of an ordinary [OpenSSH connection](https://man.openbsd.org/ssh_config.5#KexAlgorithms) and have it mixed into the transport key exchange as with [WireGuard's preshared key](../digital-civil-rights-mailu/#private-link:-wireguard-%28networking-and-network-topology-overview%29).
A password used to log in, or a passphrase that unlocks a private-key file, does not provide that function.

An outer [WireGuard tunnel](../digital-civil-rights-mailu/#private-link:-wireguard-%28networking-and-network-topology-overview%29) with a preshared key could add that protection to the network path it covers.
It would still need a working shell service at the other end, so the tunnel alone would not replace the emergency access above.
SPA serves another purpose: it controls access to the port but does not mix its secrets into the subsequent session's traffic keys.

**Check what each fresh connection actually uses.**
The practical step I can take now is to verify the hybrid exchange supported by my installed packages.
For a [normal SSH login](../openssh-fido2-hardwarekey/), I can disable connection sharing for the check and request verbose output:

```sh
ssh -vvv -o ControlMaster=no -o ControlPath=none admin@server.example
```

I would inspect the selected key-exchange algorithm, the server's host-key signature algorithm, and the algorithm used for my login signature.
These are three separate choices, so a hybrid exchange does not establish that either signature is post-quantum.
The [client configuration reference](https://man.openbsd.org/ssh_config.5#ControlPath) explains how `ControlPath=none` disables connection sharing.
For a [jump chain](../openssh-fido2-hardwarekey/#configure-proxyjump), I need to check each connection separately.
Once the relevant clients work with the new algorithms, I can require them for those hosts instead of continuing to allow an unnoticed classical fallback.

#### ttyd vs. GoTTY

My preference changed as I started preparing the emergency-access setup.
[ttyd](https://github.com/tsl0922/ttyd) initially looked like a good fit: a small executable, a browser terminal, HTTPS with client-certificate authentication, and a local shell without a separate reverse proxy or login service.
I also expected to install it through the normal package repositories on both Debian and Ubuntu.

**The first surprise was Debian 13 / Trixie.**
ttyd is packaged for [Ubuntu 24.04](https://packages.ubuntu.com/noble/ttyd) and [Ubuntu 26.04](https://packages.ubuntu.com/resolute/ttyd), but [Debian's archive lists it](https://api.ftp-master.debian.org/madison?package=ttyd&text=on) in Forky/Testing and Sid/Unstable, with no Trixie package.
That removed one of the conveniences I had counted on.

The package route still looked manageable.
An APT simulation for [Forky's ttyd 1.7.7-8 package](https://packages.debian.org/forky/ttyd) would add exactly three packages: the downloaded ttyd package, plus Trixie's `libwebsockets19t64` and `libwebsockets-evlib-uv`.
It would upgrade or remove no existing packages; the other dependencies, including OpenSSL, were already satisfied.
Before installing it, I looked for publicly reported security problems.

**The open reports changed the balance.**
As of December 15, 2026, the following issues and proposed fixes were still open:

1. **[Client certificates not enforced in upstream Linux release binaries (#1551)](https://github.com/tsl0922/ttyd/issues/1551).** The author reports that ttyd 1.7.7 binaries built with Mbed TLS accept clients that provide no certificate, despite client-certificate authentication being configured.
   This report concerns those prebuilt artifacts; it does not establish that Debian's OpenSSL-linked package has the same problem.
2. **[Plaintext WebSocket upgrades with SSL enabled (#1550)](https://github.com/tsl0922/ttyd/pull/1550).** The proposed fix describes a separate path where a plaintext WebSocket connection can be accepted on the TLS port, avoiding the TLS handshake and its expected client-certificate check.
   The report does not limit itself to the Mbed TLS binaries.
3. **[Failed privilege dropping (#1600)](https://github.com/tsl0922/ttyd/pull/1600).** The author reports that starting ttyd as root with `--uid` but without `--gid` can leave it running as root with libwebsockets 4.x.
   My intended systemd setup would start the service directly as the recovery account, avoiding that particular root-to-user transition.
4. **[WebSocket authentication state and logging (#1599)](https://github.com/tsl0922/ttyd/pull/1599).** This proposed fix covers Basic-authentication state, conditional disclosure of initial terminal metadata, and logging failed authentication tokens.
   Several findings concern Basic/AuthToken flows; they should not all be treated as demonstrated defects in certificate-only authentication.
5. **[A crash on an empty WebSocket message (#1546)](https://github.com/tsl0922/ttyd/issues/1546).** The report describes a remotely triggered crash in ttyd 1.7.7 with libwebsockets 4.3.3.
   It explicitly says that an authenticated deployment requires successful authentication before reaching the crash.

The dependencies also need attention.
Debian currently lists [CVE-2026-95114](https://security-tracker.debian.org/tracker/CVE-2026-95114) and [CVE-2026-95115](https://security-tracker.debian.org/tracker/CVE-2026-95115), two JSON-parser denial-of-service findings, as unresolved in Trixie's libwebsockets package.

> For me, the authentication reports were particularly uncomfortable in a service whose purpose is to preserve emergency administrative access.

**The separation from SSH had also grown on me.**
I wanted the recovery procedure to use a different protocol, client, credentials, and configuration.
A browser connecting directly over HTTPS gives me that separation from the OpenSSH setup I am changing.
It also makes it easier to keep the procedures distinct: I do not want a changed SSH client configuration, jump route, host-key setting, or mistaken assumption to disable both the primary connection and its fallback.
Another SSH implementation would still leave much of that client workflow shared.

A self-contained recovery executable would also reduce its dependence on shared libraries being changed during the migration.

**Further research did not produce an equally convenient packaged replacement.**
I wanted the combination that had attracted me to ttyd: a small service, a direct local shell, public-key-based client authentication, and a straightforward deployment on Debian and Ubuntu.
Cockpit's broader management interface, additional components, and [local account/password login workflow](https://docs.cockpit-project.org/cockpit-guide/main/guide/authentication.html) were more than I wanted for this temporary tool.

Putting ttyd behind [SPA](https://www.cipherdyne.org/fwknop/docs/fwknop-tutorial.html) remained an option.
It could keep the terminal port unreachable until a valid authorization request opened access from my IP address.
That would reduce exposure, while adding another daemon, client credential, and firewall procedure to recovery.
The terminal would still need correct authentication and server-identity verification once the port was open.

**Allowing a workstation build led me to GoTTY.**
The maintained [sorenisanerd/gotty fork](https://github.com/sorenisanerd/gotty) can run a local command and [provide HTTPS with mandatory client-certificate authentication](https://github.com/sorenisanerd/gotty/blob/ab853e03c0bfbc320fec7c97a8276cc2035d9240/README.md#security-options).
Its [build recipe disables CGO and includes the browser assets](https://github.com/sorenisanerd/gotty/blob/ab853e03c0bfbc320fec7c97a8276cc2035d9240/Makefile), giving me a practical route to a self-contained executable built on my workstation.
The target server would need that executable, its configuration and certificates, and a systemd unit running it directly as the recovery account.
The build tools would stay on the workstation.

GoTTY has security issues of its own.
On December 15, its latest tagged release was [v1.11.0](https://github.com/sorenisanerd/gotty/releases/tag/v1.11.0), while the [unreleased v1.12.0 notes](https://github.com/sorenisanerd/gotty/blob/ab853e03c0bfbc320fec7c97a8276cc2035d9240/NEWS.md) documented adopted fixes for framing/clickjacking, Basic-authentication activation and credential exposure, generated JavaScript and header handling, unbounded WebSocket messages, and release builds using an outdated Go toolchain.
Some concern authentication modes I do not plan to use; the browser protections and message limits still matter to the selection.

My plan is therefore to **pin an exact upstream revision containing those fixes and compile it myself with a recorded, supported Go toolchain**.
The current candidate is [revision `ab853e03`](https://github.com/sorenisanerd/gotty/commit/ab853e03c0bfbc320fec7c97a8276cc2035d9240).
Rebuilding the old release with a newer compiler would update its embedded runtime but would not add the later application fixes.

I would use client-certificate authentication for the terminal, verify the server's certificate, and retain password-required `sudo` inside the recovery shell.

I would keep the service enabled only during the upgrade period and disable it afterwards, limiting its time online to that brief window.

#### openssh-pq-upgrade

I have put this workflow into [openssh-pq-upgrade](https://github.com/cs224/openssh-pq-upgrade): a small collection of Make targets and readable scripts for setting up recovery access, changing the SSH configuration, and checking the result.
I have tested it on Debian 13 and Ubuntu 24.04.
The [README](https://github.com/cs224/openssh-pq-upgrade#readme) is the entry point; the [GoTTY](https://github.com/cs224/openssh-pq-upgrade/tree/main/00-ttyd/doc) and [OpenSSH walkthroughs](https://github.com/cs224/openssh-pq-upgrade/tree/main/10-opensshd/doc) explain the individual scripts and their failure/rollback handling.

**I see the GoTTY setup as a generally useful recovery tool for OpenSSH maintenance.**
The PQ upgrade workflow reflects my own upgrade policy and migration plan, including the algorithms I allow, the credentials I retain, and the clients and jump routes I need to support.
For that part, I would recommend **forking the project and adapting the scripts and sequence to your own policy and rollout plan** before using them.

```sh
git clone https://github.com/cs224/openssh-pq-upgrade.git
cd openssh-pq-upgrade
```

Run the commands locally as your ordinary workstation user.
Replace `my-server-root` below with an existing root SSH alias whose host key is already trusted and whose login key is unlocked (`ssh-add`ed).
If the route crosses several servers, prepare recovery access on every server affected by the migration.

##### GoTTY

First, [build and verify GoTTY on the workstation](https://github.com/cs224/openssh-pq-upgrade/blob/main/00-ttyd/README.md#prepare-the-gotty-binary-manually).
The project deliberately leaves toolchain installation and compilation to the user.
By default, installation expects `~/.local/lib/ttyd/gotty-linux-amd64` with its `.sha256` and `.build-info.txt` records alongside it; `GOTTY_BINARY` selects another artifact.
Follow the same README for prerequisites, including systemd 255 or newer and socat on the target, and uv for the local CLI connector.
The module and Make targets retain the `ttyd` name, although the executable is now GoTTY.

> **Check UFW before installing GoTTY:** the installer does not change firewall rules. Check whether UFW is available on the target server:
>
> ```sh
> ssh my-server-root 'command -v ufw'
> ```
>
> If that prints a path, inspect its status, default policy and rules:
>
> ```sh
> ssh my-server-root 'ufw status verbose'
> ```
>
> With `Status: active`, a default of `deny (incoming)` and no applicable `ALLOW IN` rule, UFW blocks incoming connections to port `22222`.
> Check whether any broader or source/interface-specific rule already covers the connection; an exact port-specific entry is not always necessary.
> If UFW is absent or inactive, no UFW exception is needed, although other host/provider firewalls may still apply.
>
> If needed, allow incoming connections to GoTTY's public TCP port on all server addresses and interfaces. Adjust `22222` if you selected another port; no IP address lookup is needed:
>
> ```sh
> ssh my-server-root 'ufw allow in 22222/tcp comment "GoTTY recovery (openssh-pq-upgrade)"'
> ```
>
> The rule covers IPv4 and also IPv6 when IPv6 support is enabled in UFW; the service's listening address still determines where GoTTY is actually reachable.
> To remove that exception later, use the same port:
>
> ```sh
> ssh my-server-root 'ufw delete allow in 22222/tcp'
> ```
>
> The backend on `127.0.0.1:22223` needs no public firewall exception. See the [UFW manual](https://manpages.ubuntu.com/manpages/noble/en/man8/ufw.8.html) for rule syntax and status output.

> **iptables with `netfilter-persistent` instead of UFW:** my [Nym node setup](../digital-civil-rights-networking-nym-node-operator-guide-2026/#ufw-vs.-netfilter-persistent-package-conflict) retains iptables rules, including chains named `ufw-*`, after the UFW package has been removed. Boot persistence comes from `/etc/iptables/rules.v4` and `rules.v6` through `netfilter-persistent`.
> Keep using that manager. An `iptables --version` result containing `(nf_tables)` means these iptables commands use the nftables backend.
>
> Inspect the target's tools, persistence and input rules, then check that the chosen recovery port is unused:
>
> ```sh
> ssh my-server-root 'command -v iptables netfilter-persistent; systemctl is-enabled netfilter-persistent.service'
> ssh my-server-root 'iptables -S INPUT'
> ssh my-server-root 'iptables -L INPUT -n -v --line-numbers'
> ssh my-server-root 'ss -ltnp "sport = :22222"; ss -lunp "sport = :22222"'
> ```
>
> `-P INPUT DROP` drops traffic not accepted by an earlier rule; inspect the jumps into other chains too. Port `22222` is absent from [Nym's standard service-port reference](https://nym.com/docs/operators/nodes/preliminary-steps/vps-setup#ports-reference-tables), but check your own listeners and Nym configuration for custom choices.
>
> For the default IPv4 GoTTY listener, insert a dedicated TCP/22222 exception at the beginning of `INPUT`, before existing firewall-chain jumps or rejection rules. The check avoids duplicate insertion on repeat runs:
>
> ```sh
> ssh my-server-root '
> iptables -w -C INPUT -p tcp --dport 22222 -m comment --comment "GoTTY recovery (openssh-pq-upgrade)" -j ACCEPT 2>/dev/null ||
> iptables -w -I INPUT 1 -p tcp --dport 22222 -m comment --comment "GoTTY recovery (openssh-pq-upgrade)" -j ACCEPT
> '
> ssh my-server-root 'netfilter-persistent save'
> ssh my-server-root 'iptables -L INPUT -n -v --line-numbers'
> ```
>
> The exception applies immediately. `netfilter-persistent save` persists the entire current ruleset, including existing Nym rules, so review that state before saving. The commands add only a host-input exception; Nym's forwarding and NAT rules remain in place.
>
> To remove the exception permanently, delete the same rule and save again:
>
> ```sh
> ssh my-server-root 'iptables -w -D INPUT -p tcp --dport 22222 -m comment --comment "GoTTY recovery (openssh-pq-upgrade)" -j ACCEPT && netfilter-persistent save'
> ```
>
> Adjust `22222` consistently if you selected another port. If you configure GoTTY to listen on IPv6 too, repeat the add/check/delete operations with `ip6tables` and save afterwards. The loopback backend on `22223` needs no public exception.
>
> > **Compatibility with Nym's network manager:** the [reviewed script](https://github.com/nymtech/nym/blob/0268c78ce46e6cefa3f0ff08069e68679646f8c5/scripts/nym-node-setup/network-tunnel-manager.sh#L558-L610) matches the copy on my node. Its host-firewall cleanup deletes `INPUT` rules carrying `NYM-NETWORK-FW`; our separate `GoTTY recovery (openssh-pq-upgrade)` label keeps this exception outside that cleanup. Its exit-policy operations concern forwarded traffic in `FORWARD`/`NYM-EXIT` rather than this host listener.
> >
> > After updating or rerunning the network manager, recheck the rule and a fresh GoTTY connection.
> >  See the [iptables manual](https://manpages.debian.org/trixie/iptables/iptables.8.en.html) and [persistence manual](https://manpages.debian.org/trixie/netfilter-persistent/netfilter-persistent.8.en.html) for these commands.

Create the reusable local client identity once, then provision and connect to a server:

```sh
make certificate
TARGET=my-server-root make recovery-account
TARGET=my-server-root make ttyd-install-and-setup
TARGET=my-server-root make ttyd-connect
```

> **Chromium-based browsers on Linux:** import the client certificate `~/.config/ttyd/identity/client.p12` once through the browser's certificate settings.
>
> After installing on each server, also trust the corresponding saved server certificate and display the URL you can use in the browser to connect:
>
> ```sh
> export TARGET=my-server-root
> certutil -d "sql:$HOME/.pki/nssdb" -A -a -t "P,," -n "ttyd-$TARGET" -i "$HOME/.config/ttyd/servers/$TARGET/server.crt"
> cat "$HOME/.config/ttyd/servers/$TARGET/connection.json"
> ```
>
> Fully quit and reopen the browser, then visit the `url` shown in `connection.json` and select your client certificate if prompted.
>
> This NSS database is a shared per-user certificate store: Chromium-based browsers using it, including Chrome/Chromium and Brave, share the imported certificates and trust settings.
>
> > Browser packaging can change the database location; see the [detailed Chromium setup](https://github.com/cs224/openssh-pq-upgrade/blob/main/00-ttyd/README.md#chromium-on-linux-concrete-certificate-setup).
>
> Follow the [Firefox/Chromium setup instructions](https://github.com/cs224/openssh-pq-upgrade/blob/main/00-ttyd/README.md#connect-from-a-browser) for other browsers.

The certificate step asks for the passphrase protecting my local client key.
Account creation asks for a separate password for the ordinary `ttyd-recovery` account's sudo access.
Installation enables the service, saves the server's public certificate through the trusted SSH connection, and exposes the recovery endpoint on port `22222` by default.
`ttyd-connect` then connects directly over HTTPS/WebSocket with client-certificate authentication, independently of OpenSSH.
Inside that shell, I check `id` and run `sudo -k id -u`: sudo should ask for the recovery account's password and print `0`.

During the upgrade, these targets show connection logs and the socket's connection-limit state:

```sh
TARGET=my-server-root make monitor-ttyd
TARGET=my-server-root make monitor-ttyd-connection-limits
```

Use `Ctrl-C` to stop monitoring, or add `MONITOR_ONCE=1` for a snapshot.

> The public listener **allows a burst of five accepted connections per 15-second polling window**.

**My normal lifecycle is to retain the installation and enable it only for an upgrade window.**
For a later window, start it and verify a fresh recovery login before changing SSH:

```sh
ssh my-server-root 'systemctl enable --now ttyd-recovery.service'
TARGET=my-server-root make ttyd-connect
```

Once the upgrade and the checks below are complete, close the recovery endpoint and disable its automatic startup:

```sh
ssh my-server-root 'systemctl disable --now ttyd-recovery.service'
```

This also stops the public socket and its connection relays, while retaining the account, binary and certificates for next time.
Permanent cleanup is optional: preview it with `TARGET=my-server-root DRY_RUN=1 make uninstall`, then omit `DRY_RUN=1` to remove the managed installation and account.
The [removal instructions](https://github.com/cs224/openssh-pq-upgrade/blob/main/00-ttyd/README.md#uninstall-the-recovery-setup) cover the retained shared client identity and separate browser-trust cleanup.

##### PQ Upgrade

My current policy uses hybrid-only key exchange, an RSA-4096 server host key with RSA-SHA2 signatures, and an encrypted P-521 software login key alongside supported FIDO2 credentials.
RSA and P-521 authentication remain classical; their eventual post-quantum replacement is a separate step.
These targets configure the distribution's installed OpenSSH rather than installing a newer upstream build.
**Keep GoTTY enabled and running throughout this work.** Every server-changing target checks recovery availability first and exits with activation instructions if it is missing.

Start with the current state and the manual local-key instructions:

```sh
TARGET=my-server-root make openssh-inspect
make openssh-key-instructions
```

The inspection distinguishes server offers from the algorithms actually negotiated, and shows host keys, login keys and package/configuration information.
The second target only prints instructions: follow them once to create the encrypted P-521 key at `~/.ssh/id_ecdsa`, keeping this SSH identity separate from published OpenPGP material.

> A SSH login public key is less widely exposed than the word "public" first suggests: I put it in a few `authorized_keys` files on trusted machines and do not publish it like I would with a OpenPGP identity.
> [SSH user authentication takes place inside the encrypted transport](https://www.rfc-editor.org/rfc/rfc4252.html#section-1), so a passive observer does not normally see that key.
>
> > Reusing a published OpenPGP authentication subkey for SSH would lose that exposure advantage.
>
> This is an additional barrier, not a guarantee: decrypting old classical-only recordings could reveal previously used user public keys, and copies on servers or in backups can also leak.
>
> **The server's host key has a different exposure model:** [it is sent during initial key exchange](https://www.rfc-editor.org/rfc/rfc4253.html#section-8) and is obtainable without a login.
>
> > An attacker able to forge its classical signatures could impersonate the server and solicit my user public key even through a hybrid exchange.
>
> For my setup, the narrower exposure of a dedicated login key supports a staged migration: [require hybrid key exchange now](https://www.openssh.org/pq.html), keep the distribution-maintained OpenSSH and its security updates, and prepare a tested move to post-quantum authentication as implementations mature, before classical signatures become practically forgeable.

> **I also considered moving SSH authentication from FIDO2 to a token's OpenPGP application to use P-521 where supported.**
> The reason for considering this switch is that **a token does not expose all its cryptographic capabilities through every interface**.
> P-521 may be available through its OpenPGP application while the FIDO2 SSH path offers only other curves; support in one application does not automatically make the curve usable through another interface and the installed SSH client.
> I discuss the device, firmware and interface differences in [Hardware SSH Keys](#hardware-ssh-keys) below.
>
> Using an authentication subkey would not require reusing the key that signs my documents.
> However, [an OpenPGP certificate can include authentication subkeys alongside its other public keys](https://www.rfc-editor.org/rfc/rfc9580.html#section-10.1).
> If I publish that certificate with the authentication subkey included, its public half is already exposed; exporting the same subkey in SSH format does not create independent key material.
>
> **That would give up the reduced public-key exposure described above.** The card still protects private-key storage, but that protection does not stop mathematical attacks against a published classical public key.
> A dedicated, unpublished authentication key could preserve the separation, subject to the card's available slots and a verified integration with my standard `ssh-agent`.
>
> > Using the same physical token for independent FIDO2 and OpenPGP keys does not itself create key reuse.
>
> For now, I therefore retain my working FIDO2 SSH credentials and add the separate software P-521 key, leaving OpenPGP-card SSH for a separate assessment.

Then load it in the standard agent and add its public half:

```sh
ssh-add ~/.ssh/id_ecdsa
TARGET=my-server-root DRY_RUN=1 make add-pubkey
TARGET=my-server-root make add-pubkey
TARGET=my-server-root make post-upgrade-verify
```

`add-pubkey` uses `ssh-copy-id` for every required account along the ProxyJump chain, retains existing entries, and proves fresh P-521 authentication at each hop and the destination.
GoTTY must be available on each affected server.

> **Early verification:** the first section of `post-upgrade-verify` should show `sign_and_send_pubkey: signing using ecdsa-sha2-nistp521` with my new key's fingerprint, followed by `Authenticated to ... using "publickey"`.
> This confirms a fresh login with the new P-521 key; the server may still offer its previous host keys and classical key-exchange methods.
>
> Before `add-rsa-server-key` has prepared `/etc/ssh/openssh-pq-upgrade/ssh_host_rsa_key.pub`, the second section is expected to report `No such file or directory`, **causing `make` to exit with an error**.
> That specific error does not invalidate the successful P-521 login above. After the server-policy steps below, I repeat this target and expect both sections to succeed.

Once the new P-521 root login is proven, disable root password login as a separate step:

```sh
TARGET=my-server-root make disable-root-password-login
```

This replaces only unindented `PermitRootLogin yes` directives in the global section of `/etc/ssh/sshd_config` with `PermitRootLogin prohibit-password`, leaving comments, included files, `Match` blocks and stricter settings alone.
It disables password and keyboard-interactive authentication for root while preserving public-key access and the recovery account's sudo password.
The target requires running GoTTY, backs up changes, validates and reloads SSH, and verifies a fresh P-521 root login with rollback on failure.
The [walkthrough](https://github.com/cs224/openssh-pq-upgrade/blob/main/10-opensshd/doc/045-disable-root-password-login.md) covers the `DRY_RUN=1` preview, repeat runs and rollback.

Next, run the host-key and key-exchange steps in order. Each also accepts `DRY_RUN=1` for a preflight preview:

```sh
TARGET=my-server-root make add-rsa-server-key
TARGET=my-server-root make hybrid-only-key-exchange
TARGET=my-server-root make activate-rsa-server-key
```

The first prepares a unique RSA-4096 host key and local trust through the existing authenticated connection, without activating it.
Prepare the corresponding trust on other workstations before activation too.
The second allows only the NTRU Prime/X25519 and ML-KEM/X25519 methods supported by the installed daemon, and checks both successful hybrid connections and rejection of a deliberately classical-only exchange.
The third activates the prepared host identity with RSA-SHA2-512/256 signatures and checks its fingerprint and fresh logins.
Previous host-key files remain available for rollback; configuration changes are backed up and restored if verification fails.

The key-distribution target follows the account chain; the server-policy targets change only the selected destination server.
Run them separately for other servers in the route, using their root aliases.
See the [OpenSSH README](https://github.com/cs224/openssh-pq-upgrade/blob/main/10-opensshd/README.md) for the exact prerequisites and rollback procedures.

Finally, inspect the result and the remaining credentials:

```sh
TARGET=my-server-root make post-upgrade-verify
TARGET=my-server-root make post-upgrade-authorized-keys-check
TARGET=my-server-root make post-upgrade-hardware-key-check
TARGET=my-server-root make post-upgrade-recommendations
```

`post-upgrade-verify` prints two separate checks: a fresh P-521 handshake showing the offered and negotiated algorithms, then the configured host-key paths and RSA key size/fingerprint.
`post-upgrade-authorized-keys-check` lists paths, line numbers and fingerprints for every account in the jump chain, distinguishing remaining non-FIDO2 Ed25519 entries from FIDO2 hardware credentials.
The hardware check matches authorized fingerprints to local FIDO2 identities, offers a selection, and executes the chosen login with PIN/touch prompts enabled; success requires that the selected key actually signed.
It tests the destination account, so use the jump account's own alias separately to check that account too.

The recommendations target collects review evidence, a general checklist, and an optional prompt to paste manually into a browser AI.
I review those findings and decide any configuration cleanup or credential removal myself, after verifying replacement access and keeping working hardware credentials.

> You can simply copy and paste the whole printed block into the AI that you trust and see its summary recommendations.

When that work is finished, I disable GoTTY as shown above.

#### Hardware SSH Keys

My [existing hardware SSH setup](../openssh-fido2-hardwarekey/) uses FIDO2.
For each token, I need to check its model and firmware, the algorithms exposed through FIDO2 versus OpenPGP, and whether my installed SSH client and standard `ssh-agent` can use the chosen path.

The comparison below covers my three main hardware keys, based on current vendor documentation.
The firmware versions are feature thresholds, not a record of the versions currently installed on my devices.

| Device | Firmware upgradeable? | P-521 through FIDO2 SSH? | P-521 through OpenPGP? |
| --- | --- | --- | --- |
| **YubiKey 5** | [No; firmware is fixed at manufacture](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-firmware-overview.html). | No. | [Available from firmware **5.2.3**](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-apps-openpgp.html), as `secp521r1`, including for authentication keys. |
| **Nitrokey 3** | [Yes](https://docs.nitrokey.com/en/nitrokeys/nitrokey3/firmware-update). | No. | [Added in firmware **1.8.0**](https://www.nitrokey.com/news/2025/nitrokey-3-firmware-18-piv-windows-login-nist-p-521-brainpool), requiring the [OpenPGP secure-element backend](https://docs.nitrokey.com/nitrokeys/nitrokey3/faq#q-which-algorithms-and-maximum-key-length-are-supported). |
| **Trezor Model T** | [Yes, through Trezor Suite](https://trezor.io/guides/trezor-suite/update-trezor-firmware). | No. | No documented P-521 support or firmware threshold; the [published cryptography capabilities](https://github.com/trezor/trezor-firmware/blob/main/crypto/README.md) list other curves. |

The FIDO2 column reflects the [security-key types supported by OpenSSH 9.6](https://github.com/openssh/openssh-portable/blob/V_9_6_P1/PROTOCOL.u2f): `ecdsa-sk` uses P-256, and `ed25519-sk` uses Ed25519.

> There is no P-521-SK key type in this client, so even if the token supported it, updating a token alone cannot provide that SSH route.

Trezor's documented [GPG integration](https://trezor.io/learn/advanced/standards-proposals/using-gpg-encryption-and-signing-with-your-trezor) uses `trezor-agent`, a different path from the OpenPGP Card interface on YubiKey and Nitrokey.

I keep working FIDO2 credentials while assessing alternatives.
Any move to OpenPGP-card SSH also needs the public-key separation and agent-integration checks discussed above.

#### Gitea SSH Service

For my separate [Gitea SSH service](../digital-civil-rights-gitea/), I plan to move access behind WireGuard, making its SSH port reachable only through my virtual private network.
I would connect to the VPN first, then clone, fetch and push over SSH as usual.

This would remove direct public access to that SSH endpoint while I assess its own cryptographic migration.
Gitea's SSH service needs separate consideration from the host's OpenSSH configuration discussed above.

### WireGuard

I applied the preshared-key approach to my VPS-to-home IPv4 tunnel and to the separate IPv6 tunnel terminating in an Incus gateway container.
The NovaCloud connection now uses NetBird and remains separate work; the older WireGuard description of that connection is no longer current.

WireGuard [mixes an optional preshared key into its handshake](https://www.wireguard.com/protocol/#key-exchange-and-data-packets).
This adds a symmetric secret to the existing public-key exchange, following the mitigation described [above](#migration-strategies).

> **WireGuard's maintainer explicitly recommends the existing PSK mechanism.**
>
> In his [2 December 2026 mailing-list message](https://lists.zx2c4.com/pipermail/wireguard/2026-December/009817.html), Jason Donenfeld recommended securely distributing a random 256-bit PSK.
> He also described an alternative: perform a post-quantum key exchange through an established WireGuard tunnel, then put the resulting secret into WireGuard's PSK slot.
> He considers both approaches useful today.

**The PSK belongs to a configured peer pair.**
Both ends store the same value in the corresponding `[Peer]` section and reuse it for subsequent handshakes.
It is not a new key for every connection, and there is no hub-wide setting that automatically requires a PSK from every peer.
The [configuration format](https://manpages.debian.org/trixie/wireguard-tools/wg.8.en.html#CONFIGURATION_FILE_FORMAT) makes this a per-peer choice.

> To require PSKs throughout a hub, every retained peer must have a `PresharedKey` configured.
> I kept my dormant peer blocks and added a PSK to those entries too, so their old configurations cannot complete new handshakes until updated with that secret.
> Reusing a PSK across several peer entries is possible, but each entry still needs its own explicit setting.
> New peers also need that setting; WireGuard does not enforce this policy automatically.

#### Example: Add a PSK to an Existing Tunnel

Assume two SSH aliases, `hub-root` and `peer-root`, with an existing `wg0` tunnel between `10.77.0.1` and `10.77.0.2`.
The commands below run from a Bash terminal on my workstation.
I first back up both `/etc/wireguard/wg0.conf` files with root-only permissions and keep management access available independently of the tunnel.

Generate one random PSK locally and prepare fresh SSH connections that require a hybrid key exchange and verify the existing host identities:

```sh
PSK_FILE=$(mktemp)
wg genpsk > "$PSK_FILE"

WG_SSH_OPTS=(
  -o BatchMode=yes
  -o KexAlgorithms=sntrup761x25519-sha512@openssh.com
  -o ControlMaster=no
  -o ControlPath=none
  -o ControlPersist=no
  -o StrictHostKeyChecking=yes
  -o UpdateHostKeys=no
)
```

`mktemp` creates the local file with permissions `0600`.
The SSH settings above protect the end-to-end connection to each destination account, including when the alias uses a jump host.

Read the value locally with `cat "$PSK_FILE"`, then edit the existing configuration on each endpoint:

```sh
ssh "${WG_SSH_OPTS[@]}" -t hub-root 'nano /etc/wireguard/wg0.conf'
ssh "${WG_SSH_OPTS[@]}" -t peer-root 'nano /etc/wireguard/wg0.conf'
```

On the hub, add the generated value to the peer block identified by the other machine's public key:

```ini
[Peer]
PublicKey = PEER_PUBLIC_KEY
PresharedKey = GENERATED_PSK
AllowedIPs = 10.77.0.2/32
```

On the other machine, add the same value to its matching peer block:

```ini
[Peer]
PublicKey = HUB_PUBLIC_KEY
PresharedKey = GENERATED_PSK
AllowedIPs = 10.77.0.1/32
```

These fragments illustrate where the new line belongs; retain the existing keys, endpoints, `AllowedIPs`, routes and hooks.
Replace `GENERATED_PSK` with the actual generated value.
Keep this secret out of Git and public diagnostics.

Apply the saved settings at both ends:

```sh
ssh "${WG_SSH_OPTS[@]}" hub-root 'chmod 600 /etc/wireguard/wg0.conf && date -u && systemctl reload wg-quick@wg0'

ssh "${WG_SSH_OPTS[@]}" peer-root 'chmod 600 /etc/wireguard/wg0.conf && date -u && systemctl reload wg-quick@wg0'
```

> On the Debian and Ubuntu installations used here, the [wg-quick systemd unit](https://github.com/WireGuard/wireguard-tools/blob/v1.0.20210914/src/systemd/wg-quick%40.service) implements reload through `wg syncconf`.
> This updates WireGuard settings without taking the interface down or rerunning its routing and firewall hooks.
> There can still be a brief interruption while only one endpoint has the new PSK.

#### Check That the PSK Is Configured and Used

Inspect the running state, explicitly hiding secret key values:

```sh
ssh hub-root 'WG_HIDE_KEYS=always wg show wg0'
ssh peer-root 'WG_HIDE_KEYS=always wg show wg0'
```

For the relevant peer, look for output like:

```text
peer: REMOTE_PUBLIC_KEY
  preshared key: (hidden)
  ...
  latest handshake: 12 seconds ago
  transfer: 1.23 KiB received, 2.34 KiB sent
```

The `preshared key: (hidden)` line confirms a PSK is configured in the running interface.
To establish that it is actually being used, wait for a **successful handshake newer than both reloads**, using the printed UTC times as the reference.
Rekeying can take a couple of minutes; an immediate successful ping alone may still use an earlier session's traffic keys.

Generate traffic in both directions and inspect the handshake age and transfer counters again:

```sh
ssh hub-root 'ping -n -c 3 10.77.0.2; WG_HIDE_KEYS=always wg show wg0'
ssh peer-root 'ping -n -c 3 10.77.0.1; WG_HIDE_KEYS=always wg show wg0'
```

A new successful handshake with a nonzero PSK configured at both ends confirms that the peers agree on the secret; there is no fallback to a handshake without that PSK.
Successful traffic after that handshake confirms the tunnel works with the new settings.
I also check the application paths carried by the tunnel, such as web access, mail routing or forwarded IPv6.

Repeat this for other tunnels with a newly generated PSK, adjusting interface names at each end.

#### WireGuard with Rosenpass

[Rosenpass](https://rosenpass.eu/about/) provides an automated alternative to manually sharing a fixed PSK.
It runs alongside WireGuard on both endpoints, performs a post-quantum authenticated key exchange, and supplies a fresh secret to WireGuard's PSK slot approximately every two minutes.
WireGuard continues to carry the VPN traffic using its existing protocol; Rosenpass handles the additional key exchange.

This would hand management of a peer's PSK to Rosenpass in place of the fixed value configured above.

The approach fits the direction described by WireGuard's maintainer described above.
Rosenpass is an independent project that works with current WireGuard.

> In a [4 December reply](https://lists.zx2c4.com/pipermail/wireguard/2026-December/009819.html), Rosenpass developer Karolin Varner pointed to that existing implementation and advised using its stable release because the development branch had recently experienced problems.

I have not deployed Rosenpass for the tunnels above.
It remains an option for automated post-quantum key exchange, with an additional service and its key configuration to operate on both endpoints.

### Web TLS

For my public web services, the main TLS endpoint I operate is [Traefik](https://weisser-zwerg.dev/posts/traefik-reverse-proxy-ansible/) on a `netcup` VPS.
I originally chose Traefik 3.5 because it supported hybrid post-quantum key exchange.
I have since upgraded that deployment to **Traefik 3.8.2**.
My blog is hosted on [Firebase](https://firebase.google.com/), which manages its HTTPS endpoint and certificate.

I reviewed the loaded routing configuration and tested fresh TLS 1.3 handshakes, including certificate-chain and hostname verification:

| Endpoint | Where TLS terminates | Observed result |
| --- | --- | --- |
| Nextcloud, Gitea, SOGo, Grommunio web, WKD and my domain websites | Traefik on `netcup-root` | Hybrid `X25519MLKEM768` works, with valid certificates |
| `weisser-zwerg.dev` | Hosting provider (Firebase) | Hybrid `X25519MLKEM768` works, with a valid certificate |

These tests succeeded with a client offering only the hybrid group.
Classical X25519-only connections also succeeded, so the current setup supports hybrid TLS without requiring it from every client.
A real connection still depends on what the client and server negotiate.

I also prepared hybrid-only enforcement in `/opt/traefik/traefik-config/dynamic.yml`.
The `tls:` block is a **top-level element alongside the existing `http:` block**, as shown in this excerpt:

```txt
http:
  # Existing routers, middlewares and services remain here.

tls:
  options:
    default:
      minVersion: VersionTLS13
      # curvePreferences:
      #   - X25519MLKEM768
      #   - SecP256r1MLKEM768
      #   - SecP384r1MLKEM1024
```

> With the `curvePreferences` restriction enabled, fresh hybrid TLS 1.3 connections succeeded, while classical-only connections were refused.
> However, my **Nextcloud desktop app** could no longer connect, so I left `curvePreferences` and its groups commented out for now.
> I will revisit enforcement once the clients I use support it.

TLS 1.3 remains required, while [Traefik uses Go's default groups](https://doc.traefik.io/traefik/v3.8/reference/routing-configuration/http/tls/tls-options/#curve-preferences), allowing hybrid exchanges for capable clients and classical fallback for others.

Connections from Traefik to my home applications travel through the PSK-protected WireGuard tunnel described above; I therefore consider that inter-server path covered for this migration.

For the certificates I manage, I will **go with the flow with Let's Encrypt**: retain automated ACME renewal and follow its [supported cryptographic migration path](https://letsencrypt.org/2026/12/03/crypto-algorithms.html).
The working hybrid key exchange still uses conventional RSA/ECDSA certificate authentication; these are separate parts of TLS.
Firebase remains responsible for the hosted blog's certificate lifecycle.

The mail-related HTTPS endpoints need separate work:

| Endpoint | Where TLS terminates | Observed result |
| --- | --- | --- |
| `mail.example.com`, `autoconfig.mail.example.com`, `autodiscover.mail.example.com` | Mailu's nginx on homeserver, through Traefik passthrough | Classical X25519 works; hybrid-only handshake fails |
| `chtml.weisser-zwerg.dev` | nginx inside my Chatmail VM, independently of Netcup's Traefik | Classical X25519 works; hybrid-only handshake fails |

For Mailu Traefik's passthrough forwards the original TLS conversation, so its own hybrid support does not upgrade Mailu's TLS endpoint.
I defer these endpoints to the later mail discussion, together with Mailu's mail-client TLS, incoming and outgoing SMTP, DKIM and related DNS policies.
For Chatmail, I will follow the project's supported upgrade path when its post-quantum TLS work is ready.

### Mailu and Delta Chat

#### Delta Chat

For my [Chatmail relay](../teleporting-public-ipv6-from-vps-to-homeserver/#step-7:-setting-up-a-chatmail-relay), I will **go with the flow**: follow the supported releases and deployment procedure of [chatmail/relay](https://github.com/chatmail/relay), and keep my Delta Chat clients updated through their normal release channels.

The relay currently runs Debian 12 / Bookworm with OpenSSL 3.0.
Its HTTPS endpoint, `chtml.weisser-zwerg.dev`, terminates TLS in nginx inside the Chatmail VM, independently of Traefik.
The tests described above confirmed classical X25519 support, while a connection offering only `X25519MLKEM768` failed.

The current upstream background explains why I am waiting for a supported migration:

- The open [post-quantum TLS issue for Postfix](https://github.com/chatmail/relay/issues/828) ties that work to Debian 13 / Trixie and OpenSSL 3.5. It also identifies Dovecot's corresponding TLS settings as work still to investigate.
- The open [Debian 13 and Dovecot 2.4 issue](https://github.com/chatmail/relay/issues/476) covers incompatible Dovecot configuration changes that the deployment needs to accommodate.
- A [pull request adding Debian 13 deployment support](https://github.com/chatmail/relay/pull/1002) is also still open and unmerged.

I will continue normal maintenance on the supported setup and follow the project's migration guidance when that work is ready.

This concerns **transport encryption** between clients and relays, and between relays.
Delta Chat's end-to-end message encryption is a separate layer; upgrading the relay's TLS stack does not by itself make that layer post-quantum.

#### Mailu

My [Mailu installation](../digital-civil-rights-mailu/) has several independent cryptographic roles.
The HTTPS test above covers one part of the migration; I also need to consider mail transport, domain signatures, certificates and the DNS policies around them.

| Area | What belongs to the review |
| --- | --- |
| Web HTTPS | Administration, webmail, autoconfiguration and autodiscovery endpoints, including their certificates and negotiated key exchange. |
| Mail-client TLS | Authenticated SMTP submission and IMAP, plus POP3 and ManageSieve where enabled. Both the server and the actual desktop/mobile clients need compatible TLS support. |
| Incoming server-to-server SMTP | STARTTLS offered to other mail servers, including which exchanges those senders can negotiate. |
| Outgoing server-to-server SMTP | Postfix's TLS connections to recipient mail servers or a configured smarthost. This uses a different TLS client stack from the incoming frontend. |
| DKIM | Domain signing keys, the public keys published in DNS, and interoperability with the servers verifying those signatures. |
| TLS certificates | Server authentication, hostname coverage and ACME renewal, separately from hybrid key exchange. |
| DNS authentication and transport policies | SPF, DMARC, and, where deployed, DNSSEC, DANE/TLSA, MTA-STS and TLS-RPT. These have different roles and dependencies. |

In my deployment, the [front container handles incoming web and mail connections](https://mailu.io/2024.06/contributors/guidelines.html#what-traffic-should-go-through-the-nginx-container), including TLS termination.
It contains nginx and a [Dovecot mail proxy](https://github.com/Mailu/Mailu/pull/4093), in addition to the separate backend Postfix and Dovecot services.
Postfix also handles outgoing SMTP, whose [TLS policy is configured separately](https://mailu.io/2024.06/configuration.html#mail-settings).
That means successful hybrid HTTPS alone would not establish that outgoing mail, or every mail client, also uses hybrid TLS.

**The overlap with Chatmail is in the underlying components and their upgrade dependencies.**
Both use Postfix and Dovecot, and changes such as Dovecot's configuration migration can affect the surrounding deployment.
Mailu supplies its components and TLS libraries through its own container images, so its supported releases determine the available upgrade path.

* [DKIM is a signature mechanism](https://www.rfc-editor.org/rfc/rfc6376), so it needs its own migration alongside TLS.
  Its public keys are deliberately published in DNS, and upgrading transport encryption does not change the signature algorithm or those keys.
  Any future post-quantum signing choice also needs support from receiving mail systems.
* [SPF and DMARC](https://mailu.io/2024.06/dns.html#dkim-spf-dmarc-entries) express authorization and handling policies; they do not themselves provide a replacement post-quantum signature algorithm.
* [MTA-STS](https://www.rfc-editor.org/rfc/rfc8461) publishes a policy for authenticated SMTP TLS, while [TLS-RPT](https://www.rfc-editor.org/rfc/rfc8460) provides reports about transport failures.
* [DANE/TLSA](https://www.rfc-editor.org/rfc/rfc7672) binds SMTP TLS authentication to DNSSEC, bringing DNSSEC's signature dependencies into the review too.

Compatibility also differs from my private SSH setup: other people's mail servers must still be able to deliver mail.
Mailu's [documentation emphasizes that SMTP compatibility](https://mailu.io/2024.06/configuration.html#advanced-settings), so enabling hybrid support and requiring it are separate policy decisions here as well.
OpenPGP or S/MIME encryption of message contents remains another layer, independent of Mailu's transport TLS and DKIM.

**My migration policy is to go with the flow here too.**
I consume Mailu as an integrated mail-server distribution delivered through container images, and expect its maintainers to coordinate the component and cryptographic-library updates.
I will follow Mailu's [release notes](https://mailu.io/2024.06/releases.html) and supported migration instructions, adopting post-quantum improvements as upstream integrates them.
The scope and timing depend on the project's published plans and supported releases.

> **Mailu's upstream work is progressing.** The `2024.06` release line continues to receive maintenance: [patch 2024.06.79](https://github.com/Mailu/Mailu/releases/tag/2024.06.79) was published on 10 December 2026.
> The [Dovecot 2.4 and Alpine 3.22 migration](https://github.com/Mailu/Mailu/pull/4093) was merged into the development branch on 23 September 2026.
>
> On 5 December 2026, Mailu merged [PQC-related passkey, OAuth and TLS options](https://github.com/Mailu/Mailu/pull/4267) into `master`.
> Its [development documentation](https://github.com/Mailu/Mailu/blob/master/docs/configuration.rst) describes `PQC_SAFE` (default `False`), requiring OpenSSL 3.5+, TLS 1.3, hybrid ML-KEM key exchange and AES-256-GCM for the affected frontend connections.
> The PR explicitly exempts SMTP port 25 from enforcement for interoperability; the setting also affects passkey and token policies.
> TLS certificate authentication remains classical.
>
> This is development-branch functionality, separate from the stable maintenance releases.
> I have not found an announced stable-release date for this work or a Mailu-specific post-quantum DKIM rollout plan, so I will follow its progress into a supported release.

My responsibility remains to apply those upgrades, and perform any documented certificate, DKIM-key or DNS changes.
Afterwards, I need to verify the web endpoints, mail-client connections and incoming/outgoing SMTP separately, including what they actually negotiate.

As with Chatmail, I want to follow a maintained upgrade path while preserving compatibility with the clients and mail systems I depend on.

### Privacy Networks

The next part of my inventory concerns the privacy networks I use and help operate, starting with NymVPN.

#### NymVPN

I operate a [Nym mixnode on an Avoro VPS](../digital-civil-rights-networking-nym-node-operator-guide/) and a [WireGuard exit gateway on a Netcup VPS](../digital-civil-rights-networking-nym-node-operator-guide-2026/).
Recently, I completed the relevant work from Nym's [gateway TLS and IP certificate announcement](https://nym.com/docs/operators/changelog#gateway-tls-upgrade).

The gateway already ran Debian 13 with nginx 1.26.3 and OpenSSL 3.5.10, so it had the required ML-KEM support without an operating-system upgrade.
I followed the upstream gateway setup procedure, preserving the existing bridge configuration and custom firewall rules.
The resulting checks showed:

| Check | Result |
| --- | --- |
| Negotiated TLS 1.3 key exchange | `X25519MLKEM768` |
| Hostname certificate | ECDSA P-384 |
| Additional IP address certificate | ECDSA P-384, covering the gateway's IPv4 and IPv6 addresses |
| Public TLS endpoints | HTTPS on `8443` and WSS on `9001`, verified over both IP families |
| Certificate renewal | Certbot and `lego-renew.timer` enabled and active |
| Node health | `nym-node` 1.46.0 healthy |

All eight TLS handshake tests negotiated `X25519MLKEM768`, with certificate-chain and endpoint-identity verification.
The existing Certbot configuration reused its P-256 key, so moving the hostname certificate to P-384 required a one-time key rotation; future renewals retain the key-reuse policy.
P-384 remains classical certificate authentication, separate from the hybrid key exchange.

**The IP certificate is an additional certificate alongside the hostname certificate.**
Its Subject Alternative Name entries identify IP addresses, allowing a client to verify a connection directly to the gateway's public IPv4 or IPv6 address.
Nym's [IP certificate setup](https://nym.com/docs/operators/nodes/nym-node/configuration/ip-certificates) uses Let's Encrypt's `shortlived` profile, valid for **160 hours**, or six days and sixteen hours.
Certbot continues managing the hostname certificate, while `lego` and its systemd renewal timer manage the IP certificate.
Automatic renewal is especially important with that short lifetime.

Nym [announced client-side support for the January 2027 release](https://nym.com/docs/operators/changelog#gateway-tls-upgrade).
Those clients are intended to try verified `wss://<PUBLIC_IP>:9001` connections first, removing the DNS lookup from that gateway connection.
The [upstream TLS policy](https://nym.com/docs/operators/nodes/nym-node/configuration/post-quantum-tls) retains classical fallback and TLS 1.2 for compatibility.

The same operator announcement also required opening the Lewes Protocol ports, `41264/tcp` and `51264/udp`, on my mixnode.
I added the missing UFW rules and verified IPv4 and IPv6 reachability, including incoming UDP test datagrams.

> **This upgrade protects a specific layer: the gateway's HTTPS and WSS transport.**
> Nym [explicitly lists layers this update leaves unchanged](https://nym.com/docs/operators/nodes/nym-node/configuration/post-quantum-tls#why), including node and client identity keys, Sphinx packet and client-gateway handshakes, and bridge/QUIC transport; post-quantum signatures are also outside its scope.
> The WireGuard datapath also remains separate from this nginx TLS change.
> I will follow those upstream changes and verify actual client connections as support arrives.

I will continue to follow the Nym project's roadmap and apply its upgrades as they arrive.
The team's concrete gateway improvements and clear communication about the remaining cryptographic layers give me confidence that it has a good grip on the post-quantum migration.
My role is to keep my nodes current and verify the changes as supported releases become available.

#### Tor

I use [Tor](../digital-civil-rights-networking-i/#tor-browser:-simplified-privacy-and-censorship-resistance) as a client, so my practical approach is to keep Tor Browser and the other Tor clients I use updated and follow the project's supported releases.

The Tor Project has [outlined its post-quantum design work](https://blog.torproject.org/happy-families/#and-what-might-grow-directories-again), addressing both future decryption of recorded traffic and eventual active attacks against relay authentication.
Its [informational proposal 355](https://spec.torproject.org/proposals/355-revisiting-pq.html) explores hybrid circuit-extension handshakes and their trade-offs.
I will follow that roadmap and adopt the resulting protections through normal client updates as they become available.

### Keybase, PGPbase and FOKS

I also need to account for **Keybase**: I use its encrypted Git repositories, and the OpenPGP key I use.
Keybase increasingly feels like a dead end for my needs, and I want a migration path whose infrastructure I can operate myself.
There are still [client commits as of December 2026](https://github.com/keybase/client/commits/master/), but the long-standing [request to open-source its server components](https://github.com/keybase/client/issues/24105) remains unresolved.
My concern is the service's direction and dependence on centrally operated, closed server infrastructure.

Two projects offer different ways forward:

| Project | Approach and relevance to my setup |
| --- | --- |
| [PGPbase](https://github.com/pgpbase/server) | Independently reimplements the server used by existing Keybase clients, including accounts, teams, chat and KBFS. This is the compatibility-oriented option for self-hosting familiar workflows. The project describes itself as experimental and unaudited; I would still need to verify encrypted Git compatibility and a post-quantum migration path. |
| [FOKS](https://foks.pub/) | A new, fully open-source client/server system with federation, end-to-end encrypted Git and secret storage. Users and teams can work across independently hosted servers. Its native encrypted Git support and hybrid public-key encryption make it the option I want to pursue. |

PGPbase's developer [announced the replacement server in the Keybase discussion](https://github.com/keybase/client/issues/24105#issuecomment-7459126379).
Its companion projects restore other pieces of the ecosystem: [kbfs-public](https://github.com/pgpbase/kbfs-public) publishes public folders and static websites, while [book-renderer](https://github.com/pgpbase/book-renderer) renders documentation in the Keybase book-content format.

FOKS is developed by [Maxwell Krohn, one of Keybase's co-founders](https://maxk.org/).
To me, it feels like what Keybase could have become had it not been acquired by Zoom: fully open-source, federated and independently hostable, with post-quantum encryption.
Krohn's [introduction to FOKS](https://blog.foks.pub/posts/introducing/) describes revisiting ideas the Keybase team had wanted to implement, including federation, an open-source backend and hardware-key support.
FOKS is a new implementation rather than a Keybase fork, so adopting it means migrating to its clients and identity model.
Its [cryptographic design](https://github.com/foks-proj/foks-whitepaper/blob/main/crypto.tex) combines Curve25519 and ML-KEM for public-key encryption, while its ordinary signatures use classical Ed25519.
That distinction between encryption and signing remains relevant here too.

**I plan to host my own FOKS instance in the near future and move my encrypted Git repositories away from Keybase.**
I will first test repository migration, access from my devices, backup and recovery, and preservation of commit history and signatures before retiring the old remotes.

> Encrypted repository hosting and Git commit signing are separate parts of this migration.
> I will handle the Keybase-associated signing key, its backup and continued verification of existing commits as part of the OpenPGP review.

### OpenPGP and Signing

In [GPG Agent Forwarding with Hardware Tokens, particularly its discussion of "The PGP Problem"](../openpgp-card-hardware-keys-remotely/#the-pgp-problem), I acknowledged OpenPGP's complexity and the opportunities for mistakes in key management.
At the same time, I value its hardware support, interoperability and recovery options.
My main OpenPGP workflow is the [OpenPGP card workflow](../openpgp-card-hardware-keys-remotely/#general-information-about-pgp/gpg): generate the key in a controlled environment, retain a protected offline backup, and import it into a hardware token for everyday use.
That backup makes the same private key available in software for emergencies, allowing me to recover access without waiting for replacement hardware.

> [Trezor's seed-based recovery model](../openpgp-card-hardware-keys-remotely/#pgp-via-roman-zayde%E2%80%99s-trezor-agent) is a different arrangement, and Trezor is not part of my normal OpenPGP workflow.
> In the recovery scenario I described, I would need to obtain another compatible device to restore access.
> That introduces potential delays and hardware-availability problems, which is why I prefer the card workflow with its independent software recovery option.

**My default is to keep private keys in a dedicated hardware signer.**
I am uncomfortable leaving a private key on an everyday computer's disk, even encrypted, and then keeping it unlocked in a software agent's memory during use.
As I explained in my [article about the signer pattern](../identity-signers-and-remoting/#pattern-overview), applications can send requests to a specialized device that performs the private-key operation internally.
Keeping the private key out of the everyday operating system's files and memory greatly reduces the opportunity for malware to steal it for later use.
The device's approval policy also matters, since a compromised computer may still request unwanted operations.

I accept software keys in selected workflows as a deliberate tradeoff between convenience and risk.
My Keybase-associated OpenPGP key for Git commit signing is one example: it is convenient to use, and Keybase provides a well-established association between that key and my public identity.

Recently, [I commented on trezor-agent's GnuPG 2.5 compatibility issue](https://github.com/romanz/trezor-agent/issues/515#issuecomment-6910162858) after encountering it with `git-remote-gcrypt`.
The discussion prompted me to examine [age for encryption and SSH signatures for signing](../openpgp-card-hardware-keys-remotely/#2026-11-16:-trezor-backed-encryption-with-age-and-ssh-signatures), following the maintainer's recommendation.
However, [comparing these alternatives with my existing workflows](../openpgp-card-hardware-keys-remotely/#which-of-my-workflows-could-use-these-alternatives?) showed why replacing OpenPGP involves more than changing encryption commands.
Email clients, Proton interoperability, WKD discovery and key certification depend on an integrated ecosystem; encrypted Git remotes and remote hardware-backed decryption also leave integration gaps.
Some workflows can move independently, while existing ciphertext, signatures and recovery procedures still need to remain usable.

#### My Three Keys

For this migration, I have three distinct OpenPGP identities to consider:

| Key | Use and custody | Public-key distribution |
| --- | --- | --- |
| **Keybase-associated RSA-4096 key** | Software key used to sign Git commits. | Widely distributed and associated with my public identity. |
| **Personal OpenPGP card key** | Encrypts and signs important data. The hardware token handles everyday operations; a protected offline software backup provides emergency recovery. | Deliberately limited distribution, for example to servers that encrypt important data to me. |
| **Separate RSA-4096 email key** | Software key for receiving OpenPGP-encrypted email. This is rarely used, although services such as Proton can discover it and encrypt mail automatically. | Published through [WKD](../digital-civil-rights-mailu/#setting-up-openpgp-web-key-directory), so it is publicly discoverable even though the correspondence is private. |

<br>

As with SSH, I continue to accept RSA-4096 for my current threat model while following the migration to mature post-quantum implementations.
The restricted distribution of my card key's public component is also relevant to its exposure, as discussed for [SSH login keys above](#pq-upgrade).
For now, I will retain these keys and my established recovery workflow while tracking the following developments.

#### Post-Quantum OpenPGP: Standards and Software

**OpenPGP now has a post-quantum standard:** [RFC 9980](https://www.rfc-editor.org/rfc/rfc9980.html), published in June 2026.
Its principal hybrid algorithms are:

| Purpose | Required combination | Larger recommended combination |
| --- | --- | --- |
| Encryption | ML-KEM-768 + X25519 | ML-KEM-1024 + X448 |
| Signatures | ML-DSA-65 + Ed25519 | ML-DSA-87 + Ed448 |

The RFC also defines optional standalone SLH-DSA signatures.
A useful migration provision in [section 3.5](https://www.rfc-editor.org/rfc/rfc9980.html#section-3.5) allows an ML-KEM-768 + X25519 encryption subkey on an existing v4 certificate.
That can preserve the primary key and fingerprint while upgrading encryption; the primary key's classical certification signatures remain unchanged.
The other new algorithms, including the hybrid signing algorithms, require v6 or newer certificates.

**Implementation support and interoperability still need care.**
[GnuPG 2.5.24](https://lists.gnupg.org/pipermail/gnupg-announce/2026q3/000516.html) added the `--allow-9980` mode in September 2026, alongside its existing LibrePGP Kyber/ECC approach.
[GnuPG 2.5.25](https://lists.gnupg.org/pipermail/gnupg-announce/2026q4/000518.html), released on 9 December, changed the default `pqc` algorithm to `kyber768_bp384`, but explicitly warns that its additional RFC 9980 support is insufficiently tested and has known import/export bugs.
A key described as `pqc` by GnuPG therefore does not automatically imply the IETF representation or compatibility with other clients.

[Sequoia has demonstrated hybrid encryption and signing](https://sequoia-pgp.org/blog/2025/11/15/202511-post-quantum-cryptography/), and [Proton is rolling out post-quantum email encryption](https://proton.me/blog/introducing-post-quantum-encryption), including to free accounts.
The [OpenPGP interoperability test suite](https://sequoia-pgp.gitlab.io/openpgp-interoperability-test-suite/) is one place to follow compatibility between implementations.

Further IETF draft work covers [NIST and Brainpool composite schemes](https://datatracker.ietf.org/doc/draft-ietf-openpgp-nist-bp-comp/), [communicating replacement keys](https://datatracker.ietf.org/doc/draft-ietf-openpgp-replacementkey/) and [references to external secret keys](https://datatracker.ietf.org/doc/draft-ietf-openpgp-external-secrets/).
These address algorithm choices, identity transitions and hardware integration; the external-key draft does not itself add cryptographic operations to a card.

#### OpenPGP Cards and an Interim Hybrid Approach

The [published OpenPGP Card specification](https://gnupg.org/ftp/specs/) remains version 3.4.1 from April 2020.

GnuPG offers an interesting intermediate arrangement.
In a [May 2025 mailing-list discussion](https://lists.gnupg.org/pipermail/gnupg-users/2025-May/067602.html), Werner Koch recommended combining **an ECC private key on a smartcard with a Kyber private key on disk**.
A [follow-up describes an experimental setup](https://lists.gnupg.org/pipermail/gnupg-users/2025-May/067630.html), and the [GnuPG manual](https://www.gnupg.org/documentation/manuals/gnupg/Operational-GPG-Commands.html) documents composite keys with one component on a smartcard.
Both components contribute to recovering the message's encryption key.

> This can protect recorded ciphertext against a future quantum attack while retaining a hardware-held classical component.
> However, the post-quantum private component is exposed to the host operating system.
> If that component is stolen, a future break of the classical algorithm could defeat the remaining protection without possession of the card.
> Recovery also needs both components.
> For me, this is an interim option to follow, with a different custody tradeoff from my preferred workflow.

The vendor announcements also need to be read by interface:

- [Yubico's next-generation PQC beta](https://www.yubico.com/pqc-beta-program/) announces ML-DSA and ML-KEM capabilities for FIDO2 and PIV use cases. It does not commit to post-quantum OpenPGP Card support. Existing YubiKey 5 devices cannot receive firmware upgrades, as noted in the [hardware comparison above](#hardware-ssh-keys).
- [Nitrokey plans PQC firmware support](https://docs.nitrokey.com/nitrokeys/nitrokey3/faq#q-what-is-the-status-of-post-quantum-cryptography-pqc-support-on-the-nitrokey-3) for Nitrokey 3, starting with ML-DSA through FIDO2. It gives no delivery date, and that first feature does not establish OpenPGP Card support.

#### My Migration Policy

I will keep my current keys for now and follow the standards, software and hardware developments together.
Before migrating, I want compatible encryption and signature verification, reliable import/export, and tested recovery for the complete key.
The card-backed identity, the public Git-signing identity and the WKD email identity can move on separate schedules.
I will retain the keys needed to decrypt existing archives and the public certificates needed to verify old signatures, including Git commits and my [RFC 3161 timestamp experiments](../trusted_timestamping/).
Re-encrypting archives I still control will be part of that migration; it cannot withdraw copies already collected by someone else.

> When migrating encryption, every recipient matters, including recovery and encrypt-to-self keys.
> [RFC 9980 section 3.1](https://www.rfc-editor.org/rfc/rfc9980.html#section-3.1) explains that adding a post-quantum recipient alongside a classical recipient leaves a classical route to the same session key.

**My preferred destination is the familiar workflow with post-quantum hardware support:** generate the key in a controlled environment, keep a protected offline software backup, import it into a compatible hardware token, and use the token for everyday operations.
I want to return to that same balance of hardware custody and independent emergency recovery once the complete stack supports it.

##### Rolling a Key

For a complete post-quantum migration, I need to replace the **primary certification key** too, giving the identity a new fingerprint.
Adding a hybrid encryption subkey to an existing certificate is a useful intermediate step, but its classical primary key remains the authority over the identity and its subkeys.
Once that primary algorithm can be broken, an attacker could forge those bindings.

For a planned replacement while the old key is still trustworthy, I would use this procedure:

1. **Create and test the replacement.** Generate the new primary key and required subkeys in the controlled environment. Preserve the complete private-key backup, public certificate and revocation certificate before importing keys into hardware. Verify hardware operation and independent software recovery.
2. **Document continuity.** Certify the new identity with the old primary certification key. Write a dated transition statement containing both full fingerprints, the reason for replacement, the changeover plan and download locations. Sign it with both old and new signing keys, following [Riseup's transition-statement example](https://riseup.net/en/security/message-security/openpgp/key-transition).
3. **Distribute the update.** Publish the replacement certificate and transition statement through the channels used for that identity. Notify correspondents directly where needed. Keep the card identity's transition within its existing limited audience.
4. **Switch and verify consumers.** Update Git signing settings and hosting accounts, email clients, server encryption recipients and backup jobs as applicable. Check actual fingerprints on new signatures and ciphertext, and verify that another client can obtain and use the replacement.
5. **Retire the old key after the cutover works.** Stop selecting it for new operations and distribute the chosen expiry or revocation update. For an ordinary replacement, use the appropriate supersession or retirement reason; compromise is a different event. [RFC 9580 distinguishes these reasons](https://www.rfc-editor.org/rfc/rfc9580.html#section-5.2.3.31), including their effect on historical signatures. Check application behavior before publishing a revocation.
6. **Preserve historical access.** Retain the old private encryption keys for existing ciphertext and the old public certificates for signature verification. Verifying an old signature does not require the old private signing key.

The old-key certification and dual signatures provide evidence of continuity, but they do not universally transfer correspondents' trust settings or other people's certifications.
Recipients may need to explicitly accept or certify the replacement.
Establish that new trust while the old algorithm is still trustworthy; its signature cannot provide permanent protection against future forgery.

**WKD and keyservers help distribute the change, with different limitations.**
[WKD](https://datatracker.ietf.org/doc/html/draft-koch-openpgp-webkey-service-22#section-3.1) publishes the current certificate for an email address and permits returning a revoked old certificate alongside the new one.
That does not guarantee clients will replace an already accepted or cached key automatically.
On [keys.openpgp.org](https://keys.openpgp.org/about/faq/), verifying the same email address for a new key moves its association to that key; third-party certifications are not distributed by default, apart from supported attested certifications.
I would therefore distribute the signed transition statement separately too.

The [OpenPGP Key Replacement draft](https://datatracker.ietf.org/doc/draft-ietf-openpgp-replacementkey/) proposes authenticated forward and backward references between primary keys, allowing supporting applications to establish an identity-equivalence binding.
As of December 2026 it remains work in progress, so I would use it where supported alongside the explicit transition procedure.

For further reading:

- [GPG Cheat Sheet](https://gock.net/blog/2020/gpg-cheat-sheet) covers the underlying operations. Use full fingerprints when selecting keys.
- [OpenPGP Best Practices](https://riseup.net/en/security/message-security/openpgp/best-practices) provides historical context, but now explicitly marks itself deprecated; its old configuration recommendations need care.
- PGP FAN's [OpenPGP Identity Structure](https://articles.59.ca/doku.php?id=pgpfan:identstruct) explains primary keys and subkeys, while [PGP Key Expiry is a Usability Nightmare](https://articles.59.ca/doku.php?id=pgpfan:expire) offers a critical view of expiry policies. Extending an expiry date does not rotate the key material.
- The [GnuPG key-management manual](https://www.gnupg.org/documentation/manuals/gnupg/OpenPGP-Key-Management.html) documents certification, revocation and card transfer, including the need to back up private keys before transferring them to a card.

### Auth

For authentication, I distinguish between delegating identity assertions to a provider and using credentials that I control directly.

#### OpenID Connect

I generally avoid third-party "Sign in with ..." services, for the reasons discussed in my [identity and credential management article](../digital-civil-rights-privacy-ii/#identity-and-credential-management).
If the identity provider closes or suspends my account, I may also lose access to services that depend on that login.
That is a dependency I prefer to avoid for important accounts.

This is a choice about whom I depend on; OpenID Connect can also use an identity provider I operate myself.
As explained in my [signer article](../identity-signers-and-remoting/#pattern-overview), the provider signs an assertion about my authentication.
Where I use OIDC, its token signatures, verification software and transport TLS need compatible migration paths.
I will follow the selected provider's and clients' supported upgrades; this is a limited part of my own migration work.

#### FIDO2, WebAuthn and Passkeys

**FIDO2 authentication is my main use for the Trezor.**
I use it to protect my [most important accounts](../digital-civil-rights-nextcloud-i/), including accounts whose recovery functions can unlock other services.
Hardware-backed FIDO2 credentials are also my normal way of authenticating to my most important SSH servers, as described in my [SSH hardware-key article](../openssh-fido2-hardwarekey/).
During everyday use, the device performs the private-key operation internally, without exporting usable private-key material to the workstation.

[Recoverability is why I prefer Trezor](../openssh-fido2-hardwarekey/#additonal-remarks:).
My existing YubiKey and Nitrokey FIDO2 credentials cannot be exported for restoration from a software backup.
Registering a second independent security key is an alternative, but it means maintaining separate registrations rather than backing up the same credentials.
Trezor lets me recover using its seed backup and a compatible replacement device, accepting the time and availability implications of obtaining one.
For [resident FIDO2 credentials](https://trezor.io/guides/bonus-tools/using-your-trezor-as-a-security-key-fido-2-and-u2f), I also need to save their credential IDs and restore them after recovering the device.
For SSH, I retain the [security-key handle files](https://trezor.io/guides/bonus-tools/ssh-with-trezor) too.
This differs from my OpenPGP card workflow, where the offline private-key backup also permits direct emergency use in software.

**The public-key exposure is relatively contained.**
A WebAuthn credential's public key is normally held by the service I registered it with; an SSH login key is held by the servers where I authorized it.
I do not publish these as widely as my OpenPGP Git-signing identity.
That is one reason I am comfortable continuing to use them while the migration develops.
The [FIDO Alliance's December 2026 statement](https://fidoalliance.org/why-passkeys-remain-essential-as-cryptography-evolves/) makes the same observation about public-key exposure and continues to recommend passkeys while accelerating work on cryptographic agility with the W3C.

My other group is [password-manager passkeys](../quick-tip-nugget-backup-ios-passwords-and-passkeys-to-keepassxc/), including those managed by iOS and Bitwarden.
Passkeys can be hardware-bound or synchronized; the latter are another way to hold and use FIDO/WebAuthn credentials.
For these providers, the cryptographic implementation and rollout are largely outside my control.
I depend on updates to the provider, operating system, browser and the websites I use, while keeping their recovery arrangements usable.

**There is already progress toward post-quantum credentials.**
[RFC 9964](https://www.rfc-editor.org/rfc/rfc9964.html), published in May 2026, defines ML-DSA for JOSE and COSE, including the encodings used by WebAuthn.
The website, verification library, browser and authenticator all need compatible support.
[1Password announced ML-DSA passkey support](https://1password.com/blog/post-quantum-passkeys) in October 2026.
[Hybrid classical/post-quantum signatures for JOSE and COSE](https://datatracker.ietf.org/doc/draft-ietf-jose-pq-composite-sigs/) are also under development.

I have not found a committed post-quantum FIDO2 rollout for my Trezor Model T.
Trezor's [Safe 7 quantum-readiness documentation](https://trezor.io/guides/trezor-devices/trezor-safe-7/going-quantum-our-choices-for-trezor-safe-7-s-quantum-readiness) concerns firmware verification and device authenticity, which are separate from post-quantum WebAuthn credentials.
A future hardware replacement should preserve the recoverability I value today.

> For hardware, the [Yubico PQC beta](https://www.yubico.com/pqc-beta-program/) includes ML-DSA passkeys on new devices; existing YubiKey 5 devices cannot gain this through a firmware update.  
> [Nitrokey plans ML-DSA for FIDO2](https://docs.nitrokey.com/nitrokeys/nitrokey3/faq#q-what-is-the-status-of-post-quantum-cryptography-pqc-support-on-the-nitrokey-3) through firmware, without a delivery date.

**The planned automatic migration is especially useful.**
The W3C's [post-quantum transition discussion](https://github.com/w3c/webauthn/issues/2417) addresses upgrading existing credentials without requiring users to manually register replacements at every website.
The proposed [`algUpgrade` extension](https://github.com/w3c/webauthn/pull/2523), opened on 15 December 2026, would work during an ordinary authentication:

1. The website requests an upgrade to a supported algorithm.
2. The authenticator generates a replacement credential.
3. The existing credential signs an assertion containing the replacement's public-key information.
4. The website verifies that assertion and records the new credential for subsequent logins.

Related proposals cover [retaining overridden credentials](https://github.com/w3c/webauthn/pull/2475) and [recovering when a replacement fails to reach the website](https://github.com/w3c/webauthn/pull/2520); [CTAP integration for hardware authenticators](https://github.com/w3c/webauthn/issues/2524) is also being discussed.
As of December 2026, these remain open proposals, with `algUpgrade` still a draft PR.
The [WebAuthn working-group charter](https://www.w3.org/2026/09/wg-webauthn-charter.html) targets Level 4 completion in Q4 2028, which is a planning target rather than a promised deployment date for this feature.

The transition must happen while the old credential still provides trustworthy authentication.
Once a replacement works, the service also needs to retire the vulnerable classical credential; leaving both accepted preserves the old authentication route.

I will continue using my existing hardware credentials, keep software and firmware current, and follow the providers' supported migration paths.

Ideally, I would like to see a production post-quantum hardware authenticator with a recovery model comparable to my Trezor!

### OS

#### APT Repository Signatures

For my Debian and Ubuntu systems, the important question is how I continue to authenticate the software installed through APT.
The distribution and third-party repository signing keys are trust anchors: if an attacker could forge their signatures, they could offer malicious updates that appear to come from a trusted publisher.
Unlike my relatively private login keys, archive signing keys are public by design.

[APT's authentication chain](https://manpages.debian.org/trixie/apt/apt-secure.8.en.html#SIGNED_REPOSITORIES) works through signed repository metadata:

```txt
Trusted archive public key
  -> verify InRelease, or Release + Release.gpg
  -> authenticate hashes of package indexes
  -> authenticate hashes of downloaded .deb files
```

APT normally authenticates packages through this chain rather than checking an individual publisher signature inside every `.deb`.
This establishes their origin and integrity relative to the trusted archive; I still depend on the publisher to deliver trustworthy software.
HTTPS can protect transport, but it does not turn a classical archive signature into a post-quantum one.

**The migration needs to preserve that existing chain of trust.**
The required ingredients are:

1. Deliver APT and verifier versions that understand the chosen post-quantum signatures.
2. Deliver the replacement trusted archive keys through updates that existing machines can still authenticate.
3. Introduce the new signatures with a compatibility period for supported clients.
4. Make upgraded clients require post-quantum authentication, then retire the classical acceptance path according to the distribution's policy.

The transition must reach deployed machines before the old signatures become practically forgeable; fetching a new key through an already broken authentication path would not establish reliable continuity.

**Ubuntu has announced work on the archive infrastructure.**
In its [December 2026 roadmap](https://ubuntu.com/blog/ubuntu-post-quantum-cryptography), Canonical states that Ubuntu's archive metadata is still signed with RSA-4096.
Ubuntu 26.10 uses Sequoia's `sqv` verifier.
Canonical explicitly identifies distribution of verification support and trusted keys through the existing authenticated update chain as a requirement, and targets significant package-signing infrastructure work for **Ubuntu 28.04 LTS and beyond**.

**Debian is discussing the transition, without a confirmed archive-signing cutover date that I could find.**
The [December 2026 developer discussion](https://lists.debian.org/debian-devel/2026/12/msg00020.html) includes [questions about the algorithms APT will accept](https://lists.debian.org/debian-devel/2026/12/msg00037.html).
The [APT maintainer's response](https://lists.debian.org/debian-devel/2026/12/msg00041.html) explains that Trixie already uses `sqv`, while the cryptographic backend used to build Sequoia also matters for post-quantum support.
This needs coordinated archive, verifier and policy changes.
Debian's existing [archive-key replacement procedure](https://ftp-master.debian.org/keys.html) already distributes new keys in archive packages and announces them before use; that provides an established mechanism for introducing new trust anchors.

**Third-party repositories need their own transitions.**
My [home-server setup](../home-server-infrastructure/#kopia-backup) also trusts repositories such as Kopia's and Docker's.
Their signing keys and release infrastructure belong to those publishers, so a distribution keyring update does not automatically migrate them.
For example, [Kopia's installation instructions](https://kopia.io/docs/installation/#linux-installation-using-apt-debian-ubuntu) install its public key in `/etc/apt/keyrings/kopia-keyring.gpg` and reference it through `Signed-By`.
I have not found a published Kopia APT post-quantum signing schedule.

My practical approach is to:

- Record each configured repository, its trusted primary and signing-subkey fingerprints, algorithms, expiry dates, and whether its keyring is package-managed or maintained manually.
- Keep supported systems current, including APT, its verifier and the appropriate `debian-archive-keyring` or `ubuntu-keyring` package, so they receive authenticated transition updates.
- Follow each third-party publisher's signing-key announcements and verify the documented replacement before updating its trusted key material.
- Use repository-specific [`Signed-By` configuration](https://manpages.debian.org/trixie/apt/sources.list.5.en.html#THE_DEB_AND_DEB-SRC_TYPES:_OPTIONS). It limits which keys authenticate that source; choosing the repository still means trusting the software it can supply.
- Keep signature verification enabled throughout the transition and verify that the upgraded client actually enforces the new authentication policy.

I will follow the distributions' supported signing-key migration rather than replace their trust anchors on my own.
For now, this remains work to track and apply through authenticated updates, with separate attention to every additional package publisher I trust.

#### Secure Boot and Kernel Signatures

Trust in the operating system also involves authenticating the software that executes during startup and the modules loaded into the kernel.
[Canonical's December 2026 roadmap](https://ubuntu.com/blog/ubuntu-post-quantum-cryptography) reports that **Ubuntu 26.10 can verify ML-DSA signatures on locally built kernel modules**, with the corresponding certificate enrolled through a Machine Owner Key (MOK).
The upstream [Linux module-signing documentation](https://www.kernel.org/doc/html/latest/admin-guide/module-signing.html) describes ML-DSA support alongside the existing classical algorithms.

This is one part of the migration: Canonical's distributed kernel images and prebuilt modules still use conventional signatures.
It does not yet provide a fully post-quantum boot chain.

On a typical Ubuntu UEFI system, [firmware verifies shim, shim verifies GRUB, and GRUB uses shim's verification facilities to authenticate the kernel](https://documentation.ubuntu.com/security/security-features/platform-protections/secure-boot/).
The kernel then verifies loadable modules according to its enforcement policy.
The complete transition therefore spans several independently maintained components:

| Component | Responsible party |
| --- | --- |
| UEFI firmware | Hardware manufacturer |
| Secure Boot trust databases | Firmware vendor and administrator |
| Shim | Distribution and signing authority |
| GRUB | Upstream project and distribution |
| Linux kernel | Kernel developers and distribution |
| Third-party kernel modules | Driver publisher |

Canonical is working with hardware manufacturers on the boot-chain transition.
As of December 2026, [Microsoft's firmware guidance](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/pqc-uefi-secure-boot-requirements-windows-devices) identifies **UEFI 2.12 as forthcoming**, with capabilities for cryptographic algorithm migration, multiple signatures and trust-database updates.
An announced specification does not establish that an existing machine's firmware implements those capabilities.

The order matters here too: firmware must first gain verification support and trusted keys through an authenticated update before it can accept a bootloader signed only with the new algorithms.
For existing hardware, the manufacturer's firmware-update support may determine whether a complete transition is possible without replacing the machine.
I will follow the supported firmware and distribution upgrades for my systems, and check boot and recovery-media compatibility before retiring old trust anchors.

### To Be Continued ...

The following inventory topics still need their own detailed review:

- OS
  - [GrapheneOS](../digital-civil-rights-privacy-ii/), verified boot and attestation - review firmware and app signatures, hardware-backed credentials and phone attestation, plus [TPM-backed keys](../identity-signers-and-remoting/) on my computers and servers.
- [DNS](../identity-rehearsal/#resolve-handshake-names-with-pi-hole) - inspect the Pi-hole → dnscrypt-proxy → Quad9 path and its negotiated protection.
  Inventory [DNSSEC](../digital-civil-rights-mailu/#domain-name-and-dns-service) across my domains and any [DANE/TLSA](../identity-rehearsal/#https-for-handshake-names) deployments.

## Conclusion

I'll work through this inventory step by step and keep this post up to date as I test changes and upgrade my setup.
Check back from time to time for new findings and practical migration notes.
