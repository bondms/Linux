#!/bin/bash

set -eux
set -o pipefail

HERE="$(readlink --canonicalize-existing "$(dirname "${BASH_SOURCE[0]}")")"
[[ -d "${HERE}" ]] || exit 1

[[ -d "/home/pi" ]] || exit 1
[[ -f /etc/debian_version ]] || exit 1

[[ -d "${HERE}/Desktop" ]] || exit 1
if [[ -d "${HOME}/Desktop" && ! -h "${HOME}/Desktop" ]]
then
    rmdir --verbose "${HOME}/Desktop" || exit 1
fi
[[ -h "${HOME}/Desktop" ]] ||
    ln --symbolic --verbose -- "${HERE}/Desktop" "${HOME}/." || exit 1
[[ -h "${HOME}/Desktop/R.Varna recorded.mp3" ]] ||
    ln --symbolic --verbose -- "${HOME}/Recordings/radio-varna.mp3" "${HOME}/Desktop/R.Varna recorded.mp3" || exit 1

sudo apt update || exit 1
sudo apt full-upgrade || exit 1

# Install vim early so that it's easier make fixes if anything fails later.
which vim || sudo apt install --assume-yes vim || exit 1

# sudo apt install --assume-yes at || exit 1
which feh || sudo apt install --assume-yes feh || exit 1
which rclone || sudo apt install --assume-yes rclone || exit 1
which rpi-eeprom-update || sudo apt install --assume-yes rpi-eeprom || exit 1
which sox || sudo apt install --assume-yes sox libsox-fmt-all || exit 1
which xscreensaver || sudo apt install --assume-yes xscreensaver || exit 1

# Playing DVDs.
which mpv || sudo apt install --assume-yes libdvd-pkg libavcodec-extra mpv || exit 1

# Playing Blu-Ray.
which bd_info || sudo apt-get install --assume-yes libbluray-bdj libbluray-bin || exit 1
[[ -d /usr/lib/jvm/java-21-openjdk-arm64 ]] || sudo apt install --assume-yes openjdk-21-jre || exit 1
which vlc || sudo apt install --assume-yes vlc || exit 1

# rgain dependencies.
which mutagen-inspect || sudo apt install --assume-yes gstreamer1.0-python3-plugin-loader python3-mutagen || exit 1

# Configure packages.
sudo rpi-eeprom-update || exit 1
sudo dpkg-reconfigure libdvd-pkg || exit 1

# Clean up.
sudo apt autoremove || exit 1
sudo apt-get autoclean || exit 1

[[ -h "${HOME}/.bash_aliases" ]] ||
    ln --symbolic --verbose -- "${HERE}/Shell/.bash_aliases" "${HOME}/." || exit 1
[[ -h "${HOME}/.bash_aliases_local" ]] ||
    ln --symbolic --verbose -- "${HERE}/Shell/.bash_aliases_local" "${HOME}/." || exit 1

[[ -h "${HOME}/RamDisk" ]] ||
    ln --symbolic --verbose -- "/dev/shm/${USER}" "${HOME}/RamDisk" || exit 1

[[ -d "${HERE}/../../rgain3" ]] ||
    git clone --depth 1 --branch 1.0.0 --verbose -- https://github.com/chaudum/rgain3.git "${HERE}/../../rgain3" || exit 1
[[ -h "${HERE}/../../rgain3/scripts/rgain3" ]] ||
    ln --symbolic --verbose -- "../rgain3" "${HERE}/../../rgain3/scripts/." || exit 1

mkdir --verbose --parents -- "${HOME}/Recordings" || exit 1

[[ -e "${HOME}/podcast-sync-secrets.sh" ]] ||
    gpg --decrypt --output "${HOME}/podcast-sync-secrets.sh" -- "${HERE}/../Scripts/podcast-sync-secrets.sh.gpg" || exit 1

crontab - << EOF || exit 1
# Record Radio Varna from 10:20 to 13:00 (2h40m) on Sundays.
# Log both stdout and stderr, and retry on failure.
20 10 * * sun sox --show-progress --clobber --type mp3 http://broadcast.masters.bg:8000/live "${HOME}/Recordings/radio-varna.mp3" trim 0 2:40:00 > "${HOME}/RamDisk/radio-varna.log" 2>&1 || sox --show-progress --clobber --type mp3 http://broadcast.masters.bg:8000/live "${HOME}/Recordings/radio-varna.mp3" trim 0 2:40:00 >> "${HOME}/RamDisk/radio-varna.log" 2>&1

# Synchronise podcasts at 8:00 am every Wednesday, and again on Thursday in case of error or late publishing.
# Log both stdout and stderr.
# 0 8 * * 3,4 "${HOME}/Linux/Scripts/podcast-sync.sh" > "${HOME}/RamDisk/podcast-sync.log" 2>&1
EOF

# Fix Roberts Beacon 320 Bluetooth speaker connection.
# if [[ ! -h /etc/udev/rules.d/99-beacon310.rules ]]
# then
#     sudo ln --symbolic --verbose -- "${HERE}/../Sound/99-beacon310.rules" /etc/udev/rules.d/. || exit 1
#     sudo udevadm control --reload-rules || exit 1
# fi
if [[ ! -h "${HOME}/.config/systemd/user/beacon310-connect.service" ]]
then
    mkdir --parents --verbose "${HOME}/.config/systemd/user/" || exit 1
    sudo ln --symbolic --verbose -- "${HERE}/Sound/beacon310-connect.service" "${HOME}/.config/systemd/user/." || exit 1
    systemctl --user daemon-reload || exit 1
fi
if [[ ! -h "${HOME}/.config/systemd/user/beacon310-connect.timer" ]]
then
    mkdir --parents --verbose "${HOME}/.config/systemd/user/" || exit 1
    sudo ln --symbolic --verbose -- "${HERE}/Sound/beacon310-connect.timer" "${HOME}/.config/systemd/user/." || exit 1
    systemctl --user daemon-reload || exit 1
    systemctl --user enable --now beacon310-connect.timer || exit 1
fi

echo "*** SUCCESS ***"
