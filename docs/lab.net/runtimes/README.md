# Published lab.net runtimes

Source code, the browser loader, tests, and publication tooling live in the private
`exergy-connect/lab.net` repository. This public repository contains built assets.
Do not edit generated assets here.

The private repository's **Publish browser site and runtimes** workflow publishes
either a released `vMAJOR.MINOR.PATCH` tag or the current `main` source commit.
It updates the public site and preserves `runtimes/` across publications:

- `runtimes/vX.Y.Z/` contains an immutable release runtime, excluding node devices.
- `runtimes/snapshots/COMMIT/` contains an immutable main-branch build.
- `runtimes/main/runtime.json` points to the latest published main snapshot.
- `runtimes/releases.json` records source commits and release directories.

Publishing a release also creates the same Git tag in this public repository,
pointing to the publication commit. Never move or force-push these tags. Browser
version discovery uses the GitHub Tags REST API for `exergy-connect/landing_page`.
The Pages site serves scripts with JavaScript MIME types and CORS headers; raw
GitHub source URLs are not browser module endpoints.

Node devices ship in the lab.net router image and are excluded from the public
site and runtime snapshots. Image-served browsers can load installed devices from
`/api/devices`; standalone controllers use the image's matching bundled devices.
Republishing a runtime removes any devices left in that directory by an older
publisher without replacing its application scripts or WASM.

Publication is explicit; Latest means the most recently **published main build**.
Changing source on main alone does not deploy it. Old releases predating the
runtime shell contract need rebuilding from source that supports that contract;
they cannot be made selectable by adding a tag alone.

The `runtime` query parameter selects `latest`, `embedded`, or a release tag such
as `v1.2.0`. With no parameter, the browser tries Latest, falling back to its
embedded runtime if unavailable. Use `?runtime=embedded` to choose the bundled
runtime explicitly. Applying a selection updates the URL, retaining other query
parameters and fragments, and reloads the page. The URL preserves the selection
across reloads and sharing without localStorage. Applying resets browser
simulation state. It does not rebuild or restart the container, replace its
standalone controller, or change the topology/provisioning implementation.

The shell checks `shellApi`, release identity, and entry-script SRI before calling
the runtime's deferred startup API. Bump the shell API in the private repository
when changing the DOM/startup contract incompatibly. Keep all assets of each
snapshot together, including hashed chunks and WASM. Main metadata bypasses the
browser cache; entry URLs carry their content digest. Cross-origin runtime
simulation uses the existing cooperative in-process engine because browsers
require worker entry URLs to share the page's origin.

If loading or compatibility checks fail, the shell uses embedded and displays the
reason. If initialization fails, it reloads into a clean document before trying
embedded. A second initialization failure stops recovery and leaves the selector
available. No GitHub credentials are stored or requested by the browser loader.
