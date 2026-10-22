# Secure Boot on ArcOS

What ArcOS needs so that every install runs with UEFI Secure Boot on (SECURITY.md BT-2, audit
finding A-03), and what it unlocks later: TPM unlock that is safe (BT-3, A-06) and a sealed boot
chain (BT-7, A-21). Facts are as of 2026-10-22, from the image and the main PC.

## How the chain works today

| Stage | Signed by | Trusted because |
| --- | --- | --- |
| shim (`shim-x64` 16.1) | Microsoft UEFI CA 2011, and the 2023 CA | The firmware's db holds Microsoft's third-party CA |
| GRUB (`grub2-efi-x64` 2.12) | Fedora Secure Boot CA | shim has Fedora's CA built in |
| Kernel (Fedora 7.2, rebuilt by uBlue) | Fedora, plus uBlue's "ublue kernel" and "ublue akmods" keys | Fedora's signature, through shim |
| In-tree modules | Fedora kernel signing key | Built into the kernel |
| NVIDIA modules (`arcos-nvidia` only) | uBlue's "ublue kernel" key | Only if that key is enrolled as a MOK (machine owner key) |

So:

- **`arcos` needs nothing extra.** Every module in it is Fedora-signed, and the kernel carries
  Fedora's signature.
- **`arcos-nvidia` needs one MOK.** It is uBlue's certificate,
  `/etc/pki/akmods/certs/akmods-ublue.der`: CN "ublue kernel", valid until 2124, SHA-256
  `4E:5C:68:47:4C:B1:33:FD:89:84:D9:59:97:62:CE:CE:91:00:C3:E6:CD:8A:97:09:AE:AA:BD:85:DD:9E:70:D1`.
  Without it, the kernel refuses the five NVIDIA modules and the machine has no GPU driver.
- **With Secure Boot on, Fedora's kernel enters lockdown (integrity mode).** Root can then no
  longer load unsigned modules, write kernel memory, kexec unsigned kernels, write MSRs, or
  hibernate.

## Requirements

**SB-1. Every boot component is signed by a key the chain trusts.** No unsigned module ever ships
in the image. *How:* a build-time check in `system.sh` that walks `/usr/lib/modules` and fails on
any module whose signer isn't "Fedora kernel signing key" or "ublue kernel". This catches a
future package that drops in an unsigned module before it reaches anyone. *Status:* enforced by
`build_files/system.sh`; all 4,855 modules of the current `arcos-nvidia` image pass.

**SB-2. The installer enrolls the NVIDIA key.** On `arcos-nvidia`, the kickstart's `%post`
queues the certificate with `mokutil --import` and a fixed one-time password. At the first
boot, shim shows MokManager: *Enroll MOK → Continue → Yes*, then the password. That is the
policy's single allowed confirmation. It has to work whether Secure Boot is on or off at install
time, so the driver keeps working if the user turns it on later (verify that shim processes the
request with Secure Boot off). The installer's last screen and the docs say what to expect.
*Status:* in the kickstart (`disk_config/iso.toml`), with the password `universalblue`. Not yet
tried in an install; the final screen's text is still to do.

**SB-3. Existing installs get the same in one command.** `ujust enable-secure-boot` queues the key
if the machine has the NVIDIA modules and it isn't enrolled or queued yet, explains the MokManager
screen and the firmware setting, and reports when everything is in place. The security status
(VS-1) will report "Secure Boot off" and "NVIDIA key not enrolled" with that command as the fix.
*Status:* the recipe is done; the status check comes with VS-1.

**SB-4. The firmware setup is documented, not assumed.** The requirements are generic:

- Secure Boot is on, with the factory keys (often called "Windows UEFI mode", or "standard").
- Microsoft's third-party UEFI CA is allowed. Some vendors switch it off by default, and then
  shim can't boot.
- CSM (legacy boot) is off.

ArcOS documents these steps, plus how to back out, and never advises leaving Secure Boot off.
*Status:* in this document and in `ujust enable-secure-boot`'s output.

**SB-5. The trust lists stay current.** fwupd fetches its metadata on a timer (`fwupd-refresh.timer`,
A-19) and offers these firmware updates:

- the KEK and db updates that add Microsoft's 2023 CAs, which shims signed only with the 2023 CA
  will need;
- dbx updates, which revoke bootloaders known to be exploitable.

Updating the bootloader comes first. `bootloader-update.service` keeps shim and GRUB current,
and fwupd refuses a dbx update that would revoke the installed shim. Each db or dbx update changes
PCR 7, so a TPM-sealed disk key falls back to the passphrase once, and the notification says so.
*Status:* `fwupd-refresh.timer` is enabled; a notification for available firmware updates comes
with A-19.

**SB-6. Defaults don't depend on what lockdown forbids.**

- **Hibernation:** wanted on laptops, but blocked by lockdown today; see
  [Hibernation and Secure Boot](#hibernation-and-secure-boot). Until it works, defaults must not
  rely on it: Caelestia's default idle actions end in `suspendThenHibernate`, which fails under
  lockdown. Desktops that also serve, like the main PC, neither hibernate nor suspend on idle.
- **Out-of-tree modules:** ones that people commonly add (v4l2loopback for virtual cameras, Xbox
  controller drivers, VirtualBox) come pre-signed, from uBlue's akmods images or built and signed
  in ArcOS's CI. They aren't built on the machine.
- **The escape hatch:** for a module ArcOS doesn't ship, the docs explain how to create and
  enroll a personal MOK and sign the module with it.
- **Undervolting tools that write MSRs** stop working. Note it.

*Status:* hibernation waits for the kernel (below); pre-signed modules and the idle defaults (A-09)
are still to decide.

**SB-7. Secure Boot is tested before release.** A VM boots the image with OVMF's Secure Boot
firmware and Microsoft's keys enrolled, and checks `mokutil --sb-state`,
`/sys/kernel/security/lockdown` and that no module was refused. A test MOK can be written into
the VM's UEFI variables beforehand (for example with `virt-fw-vars`), so the MokManager step can
be skipped. The NVIDIA modules themselves can only be tested on hardware. *Status:* the tools are in
the image (QEMU, OVMF with its `.secboot.fd` pair, swtpm, bcvk), and `scripts/run-vm.sh` uses Fedora's
OVMF; the Secure Boot mode itself is still to add.

**SB-8. The enrollment is designed for a second ArcOS key.** A sealed boot chain (BT-7) means
ArcOS signs its own unified kernel images, with a key users enroll the same way as SB-2. A TPM
policy over a signed PCR 11 then makes TPM unlock sound (A-06). Keep the enrollment generic (a
list of certificates), so adding ArcOS's key later is a one-line change. *Status:* later.

## Hibernation and Secure Boot

ArcOS wants hibernation on laptops. A laptop that runs out of battery while suspended loses
everything open. Hibernation also helps security: in suspend, the disk key stays in RAM, so a
stolen sleeping laptop is only as safe as its lock screen. A hibernated laptop has written its
memory to the encrypted disk and powered off, so the thief faces the disk passphrase, as with a
laptop that's off.

**Why it doesn't work with Secure Boot.** Lockdown, which Fedora's kernel enables automatically
under Secure Boot, disables hibernation. The kernel can't verify the image it resumes from, so root
could write a modified image to swap and resume into a kernel with lockdown switched off. That would
undo exactly what Secure Boot protects. This affects every distribution that uses lockdown, not just
ArcOS.

**State of a fix.** On 2026-10-08, Matthew Garrett (NVIDIA) posted an RFC that signs the
hibernation image with a TPM-backed key, so the kernel can detect tampering and allow hibernation
under lockdown ([patches](https://lore.kernel.org/linux-pm/20261008132532.1155166-1-matthewg@nvidia.com/),
[report](https://www.phoronix.com/news/Linux-Hibernation-With-Lockdown)). His 2021 series with
the same goal was never merged. It reaches ArcOS only once it is in mainline and Fedora's kernel.

**Ways around it, and why ArcOS doesn't take them.** Each of them gives up Secure Boot's
protection for the whole machine:

- turning Secure Boot off;
- `mokutil --disable-validation`, which keeps Secure Boot nominally on while shim stops checking;
- a kernel built without lockdown;
- the patched kernels from community guides.

**Decision (2026-10-22): hibernation is out of scope until the kernel supports it under lockdown.**
Secure Boot stays on everywhere (BT-2), and laptops suspend. The suspend has to be safe: the
lock screen must win the race with suspend (A-09), because it is the one control between a thief
and a suspended laptop. Desktops lose nothing: the main PC, a desktop that also serves, neither
hibernates nor suspends on idle.

ArcOS follows the upstream patches (audit roadmap, phase 3). Once Fedora's kernel can hibernate
under lockdown, hibernation becomes the laptop default, and needs:

- swap on the encrypted disk (a swap file on the LUKS root, sized for RAM, next to zram);
- resume through systemd's `HibernateLocation` EFI variable, so no `resume=` kernel argument needs
  managing on ostree;
- laptop idle defaults of suspend, then hibernate (`suspend-then-hibernate`).

## The main PC

**State on 2026-10-22:**

- **Firmware:** ASUS board, Secure Boot off.
- **db** (what the firmware trusts): Microsoft UEFI CA 2011, Windows Production PCA 2011,
  Canonical's CA and ASUS's own keys. Microsoft's 2023 CA is missing, so fwupd rates the db as
  "Invalid".
- **KEK:** Microsoft 2011.
- **dbx** (revocations): version 20230501, which misses everything revoked since, including the
  June 2026 shim revocations.
- **Boot software:** shim 16.1-7, GRUB 2.12-66.
- **MOK list:** only Fedora's CA; the uBlue key isn't enrolled.
- **TPM:** 2.0, with no LUKS token.
- **fwupd security level:** HSI:1.

**Turning Secure Boot on:**

1. Run `ujust enable-secure-boot` and reboot. In MokManager, choose *Enroll MOK → Continue →
   Yes*, type `universalblue`, then *Reboot*.
2. In the firmware setup (ASUS: *Boot → Secure Boot*), set *OS Type* to *Windows UEFI mode*,
   keep or install the default keys, and save.
3. Boot as usual; the disk passphrase is unchanged. Check:

   ```bash
   mokutil --sb-state
   cat /sys/kernel/security/lockdown
   nvidia-smi
   ```

   Expected: `SecureBoot enabled`, `[integrity]`, and the GPU listed.
4. Once that works, update the trust lists: `fwupdmgr refresh`, then `fwupdmgr update` (the
   2023 KEK and db, and the dbx).

If the desktop comes up without the NVIDIA driver, the key wasn't enrolled. Repeat step 1. Turning
Secure Boot off in the firmware brings the old state back.

## Open decisions

1. **Which out-of-tree modules ArcOS ships pre-signed (SB-6),** if any, beyond NVIDIA.
2. **Whether to create ArcOS's own MOK key now (SB-8),** or when sealed images become an option.
