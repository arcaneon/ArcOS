# Data disk on the PC: bulk home folders on the 4 TB HDD

One-off setup for the main PC after installing ArcOS on the M2. The HDD becomes one encrypted
ext4 filesystem at `/var/mnt/data`, unlocked at boot by a keyfile stored on the (encrypted) M2.
The home folders use short names (`docs`, `pics`, `vids`, `music`, `downloads`; step 0) and
are bind-mounted from it, so every app, Flatpaks included, sees ordinary `~/pics` etc. Everything else in the home
folder (`~/.local/share`, `~/.cache`, `~/.config`, code, toolchains) stays on the M2.

`/etc` and `/var` survive image updates and rollbacks, so this is done once. The HDD mounts are
`nofail`: a missing or dead HDD doesn't block booting; the folders are then just empty.

Run as your user, in a terminal on the PC, right after the first login (the folders must still
be empty).

## 0. Short folder names

ArcOS creates `~/Documents`, `~/Pictures` and so on at the first login, and bookmarks them in
Files. Point the XDG folders at the short names instead (`$HOME/` means "none": Desktop,
Templates and Public aren't created):

```bash
cat > ~/.config/user-dirs.dirs <<'EOF'
# Written by hand; xdg-user-dirs-update keeps existing entries.
XDG_DOCUMENTS_DIR="$HOME/docs"
XDG_PICTURES_DIR="$HOME/pics"
XDG_VIDEOS_DIR="$HOME/vids"
XDG_MUSIC_DIR="$HOME/music"
XDG_DOWNLOAD_DIR="$HOME/downloads"
XDG_DESKTOP_DIR="$HOME/"
XDG_TEMPLATES_DIR="$HOME/"
XDG_PUBLICSHARE_DIR="$HOME/"
XDG_PROJECTS_DIR="$HOME/code"
EOF

# Caelestia (screenshots, recordings, wallpapers) reads only these environment variables.
mkdir -p ~/.config/environment.d
cat > ~/.config/environment.d/90-user-dirs.conf <<'EOF'
XDG_PICTURES_DIR=${HOME}/pics
XDG_VIDEOS_DIR=${HOME}/vids
EOF

# Swap the default folders for the short ones (rmdir only removes empty folders).
rmdir ~/Desktop ~/Documents ~/Downloads ~/Music ~/Pictures ~/Projects ~/Public ~/Templates \
    ~/Videos 2>/dev/null
mkdir -p ~/docs ~/pics ~/vids ~/music ~/downloads ~/code

# Files' sidebar bookmarks still point at the default folders. Without the file, the next login
# bookmarks the short ones.
rm -f ~/.config/gtk-3.0/bookmarks
```

Log out and back in (`Super+Shift+E`, then log in at the text prompt) so the session picks up
the variables.

## 1. Identify the HDD

**Everything on the disk you pick is erased.** Use its `/dev/disk/by-id/` name, which doesn't
change between boots like `/dev/sda` can.

```bash
lsblk -d -o NAME,SIZE,ROTA,MODEL,SERIAL     # the HDD: ~3.6T, ROTA=1
ls -l /dev/disk/by-id/ | grep -v -- -part   # find the matching ata-... name
DISK=/dev/disk/by-id/ata-REPLACE_WITH_MODEL_AND_SERIAL
```

## 2. Keyfile, encryption, filesystem

```bash
# Random key on the encrypted M2; systemd also looks here by default.
sudo install -d -m 0700 /etc/cryptsetup-keys.d
sudo dd if=/dev/urandom of=/etc/cryptsetup-keys.d/data.key bs=4096 count=1 status=none
sudo chmod 0400 /etc/cryptsetup-keys.d/data.key

# One GPT partition of type "Linux LUKS", encrypted with the keyfile.
sudo wipefs --all "$DISK"
printf 'label: gpt\n,,CA7D7CCB-63ED-4C53-861C-1742536059CC\n' | sudo sfdisk --quiet "$DISK"
sudo udevadm settle
sudo cryptsetup luksFormat --type luks2 --batch-mode \
    --key-file /etc/cryptsetup-keys.d/data.key "$DISK-part1"

# Recovery passphrase in a second key slot: without it, losing the M2 (and with it the
# keyfile) means losing the HDD's data. Store it in your password manager.
sudo cryptsetup luksAddKey --key-file /etc/cryptsetup-keys.d/data.key "$DISK-part1"

sudo cryptsetup open --key-file /etc/cryptsetup-keys.d/data.key "$DISK-part1" data
sudo mkfs.ext4 -q -L arcos-data /dev/mapper/data
```

## 3. Unlock and mount at boot

```bash
echo "data UUID=$(sudo cryptsetup luksUUID "$DISK-part1") /etc/cryptsetup-keys.d/data.key luks,nofail" |
    sudo tee -a /etc/crypttab
sudo mkdir -p /var/mnt/data
echo "/dev/mapper/data /var/mnt/data ext4 defaults,nofail,x-systemd.device-timeout=30s 0 2" |
    sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo mount /var/mnt/data

# SELinux: label the per-user folders on the data disk like home content. Rules must use
# /mnt (the policy's alias rule rewrites /var/mnt to /mnt), and an equivalence rule
# (`-e /home /mnt/data`) doesn't work: only one rewrite is applied per lookup.
sudo semanage fcontext -a -t user_home_dir_t '/mnt/data/[^/]+'
sudo semanage fcontext -a -t user_home_t '/mnt/data/[^/]+/.+'
sudo restorecon -R /var/mnt/data
```

## 4. Bind the folders into the home folder

```bash
for dir in docs downloads music pics vids; do
    mkdir -p ~/"$dir"
    [ -z "$(ls -A ~/"$dir")" ] || { echo "~/$dir is not empty; move its contents away first"; break; }
    sudo install -d -o "$USER" -g "$USER" -m 0700 /var/mnt/data/"$USER"
    sudo install -d -o "$USER" -g "$USER" -m 0755 /var/mnt/data/"$USER"/"$dir"
    echo "/var/mnt/data/$USER/$dir /var/home/$USER/$dir none bind,nofail,x-systemd.requires-mounts-for=/var/mnt/data 0 0" |
        sudo tee -a /etc/fstab
done
sudo restorecon -R /var/mnt/data
sudo systemctl daemon-reload
sudo mount -a
```

## 5. Check

```bash
findmnt -t ext4 -o TARGET,SOURCE      # /var/mnt/data and the five folders
df -h ~/pics ~/.cache                 # pics on /dev/mapper/data, .cache on the M2
ls -Zd ~/pics                         # ...:user_home_t:...
```

Then reboot once: the M2 passphrase is the only prompt, and the folders are mounted again.

## Undo

Remove the `data` line from `/etc/crypttab` and the `/var/mnt/data` lines from `/etc/fstab`,
then reboot. The data stays on the HDD (unlock it with the recovery passphrase or the keyfile).
