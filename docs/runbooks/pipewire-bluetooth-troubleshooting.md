# Bluetooth speaker silent after the laptop wakes from sleep

## Symptom

On an Arch-based system (Omarchy), a paired Bluetooth speaker connects and
plays its own chime, `pactl` shows it as the default sink, and playback
reports success (Spotify shows "Playing"), but no sound comes out. A phone
plays on the same speaker fine. Headset mode (HSP/HFP) gives faint sound;
every A2DP mode is silent.

## Cause found (December 10, 2026)

It starts after the laptop suspends and resumes: the PipeWire daemon is left
in a state where A2DP output to the speaker is silent. Restarting PipeWire,
its PulseAudio server, and WirePlumber together fixes it at once.

First suspected and ruled out: reconnecting or re-pairing the speaker,
restarting `bluetooth`, restarting WirePlumber alone, speaker volume,
44.1 kHz instead of 48 kHz, one-way `a2dp-sink` instead of `a2dp-duplex`,
the codec (the speaker only offered SBC), and the PipeWire 1.6.12 update (a
rollback to 1.6.9 only seemed to help because it restarted the services; the
speaker went silent again on 1.6.9 after the next sleep). A `btmon` capture
showed A2DP packets leaving the computer and being acknowledged by the
speaker.

## Check

```bash
# Play a test sound to the first Bluetooth sink ("front left", "front right").
s=$(pactl list sinks short | awk '/bluez_output/{print $2; exit}')
for c in left right; do paplay -d "$s" /usr/share/sounds/freedesktop/stereo/audio-channel-front-$c.oga; done
# Did the laptop sleep since the sound last worked?
journalctl -b --no-pager | grep "returned from sleep" | tail -3
```

## Fix

```bash
systemctl --user restart pipewire pipewire-pulse wireplumber
```

No sudo is needed. Apps that were playing (Spotify, browsers) lose their
audio connection; quit and reopen them.

hyprdots installs a sleep hook that runs this restart after every resume
(`config/system-sleep/` in that repository), so the manual fix should only be
needed on a machine without it.

## Message for an agent

> My Bluetooth speaker connects but plays no sound from this computer, though
> my phone plays on it. Read the runbook `pipewire-bluetooth-troubleshooting.md`
> under `docs/runbooks/` in `$WIKINOTES_DIR`. Run its Check section to confirm
> the symptom, then apply its Fix and play the test sound again. If the
> laptop has not slept or the fix does not help, continue from the runbook's
> "ruled out" list instead of repeating it, and check whether the hyprdots
> sleep hook is installed with `bash doctor/system-sleep.sh` in
> `$HYPR_DOTS_DIR`. Give me any sudo step to run rather than running it.
> Afterward, update the runbook with what you found, following the runbook
> rules in the wikinotes `AGENTS.md`.
