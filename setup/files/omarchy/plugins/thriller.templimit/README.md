# CPU temperature limit (thriller.templimit)

Hardware CPU temperature cap for Intel CPUs, the Linux equivalent of
ThrottleStop's **PROCHOT Offset**. It writes MSR `0x1A2` (bits 30:24), so the
CPU itself starts throttling `target` degrees below TjMax.

## Bar widget

- Icon + `≤75°` bright = cap active, `75°` dimmed = cap off.
- **Left click**: toggle the cap.
- **Right click**: cycle the target 65 → 70 → 75 → 80 → 85 → 90 °C.

## Command line

```bash
sudo cpu-temp-limit on            # enable at the saved target (default 75)
sudo cpu-temp-limit on 80         # enable at 80 °C
sudo cpu-temp-limit off           # restore the firmware offset
sudo cpu-temp-limit set-target 75 # remember a target without enabling
sudo cpu-temp-limit cycle
sudo cpu-temp-limit status
```

## Uninstall

```bash
sudo install-cpu-temp-limit.sh --uninstall   # or:
sudo systemctl disable --now cpu-temp-limit
sudo rm -f /usr/local/bin/cpu-temp-limit \
           /etc/systemd/system/cpu-temp-limit.service \
           /usr/lib/systemd/system-sleep/cpu-temp-limit \
           /etc/sudoers.d/cpu-temp-limit \
           /etc/modules-load.d/msr.conf
sudo rm -rf /var/lib/cpu-temp-limit /run/cpu-temp-limit
sudo systemctl daemon-reload
```

Then delete this directory and its `thriller.templimit` entry in
`~/.config/omarchy/shell.json`.
