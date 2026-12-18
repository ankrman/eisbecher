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
