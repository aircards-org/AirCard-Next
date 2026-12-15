# NOTICE

AirCard Next 以 GPL-3.0 发布（见 LICENSE）。

本项目基于开源项目 **Facet**（https://github.com/huami1314/Facet，作者 huamidev，GPL-3.0）的功能设计：钱包卡面管理（扫描、裁剪、应用、备份还原）与系统自定义工具集（应用图标、角标、状态栏、相机选项、系统选项、通话提示音、快捷指令/小组件、主屏幕刷新、日志）。

Facet 上游致谢的项目：hotd0g（lostfnm / Simon Münch，GPL-3.0）、blobswap（YangJiiii / rooootdev）、NeoSpring（rooootdev，GPL-3.0）、AirBeep（LinkPass888）、Nugget（leminlimez）。

与 Facet 的关系与修改说明（GPL §5）：

- AirCard Next 是独立工程，新增 Aircards.org 商城 WebView 壳、JS Bridge、原生已购卡面与一键应用流程、CI/Release 流水线。
- v0.1 的卡面写入为本项目自有实现（无沙盒环境直读直写 + 能力探测降级），未包含 Facet 源码；后续若 vendor Facet 代码，将保留其版权头并在此标注修改。
- 分发二进制（IPA）时，同一 Release 附对应版本源码包，满足 GPL-3.0 源码提供要求。
