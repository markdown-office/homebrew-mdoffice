# homebrew-mdoffice

The Homebrew tap for [`mdoffice`](https://github.com/markdown-office/mdoffice), the
command line for the [markdown-office](https://github.com/markdown-office) suite:
Markdown to Word and to PowerPoint, in one program.

```bash
brew tap markdown-office/mdoffice
brew install mdoffice
```

## Keeping the packages up to date

Every day, two GitHub Actions workflows check the latest public
[`mdoffice` release](https://github.com/markdown-office/mdoffice/releases/latest).
You can also run them from the [Actions tab](https://github.com/markdown-office/homebrew-mdoffice/actions).

| Workflow | Schedule | What it prepares |
| --- | --- | --- |
| [Homebrew](.github/workflows/update-formula.yml) | 04:23 UTC | `Formula/mdoffice.rb` with the macOS and Linux downloads and checksums |
| [WinGet](.github/workflows/update-winget.yml) | 04:41 UTC | Three YAML files for the Windows x64 executable |

The built-in GitHub token handles read access. When the formula matches or
Microsoft already has the version, the corresponding job finishes without
writing anything. For an open PR, the jobs compare the proposed files with
the latest release. A changed checksum produces a warning and corrected
files for the maintainer to review.

**Without a write token**, a new update appears under **Artifacts** on the
workflow run. Download `homebrew-formula` and put `mdoffice.rb` in `Formula/`,
or extract `winget-manifests` under `manifests/` in the
[WinGet fork](https://github.com/markdown-office/winget-pkgs). Open a pull
request for the generated files. The warning in the run identifies this
manual step.

For a new WinGet branch, start from Microsoft’s current `master` or a fork
commit that is already an ancestor of it. Review the comparison against
`microsoft/winget-pkgs:master` before submitting. Only the three files under
`manifests/m/markdown-office/mdoffice/<version>/` should appear. An artifact
contains the files but cannot check which branch you put them on.

## Optional automatic pull requests

To have the jobs open pull requests for you, a maintainer can configure one
[fine-grained personal access token](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens).

1. Choose `markdown-office` as the resource owner and set an expiration date.
2. Select only `homebrew-mdoffice` and `winget-pkgs` in that organization.
3. Give **Contents** and **Pull requests** read and write access.
4. Save the token as `DISTRIBUTION_TOKEN` in this tap’s
   [Actions secrets](https://github.com/markdown-office/homebrew-mdoffice/settings/secrets/actions).
   Renew it before it expires. A separate `WINGET_TOKEN`, if configured, takes
   precedence for the fork.

The Homebrew PR targets this tap. WinGet stages the manifest in the
organization’s fork. A maintainer reviews the branch and submits it to
[Microsoft](https://github.com/microsoft/winget-pkgs). Keep the branch until
Microsoft has merged the update, then close the staging PR. The workflow
stops if the fork’s default branch contains changes absent from Microsoft’s
branch. Neither job merges pull requests.

## The release assets

The formula is written for the assets the release workflow publishes, and the
names are fixed here because the formula is generated from them:

| Asset | |
| --- | --- |
| `mdoffice-<version>-macos-arm64` | macOS, Apple silicon |
| `mdoffice-<version>-macos-x86_64` | macOS, Intel |
| `mdoffice-<version>-linux-x86_64` | Linux, x86-64 |
| `mdoffice-<version>-linux-aarch64` | Linux, ARM |
| `mdoffice-<version>-windows-x64.exe` | Windows, x64 — the one the `winget` manifest installs |
| `SHA256SUMS` | the checksums of the release's assets |

The URLs are of the form

```
https://github.com/markdown-office/mdoffice/releases/download/v<version>/<asset>
```

`tools/update-formula.sh` computes the checksums from the downloads and compares
them with `SHA256SUMS` before it writes the formula, so a release whose sums
file disagrees with its assets is refused rather than installed. A release whose
assets are named otherwise is refused too, and the script says which asset it
looked for.

## A formula, not a cask

`mdoffice` is a command, and it is a formula. Homebrew re-adds the quarantine
flag to what a **cask** downloads, because a cask's payload is an application
bundle that has to be opened; a formula installs into `$(brew --prefix)/bin` and
has no bundle. As a cask, `mdoffice` would give every user a Gatekeeper dialog
over a program that has no application.

The macOS binary is ad-hoc signed and not notarised, so it needs no quarantine
flag to run:

- **Installed from this tap.** Homebrew does not quarantine what it downloads,
  and the binary is signed, so it runs.
- **Downloaded from the release page with a browser.** The browser sets the
  quarantine flag, and macOS asks. Remove it before running the program:

  ```bash
  xattr -d com.apple.quarantine mdoffice
  ```

- **Downloaded with `curl`.** `curl` does not set the flag, and the program
  runs.

## The files

| | |
| --- | --- |
| `Formula/mdoffice.rb` | the formula, written by the update script |
| `tools/update-formula.sh` | writes the formula from the latest release |
| `tools/test-update-formula.sh` | checks the update script against a release that is not a release |
| `tools/update-winget-manifest.sh` | writes the `winget` manifest from the latest release |
| `tools/test-update-winget-manifest.sh` | checks that script against a release that is not a release |
| `tools/fake-curl.sh` | the GitHub the manifest test is run against |
| `.github/workflows/update-formula.yml` | runs the script and opens the pull request |
| `.github/workflows/update-winget.yml` | writes the manifest and opens the pull request against the fork |
| `.github/workflows/ci.yml` | parses the formula and runs the tests on every push |
