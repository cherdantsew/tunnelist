# tunnelist

Local macOS app for managing SSH local port-forward tunnels to VPS servers.

## Run in development

```bash
swift run Tunnelist
```

## Build

```bash
swift build
```

## Package as a macOS app

```bash
./scripts/package-app.sh
open dist/Tunnelist.app
```

The app stores configuration in:

```text
~/Library/Application Support/tunnelist/config.json
```

Private key contents are not copied into the config. Tunnelist stores only the path to the key file.

Exported configs intentionally remove private key paths. After importing a config on another Mac, edit each server and choose the private key file for that machine.

The package script generates `Assets/Tunnelist.icns` and embeds it into the app bundle.
