# ArcOS Security Policy

Version 1.0, adopted 2026-10-22. Reviewed every six months, and after any incident or change
of base image.

ArcOS is **secure by default**: someone who installs it and never reads this file gets a system
that protects them from the common attacks on a personal developer machine, without having to
know what those attacks are. This policy decides what ArcOS ships, what it refuses to ship, and
how safety is traded against convenience. Every change to the image (`arcos/`), the packages
(`copr/`), the shell (`arc-shell/`) and CI follows it.

The current state of ArcOS against this policy, with evidence and the planned fixes, is in
[docs/security/audit-2026-10.md](docs/security/audit-2026-10.md).

To report a vulnerability, see [section 9](#9-reporting-a-vulnerability).

## 1. Threat model

### Who ArcOS is for

One person per machine (direct login), on a laptop or desktop, at home and on public networks.
Often a developer who installs toolchains and runs AI coding agents, but not necessarily someone
with security knowledge.

### What it protects, in order

1. **Accounts and credentials**: browser sessions, the password manager, SSH keys, git, cloud,
   package-registry and API tokens, email.
2. **The user's data**: the home folder, source code.
3. **The system's integrity**: what runs is what ArcOS built, and nothing survives a reboot that
   the user didn't put there.

### Threats, most likely first

| ID | Threat | Typical result |
| --- | --- | --- |
| T1 | **Malicious code the user runs as themselves**: a compromised npm/PyPI/crates package or editor extension, an installer piped to a shell, an AppImage, an AI agent steered by text it read (prompt injection). | Tokens, keys and browser data stolen within seconds; the worm republishes the user's own packages. |
| T2 | **Malicious content** opened in an app: web pages, email, documents, images, media. | Code execution in the app that parsed it, or a convincing phishing page. |
| T3 | **Network attackers** on the same Wi-Fi or LAN, hostile hotspots. | Login attempts on exposed services, name spoofing, traffic tampering. |
| T4 | **ArcOS's own supply chain**: Fedora, Universal Blue, Flathub, the upstream projects ArcOS packages, GitHub Actions, the registry, the signing key. | A malicious update installed with root rights on every ArcOS machine. |
| T5 | **Physical access**: a lost or stolen device (powered off or suspended), a few unattended minutes, a malicious USB device. | Data read off the disk, or the session used while unlocked. |

### The boundary is the sandbox, not the user account

On a Linux desktop, a native program running as the user already controls the session. It can
drive the compositor over its IPC socket, ask the secret store for any secret, read the home
folder, and write the files that start programs at the next login. ArcOS therefore doesn't try to
fence the session off from code that is already running natively. It keeps untrusted code out of
the native session in the first place: apps run as Flatpaks, and untrusted projects and agents
run in a sandbox (AP-1, DV-3, DV-4). Controls inside the session (DS-1, DV-5) add depth, and are
not sold as more than that.

Out of scope: protecting several local users from each other (ArcOS is single-user), targeted
attacks with hardware implants, and stopping the user from deliberately giving root to something.
Out of scope doesn't mean ignored: a cheap measure against these is still taken.

### What AI changes

- **Exploits arrive sooner.** Automated vulnerability discovery and exploit writing shrink the time
  between a fix and its exploitation from weeks to days, and often the exploit comes first. The
  kernel alone now publishes dozens of CVEs a day. Fast updates, prompt reboots and a small attack
  surface matter more than before.
- **Small projects get found too.** Code that used to be too obscure to audit (much of what ArcOS
  packages itself) is now cheap to scan for bugs. Every package ArcOS carries is a maintenance
  promise.
- **Developer machines are the target.** Supply-chain worms steal tokens automatically, and some
  already use the AI CLIs installed on the victim's machine to search it for secrets. They persist
  where an immutable `/usr` doesn't reach: systemd user units, shell startup files, and AI-agent
  and editor configuration in the home folder and in repositories.
- **Agents act on what they read.** An AI agent with a shell, the user's secrets and network access
  can be instructed by any web page, issue or README it reads.
- **Phishing is cheap and good.** Phishing-resistant login (passkeys, FIDO2 keys) is the defence
  that doesn't depend on spotting the fake.

## 2. Principles

1. **Secure without setup.** The installed system starts in its secure state. A protection that
   needs a terminal command, a wiki page or a hidden setting is an option, not a default.
2. **Friction is a cost.** A control that annoys people gets switched off, and then it protects
   nobody. Usability is judged as carefully as safety (section 3).
3. **Updates first.** Fast, automatic, verified and reversible updates are the most important
   control ArcOS has. Anything that makes updates slower, less reliable or optional needs a very
   good reason.
4. **Verify the whole chain.** Sources, packages, the image and the boot are each checked against
   something ArcOS controls, not just downloaded.
5. **Expose nothing by default.** No listening service, privileged helper or password-free admin
   path unless a default feature needs it.
6. **Contain what parses the internet.** Apps that handle untrusted content run sandboxed.
   Untrusted code (new dependencies, unknown repositories, agents) has a contained place to run.
7. **Write little, and write it safely.** ArcOS's own components are written in memory-safe
   languages (Rust for `arc-shell`), run with the fewest privileges that work, and stay small.
8. **Show the state.** The user can see in one place whether their machine is in its secure state,
   and ArcOS tells them, with the one step to fix it, when it isn't.
9. **Recoverable.** Assume something will go wrong: rollback, reinstall from a verified image,
   recovery keys.

## 3. Usability rules

These rules are as binding as the requirements in section 4.

- **U1. No daily prompts.** Daily use of the default desktop asks for exactly three things: the
  disk passphrase at boot, the password to unlock the screen, and the password for admin actions.
  Nothing else interrupts the user to ask about security.
- **U2. One-time questions are fine** when the user starts something new that crosses a boundary,
  such as an app's first screen recording. The answer is remembered.
- **U3. Prompts are plain.** They say what will happen in everyday words, and the safe choice is
  the default button.
- **U4. Ship the fix for the friction.** A default that breaks a common workflow ships together
  with the one-step way to get that workflow back (disabling SSH comes with a command that turns
  on key-only SSH).
- **U5. Relax one thing, not everything.** Every hardening can be relaxed on its own, without
  turning off the rest, and the relaxation shows in the security status (VS-1).

How a new control is decided:

| The control is... | Default? |
| --- | --- |
| Invisible: no prompt, nothing breaks | Yes |
| A rare, one-time action (once per app or feature) | Yes, for medium or high risks |
| A recurring prompt, or it breaks a common workflow | No. Offer it as an option, and look for a design without the friction |

Every pull request that adds a prompt, a password request or a breakage says so (section 6), and
lasting friction is recorded with the exceptions (section 8).

## 4. Requirements

**MUST** is required: a gap is a bug with a priority. **SHOULD** is done unless a documented
reason says otherwise. **MAY** is optional. The IDs are referenced from pull requests and the
audit.

### 4.1 Supply chain and build (SC)

- **SC-1** Every published image MUST be signed in CI, and every installed system MUST verify that
  signature before it stages an update or switches images. An unsigned image, or one signed with
  another key, MUST be rejected. This includes the image the installer switches to.
- **SC-2** The signing key MUST be usable only by the publish job on the default branch (a
  protected GitHub environment), MUST be password-protected, and MUST have a backup key that
  clients already trust, so the key can be replaced without breaking updates. The rotation
  procedure is written down (section 7).
- **SC-3** CI MUST verify an upstream image's signature before building on it (the Universal Blue
  base, with Universal Blue's public key), and record the digest it used.
- **SC-4** GitHub Actions and container images used by CI or the build tooling MUST be pinned to
  a commit SHA or image digest, and updated through reviewed pull requests from an update bot.
  Workflows keep least-privilege `permissions`, and MUST NOT use `pull_request_target` or give
  secrets to code from pull requests.
- **SC-5** Every downloaded source MUST be checked against a checksum recorded in this repository;
  a mismatch fails the build. Packages MUST be built from source, with no prebuilt upstream
  binaries (fonts and other data files excepted). Language dependencies are vendored from the
  lockfile (`cargo vendor --locked` and equivalents).
- **SC-6** Every package ArcOS builds itself (`copr/packages.txt`) MUST have a written reason why
  Fedora's package isn't used, and MUST be watched for security releases. Security fixes in them
  MUST ship within 7 days, and within 48 hours when the bug is exploited in the wild or reachable
  over the network. A package ArcOS can't keep up with goes back to Fedora's version or is dropped.
- **SC-7** Build-time package repositories MUST have signature checking on. The one exception is
  the local repository of `just copr::rpms`, whose images are never published.
- **SC-8** Each published image SHOULD come with an SBOM, a vulnerability scan report and build
  provenance.

### 4.2 Boot, disk and physical access (BT)

- **BT-1** Installs from the ArcOS ISO MUST encrypt the root filesystem (LUKS2). An unencrypted
  install MUST NOT be a default choice.
- **BT-2** ArcOS MUST work with UEFI Secure Boot on, in every variant, and the install MUST set up
  what Secure Boot needs (enrolling the key that signs the NVIDIA module). ArcOS documentation
  MUST NOT tell users to turn Secure Boot off.
- **BT-3** Direct login (no greeter) is allowed only while unlocking the disk requires something
  the user knows: the passphrase, or TPM plus PIN. When the disk unlocks with the TPM alone,
  ArcOS MUST show a login prompt. ArcOS MUST NOT offer TPM unlock without a PIN until the boot
  chain is sealed (BT-7): while the initramfs is unsigned, the TPM hands the key to a modified one.
- **BT-4** The screen MUST lock before the system suspends, and after a period of inactivity
  (5 minutes or less by default). Playing music MUST NOT keep the screen unlocked; only a
  fullscreen video, presentation or game may hold off the idle lock, and nothing holds off the
  lock before suspend.
- **BT-5** The lock screen MUST fail closed: if it crashes, the session stays locked. It MUST be
  reliable to unlock, because a lock that rejects the right password gets disabled. It SHOULD NOT
  show notification text.
- **BT-6** Firmware updates (fwupd, LVFS) SHOULD be checked automatically and offered like OS
  updates.
- **BT-7** ArcOS SHOULD move to a boot chain that is verified end to end (signed kernel, initramfs
  and `/usr`, through unified kernel images and composefs with fs-verity) as soon as bootc supports
  it on Fedora without making updates less reliable.
- **BT-8** Laptops SHOULD hibernate to the encrypted disk after a while in suspend and when the
  battery runs low, so a sleeping laptop holds no disk key in memory and loses no work. Secure
  Boot's lockdown blocks hibernation today, so hibernation is out of scope until Fedora's kernel
  can verify hibernation images. Secure Boot (BT-2) comes first, and laptops suspend (decided
  2026-10-22; see `docs/security/secure-boot.md`).

### 4.3 Updates (UP)

- **UP-1** Images MUST be rebuilt within a day of any input changing (base image, ArcOS packages,
  `arcos/`), and within 12 hours of Fedora publishing a security update for a package in the
  image. Each build includes every Fedora stable update available at that moment, rather than
  waiting for the base image to pick them up. Clients MUST download and stage updates
  automatically. ArcOS MUST NOT reboot the machine by itself.
- **UP-7** Every published build MUST carry a version that no other build shares, so it can be
  pinned, rolled back to and named in an advisory.
- **UP-2** The user MUST be told when an update is staged, and reminded more visibly while it stays
  unapplied (for example after 3 and after 7 days). Updates that fix security issues say so.
- **UP-3** Flatpak apps and runtimes MUST update automatically.
- **UP-4** An image MUST boot to a working desktop in an automated VM test before it is published.
  A broken update is treated as a security incident, because it teaches people to stop updating.
- **UP-5** Exactly one OS updater is active, and a rollback deployment is always available.
- **UP-6** Clients SHOULD warn when the booted image is more than 14 days old, since that means
  updates are failing silently.

### 4.4 Network (NW)

- **NW-1** No inbound network service MUST be enabled by default. SSH is off; turning it on MUST be
  a single command that also restricts it to key-based login.
- **NW-2** The firewall MUST be on, with a default zone that allows only what client-side features
  need (DHCPv6 and mDNS). Port ranges MUST NOT be opened by default (Fedora Workstation's zone opens
  1025–65535). A development server listening on all interfaces stays unreachable from the network
  until the user opens its port.
- **NW-3** Name resolution MUST NOT use LLMNR.
- **NW-4** VPN networks (Tailscale) are networks like any other: services are not reachable from
  other devices on them unless the user allows it.
- **NW-5** Wi-Fi SHOULD use a random hardware address per network.

### 4.5 Desktop session (DS)

- **DS-1** In Hyprland, screen capture, input capture, new keyboards and compositor plugins MUST be
  permission checked: allowed for a named list of ArcOS components, and asked once for anything
  else, plugins included. This protects against clients that reach the
  compositor only through Wayland. It doesn't stop native code that can use Hyprland's IPC socket
  (see "The boundary is the sandbox").
- **DS-2** No binary may hold capabilities or setuid in order to bypass the compositor (for example
  screen capture straight from KMS) unless section 8 lists it.
- **DS-3** Clipboard history MUST NOT store what password managers mark as sensitive, MUST be
  limited in size, and SHOULD last only until logout.
- **DS-4** The secret store (Secret Service, the "keyring") MUST be encrypted on disk, and MUST
  unlock without an extra prompt in the normal login flow (for example from the disk passphrase).
- **DS-5** Admin actions MUST require the user's password, except for a short list that the default
  desktop needs (installing OS updates, installing and updating Flatpak apps, joining Wi-Fi
  networks). Every password-free polkit rule ArcOS ships or inherits is listed and justified in the
  audit.

### 4.6 Applications (AP)

- **AP-1** Apps that handle untrusted content (browser, email, chat, documents, images, media) MUST
  run sandboxed: as Flatpaks from Flathub, or with equivalent confinement. Native apps in the image
  are limited to system components, the desktop shell and developer tools.
- **AP-2** The default browser MUST ship its engine's security fixes within 3 days of the upstream
  release, and within 24 hours for fixes of bugs exploited in the wild. If it repeatedly misses
  this, ArcOS changes the default.
- **AP-3** Flathub is the only Flatpak remote by default. The app store MUST show whether an app is
  verified and what it can access. ArcOS SHOULD warn about apps that can write to the whole home
  folder or the host filesystem, use X11, or start host commands: those apps are effectively
  unsandboxed. An app that can write to the home folder can write the files that start programs at
  login. "Verified" proves who publishes an app, not that it is safe.
- **AP-4** ArcOS MUST NOT make unsandboxed downloads (AppImages, `curl | sh` installers) the easy
  path. Where support is needed for them (FUSE for AppImages), it is present but not promoted.
- **AP-5** Phishing-resistant login MUST work out of the box: passkeys and FIDO2 security keys in
  the default browser, and `ed25519-sk` SSH keys.

### 4.7 Developer workflows (DV)

- **DV-1** Credentials SHOULD live in the secret store or in hardware, not in plaintext dotfiles.
  ArcOS configures tools to use the secret store where they support it (git's libsecret credential
  helper, `gh`), and SSH keys are passphrase-protected in an agent, or FIDO2 keys.
- **DV-2** ArcOS MUST ship safe defaults for language package managers, through the most global
  mechanism each tool reads (system config file or environment): a minimum age for newly published
  package versions (3 days) wherever the tool supports one, and no dependency install scripts by
  default wherever the tool can allow the few a project needs (pnpm, Bun, npm 12). Both are easy to
  override per project.
- **DV-3** ArcOS MUST offer a contained place to run untrusted code: one command that opens a
  rootless container with only the project directory mounted, and no access to the home folder,
  secret store or SSH agent.
- **DV-4** ArcOS MUST ship what AI coding agents' built-in sandboxes need on Linux (bubblewrap,
  socat), so the sandbox works without setup. ArcOS recommends running agents with their sandbox
  on, and inside DV-3's container for repositories the user doesn't trust.
- **DV-5** `ptrace` MUST be limited to a process's own descendants (`kernel.yama.ptrace_scope =
  1`), so a malicious package can't read the memory of the user's other programs. Attaching a
  debugger to an unrelated running process takes `sudo`.

### 4.8 System hardening (SH)

- **SH-1** SELinux MUST stay enforcing. ArcOS's policy modules may add file labels; they MUST NOT
  make a domain permissive.
- **SH-2** ArcOS SHOULD adopt kernel and sysctl hardening that costs no usability. The baseline is
  in the audit; anything that breaks a workflow follows section 3.
- **SH-3** Unprivileged user namespaces MUST stay available. Flatpak, browser sandboxes and rootless
  containers depend on them, and those sandboxes protect more than removing them would.
- **SH-4** Every root daemon ArcOS adds (today `keyd`, `tailscaled`) MUST be justified in section 8
  and SHOULD run with systemd's sandboxing options.
- **SH-5** Every setuid or setcap binary beyond Fedora's own MUST be listed in section 8.
- **SH-6** Local changes to `/etc` SHOULD be visible to the user in the security status, since
  `/etc` survives updates. So SHOULD new user-level autostart entries (systemd user units, XDG
  autostart, AI-agent hooks), which is where malware running as the user persists.

### 4.9 Visibility (VS)

- **VS-1** ArcOS MUST provide a security status, a command now and a shell panel later, that
  checks disk encryption, Secure Boot, signature enforcement, staged-update age, firewall and
  listening services, the login mode (BT-3), the secret store's encryption and Hyprland's
  permission enforcement. Each failing check says, in one line, how to fix it.
- **VS-2** ArcOS MUST publish advisories for its own vulnerabilities (GitHub Security Advisories),
  and mark security fixes in image release notes.

### 4.10 Recovery (RC)

- **RC-1** The install SHOULD create a LUKS recovery key in addition to the passphrase, and ask the
  user once to store it (in a password manager or on paper), so a forgotten passphrase doesn't
  mean lost data.
- **RC-2** Encrypted, versioned backups of the home folder SHOULD take one step to turn on. They
  are the defence against ransomware and disk failure that works for everyone.
- **RC-3** Recovering a broken system SHOULD NOT require wiping the home folder: roll back, switch
  to a known-good image (`bootc switch`), or follow a documented reinstall that keeps `/var/home`.

## 5. Decisions at a glance

The defaults this policy leads to, and what they cost the user.

| Area | ArcOS default | Cost to the user |
| --- | --- | --- |
| Disk | LUKS2, passphrase at boot | One passphrase per boot |
| Login | Direct login after the disk passphrase; screen lock with the user's password | None |
| Secret store | Unlocked from the disk passphrase, encrypted on disk | None |
| OS updates | Signed, verified, staged daily, applied at reboot | A reboot now and then |
| Apps | Flatpak from Flathub, auto-updated | None |
| Network | Firewall on, nothing listening, no LLMNR | One command to open a port or turn on SSH |
| Screen capture | Allowed for ArcOS's tools, asked once for others | One question per new tool |
| Dependencies | 3-day minimum age, no install scripts where supported | Waiting, or a per-project override, for a brand-new release |
| Untrusted code | Container with only the project mounted, on request | Opt-in |
| Debugging | ptrace limited to child processes | `sudo` to attach to a running process |
| Secure Boot | On, with the NVIDIA key enrolled during install | One confirmation screen at first boot |

## 6. Development process

**Every pull request** that touches `arcos/`, `copr/`, `arc-shell/` or `.github/` answers these
questions in its description. A "yes" names the requirement it satisfies, or an exception
(section 8).

1. Does it add or change a listening socket, a firewall rule, or a network fetch at runtime?
2. Does it add a root service, a setuid or setcap binary, a polkit rule, a sudoers entry, or a udev
   rule that grants device access?
3. Does it add a package source: a repository, a COPR package, a Flatpak remote, a download URL?
4. Does it add a prompt or a password request, or break a workflow?
5. Does it weaken a default: a sandbox permission, SELinux, the firewall, the screen lock?
6. Does it handle secrets or credentials?

**New code** ArcOS writes is in a memory-safe language, never builds shell commands from untrusted
strings, and gets fuzzed where it parses untrusted input.

**New third-party code.** Before ArcOS packages a project: prefer Fedora's package, and Flathub for
apps. Otherwise check that the project is maintained, has a way to report vulnerabilities, and that
its history doesn't show ignored security bugs. Add it to SC-6's watch list.

**Review.** This policy is reviewed every six months. The audit is redone once a year, at each
Fedora major version, and after any incident.

## 7. Incident response

**Severity and response times**

| Severity | Example | Fix shipped within |
| --- | --- | --- |
| Critical | Remote code execution, or a signing or CI compromise | 48 hours, or the image is pulled |
| High | Local privilege escalation, a bypass of the screen lock or of signature checks | 7 days |
| Medium | Information leak, or a bypass of a sandbox or permission prompt | 30 days |
| Low | Hardening gap with no known exploit | Next planned release |

**Signing key leaked.** Remove the key from the GitHub environment. Publish an image signed with
the backup key whose `policy.json` no longer trusts the leaked key, and announce it. Clients still
trust the leaked key until they have applied that update, so this is the most time-critical
procedure. Generate a new backup key, and ship it in the next image.

**Compromised upstream** (base image, a packaged project, COPR, a Flathub app). Stop the nightly
publish, pin the last known-good digest or version, rebuild, and publish an advisory that tells
affected users to roll back (`rpm-ostree rollback`) and which credentials to rotate.

**Broken update.** Point `latest` and `44` back at the last good digest, then fix forward.

## 8. Exceptions

Accepted deviations from this policy. Each has a reason, a mitigation and a review date. Gaps that
are planned to be fixed are in the audit, not here.

| Exception | Requirement | Reason | Mitigation | Review |
| --- | --- | --- | --- | --- |
| `keyd` runs as root and reads every keyboard | SH-4 | Space as Ctrl needs a system-wide input remapper | Root-owned config; its socket's group (`keyd`) has no members; systemd sandboxing to add | 2027-04 |
| `tailscaled` runs as root | SH-4 | It is a VPN | Idle until `tailscale up`; NW-4 applies | 2027-04 |
| The NVIDIA module is signed by Universal Blue's key, not Fedora's | BT-2 | Fedora doesn't sign third-party modules | Key enrolled as a MOK during install; module built by Universal Blue from source. The MOK makes the boot chain trust anything Universal Blue signs, which ArcOS already trusts as its base | 2027-04 |
| Compilers and `-devel` libraries in the image | Principle 5 | ArcOS is a developer OS | They are not an attack surface by themselves | — |

## 9. Reporting a vulnerability

Report vulnerabilities in ArcOS privately through GitHub's private vulnerability reporting on the
`arcaneon/arcos` repository (Security → Report a vulnerability). Please don't open a public issue.

You'll get a reply within 3 days. We'll agree on a disclosure date, normally when the fix is
published and at most 90 days after the report, and credit you in the advisory unless you prefer
not to be named.

Vulnerabilities in upstream projects (Fedora, Universal Blue, Hyprland, Flathub apps) belong with
those projects. If one affects ArcOS's defaults in particular, please tell us as well.
