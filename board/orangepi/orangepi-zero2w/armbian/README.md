# Armbian

To use this extension script place it at the following location in the armbian build system:

```bash
./userpatches/extensions/mdboot.sh
```

To compile Armbian for Orange Pi Zero 2W with this extension enabled, run the following command:

```bash
./compile.sh BOARD=orangepizero2w RELEASE=trixie BUILD_DESKTOP=no BUILD_MINIMAL=yes KERNEL_CONFIGURE=no ENABLE_EXTENSIONS="mdboot"
```

The armbian build repository has been checked out from the following hash:

```log
4a09ca32ab703cc8f175513dd85632d48c09bf86
``` 
