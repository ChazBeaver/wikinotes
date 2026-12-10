# PipeWire update leaves a Bluetooth speaker silent

## Symptom

On an Arch-based system (Omarchy), a paired Bluetooth speaker connects and
plays its own chime, `pactl` shows it as the default sink, and playback
reports success, but no sound comes out. A phone plays on the same speaker
fine. Headset mode (HSP/HFP) gives faint sound; every A2DP mode is silent.

## Cause found (December 10, 2026)

The system update of December 7, 2026 moved PipeWire 1.6.9 → 1.6.12,
WirePlumber 0.5.18 → 0.5.19, and spandsp 0.0.6 → 3.1.1. Rolling those back
fixed it at once.

Ruled out first: reconnecting, re-pairing, restarting `bluetooth`, speaker
volume, 44.1 kHz instead of 48 kHz, one-way `a2dp-sink` instead of
`a2dp-duplex`, and the codec (the speaker only offered SBC). A `btmon`
capture showed A2DP packets leaving the computer and being acknowledged by
the speaker.

Known good set:

| Package | Version |
| --- | --- |
| pipewire, libpipewire, pipewire-audio, pipewire-alsa, pipewire-pulse, pipewire-jack, gst-plugin-pipewire, alsa-card-profiles | `1:1.6.9-1` |
| wireplumber, libwireplumber | `0.5.18-1` |
| spandsp | `0.0.6-7` |

## Check

```bash
# Did PipeWire change since the sound last worked?
grep -E 'upgraded (lib)?(pipewire|wireplumber|spandsp)' /var/log/pacman.log | tail
# Play a test sound to the first Bluetooth sink ("front left", "front right").
s=$(pactl list sinks short | awk '/bluez_output/{print $2; exit}')
for c in left right; do paplay -d "$s" /usr/share/sounds/freedesktop/stereo/audio-channel-front-$c.oga; done
```

## Roll back

Run as your user; it asks for sudo once. Each package comes from the pacman
cache, or from the Arch Linux Archive when the cache no longer has it. All
PipeWire packages must move together. Change the three versions at the top
to roll back to a different known good set.

```bash
#!/usr/bin/env bash
# Roll PipeWire back to a known good set for Bluetooth audio.
set -euo pipefail
PW=1:1.6.9-1 WP=0.5.18-1 SPANDSP=0.0.6-7
cache=/var/cache/pacman/pkg archive=https://archive.archlinux.org/packages
pkgs=()
add() { # name version
  local file="$1-$2-x86_64.pkg.tar.zst"
  if [ -f "$cache/$file" ]; then pkgs+=("$cache/$file")
  else pkgs+=("$archive/${1:0:1}/$1/${file/:/%3A}"); fi
}
for p in alsa-card-profiles gst-plugin-pipewire libpipewire pipewire \
  pipewire-alsa pipewire-audio pipewire-jack pipewire-pulse; do add "$p" "$PW"; done
add libwireplumber "$WP"; add wireplumber "$WP"; add spandsp "$SPANDSP"
sudo pacman -U --needed "${pkgs[@]}"
systemctl --user restart pipewire pipewire-pulse wireplumber
pacman -Q pipewire wireplumber spandsp
```

If pacman asks to skip packages with unresolvable dependencies, answer `N`:
something the old set depends on was upgraded too and must be added to the
list (that is how spandsp was found).

Nothing is pinned. The next system update reinstalls the current versions,
which also undoes the rollback; run the Check section again afterward.

## Message for an agent

> My Bluetooth speaker connects but plays no sound from this computer, though
> my phone plays on it. Read the runbook `pipewire-bluetooth-troubleshooting.md`
> under `docs/runbooks/` in `$WIKINOTES_DIR`. Run its Check section to confirm
> the symptom and see whether PipeWire changed since the sound last worked.
> If it did, adapt the Roll back script to the version that last worked and
> give it to me to run with sudo; never run pacman yourself. If it did not,
> continue from the runbook's "Ruled out" list instead of repeating it.
> Afterward, update the runbook with what you found, following the runbook
> rules in the wikinotes `AGENTS.md`.
