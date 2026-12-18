# eisbecher

Scoop bucket for [Scoop](https://scoop.sh), the Windows command-line installer.

#### General checks

[![Tests](https://github.com/ankrman/eisbecher/actions/workflows/ci.yml/badge.svg)](https://github.com/ankrman/eisbecher/actions/workflows/ci.yml) [![Excavator](https://github.com/ankrman/eisbecher/actions/workflows/excavator.yml/badge.svg)](https://github.com/ankrman/eisbecher/actions/workflows/excavator.yml) [![CodeQL](https://github.com/ankrman/eisbecher/actions/workflows/github-code-scanning/codeql/badge.svg)](https://github.com/ankrman/eisbecher/actions/workflows/github-code-scanning/codeql)

#### Custom checks

[![Update MobaXterm](https://github.com/ankrman/eisbecher/actions/workflows/update-mobaxterm.yml/badge.svg)](https://github.com/ankrman/eisbecher/actions/workflows/update-mobaxterm.yml)


## How do I install these manifests?

Add the bucket...

```pwsh
scoop bucket add eisbecher https://github.com/ankrman/eisbecher
```

 ...and install a manifest:

```pwsh
scoop install eisbecher/<manifestname>
```

Available manifests are in the [bucket](https://github.com/ankrman/eisbecher/tree/master/bucket) folder.

## Manifest notes

Some manifests need a short note beyond the app name. New notes go in the table below as new rows.

| Manifest | Note |
|----------|------|
| `remote-desktop-manager` | Current release (rdm). Updated automatically by the Excavator workflow. |
| `remote-desktop-manager-em` | Extended Maintenance release (rdm-em). Follows the Devolutions LTS channel and is updated automatically. |
| `remote-desktop-manager-eem` | Version prior to Extended Maintenance (rdm-eem), currently 2026.2.25.0. Pinned on purpose, so it is not updated automatically. |

## Custom checks

Some manifests cannot be updated by the Excavator workflow, for example when the download URL changes in a way Scoop cannot derive from the version. These manifests have a dedicated workflow and script. New custom checks go in the table below as new rows.

| Manifest | Workflow | Script | Schedule | Note |
|----------|----------|--------|----------|------|
| `mobaxterm-portable` | `.github/workflows/update-mobaxterm.yml` | `scripts/Update-MobaXterm.ps1` | Daily at 06:40 UTC | Reads the download page, updates version, url and hash, commits to `master` when the version changes. The manifest has no `autoupdate` block on purpose. |

To add a custom check:

1. Add a script under `scripts/` that updates the manifest.
2. Add a workflow under `.github/workflows/` that runs the script and commits changes.
3. Add a row to the table above.
4. Add a badge for the workflow under the "Custom checks" heading at the top of this README.
