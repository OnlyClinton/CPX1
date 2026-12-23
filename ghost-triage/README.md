# CPX / GHOST Ubuntu Triage

Read-only first-pass inventory for an Ubuntu device. It does not install packages, require root, change boot settings, modify disks, start remote access, or upload device information.

## Run from Ubuntu

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/OnlyClinton/CPX1/feature/ghost-readonly-triage-bootstrap/ghost-triage/triage.sh)
```

The report is saved in the user's home directory as `GHOST-TRIAGE-YYYYMMDD-HHMMSS.txt` and opened automatically when a desktop opener is available.

This is a diagnostic collector only. It does not install GHOST OS or provide remote access. Remote enrollment must be a separate, authenticated, user-approved step.
