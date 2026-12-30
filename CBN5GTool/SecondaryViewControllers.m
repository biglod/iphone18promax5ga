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
                    @"title": @"手动切换 4G、5G 与自动 5G",
                    @"sub": @"看懂数据线路、弱网回落和 5G-A",
                    @"icon": @"antenna.radiowaves.left.and.right",
                    @"color": CBNBlue(),
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 选择日常网络模式\n\n设置 → 蜂窝网络 → 选择号码或「蜂窝数据选项」→ 语音与数据。可选项以系统和运营商为准。\n\n## 优先用哪种网络？\n• 启用 5G：有可用的 5G 时优先使用；弱网仍可能回落。\n• 自动 5G：系统会在 5G 优势不明显时选择 LTE。\n• 4G / LTE：需要手动用 4G 时选这一项。\n\n## 什么时候用上 5G-A？\n在 5G 模式下由手机和网络协商。首页显示系统报告的制式，NR 或 NSA 不能证明本次发生了载波聚合。\n\n## 两条线路怎么区分？\n数据线路按系统服务标识匹配，不按卡号猜测。下方的卡片只检查当前配置文件。回到首页可刷新，不需要让助手常驻。"
                },
                @{
                    @"id": @"no_service",
                    @"title": @"某张卡突然「无服务」",
                    @"sub": @"区分系统无服务和助手未读到信息",
                    @"icon": @"exclamationmark.triangle.fill",
                    @"color": [UIColor systemOrangeColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 先看系统里的号码\n\n助手没有读到配置，不代表号码无服务。请在「设置 → 蜂窝网络」确认对应号码已启用。\n\n如果系统也显示无服务，请在覆盖正常的地方检查号码、套餐和运营商设置。仍不能接打电话时请联系运营商。"
                },
                @{
                    @"id": @"no_call",
                    @"title": @"能上网但打不了电话",
                    @"sub": @"数据注册不等于语音可用",
                    @"icon": @"phone.down.fill",
                    @"color": [UIColor systemRedColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 上网正常，电话异常\n\n先确认默认语音号码和出现异常的线路是否一致。可在系统里切到 4G / LTE 对照一次，再联系运营商核查语音业务和注册情况。\n\n保存 PLMN 偏好不代表 IMS 已注册。不要靠反复猜测归属码排障。"
                },
                @{
                    @"id": @"dual_sim",
                    @"title": @"双卡通话时另一条线路不可用",
                    @"sub": @"检查默认语音和数据号码",
                    @"icon": @"simcard.2.fill",
                    @"color": [UIColor systemTealColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 双卡通话时的数据线路\n\n通话时另一条线路的服务可能暂时受限。请在「设置 → 蜂窝网络 → 蜂窝数据」查看默认数据号码和「允许切换蜂窝数据」。\n\n如果挂断后仍无服务，或切回数据号码后不能上网，请核对两条线路各自的网络状态。"
                }
            ]
        },
        @{
            @"header": @"签名、报错与卡贴",
            @"items": @[
                @{
                    @"id": @"signing",
                    @"title": @"签名到期 / 素材校验失败",
                    @"sub": @"区分 App 可用性与网络注册",
                    @"icon": @"checkmark.shield.fill",
                    @"color": CBNGreen(),
                    @"actionTitle": @"一键运行 27 项素材自检",
                    @"actionKind": @"verify_assets",
                    @"body": @"# 签名和素材\n\n签名到期可能影响助手启动。手机如何注册由系统与网络决定，不能根据 App 能否打开来判断。\n\n删除 App 前先将备份导出到独立位置。如果素材自检失败，请停止更改配置。"
                },
                @{
                    @"id": @"sticker",
                    @"title": @"改卡后如何判断线路状态",
                    @"sub": @"配置、注册和通话分别看",
                    @"icon": @"lock.fill",
                    @"color": [UIColor systemIndigoColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 改卡后的线路\n\n长文件名只能帮助核对配置的运营商和版本，不能证明卡槽归属、基带型号或语音注册成功。\n\n如当前引用冲突、版本未核对或双卡偏好不一致，先保留原状，避免改动另一条线路。"
                }
            ]
        },
        @{
            @"header": @"机型、备份与日志",
            @"items": @[
                @{
                    @"id": @"models",
                    @"title": @"支持机型与三档模式说明",
                    @"sub": @"X80 完整 / 14-16 兼容 / C1·C1X·C2 拦截",
                    @"icon": @"iphone",
                    @"color": CBNBlue(),
                    @"actionTitle": @"前往运行日志生成摘要",
                    @"actionKind": @"logs",
                    @"body": [NSString stringWithFormat:@"# 支持机型与三档模式说明\n\n%@\n\n## 1. X80 完整模式\n• iPhone 17（18,3）、17 Pro（18,1）、17 Pro Max（18,2）、美版 iPhone 18 Pro Max（19,3）\n• 写入官方 6.2.162 PRI + 完整官方 74.0.2 Overlay；若检测到非 X80 板号/PRI 将自动拦截。\n\n## 2. 老高通兼容模式\n• iPhone 14/14 Plus（14,7/14,8）、14 Pro/PM（15,2/15,3）、15/15 Plus（15,4/15,5）、15 Pro/PM（16,1/16,2）、16/Plus/Pro/PM（17,1..17,4）\n• 不写 X80 6.2.162 PRI、不动软链、原样保留原生 DerPri，仅开启 SA / VoNR / NRCA 开关；禁用官方 X80 兜底。\n\n## 3. 暂不支持（硬拦截）\n• iPhone 16e（17,5 C1）、iPhone Air（18,4 C1X）、iPhone 18 Pro（19,2 暂按 C2 拦截）、iPhone 13 及更早与未核验机型。", curModelLine]
                },
                @{
                    @"id": @"backup",
                    @"title": @"删除 App 前怎样留好备份",
                    @"sub": @"把可用副本存到助手目录之外",
                    @"icon": @"clock.arrow.circlepath",
                    @"color": [UIColor systemOrangeColor],
                    @"actionTitle": @"前往安全备份与恢复",
                    @"actionKind": @"backups",
                    @"body": @"# 删除 App 前先导出\n\n## 1. 留一份独立副本\n在「安全备份与恢复」点选备份 →「导出到文件」。请选择 iCloud 云盘或其他独立位置，确认能找到 .cbnbackup.json。备份可能含线路信息，请勿公开分享。\n\n## 2. 区分卸载与删除\niOS 的「卸载 App」保留文稿与数据；「删除 App」会移除本地数据。导出文件不会让手机自动恢复配置。\n\n## 3. 重启后看什么？\n检查号码能否正常接打电话、使用蜂窝数据。重新注册、运营商设置更新或换卡后，网络状态可能变化。"
                },
                @{
                    @"id": @"logs",
                    @"title": @"怎么导出日志与一屏摘要",
                    @"sub": @"发微信 / 酷安不截断，一键导出完整包",
                    @"icon": @"doc.text.magnifyingglass",
                    @"color": [UIColor systemPurpleColor],
                    @"actionTitle": @"前往运行日志（摘要）",
                    @"actionKind": @"logs",
                    @"body": @"# 怎么导出日志与一屏摘要\n\n## 无需数据线（推荐）\n• 点主页右上角「日志」→ 点上方「体检」，自动生成 15～22 行「摘要」（含机型、模式、双卡 PRI / SA / VoNR / CarrierDomain、锁状态与素材自检）。\n• 发微信 / 酷安直接点「复制」即可不截断。\n• 需要完整日志时，点右上角分享 →「导出完整诊断包（推荐）」。\n\n## 数据线 USB 通道\n连接电脑并保持 App 在前台亮屏，可读取 Documents/engine_log.txt 与 deep_diag_latest.txt。"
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
            if ([actKind isEqualToString:@"verify_assets"]) {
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

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"摘要", @"体检", @"执行", @"启动", @"异常"]];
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

    UIButton *bDiag = MKCfgBtn(@"体检", nil, NO, CBNBlue(), CBNBlue(), 14);
    [bDiag.heightAnchor constraintEqualToConstant:38].active = YES;
    [bDiag addTarget:self action:@selector(onRunDeepDiag) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bCheck = MKCfgBtn(@"自检", nil, NO, CBNBlue(), CBNBlue(), 14);
    [bCheck.heightAnchor constraintEqualToConstant:38].active = YES;
    [bCheck addTarget:self action:@selector(onVerifyAssets) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[bRefresh, bCopy, bDiag, bCheck]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 10;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    for (UIView *v in @[_seg, _metaLabel, row]) [topWrap addSubview:v];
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
        [row.bottomAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:-10]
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
    _lastLoadedKey = nil;
    [self reloadCurrentLogForce:YES];
}

- (void)onRefreshBtn:(id)sender {
    [self reloadCurrentLogForce:YES];
}

- (void)reloadCurrentLogForce:(BOOL)force {
    if (_loading) return;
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
                if (s) s->_loading = NO;
            });
            return;
        }

        BOOL trunc = NO;
        NSString *raw = SA_ReadFileTailUTF8(path, 256 * 1024, &sz, NULL, &trunc);
        if (!raw.length) {
            raw = (idx == 0)
                ? @"（暂无一屏摘要，点上方「体检」即可自动生成，发微信 / 酷安不截断）"
                : @"（暂无内容，执行一次操作或点「体检」后这里会有记录）";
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
            if (s->_seg.selectedSegmentIndex != idx) return;
            BOOL wasEmpty = (s->_lastLoadedKey == nil);
            BOOL atBottom = (s->_tv.contentOffset.y + s->_tv.bounds.size.height >= s->_tv.contentSize.height - 80) || wasEmpty;
            s->_lastLoadedKey = curKey;
            s->_metaLabel.text = meta;
            s->_tv.attributedText = attr;
            if (atBottom && s->_tv.contentSize.height > s->_tv.bounds.size.height) {
                [s->_tv setContentOffset:CGPointMake(0, s->_tv.contentSize.height - s->_tv.bounds.size.height) animated:NO];
            }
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
    _metaLabel.text = @"正在后台生成一屏摘要与体检报告…";
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @try { [[StandaloneEngine sharedEngine] deepDiagnosticSnapshotGrant:YES]; } @catch (__unused NSException *ex) {}
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_seg.selectedSegmentIndex = 0;
            s->_lastLoadedKey = nil;
            [s reloadCurrentLogForce:YES];
        });
    });
}

- (void)onVerifyAssets {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *res = [[StandaloneEngine sharedEngine] verifyBundledAssets];
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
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
                                                              message:@"将完整保存双卡全部软链、Overlay 所有配置及四家 PRI/签名素材，并自动做 SHA-256 校验。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"备份备注（例如：重刷前正常5GA状态）";
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即备份" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        NSString *note = a.textFields.firstObject.text ?: @"";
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
                               msg:[NSString stringWithFormat:@"备注：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个\n已通过完整性校验，仅保存在本机。删除 App 前请另行导出。",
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
        UIDocumentPickerViewController *picker = nil;
        Class utCls = NSClassFromString(@"UTType");
        SEL typeSel = NSSelectorFromString(@"typeWithIdentifier:");
        SEL initSel = NSSelectorFromString(@"initForOpeningContentTypes:asCopy:");
        if (utCls && [utCls respondsToSelector:typeSel] && [UIDocumentPickerViewController instancesRespondToSelector:initSel]) {
            id tJson = ((id (*)(id, SEL, id))objc_msgSend)(utCls, typeSel, @"public.json");
            id tData = ((id (*)(id, SEL, id))objc_msgSend)(utCls, typeSel, @"public.data");
            if (tJson && tData) {
                picker = ((id (*)(id, SEL, id, BOOL))objc_msgSend)([UIDocumentPickerViewController alloc], initSel, @[tJson, tData], YES);
            }
        }
        if (!picker) {
            picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.json", @"public.data"] inMode:UIDocumentPickerModeImport];
        }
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
    if (section == 0) return @"删除 App 前，点选下方备份 → 导出到文件。请保存到助手目录之外，确认能找到 .cbnbackup.json，不要公开分享。";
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
        NSArray *titles = @[@"立即创建安全备份", @"导入外部备份", @"兜底还原与基线保护", @"清理旧自动快照"];
        NSArray *subs = @[
            @"保存双卡软链、全部 Overlay 与四家 PRI（SHA-256 校验）",
            @"导入 .cbnbackup.json 备份包",
            @"查看还原限制，导出原始基线",
            @"保留原始基线、全部手动备份与最近 3 份自动快照"
        ];
        NSArray *syms = @[@"plus.circle.fill", @"square.and.arrow.down.fill", @"shield.lefthalf.filled", @"trash.circle.fill"];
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
        [ws runExportBackupAtPath:path];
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
                                                              message:@"整包恢复可能同时改变两张卡。校验通过只代表文件完整，不代表适用于当前系统或线路。请先导出可用副本。"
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

- (void)runExportBackupAtPath:(NSString *)path {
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
                UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
                    initForExportingURLs:@[outURL] asCopy:YES];
                s->_exportTempURL = outURL;
                s->_exportPicker = picker;
                picker.delegate = s;
                [s presentViewController:picker animated:YES completion:nil];
            } else {
                [s showSimpleAlert:@"导出未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onOfficialFallbackTapped:(UIView *)anchor {
    if (_busy) return;
    NSDictionary *baseline = nil;
    for (NSDictionary *item in _autoBackups) {
        if ([item[@"kind"] isEqual:@"baseline"]) { baseline = item; break; }
    }
    NSString *detail = !baseline ? @"尚无原始基线。"
        : ([baseline[@"isDirtyBaseline"] boolValue] ? @"原始基线可能已被修改，导出仅供核对。" : @"可先导出原始基线，保存到助手目录之外。");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已暂停兜底还原"
        message:[@"批量还原或重置可能覆盖其他版本或另一张卡的配置。这里只提供备份导出。\n\n" stringByAppendingString:detail]
        preferredStyle:UIAlertControllerStyleAlert];
    NSString *path = baseline[@"path"];
    if (path.length) {
        __weak typeof(self) ws = self;
        [alert addAction:[UIAlertAction actionWithTitle:@"导出原始基线" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws runExportBackupAtPath:path];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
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
                                                              message:[NSString stringWithFormat:@"删除「%@」后不可撤销。请先确认已有独立副本。", title]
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
