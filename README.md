<p align="center">
  <img src="Assets/Tunnelist.iconset/icon_128x128@2x.png" width="92" alt="">
</p>

<h1 align="center">Tunnelist</h1>

<p align="center"><strong>SSH tunnels in your Mac’s menu bar</strong></p>
<p align="center">
  <a href="https://github.com/cherdantsew/tunnelist/releases/latest"><strong>Download for Mac</strong></a> ·
  <a href="#your-first-tunnel">Quick start</a> ·
  <a href="CONTRIBUTING.md">Contribute</a> ·
  <a href="README.ru.md">По-русски</a>
</p>

If you keep a terminal tab open for each `ssh -L` command, save those routes in Tunnelist. Switch on a single database connection from the menu bar, or start a whole folder of dashboards together. Tunnelist runs the OpenSSH client that ships with macOS.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/tunnelist-dark.png">
  <img src="docs/images/tunnelist.png" alt="Five example tunnels on two servers. Grafana and JupyterLab are connected. PostgreSQL, Redis and Prometheus are switched off.">
</picture>

## Install

[Download the latest release](https://github.com/cherdantsew/tunnelist/releases/latest) for **Apple Silicon · macOS 14 or later**. Unzip the `macOS-arm64.zip` asset and move `Tunnelist.app` to Applications.

The build is ad hoc signed. Apple hasn’t notarized it, so macOS may block the first launch. You can also [build it locally](#build-from-source).

<details>
<summary>Verify the download</summary>

Download `SHA256SUMS.txt` from the same release. In the folder containing both files, run the following command and check that it prints `OK` for the ZIP.

```sh
shasum -a 256 -c SHA256SUMS.txt
```

</details>

## Your first tunnel

Suppose Grafana listens on port 3000 on your SSH server. You also have a local app on port 3000. Use a different port on your Mac and leave both services where they are.

1. Choose **Add Server**. Enter the SSH host, user and port for a server you can already reach. Choose your key, click **Test SSH Connection**, then **Save Server**.
2. Choose **New Tunnel**, name it **Grafana** and select that server. Enter the first row below.
3. Click **Save Tunnel**, switch it on and click **Open**. Your browser goes to `http://localhost:13000`.

| Service | Local bind host | Local port | Remote host | Remote port |
| --- | --- | --- | --- | --- |
| Grafana on the SSH server | `127.0.0.1` | `13000` | `127.0.0.1` | `3000` |
| PostgreSQL behind the SSH server | `127.0.0.1` | `15432` | `db.internal` | `5432` |

The SSH server resolves the **remote host**. For PostgreSQL, replace `db.internal` with the database address your server can reach, then point your database client at `127.0.0.1:15432`. **Open** is for web services.

### When ports collide

Tunnelist checks whether a local port is busy and shows the listening process when macOS can identify it. For dashboards, enable **Use a random free local port on every connect**. **Open** uses the port assigned for that connection and keeps your URL path. For a database client, a fixed port is usually easier.

### What stays on your Mac

Tunnelist saves routes, usernames and key paths in `~/Library/Application Support/tunnelist/config.json`. Your private keys stay in their original files. **Export Config** strips key paths, but the file still contains server details. **Import Config** replaces the current settings. See [security and configuration](SECURITY.md) before sharing examples.

## Build from source

Use macOS with Swift 6.2 or newer. The Swift package has no external dependencies.

```sh
git clone https://github.com/cherdantsew/tunnelist.git
cd tunnelist
swift run Tunnelist
```

To create the app bundle, run `./scripts/package-app.sh` and open `dist/Tunnelist.app`.

## Get involved

[Report a bug or suggest a change](https://github.com/cherdantsew/tunnelist/issues/new/choose). If you’d like to contribute code, [pick a first issue](https://github.com/cherdantsew/tunnelist/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22) and read the [contribution guide](CONTRIBUTING.md).

If Tunnelist has replaced a few of your terminal tabs, star the repository so you can find it again.

[MIT license](LICENSE)
