# Security

Tunnelist is a local macOS app that starts `/usr/bin/ssh` with argument arrays, not shell command strings.

## Sensitive data

- Private key files and passphrases are not stored by Tunnelist.
- The local app config stores server names, SSH hosts, SSH usernames, tunnel routes, and local private key paths.
- Exported configs remove private key paths. Imported servers must be re-linked to a private key on the target Mac.
- The displayed SSH command masks the private key path and SSH host. Usernames, forwarded addresses and raw SSH output may still appear in the log.
- Only import files you trust. Import replaces your settings, including startup options and tunnel destinations.

## Local port binding

New tunnels bind to `127.0.0.1` by default. Binding to broader interfaces can expose a forwarded service to other devices on the network.

## Destructive actions

The action that sends `SIGTERM` to a process owning a local port is disabled by default. Enable it only if you understand which local process will be stopped.

## Reporting issues

For routine bugs, use the [issue forms](https://github.com/cherdantsew/tunnelist/issues/new/choose). Replace server addresses with examples such as `ssh.example.com` and check screenshots for private details. Never attach a private key, an exported configuration or an unedited log.

For a security issue, use **Security → Report a vulnerability** if available. If you cannot find that option, open an issue asking for a private contact channel and leave out the details until one is available.
