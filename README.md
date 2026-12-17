# eisbecher

[![Tests](https://github.com/ankrman/eisbecher/actions/workflows/ci.yml/badge.svg)](https://github.com/ankrman/eisbecher/actions/workflows/ci.yml) [![Excavator](https://github.com/ankrman/eisbecher/actions/workflows/excavator.yml/badge.svg)](https://github.com/ankrman/eisbecher/actions/workflows/excavator.yml)

Scoop bucket for [Scoop](https://scoop.sh), the Windows command-line installer.

## How do I install these manifests?

Add the bucket and install a manifest:

```pwsh
scoop bucket add eisbecher https://github.com/ankrman/eisbecher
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

## How do I contribute new manifests?

1. Create a new manifest by copying an existing file from `bucket/` to
   `bucket/<app-name>.json` and adapting it.
2. Check the manifest with the scripts in `bin/` (for example `checkhashes.ps1`
   and `checkurls.ps1`).
3. Commit and push the change.

To make a new manifest contribution, please read the [Contributing
Guide](https://github.com/ScoopInstaller/.github/blob/main/.github/CONTRIBUTING.md)
and [App Manifests](https://github.com/ScoopInstaller/Scoop/wiki/App-Manifests)
wiki page.
