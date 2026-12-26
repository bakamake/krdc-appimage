# KRDC AppImage

从 [KDE KRDC](https://invent.kde.org/network/krdc) 上游源码构建（启用 VNC、RDP、SPICE 及 SSH 隧道支持），用 [Anylinux-AppImages](https://github.com/pkgforge-dev/Anylinux-AppImages) 的 quick-sharun 打包。

在已配置 `archbox` 的环境中执行：

```sh
./build-krdc.sh
```

产物生成在本目录。AppImage 作为 GitHub Release 附件发布，不加入 Git 仓库。
