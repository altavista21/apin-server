#!/usr/bin/env python3
"""A small, safe Ubuntu-style server shell backed by simulated state."""

from __future__ import annotations

import argparse
import json
import os
import posixpath
import shlex
import sys
from datetime import datetime, timezone
from pathlib import Path


AVAILABLE_PACKAGES = {
    "curl": "Transfer data from or to a server",
    "git": "Distributed version control system",
    "nginx": "Web server and reverse proxy",
    "python3": "Python programming language",
    "vim": "Vi IMproved text editor",
}
DEFAULT_SERVICES = {
    "cron.service": True,
    "nginx.service": False,
    "ssh.service": True,
    "systemd-resolved.service": True,
    "ufw.service": False,
}

HELP = """\
Ubuntu Server simulator commands:
  help, man COMMAND       Show help
  pwd, ls [-la] [PATH]    Browse the simulated filesystem
  cd [PATH], mkdir [-p] PATH, touch PATH
  cat PATH, echo TEXT, rm [-r] PATH
  whoami, hostname, hostnamectl, uname [-a], date
  ip addr|route, ping HOST, ps, free, df, uptime
  apt update|install|remove|list|search [PACKAGE]
  systemctl status|start|stop|restart|enable|disable|list-units [UNIT]
  clear, exit

Everything runs in a simulated machine. Commands never execute on your host OS.
Use quotes to pass arguments containing spaces. State persists between launches.
"""


def default_state() -> dict:
    return {
        "hostname": "apin-server",
        "dirs": [
            "/",
            "/bin",
            "/dev",
            "/etc",
            "/etc/apt",
            "/home",
            "/home/ubuntu",
            "/home/ubuntu/.config",
            "/media",
            "/mnt",
            "/opt",
            "/proc",
            "/root",
            "/run",
            "/srv",
            "/tmp",
            "/usr",
            "/usr/bin",
            "/var",
            "/var/cache",
            "/var/log",
            "/var/www",
        ],
        "files": {
            "/etc/hostname": "apin-server\n",
            "/etc/os-release": (
                'NAME="Ubuntu"\nVERSION="24.04 LTS (Noble Numbat)"\n'
                'ID=ubuntu\nPRETTY_NAME="Ubuntu 24.04 LTS"\n'
            ),
            "/home/ubuntu/README": "Welcome to your simulated Ubuntu Server.\n",
            "/var/log/syslog": "System ready.\n",
        },
        "packages": ["base-files", "bash", "coreutils", "openssh-server"],
        "services": DEFAULT_SERVICES.copy(),
        "enabled_services": ["ssh.service", "systemd-resolved.service"],
    }


class VirtualOS:
    def __init__(self, state_file: Path):
        self.state_file = state_file
        self.cwd = "/home/ubuntu"
        self.user = "ubuntu"
        self.started_at = datetime.now(timezone.utc)
        self.state = self._load_state()

    def _load_state(self) -> dict:
        try:
            state = json.loads(self.state_file.read_text(encoding="utf-8"))
            initial = default_state()
            for key in initial:
                if key not in state:
                    state[key] = initial[key]
            return state
        except FileNotFoundError:
            return default_state()
        except (json.JSONDecodeError, OSError) as exc:
            raise RuntimeError(f"Cannot read state file {self.state_file}: {exc}") from exc

    def save(self) -> None:
        try:
            self.state_file.parent.mkdir(parents=True, exist_ok=True)
            temporary = self.state_file.with_suffix(self.state_file.suffix + ".tmp")
            temporary.write_text(json.dumps(self.state, indent=2) + "\n", encoding="utf-8")
            os.replace(temporary, self.state_file)
        except OSError as exc:
            raise RuntimeError(f"Cannot save state file {self.state_file}: {exc}") from exc

    def path(self, value: str = ".") -> str:
        if value == "~":
            value = "/home/ubuntu"
        elif value.startswith("~/"):
            value = "/home/ubuntu/" + value[2:]
        elif not value.startswith("/"):
            value = posixpath.join(self.cwd, value)
        return "/" + posixpath.normpath(value).lstrip("/")

    @staticmethod
    def _error(message: str) -> str:
        return f"apin-server: {message}"

    def _is_dir(self, path: str) -> bool:
        return path in self.state["dirs"]

    def _is_file(self, path: str) -> bool:
        return path in self.state["files"]

    def _mkdir(self, path: str, parents: bool = False) -> str | None:
        if self._is_dir(path) or self._is_file(path):
            if parents and self._is_dir(path):
                return None
            return self._error(f"cannot create directory '{path}': File exists")
        parent = posixpath.dirname(path) or "/"
        if not self._is_dir(parent):
            if not parents:
                return self._error(f"cannot create directory '{path}': No such file or directory")
            missing = []
            current = path
            while current != "/" and not self._is_dir(current):
                missing.append(current)
                current = posixpath.dirname(current) or "/"
            for directory in reversed(missing):
                self.state["dirs"].append(directory)
            return None
        self.state["dirs"].append(path)
        return None

    def _remove(self, path: str, recursive: bool) -> str | None:
        if path == "/":
            return self._error("refusing to remove '/'")
        if self._is_dir(path):
            descendants = [p for p in self.state["dirs"] if p.startswith(path + "/")]
            files = [p for p in self.state["files"] if p.startswith(path + "/")]
            if (descendants or files) and not recursive:
                return self._error(f"cannot remove '{path}': Is a directory")
            self.state["dirs"] = [p for p in self.state["dirs"] if p != path and not p.startswith(path + "/")]
            self.state["files"] = {
                p: content for p, content in self.state["files"].items()
                if not (p == path or p.startswith(path + "/"))
            }
            if self.cwd == path or self.cwd.startswith(path + "/"):
                self.cwd = "/home/ubuntu"
            return None
        if self._is_file(path):
            del self.state["files"][path]
            return None
        return self._error(f"cannot remove '{path}': No such file or directory")

    def _apt(self, args: list[str]) -> str:
        if not args:
            return "Usage: apt update|install|remove|list|search [PACKAGE]"
        action, *packages = args
        installed = self.state["packages"]
        if action == "update":
            return "Hit:1 http://archive.ubuntu.com/ubuntu noble InRelease\nPackage lists updated."
        if action == "list":
            return "\n".join(f"{name}/noble,now 1.0 amd64 [installed]" for name in installed)
        if action == "search":
            query = " ".join(packages).lower()
            matches = [
                f"{name} - {description}"
                for name, description in AVAILABLE_PACKAGES.items()
                if query in name.lower() or query in description.lower()
            ]
            return "\n".join(matches) if matches else "No packages found."
        if action in ("install", "remove") and packages:
            output = []
            for package in packages:
                if action == "install":
                    if package not in AVAILABLE_PACKAGES:
                        output.append(f"E: Unable to locate package {package}")
                    elif package in installed:
                        output.append(f"{package} is already the newest version.")
                    else:
                        installed.append(package)
                        if package == "nginx":
                            self.state["services"]["nginx.service"] = True
                        output.append(f"Setting up {package} ...")
                elif package not in installed:
                    output.append(f"Package '{package}' is not installed.")
                else:
                    installed.remove(package)
                    if package == "nginx":
                        self.state["services"]["nginx.service"] = False
                    output.append(f"Removing {package} ...")
            return "\n".join(output)
        return "Usage: apt update|install|remove|list|search [PACKAGE]"

    def _systemctl(self, args: list[str]) -> str:
        if not args:
            return "Usage: systemctl status|start|stop|restart|enable|disable|list-units [UNIT]"
        action, *targets = args
        services = self.state["services"]
        enabled = self.state["enabled_services"]
        if action == "list-units":
            return "\n".join(
                f"{name:30} loaded active {'running' if active else 'dead'}"
                for name, active in services.items()
            )
        if not targets:
            return "Usage: systemctl status|start|stop|restart|enable|disable UNIT"
        output = []
        for target in targets:
            unit = target if "." in target else target + ".service"
            if unit not in services:
                output.append(f"Unit {unit} could not be found.")
            elif action == "status":
                status = "active (running)" if services[unit] else "inactive (dead)"
                output.append(f"● {unit} - {unit.removesuffix('.service')}\n   Loaded: loaded\n   Active: {status}")
            elif action in ("start", "restart"):
                services[unit] = True
                output.append(f"Started {unit}.")
            elif action == "stop":
                services[unit] = False
                output.append(f"Stopped {unit}.")
            elif action == "enable":
                if unit not in enabled:
                    enabled.append(unit)
                output.append(f"Enabled {unit}.")
            elif action == "disable":
                if unit in enabled:
                    enabled.remove(unit)
                output.append(f"Disabled {unit}.")
            else:
                return "Usage: systemctl status|start|stop|restart|enable|disable|list-units [UNIT]"
        return "\n".join(output)

    def run(self, line: str) -> str:
        try:
            args = shlex.split(line)
        except ValueError as exc:
            return self._error(str(exc))
        if not args:
            return ""
        command, *args = args
        if command == "sudo":
            return self.run(" ".join(shlex.quote(arg) for arg in args)) if args else ""
        if command in ("help", "--help", "-h"):
            return HELP.rstrip()
        if command == "man":
            return HELP.rstrip() if args and args[0] else "What manual page do you want?"
        if command in ("exit", "logout", "quit"):
            return "__EXIT__"
        if command == "clear":
            return "__CLEAR__"
        if command == "pwd":
            return self.cwd
        if command == "whoami":
            return self.user
        if command == "hostname":
            return self.state["hostname"]
        if command == "hostnamectl":
            return (
                f" Static hostname: {self.state['hostname']}\n"
                "       Icon name: computer-server\n"
                " Operating System: Ubuntu 24.04 LTS (simulated)\n"
                "           Kernel: Linux 6.8.0-apin\n"
                "         Hardware: Virtual server"
            )
        if command == "uname":
            return "Linux apin-server 6.8.0-apin #1 SMP x86_64 GNU/Linux" if "-a" in args else "Linux"
        if command == "date":
            return datetime.now(timezone.utc).strftime("%a %b %d %H:%M:%S UTC %Y")
        if command == "ls":
            paths = [arg for arg in args if not arg.startswith("-")]
            target = self.path(paths[-1]) if paths else self.cwd
            if self._is_file(target):
                return posixpath.basename(target)
            if not self._is_dir(target):
                return self._error(f"cannot access '{target}': No such file or directory")
            children = set()
            prefix = target.rstrip("/") + "/" if target != "/" else "/"
            for item in self.state["dirs"] + list(self.state["files"]):
                if item.startswith(prefix):
                    name = item[len(prefix):].split("/", 1)[0]
                    if name:
                        children.add(name + ("/" if self._is_dir(prefix.rstrip("/") + "/" + name) else ""))
            return "  ".join(sorted(children))
        if command == "cd":
            target = self.path(args[0]) if args else "/home/ubuntu"
            if not self._is_dir(target):
                return self._error(f"cd: {target}: No such file or directory")
            self.cwd = target
            return ""
        if command == "mkdir":
            parents = "-p" in args
            paths = [arg for arg in args if not arg.startswith("-")]
            if not paths:
                return "mkdir: missing operand"
            return "\n".join(
                error for path in paths
                if (error := self._mkdir(self.path(path), parents)) is not None
            )
        if command == "touch":
            if not args:
                return "touch: missing file operand"
            errors = []
            for value in args:
                path = self.path(value)
                if self._is_dir(path):
                    errors.append(self._error(f"cannot touch '{path}': Is a directory"))
                elif not self._is_file(path):
                    parent = posixpath.dirname(path) or "/"
                    if not self._is_dir(parent):
                        errors.append(self._error(f"cannot touch '{path}': No such file or directory"))
                    else:
                        self.state["files"][path] = ""
            return "\n".join(errors)
        if command == "cat":
            if not args:
                return "cat: missing file operand"
            output = []
            for value in args:
                path = self.path(value)
                if self._is_file(path):
                    output.append(self.state["files"][path].rstrip("\n"))
                else:
                    output.append(self._error(f"{value}: No such file or directory"))
            return "\n".join(output)
        if command == "echo":
            return " ".join(args)
        if command == "rm":
            recursive = any(flag in args for flag in ("-r", "-R", "-rf", "-fr"))
            paths = [arg for arg in args if not arg.startswith("-")]
            if not paths:
                return "rm: missing operand"
            return "\n".join(
                error for value in paths
                if (error := self._remove(self.path(value), recursive)) is not None
            )
        if command == "apt":
            return self._apt(args)
        if command == "systemctl":
            return self._systemctl(args)
        if command == "ip":
            if args[:1] == ["addr"]:
                return "1: lo: <LOOPBACK,UP> mtu 65536\n    inet 127.0.0.1/8 scope host lo\n2: eth0: <BROADCAST,UP> mtu 1500\n    inet 192.168.1.100/24 scope global eth0"
            if args[:1] == ["route"]:
                return "default via 192.168.1.1 dev eth0\n192.168.1.0/24 dev eth0 proto kernel scope link"
            return "Usage: ip addr|route"
        if command == "ping":
            host = args[-1] if args and args[-1] != "-c" else "localhost"
            return f"PING {host} (127.0.0.1): simulated network is reachable\n--- {host} ping statistics ---\n1 packets transmitted, 1 received, 0% packet loss"
        if command == "ps":
            return "  PID TTY          TIME CMD\n    1 ?        00:00:01 systemd\n  412 pts/0    00:00:00 bash\n  428 pts/0    00:00:00 ps"
        if command == "free":
            return "               total        used        free\nMem:         8192000     1024000     7168000\nSwap:        2048000           0     2048000"
        if command == "df":
            return "Filesystem      Size  Used Avail Use% Mounted on\n/dev/vda1        40G  4.2G   36G  11% /"
        if command == "uptime":
            seconds = int((datetime.now(timezone.utc) - self.started_at).total_seconds())
            return f" {datetime.now().strftime('%H:%M:%S')} up {seconds // 60} min, 1 user, load average: 0.00, 0.01, 0.00"
        return self._error(f"{command}: command not found")


def main() -> int:
    parser = argparse.ArgumentParser(description="Ubuntu-style simulated server shell")
    parser.add_argument(
        "--state-file",
        type=Path,
        default=Path.home() / ".apin-server" / "state.json",
        help="path to the simulated machine's persistent state",
    )
    options = parser.parse_args()
    try:
        machine = VirtualOS(options.state_file.expanduser())
    except RuntimeError as exc:
        print(exc, file=sys.stderr)
        return 1
    print("Welcome to apin-server (Ubuntu 24.04 LTS simulator). Type 'help' for commands.")
    while True:
        try:
            line = input(f"{machine.user}@{machine.state['hostname']}:{machine.cwd}$ ")
        except EOFError:
            print()
            break
        result = machine.run(line)
        if result == "__EXIT__":
            break
        if result == "__CLEAR__":
            print("\033[2J\033[H", end="")
            continue
        if result:
            print(result)
        try:
            machine.save()
        except RuntimeError as exc:
            print(exc, file=sys.stderr)
            return 1
    try:
        machine.save()
    except RuntimeError as exc:
        print(exc, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
