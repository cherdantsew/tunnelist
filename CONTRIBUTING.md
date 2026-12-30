# Contributing to Tunnelist

English and Russian are both welcome. Можно писать по-русски.

Start with a [small, open task](https://github.com/cherdantsew/tunnelist/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22) or [describe a problem](https://github.com/cherdantsew/tunnelist/issues/new/choose). For a larger change, outline the workflow you want to improve before writing code. Documentation fixes can go straight to a pull request.

## Run locally

Fork the repository, clone your fork and create a branch from `main`. On macOS 14 or later with Swift 6.2 or newer, run the following commands in the repository root.

```sh
swift --version
swift build
swift run Tunnelist
```

The development build uses the same settings as the installed app. Quit the installed app and check your auto-connect settings before a test run. A separate macOS account is useful for testing an empty configuration. Import replaces existing settings, so use disposable data for import tests.

## Find the relevant code

| Area | Start here |
| --- | --- |
| Window, menu bar panel and editors | [Views.swift](Sources/Tunnelist/Views.swift) |
| App startup and menu bar lifecycle | [TunnelistApp.swift](Sources/Tunnelist/TunnelistApp.swift) and [AppDelegate.swift](Sources/Tunnelist/AppDelegate.swift) |
| Local ports and conflicts | [PortAvailability.swift](Sources/Tunnelist/PortAvailability.swift) |
| OpenSSH arguments and connection state | [TunnelManager.swift](Sources/Tunnelist/TunnelManager.swift) |
| Configuration and import/export | [Models.swift](Sources/Tunnelist/Models.swift) and [PersistenceStore.swift](Sources/Tunnelist/PersistenceStore.swift) |

## Send a pull request

Target `main` and describe what changes for the user. Link the issue if there is one. Include your macOS version, what you tried and the result.

- For UI changes, show the affected view with fictional names and hosts. Check the main window and menu bar if both use the control.
- For changes to tunnels, test only with a server you control or have permission to use. Check connect and disconnect. For random ports, check that **Open** uses the actual port and preserves the URL path.
- For settings changes, verify that an older configuration still loads and that exported server entries have empty key paths.
- For packaging changes, run `./scripts/package-app.sh` and check `codesign --verify --deep --strict dist/Tunnelist.app`.

Keep private settings, raw logs, key material and build output out of the PR. See [SECURITY.md](SECURITY.md) for what to remove from reports. Code contributions use the project’s [MIT license](LICENSE).
