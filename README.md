# ForgeClip

ForgeClip is a local-first macOS clipboard context center for developer workflows.

## Local App Bundle

Build the unsigned local app bundle:

```bash
scripts/build-app-bundle.sh
```

The default output is:

```text
.build/app/ForgeClip.app
```

Run it from Finder or Terminal:

```bash
open .build/app/ForgeClip.app
```

Install it into the user Applications folder so Launchpad can discover it:

```bash
./script/build_and_run.sh --install
```

Useful overrides:

```bash
CONFIGURATION=release scripts/build-app-bundle.sh
OUTPUT_DIR=.local/package-test scripts/build-app-bundle.sh
```

The bundle is intended for local development and validation. It is not signed, notarized, or packaged for distribution.
