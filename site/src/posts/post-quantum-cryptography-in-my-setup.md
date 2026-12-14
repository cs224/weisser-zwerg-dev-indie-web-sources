---
layout: "layouts/post-with-toc.njk"
title: "Post-Quantum Cryptography in My Setup"
description: "Taking stock of my public-key cryptography and planning incremental upgrades, starting with SSH, TLS, hardware keys, and recovery access."
seodescription: "A practical post-quantum migration plan for SSH and TLS on Debian and Ubuntu, covering hybrid key exchange, signatures, hardware keys, and recovery access."
creationdate: 2026-12-14
keywords: post-quantum cryptography, PQC, SSH, OpenSSH, TLS, hybrid key exchange, ML-KEM, ML-DSA, harvest now decrypt later, man-in-the-middle attacks, hardware keys, HostKeyAlias, Debian, Ubuntu, recovery access, ttyd, WireGuard, FIDO2, passkeys, OpenPGP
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
Two candidates are still under consideration:

- **[wolfSSHD](https://github.com/wolfSSL/wolfssh/blob/v1.6.0-stable/README.md):** a separate server that accepts ordinary OpenSSH clients when both support the chosen algorithms.
  I would build it with the wolfSSH and wolfSSL libraries linked into the executable and leave its post-quantum features disabled.
  Its job would be to provide a dependable classical emergency login while I work on the main service.
  Library security updates would require rebuilding and replacing that executable.
- **[ttyd](https://github.com/tsl0922/ttyd):** a browser terminal that can start a local shell directly.
  I would give it its own HTTPS endpoint and authentication, and run the shell as a recovery user with `sudo` access.
  It would run directly as a system service, independently of my normal reverse proxy, containers, and central login services.
  Upstream also offers static binaries, which I would evaluate to avoid sharing cryptographic libraries with the main service.

I still need to choose between them after checking their security history, update process, and behaviour on my distributions.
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
> At this point, **ttyd with its own HTTPS and client-certificate authentication looks like the option with fewer moving parts**.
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

### To Be Continued ...

## Conclusion

I'll work through this inventory step by step and keep this post up to date as I test changes and upgrade my setup.
Check back from time to time for new findings and practical migration notes.
