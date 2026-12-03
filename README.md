# Video Calls for Calendar

Adds Zoom, Microsoft Teams, Google Meet, Webex, Whereby and Jitsi Meet to the **Add Video Call** menu in Apple Calendar on macOS. Pick one while editing an event and Calendar attaches your meeting link, with the service's own icon.

## Install

Needs macOS 14+, Xcode and [`just`](https://github.com/casey/just).

```sh
git clone https://github.com/seran-shan/apple-calendar-video-calls.git
cd apple-calendar-video-calls
just install
```

This builds and signs the app locally, installs it in `~/Applications`, registers its Calendar extensions and opens the settings. Icons come from the vendors' Mac apps when they are installed; other services get a generated icon. Quit and reopen Calendar if it was running.

## Use

1. In **Video Calls for Calendar**, paste a link for each service you use. Links save as you type; clear a field to hide that service from Calendar.
2. In Calendar, open an event you organize, click **Add Location or Video Call** and choose a service.

Zoom, Teams, Meet, Webex and Whereby attach the reusable link you saved, such as your Zoom personal room's attendee link. Jitsi Meet takes a server address (`https://meet.jit.si` or your own) and creates a new meeting each time.

To uninstall, move the app to the Trash and reopen Calendar.

## Develop

```sh
just test       # unit tests (Swift Testing)
just build      # build/Video Calls for Calendar.app, signed and checked
just install    # build, install and register
just logs       # stream extension errors while you use Calendar
```

Open `Package.swift` in Xcode to edit and run tests. The code lives in three places:

- `Sources/VideoCallsCore` holds the provider catalog, link validation and saved links. To add a service, add one entry to `Provider.all`.
- `Sources/VideoCalls` is the settings window. `Sources/VideoCallsExtension` is the Calendar extension. Its binary is copied into one `.appex` per provider, because Calendar shows each extension's icon.
- `Sources/bundle` assembles and ad-hoc signs the app.

Calendar passes no event details to extensions, so a provider can return a saved link or a new one, but not one based on the event's title or guests.

Use Conventional Commits, for example `fix: accept Webex personal room links`.

Code is [MIT licensed](LICENSE). Service names and icons belong to their owners.
