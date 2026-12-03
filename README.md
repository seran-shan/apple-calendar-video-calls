# Zoom and Teams extensions for Apple Calendar

**Calendar Providers** adds Zoom and Microsoft Teams to the **Add Video Call** menu in Apple Calendar on macOS. Choose a provider while editing an event and Calendar attaches the reusable attendee link you saved for that service. Each entry has its own icon.

## Install

On a Mac with macOS 14 or later and the Xcode 15 or newer command-line toolchain, run:

```sh
git clone https://github.com/seran-shan/calendar-providers.git
cd calendar-providers
./scripts/install.sh
```

The installer builds and signs the app locally, installs it in `~/Applications`, and opens its settings. It picks up each provider’s icon from the corresponding installed Mac app while building. An original fallback icon is included for each service. To refresh the icons after installing Zoom or Teams, run the installer again.

## Set up a room

1. Open **Calendar Providers**. Paste your Zoom personal room’s **attendee join link**, a Microsoft Teams meeting link intended for reuse, or both. Click **Save**.
2. In **Apple Calendar**, open an event you organize, click **Add Location or Video Call**, and open the video call menu.
3. Choose **Zoom** or **Microsoft Teams**. The event uses the saved URL for that service. If Calendar was open during installation and the entries are missing, quit and reopen Calendar.

Choose links you control and intend to share with everyone invited. Each service reuses its saved room across events. To use a different room for future selections, update the link in settings. The app stores the links in local preferences. Each extension reads those preferences and returns a conference descriptor to Calendar.

## Development

Use Conventional Commits, for example `fix: preserve encoded Teams passcodes`.

The Swift settings app embeds two sandboxed EventKit extensions. They share the same implementation and have distinct bundle IDs and icon resources. The provider icon is selected when the app is built. To build with the repository’s original icons and check the bundle:

```sh
./scripts/build.sh --generic-icons
./scripts/test.sh
```

On a Mac where the app has been installed and opened, check that macOS registered both providers:

```sh
./scripts/verify.sh --registered "$HOME/Applications/Calendar Providers.app"
```

Set `CALENDAR_PROVIDERS_INSTALL_DIR` to choose a different install directory. Pass `--no-open` to the installer for unattended installs. To uninstall, move **Calendar Providers.app** to the Trash and reopen Calendar.

The project’s code and original artwork use the [MIT license](LICENSE). Zoom and Microsoft Teams are trademarks of their respective owners.
