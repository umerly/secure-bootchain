# meta-volcano

The project's own Yocto layer: recipes, bbappends and configuration specific to this secure boot chain, kept separate from the upstream layers (oe-core, meta-openembedded, meta-st-*). Changes to upstream components go here as `.bbappend` files, never as edits inside the upstream submodules.

## Layer information

| | |
|---|---|
| Collection name | `volcano` |
| Priority | `10` (above the ST layers, which use 5 to 7) |
| Compatible with | Scarthgap |
| Depends on | `core`, `stm-st-stm32mp` (meta-st-stm32mp), `st-openstlinux` (meta-st-openstlinux) |

The layer is listed in `yocto/conf/bblayers.conf`. Check it is active from `make shell`:

```bash
bitbake-layers show-layers
```

## Layout

Recipes follow the usual `recipes-<category>/<name>/<name>_<version>.bb` layout, which `conf/layer.conf` picks up automatically:

```
meta-volcano/
└── conf/
    └── layer.conf
```

Typical additions:

| Path | For |
|---|---|
| `recipes-bsp/tf-a/tf-a-stm32mp_%.bbappend` | Changes to TF-A |
| `recipes-security/optee/optee-os-stm32mp_%.bbappend` | Changes to OP-TEE |
| `recipes-bsp/u-boot/u-boot-stm32mp_%.bbappend` | Changes to U-Boot |
| `recipes-kernel/linux/linux-stm32mp_%.bbappend` | Kernel config fragments and patches |
| `recipes-core/images/` | The project's own image recipes |

## License

Covered by the repository's [LICENSE](../../../LICENSE) (GPLv3). Recipes declare the license of the software they build in their own `LICENSE` field.
