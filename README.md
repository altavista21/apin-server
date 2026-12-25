# apin-server

An Ubuntu Server-inspired command-line operating-system simulator. Explore a
virtual filesystem, install simulated packages, and manage simulated services
from a familiar shell prompt.

## Run

Requires Python 3.10 or newer; no third-party runtime dependencies are needed.

```bash
python3 apin_server.py
```

Or install the command locally:

```bash
python3 -m pip install .
apin-server
```

Use `--state-file PATH` to store the simulated machine somewhere specific.
Without that option, state is saved in `~/.apin-server/state.json` and survives
between launches.

## Commands

Type `help` inside the shell for the full list. Examples:

```text
ls -la
mkdir -p /home/ubuntu/sites/demo
cd /home/ubuntu/sites/demo
touch index.html
sudo apt update
sudo apt install nginx
systemctl status nginx
```

## Safety and scope

This is a simulator, not a Linux distribution or container. Its filesystem,
packages, services, network, and system information are simulated. It does not
execute host shell commands or modify host system files; only its JSON state
file is written on the host. Commands outside the implemented set report
`command not found`.

## Tests

```bash
python3 -m unittest discover -s tests -v
```
