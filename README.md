# iphone18promax5ga（运营商 5GA 助手）

美版 iPhone 18 Pro Max 运营商 5G / 5GA 参数配置工具。

> **说明**：旧版 `v1.3.4～v1.3.9` 已全部弃用；当前 **v1.4.0 (build 14)** 是基于稳定基线 `v1.3.3` 重新梳理与精简修复后的正式版本。

- **已实测**：中国移动（46000，n41 频段跑出 5GA）、中国广电（46015）5GA 正常激活与驻留。
- **适配备用（未经真机插卡实测）**：中国联通、中国电信按相同原理完成官方参数适配，不保证所有环境可用。
- **适用前提**：美版**有锁**机器仍需配合原有可用的卡贴/解锁环境，**本工具不破解运营商网络锁**。

## 未签名安装包下载
- **v1.4.0 (build 14)（推荐，纯未签名）**：
  - Release 页面：[运营商5GA助手 v1.4.0 (build 14)](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.0)
  - 浏览器直链：[Operator5GA_1.4.0_b14_unsigned.ipa](https://github.com/biglod/iphone18promax5ga/releases/latest/download/Operator5GA_1.4.0_b14_unsigned.ipa)（`531,173` 字节，SHA-256：`7053c7db55a9f114941bfbfa280a74c130e551f84ea70d2eb1c8cbf73b50458b`）
  - CI 自动构建：[Actions 构建页](https://github.com/biglod/iphone18promax5ga/actions/workflows/build-ipa.yml)
- 历史稳定版备用：[Operator5GA_1.3.3_unsigned.ipa](https://github.com/biglod/iphone18promax5ga/raw/refs/heads/main/packages/Operator5GA_1.3.3_unsigned.ipa)

### v1.4.0 (build 14) 更新说明
旧版 `1.3.4～1.3.9` 已全部弃用，本版基于 `1.3.3` 干净重做，建议直接覆盖升级（同包名，备份不丢）：

1. 移动/联通/电信/广电四家全部打开设置里的「独立 5G」开关，保留 5GA（广电软链变 `74.0.2` 也能开了）
2. 补齐广电官方底稿缺失的 42 个 `IMSConfig` 参数
3. 修复移动非 `46000` 号段能上网但打不了电话 / 无法接收短信（去掉硬编码 `mnc000`，改跟官方动态匹配）
4. 修复双卡同运营商副卡漏写卡 LTE（如双卡移动只有一张卡有 5GA）的 Bug，以及 `/var/mobile` 路径漏判
5. 新增「安全备份与恢复」：手动备注备份、SHA-256 校验、导出/导入、恢复前自动留安全点，兼容旧备份
6. 新增微信赞赏码（支付宝/微信可切换），精简界面文案

**用法 / `1.3.6～1.3.9` 变 LTE 救回步骤**：
覆盖安装 → 先在「安全备份与恢复」新建一份备份 → 确认「更改→PLMN 归属域」为「自动」→ 点「开启 5G/5GA」→ 手动关机等 10 秒再开机。
（要是还不行，在备份管理里先恢复最早的 `[基线]` 重启后再开。）

纯未签名包，用自己 Apple ID 自签，请勿使用他人代签。

### v1.3.3 更新说明
- **修复部分号码「能上网但打不了电话」（PLMN / IMS 归属域适配）**：旧版在读取不到 SIM 码时会把联通 IMS 语音域名兜底写死为 `ims.mnc001.mcc460.3gppnetwork.org`（对应 `46001`），导致归属 `46009` 等其他 PLMN 的号码注册不上语音域、电话打不出去。本版默认「自动」模式不再硬编码该域名，保留官方原生 IMS 配置，由系统按 SIM 卡真实 IMSI 自动匹配归属域。
- **新增手动 PLMN 归属域选项**：点击卡片右上角「更改」→「PLMN 归属域」，可按运营商切换：联通 `46001 / 46006 / 46009 / 46010`、CUniq HK `45407`、移动 `46000 / 46002 / 46007 / 46008`、电信 `46011 / 46003 / 46005`。手动指定后会同步对齐 `CarrierDomain`、`SupportedSIMs` 及本卡 Overlay 软链指向，卡片副行会显示当前 PLMN。选定后需重新点「开启 5G/5GA」写入并关机重启生效。
- **修复「问题指南」只有点四个字才可点击的问题**：现整张「问题指南」卡片任意位置点击均可打开；指南正文同步新增「能上网但打不了电话（VoLTE / VoNR）怎么办？」排查指引。
- 继续沿用上一版的写入兼容修复（同目录临时文件写入后原子替换兜底，解决部分设备原生 Overlay 文件属主为 `root` 时报 `Permission denied (errno 13)` 的问题）及写前快照、失败自动回滚保护。
- 请使用爱思助手 Apple ID 签名、AltStore / SideStore 等方式**使用你自己的账号自签**后安装。
- 请勿下载或使用他人证书代签的安装包（个人证书绑定设备 UDID，他人代签包既装不上也可能被篡改，并涉及隐私泄露）。

## 原理简述
美版 iPhone 18 Pro Max 采用与 iPhone 17 系列相同的 X80 基带。
本工具利用 hotd0g / worse_query 获取系统运营商配置目录的临时访问权限，在**不修改基带固件、不破坏系统签名**的前提下：
1. 写入匹配基带的官方 **PRI** 文件（6.2.162）及配套官方签名；
2. 以官方 74.0.2 IPCC（`carrier.plist` 与 `overrides` 递归深度合并）还原纯净配置底稿，完整保留 `IMSConfig.Signaling` 官方 IMS 信令参数；
3. 将 `73.0` 与 `74.0.2` Overlay 统一写入，并保持原生运营商 Bundle 软链指向；
4. 开启目录防回写锁，写入完成后持久保存在系统中，App 签名 7 天到期也不影响已生效配置。

许多旧工具（基于 CarrierLab / LockIPCC 思路）虽已能触发部分 5G 参数，但因缺乏完整的国内运营商 IMS 信令参数适配，IMS 注册与 IPv6 承载协商异常，常表现为开关飞行模式闪现一下 5G 后掉回 4G。本工具通过完整官方配置与官方 PRI 对齐大幅改善驻留稳定性。

## 使用方法
1. 用你自己的 Apple ID 自签 `Operator5GA_1.4.0_b14_unsigned.ipa`（从 Releases 下载）并安装（证书 7 天有效足够完成写入）。
2. 打开 App（纯本地运行，无任何联网上报），主页自动识别卡 1 / 卡 2 运营商。
3. 点击对应卡片 **「开启 5G/5GA」**，工具会在写入前自动备份原配置并显示进度。若出现能上网但打不了电话，可先在右上角「更改」→「PLMN 归属域」切换归属域后再写入。
4. 写入成功后 **手动关机再开机**（滑动关机，等屏幕全黑约 10 秒后再按电源键开机）。
5. 开机后进入「设置 → 蜂窝网络 → 对应 SIM → 蜂窝数据选项（语音与数据）」，选择「启用 5G」或「自动 5G」，等待 1～2 分钟网络注册。
6. 如需还原：点击对应卡片的「恢复配置」（单卡独立恢复，不回滚另一张卡的配置），再手动关机重启。

## 调试与日志
App 内置数据线 USB 日志通道（保持 App 在前台运行）：
- 沙盒 `Documents/engine_log.txt`：工具执行日志。
- 沙盒 `Documents/deep_diag_latest.txt`：详细配置体检报告（可在 App「日志 → 体检 → 生成体检」生成）。
- 可使用 `pymobiledevice3 apps pull <bundle_id> Documents/engine_log.txt ./engine_log.txt`（house_arrest 方式）或 Xcode / 爱思文件管理读取。

## 风险声明
- 修改系统运营商配置存在导致短暂无服务、配置回滚等风险；工具虽提供自动备份与失败回滚，但**刷机风险自负**。
- iOS 系统大版本升级、抹除设备后配置可能被还原或失效，请勿在配置异常时强行升级系统。

## 开源协议与第三方致谢
本项目包含并修改了 GPL-3.0-or-later 开源组件，整体以 **GPL-3.0-or-later** 协议发布（详见 `LICENSE` 与 `NOTICE.txt`）：

- **hotd0g** — by Simon Münch ([@lostfnm](https://github.com/lostfnm)), GPL-3.0-or-later  
  来源：https://github.com/lostfnm/hotd0g
- **worse_query / WQ Files (WQAccess)** — by Taj C ([@forcequitOS](https://github.com/forcequitOS)), GPL-3.0-or-later  
  来源：https://github.com/forcequitOS/worse_query
- 运营商 Bundle / Overlay 软链与配置适配思路参考自 **CarrierLab**、**LockIPCC** 等社区开源项目。

作者未授权任何第三方收费代刷或倒卖本工具。二次使用与分发请遵循 GPL-3.0 协议并保留上述原作者署名与许可证。
