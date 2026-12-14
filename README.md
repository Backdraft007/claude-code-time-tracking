# Claude Code time tracking with Workbuttons

Automatic time tracking for [Claude Code](https://claude.com/claude-code). Two small hooks book the time you spend
in Claude Code to the matching project in [Workbuttons](https://workbuttons.de/claude-code), a simple
start/stop time tracker for the browser and your phone.

- **On every prompt** (`UserPromptSubmit`) the project of the session starts. If another project is running, it switches.
- **When the session ends** (`SessionEnd`) the timer stops, but only if this session's project is still running.
- **When you are idle** nothing stops automatically. You fix entries in the time entries view.

Only the project name and the action (start/stop) are sent. Nothing from your prompts, code or files leaves your machine.

## Install as a plugin (recommended)

In Claude Code:

```
/plugin marketplace add Backdraft007/claude-code-time-tracking
/plugin install workbuttons@workbuttons
```

Claude Code asks for your **Workbuttons API key** and stores it in its credential store.
Create the key on the **Account** page at [workbuttons.de](https://workbuttons.de) (the API is included from the Plus plan).
Then run `/reload-plugins` or start a new session.

To change the key later: `/plugin configure workbuttons@workbuttons`.

**Requirements**

- Linux, macOS, WSL: `bash`, `curl` and `jq` (Debian/Ubuntu: `sudo apt install curl jq`, macOS: `brew install jq`).
- Windows: Git Bash, which Claude Code uses to run hooks, and Windows PowerShell (built in).
  Without `jq` the bash script hands over to `workbuttons.ps1`, so nothing else is needed.

## Which project?

1. The first line of a `.workbuttons` file in the working directory or a parent directory, for example:

   ```
   echo "Customer portal" > .workbuttons
   ```

   The file can be committed. Everyone on the team then books to their own button with that name.
2. Without a `.workbuttons` file, the name of the repository folder (or the working directory) is used.
3. If there is no visible button with that name, nothing is booked and Claude Code shows a notice once per session.

Names are not case-sensitive. Buttons are never created automatically.

## Manual installation

Without the plugin system, copy the script for your platform and add the hooks to `~/.claude/settings.json` yourself.
Step-by-step commands with copy buttons: **https://workbuttons.de/claude-code**

Configuration for a manual installation (the plugin does not need this):

- `WORKBUTTONS_API_KEY` as an environment variable, or in `~/.workbuttons.conf` (Windows: `%USERPROFILE%\.workbuttons.conf`):

  ```
  WORKBUTTONS_API_KEY=wb_...
  ```

- `WORKBUTTONS_URL` is optional and defaults to `https://workbuttons.de`.

Keep the key out of your repositories.

## Test without Claude Code

```bash
echo '{"session_id":"test","cwd":"'"$PWD"'"}' | WORKBUTTONS_API_KEY=wb_... bash hooks/workbuttons.sh start
```

No output means success: the timer is now running on the Workbuttons start page.

## Behaviour on errors

The hooks never block Claude Code. If the server cannot be reached, Claude Code keeps working and nothing is booked.
Requests time out after 5 seconds.

## License

[MIT](LICENSE)

---

## Deutsch

Die Hooks buchen deine Arbeit in Claude Code automatisch auf den passenden Button in
[Workbuttons](https://workbuttons.de/claude-code): bei jeder Eingabe Start (bzw. Umschalten), am Sitzungsende Stopp.
Übertragen werden nur Projektname und Aktion.

Installation als Plugin in Claude Code:

```
/plugin marketplace add Backdraft007/claude-code-time-tracking
/plugin install workbuttons@workbuttons
```

Claude Code fragt nach deinem API-Schlüssel (Seite **Konto** auf workbuttons.de, API ab Plan Plus).
Das Projekt ist die erste Zeile der Datei `.workbuttons` im Projektordner, sonst der Name des Repo-Ordners.
Anleitung für die manuelle Einrichtung auf Deutsch: **https://workbuttons.de/claude-code**
