# Security

Tunnelist is a local macOS app that starts `/usr/bin/ssh` with argument arrays, not shell command strings.

## Sensitive data

- Private key files and passphrases are not stored by Tunnelist.
- The local app config stores server names, SSH hosts, SSH usernames, tunnel routes, and local private key paths.
- Exported configs remove private key paths. Imported servers must be re-linked to a private key on the target Mac.
- SSH runtime logs redact the private key path and server host from the displayed command.

## Local port binding

New tunnels bind to `127.0.0.1` by default. Binding to broader interfaces can expose a forwarded service to other devices on the network.

## Destructive actions

The action that sends `SIGTERM` to a process owning a local port is disabled by default. Enable it only if you understand which local process will be stopped.

## Reporting issues

Please avoid posting real VPS IPs, usernames, private key paths, or tunnel configs in public issues.
