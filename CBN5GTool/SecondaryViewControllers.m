/*
 * iphone18promax5ga (Operator 5GA Helper / 运营商5GA助手)
 * Copyright (C) 2026 biglod <biglod@163.com>
 * Official Repository: https://github.com/biglod/iphone18promax5ga
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * This file is part of Operator 5GA Helper, distributed under the GNU General
 * Public License v3.0 or later (see LICENSE and NOTICE.txt in the repository).
 * Third-party components in Vendor/WQAccess remain under their respective authors'
 * copyrights (see NOTICE.txt).
 *
 * Redistribution or modification (including commercial/bundled distribution)
 * must preserve all copyright/license notices and provide Corresponding Source
 * per GPL-3.0 Sections 4-6. Misrepresenting origin or removing legal notices
 * terminates the license per Section 8 and may violate applicable law.
 */

#import "SecondaryViewControllers.h"
#import "UIHelpers.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"
#import <objc/message.h>

#pragma mark - 文本详情页（问题指南 / 开源协议与版权声明）

@implementation TextDetailViewController {
    NSString *_contentText;
    NSString *_actionTitle;
    void (^_actionHandler)(UIViewController *vc);
    SA_AmbientBackdropView *_backdrop;
}

- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText {
    return [self initWithTitle:title reportText:reportText actionTitle:nil actionHandler:nil];
}

- (instancetype)initWithTitle:(NSString *)title
                   reportText:(NSString *)reportText
                  actionTitle:(nullable NSString *)actionTitle
                actionHandler:(nullable void (^)(UIViewController *vc))actionHandler {
    self = [super init];
    if (self) {
        self.title = title;
        _contentText = reportText ?: @"";
        _actionTitle = actionTitle;
        _actionHandler = [actionHandler copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    _backdrop = SA_InstallAmbientBackdrop(self.view);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShare)];

    UITextView *tv = [[UITextView alloc] init];
    tv.editable = NO;
    tv.alwaysBounceVertical = YES;
    tv.backgroundColor = [UIColor clearColor];
    tv.textContainerInset = UIEdgeInsetsMake(18, 18, (_actionTitle.length ? 88 : 32), 18);
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tv];
    [NSLayoutConstraint activateConstraints:@[
        [tv.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [tv.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [tv.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [tv.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    [self setContentScrollView:tv forEdge:NSDirectionalRectEdgeAll];

    if (_actionTitle.length && _actionHandler) {
        UIButton *actBtn = MKCfgBtn(_actionTitle, @"arrow.right.circle.fill", YES, CBNBlue(), [UIColor whiteColor], 16);
        [actBtn.heightAnchor constraintEqualToConstant:48].active = YES;
        [actBtn addTarget:self action:@selector(onBottomAction) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:actBtn];
        [NSLayoutConstraint activateConstraints:@[
            [actBtn.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
            [actBtn.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
            [actBtn.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-14]
        ]];
    }

    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] init];
    UIFont *titleF = [UIFont systemFontOfSize:18 weight:UIFontWeightBold];
    UIFont *headF  = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    UIFont *bodyF  = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    for (NSString *line in [_contentText componentsSeparatedByString:@"\n"]) {
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.lineSpacing = 4;
        if ([line hasPrefix:@"# "]) {
            ps.paragraphSpacing = 8;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", [line substringFromIndex:2]] attributes:@{NSFontAttributeName: titleF, NSForegroundColorAttributeName: CBNInk(), NSParagraphStyleAttributeName: ps}]];
        } else if ([line hasPrefix:@"## "]) {
            ps.paragraphSpacingBefore = 10;
            ps.paragraphSpacing = 4;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", [line substringFromIndex:3]] attributes:@{NSFontAttributeName: headF, NSForegroundColorAttributeName: CBNBlue(), NSParagraphStyleAttributeName: ps}]];
        } else {
            ps.paragraphSpacing = 4;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", line] attributes:@{NSFontAttributeName: bodyF, NSForegroundColorAttributeName: CBNInk(), NSParagraphStyleAttributeName: ps}]];
        }
    }
    tv.attributedText = attr;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_backdrop stopAmbientMotion];
}

- (void)onShare {
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[_contentText] applicationActivities:nil];
    av.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:av animated:YES completion:nil];
}

- (void)onBottomAction {
    if (_actionHandler) _actionHandler(self);
}

@end

#pragma mark - 分类问题指南（按症状直达 + 快捷操作按钮）

@implementation GuideViewController {
    NSString *_initialTopicId;
    BOOL _didAutoOpen;
    NSArray<NSDictionary *> *_sections;
    SA_AmbientBackdropView *_backdrop;
}

- (instancetype)initWithInitialTopicId:(nullable NSString *)topicId {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        self.title = @"问题指南";
        _initialTopicId = topicId;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundColor = [UIColor clearColor];
    _backdrop = SA_MakeAmbientBackdropView();
    self.tableView.backgroundView = _backdrop;
    self.tableView.separatorColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithWhite:1.0 alpha:0.14] : [UIColor colorWithWhite:0.0 alpha:0.08];
    }];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 62;

    NSDictionary *compat = [[StandaloneEngine sharedEngine] deviceCompatibilityInfo];
    NSString *curModelLine = [NSString stringWithFormat:@"当前设备：%@（%@）\n当前模式：%@",
                              compat[@"friendlyName"] ?: compat[@"machine"] ?: @"未知",
                              compat[@"machine"] ?: @"-",
                              compat[@"reason"] ?: @"-"];

    _sections = @[
        @{
            @"header": @"信号与通话故障",
            @"items": @[
                @{
                    @"id": @"no_5ga",
                    @"title": @"刷完没生效 / 掉 4G / 无 5GA",
                    @"sub": @"关机重启、蜂窝选项与基站覆盖",
                    @"icon": @"antenna.radiowaves.left.and.right",
                    @"color": CBNBlue(),
                    @"actionTitle": @"前往运行日志排查",
                    @"actionKind": @"logs",
                    @"body": @"# 刷完没生效 / 掉 4G / 无 5GA\n\n## 1. 必须手动关机再开机\n长按电源键 + 音量键滑动关机，等屏幕全黑约 10 秒再开机。只开关飞行模式不会重读 PRI。\n\n## 2. 检查蜂窝选项\n请从主屏幕手动打开「设置 → 蜂窝网络 → 对应 SIM → 蜂窝数据选项（语音与数据）」，选「启用 5G」或「自动 5G」，等待 1～2 分钟注册网络。\n\n## 3. 分开看「配置状态」与「蜂窝制式」\n主页上方「当前蜂窝制式」显示的是 iOS 系统实时报告的制式（4G LTE / 5G NSA / 5G NR），不代表物理卡槽序号；即使写入完成或显示 5G NR，是否显示 5GA 仍取决于当地基站是否开通 3CC / 5G-A（如 n41 / n79 多载波聚合）。"
                },
                @{
                    @"id": @"no_service",
                    @"title": @"某张卡突然「无服务」",
                    @"sub": @"开关号码、卡贴重启或恢复本卡",
                    @"icon": @"exclamationmark.triangle.fill",
                    @"color": [UIColor systemOrangeColor],
                    @"actionTitle": @"前往运行日志排查",
                    @"actionKind": @"logs",
                    @"body": @"# 某张卡突然「无服务」\n\n## 排查顺序\n• 第一步：请从主屏幕手动打开「设置 → 蜂窝网络 → 对应号码」，关闭再打开「启用此号码」。\n• 第二步：进入「SIM 卡应用程序（卡贴菜单）」点一次「重启 SIM 卡」，等待 10～20 秒。\n• 第三步：仍无服务，回本 App 主页点对应卡片「恢复配置」，关机等屏幕全黑约 10 秒再开机，等待 1～2 分钟注册网络。"
                },
                @{
                    @"id": @"no_call",
                    @"title": @"能上网但打不了电话",
                    @"sub": @"VoLTE / VoNR 与 PLMN 归属域",
                    @"icon": @"phone.down.fill",
                    @"color": [UIColor systemRedColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 能上网但打不了电话\n\n## 原因\n上网与通话走不同通道，通话需要注册 IMS 语音网，归属域与号码 PLMN 绑定。\n\n## 解决办法\n• 默认自动适配号码归属域（请先保持「自动」模式重新写入并关机等屏幕全黑约 10 秒再开机）。\n• 仍打不了：点卡片右上角「更改」→「PLMN 归属域」，选对应号段（联通 46001/46009，移动 46000/46002/46004/46007/46008，电信 46011/46003/46005），重刷并关机重启测试。\n• 同时确认号码已开通 VoLTE 高清通话业务。"
                },
                @{
                    @"id": @"dual_sim",
                    @"title": @"双卡通话另一卡无服务 / 30 秒掉网",
                    @"sub": @"DSDS 硬件机制与允许切换蜂窝数据",
                    @"icon": @"simcard.2.fill",
                    @"color": [UIColor systemTealColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 双卡通话异常说明\n\n## 1. DSDS 单通机制\niPhone 是双卡双待单通：一张卡通话占住射频时，另一张卡无信号或约 20～30 秒变无服务属正常硬件限制，挂断几秒后自动恢复。\n\n## 2. 必开选项\n设置 → 蜂窝网络 → 蜂窝数据 → 开启「允许切换蜂窝数据」，否则非数据卡通话时两边都会断网，也更容易弹出无法上网提示。\n\n## 3. VoNR 回退\n若电信 / 联通通话时仍断网或挂断后长期无服务，可在「语音与数据」里关闭「独立 5G 语音（VoNR）」回退 VoLTE（保留 5G/5GA 上网）。"
                }
            ]
        },
        @{
            @"header": @"签名、报错与卡贴",
            @"items": @[
                @{
                    @"id": @"signing",
                    @"title": @"签名到期 / 素材异常 / 哈希报错",
                    @"sub": @"重签不影响已生效配置，可一键自检",
                    @"icon": @"checkmark.shield.fill",
                    @"color": CBNGreen(),
                    @"actionTitle": @"一键运行 41 项素材自检",
                    @"actionKind": @"verify_assets",
                    @"body": @"# 签名到期 / 素材异常 / 哈希报错\n\n## 1. 签名到期会掉 5GA 吗？\n不会。配置已写入系统目录并锁定，App 7 天到期打不开也不影响 5G/5GA。需要重新写入或恢复时，用同一 Bundle ID 覆盖重签安装即可（原备份不丢）。\n\n## 2. 提示素材校验失败或哈希不一致\n通常是下载/转存/签名工具丢包或第三方二改包导致。请从官方 GitHub Release 重新下载未签名包并核对 SHA-256，换常用工具（爱思 / AltStore / SideStore / Sideloadly）自签覆盖。"
                },
                @{
                    @"id": @"sticker",
                    @"title": @"卡贴菜单改不动配置",
                    @"sub": @"防回写锁说明与解锁步骤",
                    @"icon": @"lock.fill",
                    @"color": [UIColor systemIndigoColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 卡贴菜单改不动配置\n\n## 原因\n开启 5G/5GA 后会给运营商目录加防回写锁（0555 + uchg），防止系统后台把 5GA 参数覆盖。\n\n## 操作顺序\n需要进卡贴菜单切换运营商或换卡（含 eSIM）时，先回本 App 主页关闭「目录防回写锁」开关（自动解锁为 0755，不会删除已写配置），操作完再重新开启即可；如需彻底回退，再对那张卡点「恢复配置」。"
                }
            ]
        },
        @{
            @"header": @"机型、备份与日志",
            @"items": @[
                @{
                    @"id": @"models",
                    @"title": @"支持机型与推荐模式说明",
                    @"sub": @"全部机型可自选正常/兼容，仅做推荐与高危提示",
                    @"icon": @"iphone",
                    @"color": CBNBlue(),
                    @"actionTitle": @"前往运行日志生成摘要",
                    @"actionKind": @"logs",
                    @"body": [NSString stringWithFormat:@"# 支持机型与推荐模式说明\n\n%@\n\n现已开放全部机型在点「开启 5G/5GA」弹窗内自选「正常模式」或「兼容模式」，系统只按硬件与基带特征给出推荐与风险提示：\n\n## 1. 推荐正常模式（X80 完整）\n• iPhone 17（18,3）、17 Pro（18,1）、17 Pro Max（18,2）、美版 iPhone 18 Pro Max（19,3，A3473）\n• 写入对应官方 PRI（大陆 6.2.162 / CUniq HK 0.1.161 / Singtel 6.2.161）及各版本官方 Overlay。若某张卡检测到非常规 PRI/板号，会自动改推兼容模式，仍可自选正常模式。\n\n## 2. 推荐兼容模式（老高通 / 非常规 PRI）\n• iPhone 14/14 Plus（14,7/14,8）、14 Pro/PM（15,2/15,3）、15/15 Plus（15,4/15,5）、15 Pro/PM（16,1/16,2）、16/Plus/Pro/PM（17,1..17,4）\n• 兼容模式保留原生 DerPri 与软链，仅开启 5G / SA / VoNR / NRCA；也可自选正常模式（同 v1.4.5）。\n\n## 3. 高危机型（推荐兼容模式，强行正常模式需二次确认）\n• iPhone 16e（17,5 C1）、iPhone Air（18,4 C1X）、iPhone 18 Pro（19,2 C2）、非美版 iPhone 18 Pro Max（19,7 C2）、iPhone 13 及更早与未核验机型。\n• 对非高通基带强行写入 X80 PRI 极可能导致无服务，请务必先留好备份。", curModelLine]
                },
                @{
                    @"id": @"backup",
                    @"title": @"备份失效 / 重装丢失 / 兜底还原",
                    @"sub": @"安全点机制、导出与官方纯净底稿",
                    @"icon": @"clock.arrow.circlepath",
                    @"color": [UIColor systemOrangeColor],
                    @"actionTitle": @"前往安全备份与恢复",
                    @"actionKind": @"backups",
                    @"body": @"# 备份失效 / 重装丢失 / 兜底还原\n\n## 1. 区分「卸载 App」与「删除 App」\niOS 的「卸载 App」会保留文稿与数据；「删除 App」或更换签名工具（Bundle ID 变更）会直接清空 Documents 里的所有本地备份。重要配置请先点选备份 →「导出到文件」，存到 iCloud 云盘或其他独立位置（备份含线路信息，请勿公开分享）。\n\n## 2. 恢复前自动留安全点\n无论主页「恢复配置」、备份页整包恢复还是兜底还原，都会先自动保存 pre_restore_* 安全点，选错可随时反悔。\n\n## 3. 官方纯净底稿（兜底）\n仅限 X80 完整模式机型：旧基线被废弃版本污染时可用「常规还原」，仍无效再用「强力重置」（有锁卡贴机慎用）。"
                },
                @{
                    @"id": @"logs",
                    @"title": @"怎么导出日志与一屏摘要",
                    @"sub": @"发微信 / 酷安不截断，一键导出完整包",
                    @"icon": @"doc.text.magnifyingglass",
                    @"color": [UIColor systemPurpleColor],
                    @"actionTitle": @"前往运行日志（摘要）",
                    @"actionKind": @"logs",
                    @"body": @"# 怎么导出日志与一屏摘要\n\n## 无需数据线（推荐）\n• 点主页右上角「日志」→ 点上方「运行体检」，自动生成 15～22 行「摘要」（含机型、模式、双卡 PRI / SA / VoNR / CarrierDomain、锁状态与素材自检）。\n• 发微信 / 酷安直接点「复制」即可不截断。\n• 需要完整日志时，点右上角分享 →「导出完整诊断包（推荐）」。\n\n## 数据线 USB 调试通道（默认关闭）\n可在「运行日志」页手动开启「USB 调试通道」（开启前需确认）。开启并保持 App 前台亮屏时，可通过「文件」或数据线读取日志及投递 task.json 指令。"
                }
            ]
        }
    ];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
    if (_initialTopicId.length && !_didAutoOpen) {
        _didAutoOpen = YES;
        for (NSDictionary *sec in _sections) {
            for (NSDictionary *item in sec[@"items"]) {
                if ([item[@"id"] isEqualToString:_initialTopicId]) {
                    [self openTopic:item];
                    return;
                }
            }
        }
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_backdrop stopAmbientMotion];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return _sections.count; }

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return _sections[section][@"header"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [(NSArray *)_sections[section][@"items"] count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"GuideCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"GuideCell"];
    NSDictionary *item = _sections[indexPath.section][@"items"][indexPath.row];

    UIListContentConfiguration *cfg = [UIListContentConfiguration subtitleCellConfiguration];
    cfg.textToSecondaryTextVerticalPadding = 2.0;
    cfg.imageProperties.reservedLayoutSize = CGSizeMake(24, 24);
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIFontWeightSemibold];
    cfg.image = [UIImage systemImageNamed:item[@"icon"] withConfiguration:ic];
    cfg.imageProperties.tintColor = item[@"color"];
    cfg.text = item[@"title"];
    cfg.textProperties.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    cfg.textProperties.color = CBNInk();
    cfg.secondaryText = item[@"sub"];
    cfg.secondaryTextProperties.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    cfg.secondaryTextProperties.color = CBNSub();
    cfg.secondaryTextProperties.numberOfLines = 1;
    cell.contentConfiguration = cfg;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    cell.backgroundColor = SA_GlassTableCellBg();
    UIView *selBg = [[UIView alloc] init];
    selBg.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithWhite:1.0 alpha:0.18] : [UIColor colorWithWhite:0.0 alpha:0.06];
    }];
    cell.selectedBackgroundView = selBg;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [self openTopic:_sections[indexPath.section][@"items"][indexPath.row]];
}

- (void)openTopic:(NSDictionary *)item {
    NSString *actTitle = item[@"actionTitle"];
    NSString *actKind = item[@"actionKind"];
    void (^handler)(UIViewController *) = nil;
    if (actTitle.length && actKind.length) {
        handler = ^(UIViewController *vc) {
            if ([actKind isEqualToString:@"settings"]) {
                NSURL *u = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
                if (u) [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:nil];
            } else if ([actKind isEqualToString:@"verify_assets"]) {
                __weak UIViewController *wvc = vc;
                dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                    NSDictionary *res = [[StandaloneEngine sharedEngine] verifyBundledAssets];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        UIViewController *s = wvc;
                        if (!s) return;
                        UIAlertController *a = [UIAlertController alertControllerWithTitle:([res[@"ok"] boolValue] ? @"内置素材完整" : @"检测到素材异常")
                                                                                  message:(res[@"summary"] ?: @"无结果")
                                                                           preferredStyle:UIAlertControllerStyleAlert];
                        [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
                        [s presentViewController:a animated:YES completion:nil];
                    });
                });
            } else if ([actKind isEqualToString:@"backups"]) {
                [vc.navigationController pushViewController:[[BackupManagerViewController alloc] init] animated:YES];
            } else if ([actKind isEqualToString:@"logs"]) {
                [vc.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
            }
        };
    }
    TextDetailViewController *dvc = [[TextDetailViewController alloc] initWithTitle:item[@"title"]
                                                                         reportText:item[@"body"]
                                                                        actionTitle:(actTitle.length ? actTitle : nil)
                                                                      actionHandler:handler];
    [self.navigationController pushViewController:dvc animated:YES];
}

@end

#pragma mark - 赞赏页（支付宝 / 微信收款码切换）

@implementation DonateViewController {
    UISegmentedControl *_paySeg;
    UIImageView *_qrView;
    UIButton *_saveBtn;
    SA_AmbientBackdropView *_backdrop;
}

- (UIImage *)currentQRImage {
    NSString *res = (_paySeg.selectedSegmentIndex == 1) ? @"donate_wechat" : @"donate_qr";
    NSString *p = [[NSBundle mainBundle] pathForResource:res ofType:@"jpg"];
    return p ? [UIImage imageWithContentsOfFile:p] : nil;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"赞赏支持";
    self.view.backgroundColor = [UIColor clearColor];
    _backdrop = SA_InstallAmbientBackdrop(self.view);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    if (self.presentingViewController) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(onCloseSheet)];
    }

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.backgroundColor = [UIColor clearColor];
    scroll.alwaysBounceVertical = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];

    UILabel *tip = MKLabel(@"自愿赞赏，请作者喝杯奶茶（不影响任何功能）", 13, UIFontWeightMedium, CBNSub());
    tip.textAlignment = NSTextAlignmentCenter;

    _paySeg = [[UISegmentedControl alloc] initWithItems:@[@"支付宝", @"微信"]];
    _paySeg.selectedSegmentIndex = 0;
    [_paySeg addTarget:self action:@selector(onPayChannelChanged) forControlEvents:UIControlEventValueChanged];
    _paySeg.translatesAutoresizingMaskIntoConstraints = NO;

    UIImage *img = [self currentQRImage];
    SA_GlassCard *qrGlass = [[SA_GlassCard alloc] initWithRadius:26.0 interactive:NO];
    qrGlass.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *qrWrap = [[UIView alloc] init];
    qrWrap.backgroundColor = [UIColor whiteColor]; // 深色模式下保持白底确保扫码成功
    SA_ApplySquircle(qrWrap, 18.0);
    qrWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [qrGlass.contentView addSubview:qrWrap];

    _qrView = [[UIImageView alloc] initWithImage:img];
    _qrView.contentMode = UIViewContentModeScaleAspectFit;
    _qrView.clipsToBounds = YES;
    _qrView.translatesAutoresizingMaskIntoConstraints = NO;
    [qrWrap addSubview:_qrView];
    [NSLayoutConstraint activateConstraints:@[
        [qrWrap.topAnchor constraintEqualToAnchor:qrGlass.contentView.topAnchor constant:12],
        [qrWrap.bottomAnchor constraintEqualToAnchor:qrGlass.contentView.bottomAnchor constant:-12],
        [qrWrap.leadingAnchor constraintEqualToAnchor:qrGlass.contentView.leadingAnchor constant:12],
        [qrWrap.trailingAnchor constraintEqualToAnchor:qrGlass.contentView.trailingAnchor constant:-12],
        [_qrView.topAnchor constraintEqualToAnchor:qrWrap.topAnchor constant:10],
        [_qrView.bottomAnchor constraintEqualToAnchor:qrWrap.bottomAnchor constant:-10],
        [_qrView.leadingAnchor constraintEqualToAnchor:qrWrap.leadingAnchor constant:10],
        [_qrView.trailingAnchor constraintEqualToAnchor:qrWrap.trailingAnchor constant:-10],
        [qrWrap.heightAnchor constraintEqualToConstant:340]
    ]];

    _saveBtn = MKCfgBtn(img ? @"保存收款码到相册" : @"未找到收款码图片", @"square.and.arrow.down", YES, CBNBlue(), [UIColor whiteColor], 16);
    [_saveBtn.heightAnchor constraintEqualToConstant:50].active = YES;
    [_saveBtn addTarget:self action:@selector(onSave:) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *st = [[UIStackView alloc] initWithArrangedSubviews:@[tip, _paySeg, qrGlass, _saveBtn]];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = 16;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [st.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [st.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [st.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:20],
        [st.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-20]
    ]];
    [self setContentScrollView:scroll forEdge:NSDirectionalRectEdgeAll];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_backdrop stopAmbientMotion];
}

- (void)onCloseSheet {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)onPayChannelChanged {
    UIImage *img = [self currentQRImage];
    [UIView transitionWithView:_qrView duration:0.18 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
        self->_qrView.image = img;
    } completion:nil];
    UIColor *accent = (_paySeg.selectedSegmentIndex == 1) ? [UIColor systemGreenColor] : CBNBlue();
    UIButtonConfiguration *cfg = _saveBtn.configuration;
    cfg.title = img ? @"保存收款码到相册" : @"未找到收款码图片";
    cfg.baseBackgroundColor = accent;
    _saveBtn.configuration = cfg;
}

- (void)onSave:(UIButton *)sender {
    UIImage *img = [self currentQRImage];
    if (!img) return;
    _saveBtn.enabled = NO;
    UIImageWriteToSavedPhotosAlbum(img, self, @selector(imgSaved:didFinishSavingWithError:contextInfo:), NULL);
}

- (void)imgSaved:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo {
    _saveBtn.enabled = YES;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:(error ? @"保存未成功" : @"已保存到相册") message:(error ? error.localizedDescription : @"可在相册中查看收款码。") preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

@end

#pragma mark - 日志页（后台尾读 256 KB + 轻量语义高亮 + 液态玻璃卡片）

static NSAttributedString *SA_HighlightLogText(NSString *raw) {
    UIFont *font = [UIFont fontWithName:@"Menlo" size:11.5] ?: [UIFont systemFontOfSize:11.5];
    UIColor *defCol = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithRed:0.88 green:0.93 blue:0.89 alpha:1.0]
                    : [UIColor colorWithRed:0.12 green:0.14 blue:0.18 alpha:1.0];
    }];
    UIColor *okCol = [UIColor systemGreenColor];
    UIColor *warnCol = [UIColor systemOrangeColor];
    UIColor *errCol = [UIColor systemRedColor];
    UIColor *headCol = [UIColor systemBlueColor];

    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];
    NSDictionary *defAttrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: defCol};
    NSArray<NSString *> *lines = [raw componentsSeparatedByString:@"\n"];
    for (NSUInteger i = 0; i < lines.count; i++) {
        NSString *line = lines[i];
        NSString *withNL = (i + 1 < lines.count) ? [line stringByAppendingString:@"\n"] : line;
        UIColor *c = nil;
        if ([line containsString:@"❌"] || [line containsString:@"[CRASH"] || [line containsString:@"[UNCAUGHT"]) {
            c = errCol;
        } else if ([line containsString:@"⚠️"]) {
            c = warnCol;
        } else if ([line containsString:@"✅"]) {
            c = okCol;
        } else if ([line hasPrefix:@"══"] || [line hasPrefix:@"──"] || [line hasPrefix:@"====="]) {
            c = headCol;
        }
        NSDictionary *attrs = c ? @{NSFontAttributeName: font, NSForegroundColorAttributeName: c} : defAttrs;
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:withNL attributes:attrs]];
    }
    return out;
}

static NSString *SA_ReadFileTailUTF8(NSString *path, unsigned long long maxBytes, unsigned long long *outSize, NSDate **outMTime, BOOL *outTruncated) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
    if (!attrs) {
        if (outSize) *outSize = 0;
        if (outMTime) *outMTime = nil;
        if (outTruncated) *outTruncated = NO;
        return nil;
    }
    unsigned long long fSize = attrs.fileSize;
    if (outSize) *outSize = fSize;
    if (outMTime) *outMTime = attrs.fileModificationDate;
    if (fSize == 0) {
        if (outTruncated) *outTruncated = NO;
        return @"";
    }
    BOOL trunc = (fSize > maxBytes);
    if (outTruncated) *outTruncated = trunc;
    if (!trunc) {
        return [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
    }
    NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:path];
    if (!fh) return nil;
    [fh seekToFileOffset:(fSize - maxBytes)];
    NSData *tail = [fh readDataToEndOfFile];
    [fh closeFile];
    if (!tail.length) return @"";
    // 跳过截断处的半个 UTF-8 字符
    NSUInteger start = 0;
    const uint8_t *bytes = tail.bytes;
    while (start < tail.length && start < 4 && (bytes[start] & 0xC0) == 0x80) start++;
    NSData *clean = (start > 0) ? [tail subdataWithRange:NSMakeRange(start, tail.length - start)] : tail;
    NSString *s = [[NSString alloc] initWithData:clean encoding:NSUTF8StringEncoding];
    if (!s) s = [[NSString alloc] initWithData:clean encoding:NSISOLatin1StringEncoding];
    return s;
}

@implementation LogsViewController {
    UITextView *_tv;
    UISegmentedControl *_seg;
    UILabel *_metaLabel;
    NSTimer *_timer;
    NSArray<NSDictionary *> *_sources;
    dispatch_queue_t _ioQueue;
    NSString *_lastLoadedKey;
    BOOL _busyDiag;
    BOOL _loading;
    BOOL _pendingReload;
    BOOL _pendingForce;
    BOOL _switchedTab;
    UIButton *_diagBtn;
    UIButton *_checkBtn;
    UISwitch *_usbSwitch;
    SA_AmbientBackdropView *_backdrop;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"运行日志";
    self.view.backgroundColor = [UIColor clearColor];
    _backdrop = SA_InstallAmbientBackdrop(self.view);
    _ioQueue = dispatch_queue_create("com.cbn5g.logs.io", DISPATCH_QUEUE_SERIAL);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShareCurrentLog)];
    _sources = @[
        @{@"file": @"diag_summary_latest.txt"},
        @{@"file": @"deep_diag_latest.txt"},
        @{@"file": @"engine_log.txt"},
        @{@"file": @"boot_trace.log"},
        @{@"file": @"exception_last.txt"}
    ];

    UIView *topWrap = [[UIView alloc] init];
    topWrap.backgroundColor = [UIColor clearColor];
    topWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:topWrap];

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"摘要", @"报告", @"执行", @"启动", @"异常"]];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    BOOL hasSummary = docs && [NSFileManager.defaultManager fileExistsAtPath:[docs stringByAppendingPathComponent:@"diag_summary_latest.txt"]];
    _seg.selectedSegmentIndex = hasSummary ? 0 : 2;
    [_seg addTarget:self action:@selector(onSegChanged) forControlEvents:UIControlEventValueChanged];
    _seg.translatesAutoresizingMaskIntoConstraints = NO;

    _metaLabel = MKLabel(@"", 12, UIFontWeightMedium, CBNSub());
    _metaLabel.numberOfLines = 1;
    _metaLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;

    UIButton *bRefresh = MKCfgBtn(@"刷新", nil, NO, CBNBlue(), CBNBlue(), 14);
    [bRefresh.heightAnchor constraintEqualToConstant:38].active = YES;
    [bRefresh addTarget:self action:@selector(onRefreshBtn:) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bCopy = MKCfgBtn(@"复制", nil, NO, CBNBlue(), CBNBlue(), 14);
    [bCopy.heightAnchor constraintEqualToConstant:38].active = YES;
    [bCopy addTarget:self action:@selector(onCopy) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bDiag = MKCfgBtn(@"运行体检", nil, NO, CBNBlue(), CBNBlue(), 13);
    [bDiag.heightAnchor constraintEqualToConstant:38].active = YES;
    [bDiag addTarget:self action:@selector(onRunDeepDiag) forControlEvents:UIControlEventTouchUpInside];
    _diagBtn = bDiag;

    UIButton *bCheck = MKCfgBtn(@"自检", nil, NO, CBNBlue(), CBNBlue(), 14);
    [bCheck.heightAnchor constraintEqualToConstant:38].active = YES;
    [bCheck addTarget:self action:@selector(onVerifyAssets) forControlEvents:UIControlEventTouchUpInside];
    _checkBtn = bCheck;

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[bRefresh, bCopy, bDiag, bCheck]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 8;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    SA_GlassCard *usbCard = [[SA_GlassCard alloc] initWithRadius:14.0 interactive:YES];
    usbCard.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *usbTitle = MKLabel(@"USB 调试通道（task.json）", 13, UIFontWeightSemibold, CBNInk());
    usbTitle.numberOfLines = 1;
    usbTitle.lineBreakMode = NSLineBreakByTruncatingTail;
    [usbTitle setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UILabel *usbSub = MKLabel(@"默认关闭 · 开启后允许数据线写入指令", 11, UIFontWeightRegular, CBNSub());
    usbSub.numberOfLines = 1;
    usbSub.lineBreakMode = NSLineBreakByTruncatingTail;
    [usbSub setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *usbText = [[UIStackView alloc] initWithArrangedSubviews:@[usbTitle, usbSub]];
    usbText.axis = UILayoutConstraintAxisVertical;
    usbText.spacing = 1;
    [usbText setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [usbText setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    _usbSwitch = [[UISwitch alloc] init];
    _usbSwitch.onTintColor = CBNBlue();
    _usbSwitch.on = [NSUserDefaults.standardUserDefaults boolForKey:@"usb_automation_enabled"];
    _usbSwitch.accessibilityLabel = @"USB 调试通道";
    [_usbSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_usbSwitch setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_usbSwitch addTarget:self action:@selector(onToggleUsbSwitch:) forControlEvents:UIControlEventValueChanged];
    UIStackView *usbRow = [[UIStackView alloc] initWithArrangedSubviews:@[usbText, _usbSwitch]];
    usbRow.axis = UILayoutConstraintAxisHorizontal;
    usbRow.alignment = UIStackViewAlignmentCenter;
    usbRow.spacing = 10;
    usbRow.layoutMargins = UIEdgeInsetsMake(8, 12, 8, 12);
    usbRow.layoutMarginsRelativeArrangement = YES;
    usbRow.translatesAutoresizingMaskIntoConstraints = NO;
    [usbCard.contentView addSubview:usbRow];
    [NSLayoutConstraint activateConstraints:@[
        [usbRow.topAnchor constraintEqualToAnchor:usbCard.contentView.topAnchor],
        [usbRow.bottomAnchor constraintEqualToAnchor:usbCard.contentView.bottomAnchor],
        [usbRow.leadingAnchor constraintEqualToAnchor:usbCard.contentView.leadingAnchor],
        [usbRow.trailingAnchor constraintEqualToAnchor:usbCard.contentView.trailingAnchor]
    ]];

    for (UIView *v in @[_seg, _metaLabel, row, usbCard]) [topWrap addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [topWrap.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [topWrap.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [topWrap.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_seg.topAnchor constraintEqualToAnchor:topWrap.topAnchor constant:10],
        [_seg.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [_seg.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [_metaLabel.topAnchor constraintEqualToAnchor:_seg.bottomAnchor constant:10],
        [_metaLabel.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [_metaLabel.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [row.topAnchor constraintEqualToAnchor:_metaLabel.bottomAnchor constant:8],
        [row.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [row.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [usbCard.topAnchor constraintEqualToAnchor:row.bottomAnchor constant:8],
        [usbCard.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [usbCard.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [usbCard.bottomAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:-8]
    ]];

    SA_GlassCard *logCard = [[SA_GlassCard alloc] initWithRadius:22.0 interactive:NO];
    logCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:logCard];

    _tv = [[UITextView alloc] init];
    _tv.editable = NO;
    _tv.alwaysBounceVertical = YES;
    _tv.backgroundColor = [UIColor clearColor];
    _tv.textContainerInset = UIEdgeInsetsMake(14, 12, 16, 12);
    _tv.translatesAutoresizingMaskIntoConstraints = NO;
    [logCard.contentView addSubview:_tv];

    [NSLayoutConstraint activateConstraints:@[
        [logCard.topAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:6],
        [logCard.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-8],
        [logCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [logCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [_tv.topAnchor constraintEqualToAnchor:logCard.contentView.topAnchor],
        [_tv.bottomAnchor constraintEqualToAnchor:logCard.contentView.bottomAnchor],
        [_tv.leadingAnchor constraintEqualToAnchor:logCard.contentView.leadingAnchor],
        [_tv.trailingAnchor constraintEqualToAnchor:logCard.contentView.trailingAnchor]
    ]];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _usbSwitch.on = [NSUserDefaults.standardUserDefaults boolForKey:@"usb_automation_enabled"];
    [self reloadCurrentLogForce:YES];
    [_timer invalidate];
    __weak typeof(self) ws = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:1.5 repeats:YES block:^(NSTimer * _) {
        LogsViewController *s = ws;
        if (!s || s->_busyDiag) return;
        [s reloadCurrentLogForce:NO];
    }];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_timer invalidate];
    _timer = nil;
    [_backdrop stopAmbientMotion];
}

- (void)dealloc { [_timer invalidate]; }

- (void)onSegChanged {
    _switchedTab = YES;
    _lastLoadedKey = nil;
    [self reloadCurrentLogForce:YES];
}

- (void)onToggleUsbSwitch:(UISwitch *)sender {
    if (!sender.isOn) {
        [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"usb_automation_enabled"];
        [[StandaloneEngine sharedEngine] pauseUsbPolling];
        return;
    }
    [sender setOn:NO animated:NO];
    __weak typeof(self) ws = self;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"开启 USB 调试通道？"
                                                              message:@"开启后，任何可访问「文件」或数据线共享目录（Documents）的工具向 task.json 写入指令时，本 App 在前台会自动执行诊断、开启或恢复等操作。\n\n仅建议调试时临时开启，用完请及时关闭。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认开启" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        LogsViewController *s = ws;
        if (!s) return;
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"usb_automation_enabled"];
        [s->_usbSwitch setOn:YES animated:YES];
        [[StandaloneEngine sharedEngine] resumeUsbPolling];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onRefreshBtn:(id)sender {
    [self reloadCurrentLogForce:YES];
}

- (void)reloadCurrentLogForce:(BOOL)force {
    if (_loading) {
        _pendingReload = YES;
        if (force) _pendingForce = YES;
        return;
    }
    NSInteger idx = _seg.selectedSegmentIndex;
    if (idx < 0 || idx >= (NSInteger)_sources.count) return;
    NSString *fileName = _sources[idx][@"file"];
    NSString *lastKey = force ? nil : _lastLoadedKey;
    _loading = YES;

    __weak typeof(self) ws = self;
    dispatch_async(_ioQueue, ^{
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        NSString *path = [docs stringByAppendingPathComponent:fileName];
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
        unsigned long long sz = attrs ? attrs.fileSize : 0;
        double mtime = attrs.fileModificationDate ? attrs.fileModificationDate.timeIntervalSince1970 : 0.0;
        NSString *curKey = [NSString stringWithFormat:@"%@|%llu|%.3f", fileName, sz, mtime];

        if (lastKey && [lastKey isEqualToString:curKey]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                LogsViewController *s = ws;
                if (!s) return;
                s->_loading = NO;
                BOOL runPending = s->_pendingReload;
                BOOL pf = s->_pendingForce;
                s->_pendingReload = NO;
                s->_pendingForce = NO;
                if (runPending) [s reloadCurrentLogForce:pf];
            });
            return;
        }

        BOOL trunc = NO;
        NSString *raw = SA_ReadFileTailUTF8(path, 256 * 1024, &sz, NULL, &trunc);
        if (!raw.length) {
            raw = (idx == 0)
                ? @"（暂无一屏摘要，点上方「运行体检」即可自动生成，发微信 / 酷安不截断）"
                : @"（暂无内容，执行一次操作或点「运行体检」后这里会有记录）";
        } else if (trunc) {
            raw = [@"（文件较大，仅预览末尾 256 KB；点右上角分享可导出完整文件）\n\n" stringByAppendingString:raw];
        }
        NSAttributedString *attr = SA_HighlightLogText(raw);
        NSString *timeTag = @"";
        if (attrs && attrs.fileModificationDate) {
            static NSDateFormatter *mdf = nil;
            static dispatch_once_t once;
            dispatch_once(&once, ^{ mdf = [[NSDateFormatter alloc] init]; mdf.dateFormat = @"MM-dd HH:mm"; });
            timeTag = [NSString stringWithFormat:@" · 更新于 %@", [mdf stringFromDate:attrs.fileModificationDate]];
        }
        NSString *meta = (sz >= 1024)
            ? [NSString stringWithFormat:@"%@ · %.1f KB%@", fileName, (double)sz / 1024.0, timeTag]
            : [NSString stringWithFormat:@"%@ · %llu B%@", fileName, sz, timeTag];

        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_loading = NO;
            BOOL runPending = s->_pendingReload;
            BOOL pf = s->_pendingForce;
            s->_pendingReload = NO;
            s->_pendingForce = NO;
            if (s->_seg.selectedSegmentIndex == idx) {
                BOOL scrollTop = s->_switchedTab;
                BOOL wasEmpty = (s->_lastLoadedKey == nil);
                BOOL tailTab = (idx == 2 || idx == 3);
                BOOL atBottom = !scrollTop && tailTab && ((s->_tv.contentOffset.y + s->_tv.bounds.size.height >= s->_tv.contentSize.height - 80) || wasEmpty);
                s->_switchedTab = NO;
                s->_lastLoadedKey = curKey;
                s->_metaLabel.text = meta;
                s->_tv.attributedText = attr;
                if (scrollTop) {
                    [s->_tv setContentOffset:CGPointMake(0, 0) animated:NO];
                } else if (atBottom && s->_tv.contentSize.height > s->_tv.bounds.size.height) {
                    [s->_tv setContentOffset:CGPointMake(0, s->_tv.contentSize.height - s->_tv.bounds.size.height) animated:NO];
                }
            }
            if (runPending) [s reloadCurrentLogForce:pf];
        });
    });
}

- (void)onCopy {
    NSString *txt = _tv.text ?: @"";
    [UIPasteboard generalPasteboard].string = txt;
    BOOL isSum = (_seg.selectedSegmentIndex == 0);
    NSString *tip = isSum
        ? [NSString stringWithFormat:@"已复制一屏摘要（%lu 字），可直接发微信 / 酷安不截断。", (unsigned long)txt.length]
        : [NSString stringWithFormat:@"已复制当前内容（%lu 字）。若发微信/酷安被截断，请切到「摘要」复制或点右上角分享。", (unsigned long)txt.length];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"已复制" message:tip preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onShareCurrentLog {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"导出诊断信息"
                                                                  message:@"发群/反馈推荐优先发「摘要」或导出完整诊断包。"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"分享当前页文件" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        LogsViewController *s = ws;
        if (!s) return;
        NSDictionary *src = s->_sources[s->_seg.selectedSegmentIndex];
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        NSString *path = [docs stringByAppendingPathComponent:src[@"file"]];
        NSArray *items = [NSFileManager.defaultManager fileExistsAtPath:path]
            ? @[[NSURL fileURLWithPath:path]]
            : @[s->_tv.text ?: @""];
        UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
        av.popoverPresentationController.barButtonItem = s.navigationItem.rightBarButtonItem;
        [s presentViewController:av animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"导出完整诊断包（推荐）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        LogsViewController *s = ws;
        if (!s) return;
        NSString *bundlePath = CBNExportDiagnostics();
        if (!bundlePath.length) return;
        UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[[NSURL fileURLWithPath:bundlePath]] applicationActivities:nil];
        av.popoverPresentationController.barButtonItem = s.navigationItem.rightBarButtonItem;
        [s presentViewController:av animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)onRunDeepDiag {
    if (_busyDiag) return;
    _busyDiag = YES;
    _diagBtn.enabled = NO;
    _checkBtn.enabled = NO;
    _metaLabel.text = @"正在后台生成一屏摘要与体检报告…";
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @try { [[StandaloneEngine sharedEngine] deepDiagnosticSnapshotGrant:YES]; } @catch (__unused NSException *ex) {}
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_diagBtn.enabled = YES;
            s->_checkBtn.enabled = YES;
            s->_switchedTab = YES;
            s->_seg.selectedSegmentIndex = 0;
            s->_lastLoadedKey = nil;
            [s reloadCurrentLogForce:YES];
        });
    });
}

- (void)onVerifyAssets {
    if (_busyDiag) return;
    _busyDiag = YES;
    _diagBtn.enabled = NO;
    _checkBtn.enabled = NO;
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *res = [[StandaloneEngine sharedEngine] verifyBundledAssets];
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_diagBtn.enabled = YES;
            s->_checkBtn.enabled = YES;
            UIAlertController *a = [UIAlertController alertControllerWithTitle:([res[@"ok"] boolValue] ? @"内置素材完整" : @"检测到素材异常")
                                                                      message:(res[@"summary"] ?: @"无结果")
                                                               preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
            [s presentViewController:a animated:YES completion:nil];
        });
    });
}

@end

#pragma mark - 安全备份管理页（UIListContentConfiguration + 语义图标 + 可取消权限等待）

@interface BackupManagerViewController ()
@property (atomic, assign) BOOL cancelRequested;
@end

@implementation BackupManagerViewController {
    StandaloneEngine *_eng;
    NSArray<NSDictionary *> *_manualBackups;
    NSArray<NSDictionary *> *_autoBackups;
    __weak UIDocumentPickerViewController *_exportPicker;
    NSURL *_exportTempURL;
    BOOL _busy;
    UIActivityIndicatorView *_spinner;
    SA_AmbientBackdropView *_backdrop;
}

- (void)dealloc {
    if (_exportTempURL) [NSFileManager.defaultManager removeItemAtURL:_exportTempURL error:NULL];
}

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        self.title = @"安全备份与恢复";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundColor = [UIColor clearColor];
    _backdrop = SA_MakeAmbientBackdropView();
    self.tableView.backgroundView = _backdrop;
    self.tableView.separatorColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithWhite:1.0 alpha:0.14] : [UIColor colorWithWhite:0.0 alpha:0.08];
    }];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    _eng = [StandaloneEngine sharedEngine];
    _manualBackups = @[];
    _autoBackups = @[];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 68;

    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithTitle:@"新建" style:UIBarButtonItemStyleDone target:self action:@selector(onCreateBackupTapped)];
    self.navigationItem.rightBarButtonItem = addBtn;

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.hidesWhenStopped = YES;
    [self reloadBackups];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadBackups];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_backdrop stopAmbientMotion];
}

- (void)reloadBackups {
    NSArray<NSDictionary *> *all = [_eng listAllBackups] ?: @[];
    NSMutableArray *manual = [NSMutableArray array];
    NSMutableArray *autos = [NSMutableArray array];
    for (NSDictionary *bk in all) {
        if ([bk[@"kind"] isEqualToString:@"manual"]) [manual addObject:bk];
        else [autos addObject:bk];
    }
    _manualBackups = manual;
    _autoBackups = autos;
    [self.tableView reloadData];
    if (self.onBackupsChanged) self.onBackupsChanged();
}

- (void)setBusyState:(BOOL)busy title:(NSString *)title cancellable:(BOOL)cancellable {
    _busy = busy;
    if (!busy) self.cancelRequested = NO;
    self.navigationItem.hidesBackButton = busy;
    self.navigationController.interactivePopGestureRecognizer.enabled = !busy;
    self.tableView.userInteractionEnabled = !busy;
    if (busy) {
        self.title = title ?: @"处理中…";
        [_spinner startAnimating];
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:_spinner];
        if (cancellable) {
            self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"取消" style:UIBarButtonItemStylePlain target:self action:@selector(onCancelBusyTapped)];
        } else {
            self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"新建" style:UIBarButtonItemStyleDone target:self action:@selector(onCreateBackupTapped)];
            self.navigationItem.rightBarButtonItem.enabled = NO;
        }
    } else {
        self.title = @"安全备份与恢复";
        [_spinner stopAnimating];
        self.navigationItem.leftBarButtonItem = nil;
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"新建" style:UIBarButtonItemStyleDone target:self action:@selector(onCreateBackupTapped)];
        self.navigationItem.rightBarButtonItem.enabled = YES;
    }
}

- (void)onCancelBusyTapped {
    self.cancelRequested = YES;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    self.title = @"正在取消…";
}

- (void)showSimpleAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (BOOL)ensureAccessWithUI:(StandaloneEngine *)engRef {
    __weak typeof(self) ws = self;
    return SA_EnsureAccessWithCancel(engRef, 3, 15.0, ^BOOL{
        BackupManagerViewController *s = ws;
        return !s || s.cancelRequested;
    }, ^(NSInteger attempt) {
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (s && s->_busy && !s.cancelRequested) {
                s.title = [NSString stringWithFormat:@"申请权限 (%ld/3)…", (long)attempt];
            }
        });
    });
}

- (NSString *)formatBytes:(unsigned long long)bytes {
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024 * 1024) return [NSString stringWithFormat:@"%.1f KB", (double)bytes / 1024.0];
    return [NSString stringWithFormat:@"%.2f MB", (double)bytes / (1024.0 * 1024.0)];
}

- (void)onCreateBackupTapped {
    if (_busy) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"创建安全备份"
                                                              message:@"将完整保存双卡全部软链、Overlay 所有配置及六家 PRI/签名素材，并自动做 SHA-256 校验。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"备份备注（例如：重刷前正常5GA状态）";
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __weak typeof(self) ws = self;
    __weak UIAlertController *wa = a;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即备份" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        UIAlertController *sa = wa;
        NSString *note = sa.textFields.firstObject.text ?: @"";
        [ws runCreateBackupWithNote:note];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runCreateBackupWithNote:(NSString *)note {
    self.cancelRequested = NO;
    [self setBusyState:YES title:@"正在备份…" cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        NSDictionary *created = nil;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消操作。" : @"暂时未获取系统目录读取权限，请保持屏幕常亮后重试。"}];
        } else {
            @try { created = [engRef createManualBackupWithNote:note error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"备份异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            if (created) {
                [s showSimpleAlert:@"安全备份成功 ✅"
                               msg:[NSString stringWithFormat:@"备注：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个\n已通过 SHA-256 完整性校验，保存在「文件」App → 我的 iPhone → 5GA 助手 → SafeBackups。",
                                    created[@"title"] ?: @"手动备份", created[@"linkCount"] ?: @0, created[@"overlayCount"] ?: @0, created[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : @"备份未完成") msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onImportBackupTapped {
    if (_busy) return;
    @try {
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.json", @"public.data"] inMode:UIDocumentPickerModeImport];
        picker.delegate = self;
        picker.allowsMultipleSelection = NO;
        [self presentViewController:picker animated:YES completion:nil];
    } @catch (NSException *ex) {
        [self showSimpleAlert:@"无法打开文件选择器" msg:(ex.reason ?: @"请在「文件」App 或爱思/数据线中管理 .cbnbackup.json。")];
    }
}

- (void)finishExport {
    if (_exportTempURL) [NSFileManager.defaultManager removeItemAtURL:_exportTempURL error:NULL];
    _exportTempURL = nil;
    _exportPicker = nil;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    if (controller == _exportPicker) [self finishExport];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (controller == _exportPicker) {
        [self finishExport];
        return;
    }
    NSURL *url = urls.firstObject;
    if (!url) return;
    [self setBusyState:YES title:@"正在导入…" cancellable:NO];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        NSError *err = nil;
        NSDictionary *imp = nil;
        @try { imp = [engRef importBackupFromURL:url error:&err]; }
        @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"导入异常"}]; }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            if (imp) {
                [s showSimpleAlert:@"导入成功 ✅"
                               msg:[NSString stringWithFormat:@"已校验并导入：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个",
                                    imp[@"title"] ?: @"", imp[@"linkCount"] ?: @0, imp[@"overlayCount"] ?: @0, imp[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:@"导入未完成" msg:(err.localizedDescription ?: @"文件格式或校验未通过。")];
            }
        });
    });
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"快捷操作";
    if (section == 1) return [NSString stringWithFormat:@"手动安全备份（%lu）", (unsigned long)_manualBackups.count];
    return [NSString stringWithFormat:@"自动快照与原始基线（%lu）", (unsigned long)_autoBackups.count];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 2) return @"每次恢复或兜底前自动保存安全点；重装或换签名工具会清空本地备份，重要配置请先导出 .cbnbackup.json。";
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 4;
    if (section == 1) return MAX((NSInteger)1, (NSInteger)_manualBackups.count);
    return MAX((NSInteger)1, (NSInteger)_autoBackups.count);
}

- (NSDictionary *)backupForIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1 && _manualBackups.count > 0) return _manualBackups[indexPath.row];
    if (indexPath.section == 2 && _autoBackups.count > 0) return _autoBackups[indexPath.row];
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ModernCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ModernCell"];

    UIListContentConfiguration *cfg = [UIListContentConfiguration subtitleCellConfiguration];
    cfg.textToSecondaryTextVerticalPadding = 3.0;
    cfg.imageProperties.reservedLayoutSize = CGSizeMake(24, 24);
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIFontWeightSemibold];

    if (indexPath.section == 0) {
        NSArray *titles = @[@"立即创建安全备份", @"导入外部备份", @"官方纯净底稿（兜底）", @"清理旧自动快照"];
        NSArray *subs = @[
            @"保存双卡软链、全部 Overlay 与六家 PRI（SHA-256 校验）",
            @"导入 .cbnbackup.json 备份包",
            @"常规还原或强力重置（不依赖旧备份）",
            @"保留原始基线、全部手动备份与最近 3 份自动快照"
        ];
        NSArray *syms = @[@"plus.circle.fill", @"square.and.arrow.down.fill", @"arrow.triangle.2.circlepath.circle.fill", @"trash.circle.fill"];
        NSArray *colors = @[CBNBlue(), [UIColor systemIndigoColor], [UIColor systemOrangeColor], [UIColor systemTealColor]];

        cfg.text = titles[indexPath.row];
        cfg.textProperties.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        cfg.textProperties.color = CBNBlue();
        cfg.secondaryText = subs[indexPath.row];
        cfg.secondaryTextProperties.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
        cfg.secondaryTextProperties.color = CBNSub();
        cfg.secondaryTextProperties.numberOfLines = 0;
        cfg.image = [UIImage systemImageNamed:syms[indexPath.row] withConfiguration:ic];
        cfg.imageProperties.tintColor = colors[indexPath.row];
        cell.contentConfiguration = cfg;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return cell;
    }

    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) {
        cfg.text = (indexPath.section == 1) ? @"暂无手动安全备份" : @"暂无自动快照或原始基线";
        cfg.textProperties.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
        cfg.textProperties.color = CBNSub();
        cfg.image = [UIImage systemImageNamed:@"tray" withConfiguration:ic];
        cfg.imageProperties.tintColor = [UIColor tertiaryLabelColor];
        cell.contentConfiguration = cfg;
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    NSString *kind = bk[@"kind"] ?: @"auto";
    NSString *symName = @"clock";
    UIColor *symColor = CBNSub();
    NSString *kindTag = @"自动快照";
    if ([kind isEqualToString:@"baseline"]) {
        symName = @"shield.lefthalf.filled";
        symColor = CBNGreen();
        kindTag = @"原始基线";
    } else if ([kind isEqualToString:@"manual"]) {
        symName = @"bookmark.fill";
        symColor = CBNBlue();
        kindTag = @"手动备份";
    } else if ([kind isEqualToString:@"pre_restore"]) {
        symName = @"clock.arrow.circlepath";
        symColor = [UIColor systemOrangeColor];
        kindTag = @"恢复前安全点";
    }

    cfg.text = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    cfg.textProperties.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    cfg.textProperties.color = CBNInk();
    cfg.image = [UIImage systemImageNamed:symName withConfiguration:ic];
    cfg.imageProperties.tintColor = symColor;

    NSString *szStr = [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]];
    NSMutableString *detail = [NSMutableString stringWithFormat:@"%@ · %@ · %@\n软链 %@ · Overlay %@ · 素材 %@",
        kindTag, bk[@"createdAt"] ?: @"", szStr, bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    NSString *appVer = [bk[@"appVersion"] isKindOfClass:[NSString class]] ? bk[@"appVersion"] : @"";
    if (appVer.length) [detail appendFormat:@" · v%@", appVer];
    NSString *hwM = [bk[@"hwMachine"] isKindOfClass:[NSString class]] ? bk[@"hwMachine"] : @"";
    if (hwM.length) [detail appendFormat:@" · %@", hwM];
    if ([bk[@"isDirtyBaseline"] boolValue]) [detail appendString:@"\n⚠️ 基线可能已被旧版或工具改动（勿直接依赖）"];
    if ([bk[@"isLegacyBaseline"] boolValue]) [detail appendString:@" · 旧版基线"];
    if (![bk[@"hasDirMeta"] boolValue]) [detail appendString:@" · 旧版兼容"];
    if (![bk[@"canDelete"] boolValue]) [detail appendString:@" · 受保护"];

    cfg.secondaryText = detail;
    cfg.secondaryTextProperties.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    cfg.secondaryTextProperties.color = CBNSub();
    cfg.secondaryTextProperties.numberOfLines = 0;

    cell.contentConfiguration = cfg;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    cell.backgroundColor = SA_GlassTableCellBg();
    UIView *selBg = [[UIView alloc] init];
    selBg.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithWhite:1.0 alpha:0.18] : [UIColor colorWithWhite:0.0 alpha:0.06];
    }];
    cell.selectedBackgroundView = selBg;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_busy) return;
    if (indexPath.section == 0) {
        UITableViewCell *anchor = [tableView cellForRowAtIndexPath:indexPath];
        if (indexPath.row == 0) [self onCreateBackupTapped];
        else if (indexPath.row == 1) [self onImportBackupTapped];
        else if (indexPath.row == 2) [self onOfficialFallbackTapped:anchor];
        else [self onCleanupAutoBackupsTapped];
        return;
    }
    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) return;
    NSString *path = bk[@"path"];
    NSString *title = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];

    NSString *msg = [NSString stringWithFormat:@"目录：%@\n时间：%@\n大小：%@\n软链 %@ · Overlay %@ · 素材 %@",
        bk[@"id"] ?: @"", bk[@"createdAt"] ?: @"", [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]],
        bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;

    [sheet addAction:[UIAlertAction actionWithTitle:@"完整性校验" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws runVerifyBackupAtPath:path title:title];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"从该备份恢复" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws confirmRestoreBackupAtPath:path title:title];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"导出到文件" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws runExportBackupAtPath:path anchorView:cell];
    }]];
    if ([bk[@"canDelete"] boolValue]) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"删除此备份" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            [ws confirmDeleteBackupAtPath:path title:title];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = cell ?: self.view;
    sheet.popoverPresentationController.sourceRect = cell ? cell.bounds : self.view.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)runVerifyBackupAtPath:(NSString *)path title:(NSString *)title {
    [self setBusyState:YES title:@"校验中…" cancellable:NO];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *ver = [sBg->_eng verifyBackupAtPath:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s showSimpleAlert:title msg:(ver[@"summary"] ?: @"无校验结果")];
        });
    });
}

- (void)confirmRestoreBackupAtPath:(NSString *)path title:(NSString *)title {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"从「%@」完整恢复？", title]
                                                              message:@"恢复前会自动校验 SHA-256，并先保存当前状态为 pre_restore_* 安全点（选错也能随时还原）。\n\n恢复完成后需【手动关机再开机】生效。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runRestoreBackupAtPath:path title:title];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runRestoreBackupAtPath:(NSString *)path title:(NSString *)title {
    self.cancelRequested = NO;
    [self setBusyState:YES title:@"正在恢复…" cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消恢复，未做任何改动。" : @"暂时未获取系统目录写入权限，未做任何改动。"}];
        } else {
            @try { ok = [engRef restoreFromBackupPath:path error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"恢复异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            if (ok) {
                [s showSimpleAlert:@"恢复完成 ✅"
                               msg:[NSString stringWithFormat:@"已还原备份「%@」，恢复前状态已自动保存为 pre_restore_* 安全点。\n\n请【手动关机再开机】使配置生效。", title]];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : @"恢复未完成") msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)runExportBackupAtPath:(NSString *)path anchorView:(UIView *)anchor {
    [self setBusyState:YES title:@"打包导出…" cancellable:NO];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSError *err = nil;
        NSURL *outURL = nil;
        @try { outURL = [sBg->_eng exportBackupAtPath:path error:&err]; }
        @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"导出异常"}]; }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            if (outURL) {
                if (s->_exportTempURL) [NSFileManager.defaultManager removeItemAtURL:s->_exportTempURL error:NULL];
                UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[outURL] asCopy:YES];
                s->_exportTempURL = outURL;
                s->_exportPicker = picker;
                picker.delegate = s;
                picker.popoverPresentationController.sourceView = anchor ?: s.view;
                picker.popoverPresentationController.sourceRect = anchor ? anchor.bounds : s.view.bounds;
                [s presentViewController:picker animated:YES completion:nil];
            } else {
                [s showSimpleAlert:@"导出未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onOfficialFallbackTapped:(UIView *)anchor {
    if (_busy) return;
    NSDictionary *compat = [_eng deviceCompatibilityInfo];
    if (![compat[@"canUseOfficialFallback"] boolValue]) {
        [self showSimpleAlert:@"当前机型不支持官方兜底"
                          msg:[NSString stringWithFormat:@"%@\n\n兜底底稿为 X80 / iPhone 17 / 74.0.2 参数，不适用于非 X80 机型。如需还原请直接点主页「恢复配置」或从下方备份列表还原最早快照。", compat[@"reason"] ?: @"非 X80 机型"]];
        return;
    }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"官方纯净底稿（兜底）"
                                                                  message:@"旧版基线被 1.3.4～1.3.9 或其他工具污染时使用。不依赖历史备份，写回对应官方原生参数（大陆 / CUniq 74.0.2 · Singtel 74.0）。"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    for (NSString *sl in @[@"1", @"2"]) {
        NSString *ct = [_eng normalizeCarrierType:nil forSlot:sl];
        if (![@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"] containsObject:ct]) continue;
        NSString *cTitle = [_eng carrierTitleForType:ct];
        NSString *itemTitle = [NSString stringWithFormat:@"卡 %@ · %@", sl, cTitle];
        [sheet addAction:[UIAlertAction actionWithTitle:itemTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws chooseFallbackModeForCarrierType:ct slot:sl title:itemTitle anchorView:anchor];
        }]];
    }
    NSArray *manualItems = @[
        @[@"中国移动（全部匹配）", @"cmcc"],
        @[@"中国联通（全部匹配）", @"unicom"],
        @[@"CUniq HK（全部匹配）", @"cuniq"],
        @[@"Singtel 新加坡（全部匹配）", @"singtel"],
        @[@"中国电信（全部匹配）", @"telecom"],
        @[@"中国广电（全部匹配）", @"cbn"]
    ];
    for (NSArray *pair in manualItems) {
        NSString *label = pair[0], *ct = pair[1];
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws chooseFallbackModeForCarrierType:ct slot:nil title:label anchorView:anchor];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = anchor ?: self.view;
    sheet.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)chooseFallbackModeForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title anchorView:(UIView *)anchor {
    UIAlertController *mode = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"选择重置方式 · %@", title]
                                                                 message:@"建议先用「常规还原」；仅在重启后仍无效时再用「强力重置」。"
                                                          preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    [mode addAction:[UIAlertAction actionWithTitle:@"常规还原（推荐，保留卡贴软链）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws confirmOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:NO];
    }]];
    [mode addAction:[UIAlertAction actionWithTitle:@"强力重置（清除自建目录与死软链）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws confirmOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:YES];
    }]];
    [mode addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    mode.popoverPresentationController.sourceView = anchor ?: self.view;
    mode.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:mode animated:YES completion:nil];
}

- (void)confirmOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    NSString *head = deep ? [NSString stringWithFormat:@"强力重置「%@」？", title] : [NSString stringWithFormat:@"常规还原「%@」？", title];
    NSString *msg = deep
        ? @"执行前会自动保存安全点。将先写回对应官方原生参数（大陆 / CUniq 74.0.2 · Singtel 74.0）、解锁目录，再清除本工具自建的 PRI 目录与失效/自建 prefs 软链。\n\n美版有锁卡贴机慎用（若卡贴失效需进卡贴菜单重刷）。完成后需【手动关机等屏幕全黑约 10 秒再开机】。"
        : @"执行前会自动保存安全点（可随时反悔）。还原后将写回对应官方原生参数（大陆 / CUniq 74.0.2 · Singtel 74.0）、归位被误指到自建目录的软链并解锁目录（保留卡贴原有其它软链）。\n\n完成后需【手动关机等屏幕全黑约 10 秒再开机】生效。";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:head message:msg preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:(deep ? @"确认强力重置" : @"确认还原") style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:deep];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    self.cancelRequested = NO;
    [self setBusyState:YES title:(deep ? @"强力重置中…" : @"官方兜底恢复中…") cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消操作，未做任何改动。" : @"暂时未获取系统目录写入权限，未做任何改动。"}];
        } else {
            @try {
                ok = deep
                    ? [engRef deepResetCarrierForType:cType slot:slot error:&err]
                    : [engRef restoreOfficialCleanFallbackForCarrierType:cType slot:slot error:&err];
            } @catch (NSException *ex) {
                err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"兜底恢复异常"}];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            if (ok) {
                NSString *okTitle = deep ? @"强力重置完成 ✅" : @"官方兜底恢复完成 ✅";
                NSString *okMsg = deep
                    ? [NSString stringWithFormat:@"已完成「%@」强力重置并保存安全点。\n\n请【手动关机等屏幕全黑约 10 秒再开机】，让系统重建配置后再决定是否重开 5G/5GA。", title]
                    : [NSString stringWithFormat:@"已将「%@」还原为对应官方原生参数并解锁目录（已保存安全点）。\n\n请【手动关机等屏幕全黑约 10 秒再开机】生效；如需重开 5G/5GA，重启后再点「开启 5G/5GA」。", title];
                [s showSimpleAlert:okTitle msg:okMsg];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : (deep ? @"强力重置未完成" : @"官方兜底恢复未完成")) msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onCleanupAutoBackupsTapped {
    if (_busy) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"清理旧自动快照？"
                                                              message:@"将删除较早的自动快照（install_* / pre_restore_*），始终保留原始基线、全部手动备份和最近 3 份自动快照。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即清理" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        BackupManagerViewController *s0 = ws;
        if (!s0) return;
        [s0 setBusyState:YES title:@"清理中…" cancellable:NO];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            BackupManagerViewController *sBg = ws;
            if (!sBg) return;
            NSError *err = nil;
            NSDictionary *res = [sBg->_eng cleanupOldAutoBackupsKeepRecent:3 error:&err];
            dispatch_async(dispatch_get_main_queue(), ^{
                BackupManagerViewController *s = ws;
                if (!s) return;
                [s setBusyState:NO title:nil cancellable:NO];
                [s reloadBackups];
                if ([res[@"ok"] boolValue]) {
                    NSUInteger rm = [res[@"removed"] unsignedIntegerValue];
                    unsigned long long freed = [res[@"freedBytes"] unsignedLongLongValue];
                    NSString *msg = (rm == 0)
                        ? @"当前自动快照不超过 3 份，无需清理。"
                        : [NSString stringWithFormat:@"已清理 %lu 份旧自动快照，释放 %@。", (unsigned long)rm, [s formatBytes:freed]];
                    [s showSimpleAlert:@"清理完成" msg:msg];
                } else {
                    [s showSimpleAlert:@"清理未完成" msg:(err.localizedDescription ?: @"请稍后重试")];
                }
            });
        });
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)confirmDeleteBackupAtPath:(NSString *)path title:(NSString *)title {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"删除此备份？"
                                                              message:[NSString stringWithFormat:@"删除「%@」后不可撤销（不影响手机当前已生效的配置）。", title]
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        BackupManagerViewController *s = ws;
        if (!s) return;
        NSError *err = nil;
        BOOL ok = [s->_eng deleteBackupAtPath:path error:&err];
        [s reloadBackups];
        if (!ok) [s showSimpleAlert:@"删除失败" msg:(err.localizedDescription ?: @"未知错误")];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
