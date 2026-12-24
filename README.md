# RePass Cloud Homebrew Tap

Official Homebrew tap for software published by **RePass Cloud Pty Ltd**.

This repository provides Homebrew formulae and casks for installing RePass Cloud command-line tools and macOS applications.

## Installation

Add the RePass Cloud tap:

```bash
brew tap repasscloud/tap
```

Once the tap has been added, available packages can be installed normally with Homebrew.

For example:

```bash
brew install cursdel           # a command-line tool (formula)
brew install --cask telecue    # a macOS app (cask)
```

You can also install a package directly without manually adding the tap first:

```bash
brew install repasscloud/tap/frk
brew install --cask repasscloud/tap/telecue
```

## Available Packages

### Formulae

Command-line tools, installed with `brew install <package>`.

| Package | Command | Description | Requires |
| --- | --- | --- | --- |
| [`bigdl`](https://github.com/repasscloud/bigdl) | `bigdl` | Command-line downloader for large files with resumable and multi-part downloads | |
| [`cursdel`](https://github.com/repasscloud/cursedelete-2) | `cursdel` | Fast, native, cross-platform deletion for files and directory trees | |
| [`frk`](https://repasscloud.com/products/frk/) | `frk` | Flutter Release Kit: build, deploy and release Flutter apps the same way, from your own machine | Apple Silicon Mac; macOS 14 Sonoma or later; [Flutter](https://docs.flutter.dev/get-started/install) |
| [`ytpub`](https://github.com/repasscloud/ytpub) | `ytpub` | Upload videos to YouTube from a JSON manifest per episode | macOS or Linux |

### Casks

macOS applications, installed with `brew install --cask <application>`.

| Application | App | Description | Requires |
| --- | --- | --- | --- |
| [`telecue`](https://github.com/repasscloud/telecue) | TeleCue.app | Native teleprompter with an always-on-top floating prompter window | macOS 14 Sonoma or later |
| [`my-little-crm`](https://github.com/repasscloud/my-little-crm) | My Little CRM.app | Private, offline record of who you spoke with and what was said | Apple Silicon Mac; macOS 12 Monterey or later |

## Repository Structure

```text
homebrew-tap/
├── Formula/
│   ├── bigdl.rb
│   ├── cursdel.rb
│   ├── frk.rb
│   └── ytpub.rb
├── Casks/
│   ├── my-little-crm.rb
│   └── telecue.rb
├── validate.sh                # checks every package without installing (used by CI)
├── bigdl-formula-test.sh      # local smoke test for each package
├── cursdel-formula-test.sh
├── frk-formula-test.sh
├── telecue-cask-test.sh
├── ytpub-formula-test.sh
├── update-frk-formula.sh      # sets a new frk version and its checksums
└── README.md
```

### Formula

Homebrew formulae are stored under:

```text
Formula/
```

Formulae are primarily used for command-line applications.

Example:

```text
Formula/frk.rb
```

### Casks

Homebrew casks are stored under:

```text
Casks/
```

Casks are used for macOS applications distributed as application bundles, DMGs, PKGs, or similar desktop application formats.

Example:

```text
Casks/telecue.rb
```

## Updating

Homebrew automatically checks tapped repositories when updating.

To update Homebrew and all configured taps:

```bash
brew update
```

To upgrade an installed package:

```bash
brew upgrade <package>           # e.g. brew upgrade frk
brew upgrade --cask <application> # e.g. brew upgrade --cask telecue
```

To upgrade everything installed from this tap at once, run `brew upgrade`.

To reinstall a package:

```bash
brew reinstall <package>
brew reinstall --cask <application>
```

## Removing a Package

To uninstall a formula:

```bash
brew uninstall <package>         # e.g. brew uninstall bigdl
```

To uninstall a cask:

```bash
brew uninstall --cask <application>
```

## Removing the Tap

To remove the RePass Cloud tap:

```bash
brew untap repasscloud/tap
```

Removing the tap does not automatically uninstall packages that were previously installed from it.

## Package Releases

Formulae and casks in this repository reference official release artifacts published by the corresponding RePass Cloud project.

Release artifacts are expected to be:

- versioned
- cryptographically checksummed using SHA-256
- published through the project's official release process
- referenced by an immutable release version

Where platform-specific binaries are provided, separate artifacts may be used for Apple Silicon and Intel macOS systems.

For example:

```text
aarch64-apple-darwin
x86_64-apple-darwin
```

Homebrew selects the appropriate artifact for the current Mac.

## Verifying an Installation

Installed package information can be viewed with:

```bash
brew info <package>              # e.g. brew info cursdel
brew info --cask <application>   # e.g. brew info --cask telecue
```

The installed binary location of a command-line tool can be checked with:

```bash
which <command>                  # e.g. which frk
```

All command-line tools in this tap report their version:

```bash
bigdl --version
cursdel --version
frk --version
ytpub --version
```

## Troubleshooting

First update Homebrew:

```bash
brew update
```

Then check the package:

```bash
brew info <package>
```

If required, reinstall it:

```bash
brew reinstall <package>
```

`frk` needs Flutter on your `PATH` at run time. If `frk` reports that Flutter is missing, install it with `brew install --cask flutter` or follow the [Flutter install guide](https://docs.flutter.dev/get-started/install).

For tap-related issues:

```bash
brew untap repasscloud/tap
brew tap repasscloud/tap
```

Homebrew diagnostics can also be run with:

```bash
brew doctor
```

## For Maintainers

Each application should have its own formula or cask within this repository.

A command-line application normally uses:

```text
Formula/<package>.rb
```

A macOS desktop application normally uses:

```text
Casks/<package>.rb
```

When publishing a new version:

1. Publish the application release and its artifacts.
2. Confirm the release artifacts are downloadable.
3. Calculate or obtain the SHA-256 checksum for each artifact.
4. Update the corresponding formula or cask.
5. Test the package locally.
6. Run Homebrew style and audit checks.
7. Commit and push the updated package definition.

Useful checks include:

```bash
brew style Formula/<package>.rb
brew audit --strict Formula/<package>.rb
```

For a cask:

```bash
brew style Casks/<application>.rb
brew audit --cask --strict Casks/<application>.rb
```

CI runs on Ubuntu only. On every push to `dev` it runs `brew style` and `./validate.sh`, which downloads each Apple Silicon and (where there are any) Intel and Linux artifact and checks its SHA-256, contents and architecture (and the app version for casks). If that passes, `dev` is promoted to `main`. CI does not run the macOS binaries or check what `--version` reports, so test those on a Mac before pushing.

Each package has a smoke-test script at the repository root. It points the tap at your local checkout, runs `brew style`, `brew audit`, install, a version check, `brew test` and uninstall, then restores the tap:

```bash
./bigdl-formula-test.sh
./cursdel-formula-test.sh
./frk-formula-test.sh
./telecue-cask-test.sh
./ytpub-formula-test.sh
```

The scripts download the real release artifacts, so run them after the release is published.

### Releasing a new frk version

frk is published for Apple Silicon (`aarch64`) only. Once the signed and notarized tarball is built, run:

```bash
./update-frk-formula.sh 0.3.0 path/to/frk-0.3.0-aarch64-apple-darwin.tar.gz
```

This sets the version in the download URL and writes the tarball's SHA-256 into `Formula/frk.rb`. Upload the same tarball to the `v0.3.0` GitHub release, then run `./frk-formula-test.sh`.

After publishing, a clean install should also be tested using the tap:

```bash
brew uninstall <package>
brew tap repasscloud/tap
brew install <package>
<package> --version
```

## Automation

Package updates may be automated from each application's release pipeline.

A typical release workflow can:

1. create the application release
2. publish platform-specific artifacts
3. generate SHA-256 checksums
4. update the appropriate formula or cask in this repository
5. open or merge a pull request containing the version update
6. run Homebrew validation before publishing

The application repositories remain the source of truth for application code and release artifacts.

This repository is only the Homebrew distribution catalogue.

## Issues

For problems with an application itself, report the issue in that application's project repository.

For problems specifically related to a Homebrew formula, cask, installation, checksum, or package definition, open an issue against this tap repository.

When reporting a Homebrew issue, include:

```bash
brew --version
brew config
brew info <package>
```

and the full installation or upgrade error where applicable.

## Security

Do not report security vulnerabilities through a public GitHub issue.

Use the security reporting process defined by the affected RePass Cloud project.

## Licensing

Each application distributed through this tap retains its own licence.

The licence declared by a Homebrew formula or cask describes the licence of the application being distributed and does not imply that every application in this repository uses the same licence.

Formula and cask definitions in this repository are maintained solely to facilitate installation through Homebrew.

## About

This is the official Homebrew package repository for RePass Cloud software.

```bash
brew tap repasscloud/tap
```
