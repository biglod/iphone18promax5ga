# iphone18promax5ga（运营商 5GA 助手）

iPhone 运营商 5G / 5GA 参数配置工具（支持 iPhone 17 系列与美版 18 Pro Max X80 完整模式，以及 iPhone 14/15/16 高通兼容模式）。纯本地运行，无联网上报。

[![Latest Release](https://img.shields.io/github/v/release/biglod/iphone18promax5ga?label=Release)](https://github.com/biglod/iphone18promax5ga/releases/latest)
[![Build Unsigned IPA](https://github.com/biglod/iphone18promax5ga/actions/workflows/build-ipa.yml/badge.svg)](https://github.com/biglod/iphone18promax5ga/actions/workflows/build-ipa.yml)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-blue.svg)](LICENSE)
![iOS 15.0+](https://img.shields.io/badge/iOS-15.0%2B-lightgrey.svg)

[支持机型](#支持机型与运营商) · [下载安装](#下载安装) · [使用步骤](#使用步骤) · [更新摘要](#当前版本更新v147-build-20) · [常见问题](#常见问题与自救) · [诊断反馈](#诊断与反馈) · [版权声明](#风险版权声明与开源致谢)

> **版权提示**：唯一官方仓库 [`biglod/iphone18promax5ga`](https://github.com/biglod/iphone18promax5ga)，作者 `biglod`（`biglod@163.com`），以 **GPL-3.0-or-later** 开源；从未授权任何第三方收费代刷、倒卖或冒充原创。转载、引用或分发前请阅读 [STATEMENT.md](STATEMENT.md)，完整权属与版本 SHA-256 核验见 [EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md)。

> **2026-12-30 · 诊断更新（尚未发布）**：以下使用步骤对应当前源码，与 v1.4.7 安装包的界面有所不同。配置字段匹配不代表已经注册 5G、正在聚合或通话正常。

## 支持机型与运营商

App 主页顶部「机型模式胶囊」会自动检测并匹配以下三档（仅按硬件与现有运营商包/PRI 判定）：

| 模式 | 对应机型（`hw.machine`） | 行为说明 |
| --- | --- | --- |
| **X80 完整模式** | iPhone 17（`18,3`）、17 Pro（`18,1`）、17 Pro Max（`18,2`）、美版 18 Pro Max（`19,3`） | 按 `6.2.162` PRI 与 `74.0.2` 配置核对；本修订暂停兜底还原 |
| **老高通兼容模式** | iPhone 14（`14,7`）、14 Plus（`14,8`）、14 Pro（`15,2`）、14 Pro Max（`15,3`）、15（`15,4`）、15 Plus（`15,5`）、15 Pro（`16,1`）、15 Pro Max（`16,2`）、16（`17,3`）、16 Plus（`17,4`）、16 Pro（`17,1`）、16 Pro Max（`17,2`） | **不写入 PRI、不改动任何软链**，仅原地开启 SA / VoNR / `NRCA`；**不支持**官方 X80 兜底还原 |
| **硬拦截（不支持）** | iPhone 16e（`17,5`，C1）、iPhone Air（`18,4`，C1X）、iPhone 18 Pro（`19,2`，暂按 C2 拦截）、iPhone 13 及更早与其他未核验机型 | 硬拦截写入、兜底还原与跨机型备份导入 |

- **运营商现状**：四家均有正常可用样本——中国移动（46000，n41 跑出 5GA）、中国广电（46015）已实测；中国联通、中国电信已有社区用户正常可用反馈（不同地区、号段或卡贴环境可能存在差异）。
- **有锁机前提**：美版**有锁**机器仍需配合原有可用的卡贴/解锁环境，**本工具不破解运营商网络锁**。

## 下载安装

已发布版本：**`v1.4.7 (build 20)`**（纯未签名 IPA，Xcode 26.6 + `iPhoneOS26.5.sdk` 编译，iOS 15.0+，已内置 `LICENSE` / `NOTICE.txt` / `STATEMENT.md`）：

- **Release 页面**：[运营商5GA助手 v1.4.7 (build 20)](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.7)（`2026-12-30 13:43:14 UTC+8` 发布，资产于 `16:41:23` 热更新替换）
- **浏览器直链**：[Operator5GA_1.4.7_b20_sdk26.5_unsigned.ipa](https://github.com/biglod/iphone18promax5ga/releases/latest/download/Operator5GA_1.4.7_b20_sdk26.5_unsigned.ipa)
- **文件大小 / SHA-256**：`966,899` 字节 / `b0e651ff3f6e71c57640064d705e180a868fbb97fb303236f10f84e1e5594b97`
- **CI 自动构建**：[GitHub Actions（Build Unsigned IPA）](https://github.com/biglod/iphone18promax5ga/actions/workflows/build-ipa.yml)

> 历史版本下载与全部 commit / SHA-256 核验清单请见 [Releases](https://github.com/biglod/iphone18promax5ga/releases) 与 [docs/EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md)；`v1.3.4～v1.3.9` 已全部弃用下架，早期回退基线 `v1.3.3` 未签名包亦保留在 [`packages/Operator5GA_1.3.3_unsigned.ipa`](packages/Operator5GA_1.3.3_unsigned.ipa)。

## 使用步骤

- **选网**：在「设置 → 蜂窝网络 → 对应号码或蜂窝数据选项 → 语音与数据」选择系统提供的「启用 5G」「自动 5G」或「4G / LTE」。不需要在助手中更改配置。
- **看网络**：首页按 iOS 数据服务标识显示制式。数据线路不明确时不猜卡号。NR、NSA 和 NRCA 字段均不能单独证明正在使用 5G-A。
- **看配置**：只看当前 carrier 引用；存在的 operator 引用也须能核对。状态刷新不申请额外权限。系统未开放读取时显示无法核对，不等于掉线。USB 的 status 同样只读。
- **保护另一条线路**：在首页确认更改和按卡恢复前，会检查当前引用和版本。X80 同网目录中出现非 74.0.2 或未知版本时也会停止。两卡同网且 PLMN 偏好不同时不从首页更改。备份页暂停批量兜底和强力重置。整包恢复和已有 USB 操作不属于首页检查范围。
- **删除 App 前**：在「安全备份与恢复」点选备份 →「导出到文件」，保存到助手目录之外并在「文件」里确认存在。备份可能含线路标识，请勿公开分享。
- **离线回归**：macOS 安装命令行工具后，在仓库根目录执行 `sh scripts/test_network_status.sh > /dev/null`。只运行 Foundation 诊断测试，涵盖四家主底稿、长文件名、旧文件残留、服务切换、版本冲突和精简广电样本。

## 当前版本更新（v1.4.7 build 20）

相对 `v1.4.5` 的主要改动：

- **三档机型/基带分级适配 + 主页机型胶囊**：新增老高通 14/15/16 Overlay-only 兼容模式（保留原生 PRI 与软链），拦截 C1 / C1X / C2 与 ≤iPhone 13；紧急热更新修复美版 `iPhone19,3` / `18,x` 搭载旧运营商包（如 `72.0.1`）误降级的问题。
- **备份与恢复链路加固**：恢复前统一自动存 `pre_restore_*` 安全点；双卡同运营商弹窗选择是否连同共享 Overlay 恢复；校验全部写入/解锁返回值并保持公共目录 `0755` 未锁；清单升级 `v7`（含 `hw_machine`、`is_dirty_baseline`）、强制非空 SHA-256 并拦截跨机型导入。
- **分类直达问题指南与一屏摘要**：问题指南重构为分组列表（底部内置素材自检/设置/备份/日志快捷按钮）；生成 15～22 行 `diag_summary_latest.txt`（默认 Tab 切为 `摘要 / 体检 / 执行 / 启动 / 异常`），支持一键导出完整诊断包，`engine_log.txt` 加日期改尾留滚动，`boot_trace.log` 加 `256 KB` 上限。
- **`Assets.car` 无损瘦身与安全修复**：`actool` 启用 `--target-device iphone --optimization space`，包体由 `1,126,245` B 降至 **`966,899` B**；同步修复赞赏页回调野指针隐患、`_lastGrantOK` 原子性与回滚顺序。

完整历史变更记录见 [CHANGELOG.md](CHANGELOG.md)。

## 常见问题与自救

| 反馈问题 | 原因说明与解决办法 |
| --- | --- |
| **蜂窝制式暂时回到 LTE** | 看系统的语音与数据选择，以及离开弱覆盖区域后能否重新注册。 |
| **当前配置不可读** | 助手不能确认文件状态。用系统蜂窝网络页面和实际通话、数据判断。 |
| **双卡通话后无法联网** | 核对两条线路和默认数据号码；持续无服务时联系运营商核实注册情况。 |
| **内置素材校验失败** | 停止更改配置，保留已有备份。 |

## 诊断与反馈

- **无需数据线（推荐）**：打开 App 右上角 **「日志」→ 点「体检」**，自动生成 15～22 行 **`摘要`（`diag_summary_latest.txt`）**。日志页共 5 个 Tab：`摘要 / 体检 / 执行 / 启动 / 异常`（有摘要时默认打开「摘要」）。
  - 群聊/酷安/Issue 反馈：直接点 **「复制」** 粘贴一屏摘要，不易被截断（**提交前请自行打码敏感信息**）。
  - 需完整排查信息：点右上角分享按钮 → **「导出完整诊断包（推荐）」**。
- **数据线 USB 通道**（保持 App 前台亮屏，Bundle ID 为 `com.cbn5g.helper.orbitb7636514`）：
  - 沙盒 `Documents/` 下可读取：`diag_summary_latest.txt`（一屏摘要）、`deep_diag_latest.txt`（深度体检）、`engine_log.txt`（执行日志）、`boot_trace.log` / `boot_trace_prev.log`（启动轨迹）、`exception_last.txt`（上次异常）。
  - 示例命令：
    ```bash
    pymobiledevice3 apps pull com.cbn5g.helper.orbitb7636514 Documents/diag_summary_latest.txt ./diag_summary_latest.txt
    pymobiledevice3 apps pull com.cbn5g.helper.orbitb7636514 Documents/engine_log.txt ./engine_log.txt
    ```
- **提交反馈**：[新建 Issue](https://github.com/biglod/iphone18promax5ga/issues/new/choose)（已提供反馈模板）。

## 原理简述

首页按系统报告的数据服务显示网络制式，系统报告变化时刷新。卡片上的版本和字段来自当前可读的配置引用，支持含自定义长名的文件。没有足够证据时，主页只允许查看，不会因目录里有旧文件而显示已匹配。

本地回放只核对配置和显示逻辑。信号、通话和删除助手后能否重新注册，仍取决于设备、线路和实网。

## 风险、版权声明与开源致谢

- **风险声明**：修改系统运营商配置可能导致短暂无服务或配置回滚，虽内置自动备份与回滚保护，**刷机风险自负**。iOS 大版本升级或抹除设备后配置可能被还原，请勿在配置异常时强行升级系统。
- **GPL-3.0-or-later 与转载规范**：本项目整体以 **GPL-3.0-or-later** 发布（详见 [LICENSE](LICENSE)、[NOTICE.txt](NOTICE.txt) 与完整声明 [STATEMENT.md](STATEMENT.md)）。
  - 复制、修改、打包、预装或收费分发本工具（含安装包），必须完整保留版权声明、`LICENSE`、`NOTICE.txt` 及界面署名，标明改动与日期，并按 GPL-3.0 第 6 条提供对应源代码；违约者按第 8 条自动终止授权。
  - 视频引用与评测请在简介、字幕、置顶评论或口播显著标注：`项目：iphone18promax5ga，作者：biglod，仓库：https://github.com/biglod/iphone18promax5ga`，严禁冒充原创或使用「独家破解」「永久免卡贴解锁」等误导表述。
  - 侵权整改/维权联系：`biglod@163.com` / [GitHub Issues](https://github.com/biglod/iphone18promax5ga/issues)。
- **第三方致谢**：
  - [**hotd0g**](https://github.com/lostfnm/hotd0g) — by Simon Münch ([@lostfnm](https://github.com/lostfnm)), GPL-3.0-or-later
  - [**worse_query / WQ Files (WQAccess)**](https://github.com/forcequitOS/worse_query) — by Taj C ([@forcequitOS](https://github.com/forcequitOS)), GPL-3.0-or-later
  - 运营商 Bundle / Overlay 软链与配置适配思路参考自 **CarrierLab** 等社区开源项目。

## 文档索引

- **用户与维权**：[CHANGELOG.md](CHANGELOG.md) · [STATEMENT.md](STATEMENT.md) · [docs/EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md) · [LICENSE](LICENSE) · [NOTICE.txt](NOTICE.txt)
- **开发与协作**：[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) · [docs/PITFALLS.md](docs/PITFALLS.md) · [AGENTS.md](AGENTS.md)
