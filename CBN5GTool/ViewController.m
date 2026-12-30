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

#import "ViewController.h"
#import "UIHelpers.h"
#import "SecondaryViewControllers.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"
#import "CBNLineStatus.h"
#import <CoreTelephony/CTTelephonyNetworkInfo.h>

#pragma mark - 单张 SIM 卡视图模型

@interface SimCardBox : NSObject
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, copy) NSString *detectedType;
@property (nonatomic, assign) BOOL profileUncertain;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *changeBtn;
@property (nonatomic, strong) UIImageView *statusIcon;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *subStatusLabel;
@property (nonatomic, strong) UIButton *installBtn;
@property (nonatomic, strong) UIButton *restoreBtn;
@property (nonatomic, strong) UIView *progressBox;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) UIButton *cancelBtn;
@end
@implementation SimCardBox
@end

#pragma mark - 主界面

@interface ViewController () <CTTelephonyNetworkInfoDelegate>
@property (atomic, assign) BOOL cancelAccessRequested;
@property (atomic, assign) BOOL inWritePhase;
@end

@implementation ViewController {
    StandaloneEngine *eng;
    dispatch_queue_t workQueue;
    SA_AmbientBackdropView *_backdrop;
    UIScrollView *_scrollView;
    UIStackView *_rootStack;
    SimCardBox *_box1;
    SimCardBox *_box2;
    NSString *_manualType1;   // nil = 自动识别
    NSString *_manualType2;
    BOOL _isBusy;
    NSString *_activeSlot;
    NSUInteger _refreshGeneration;
    CTTelephonyNetworkInfo *_networkInfo;
    UILabel *_radioLabel;
    UILabel *_backupSubLabel;
    UIImageView *_deviceIconView;
    UILabel *_deviceModeLabel;
    NSDictionary *_lastCompat;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CBNTraceLog(@"ViewController v%@ UI viewDidLoad enter", [StandaloneEngine appVersionDisplay]);
    self.title = @"5GA 助手";
    self.view.backgroundColor = [UIColor clearColor];
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.navigationController.navigationBar.tintColor = CBNBlue();
    if (!SA_IsLiquidGlassAvailable()) {
        UINavigationBarAppearance *stdNav = [[UINavigationBarAppearance alloc] init];
        [stdNav configureWithDefaultBackground];
        UINavigationBarAppearance *edgeNav = [[UINavigationBarAppearance alloc] init];
        [edgeNav configureWithTransparentBackground];
        self.navigationItem.standardAppearance = stdNav;
        self.navigationItem.compactAppearance = stdNav;
        self.navigationItem.scrollEdgeAppearance = edgeNav;
    }
    _backdrop = SA_InstallAmbientBackdrop(self.view);

    eng = [StandaloneEngine sharedEngine];
    [eng startUsbPolling];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onUsbTaskDone:) name:@"CBN5GSAUsbTaskDone" object:nil];

    workQueue = dispatch_queue_create("com.cbn5g.eng.work.v130", DISPATCH_QUEUE_SERIAL);

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"日志" style:UIBarButtonItemStylePlain target:self action:@selector(onOpenLogs)];

    _networkInfo = [CTTelephonyNetworkInfo new];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onAppActive:)
        name:UIApplicationDidBecomeActiveNotification object:nil];
    [self buildSimpleUI];

    __weak typeof(self) ws = self;
    [eng setLogHandler:^(NSString *msg) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s || !s->_isBusy || !s.inWritePhase) return;
            SimCardBox *b = [s boxForSlot:s->_activeSlot];
            if (b && [msg hasPrefix:@"══"]) return;
            if (b && msg.length > 0 && msg.length <= 42) b.progressLabel.text = msg;
        });
    }];

    // 启动只做本地素材自检。状态刷新不申请系统权限。
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        NSDictionary *assetRes = [s->eng verifyBundledAssets];
        if (![assetRes[@"ok"] boolValue]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws showAlert:@"检测到安装包异常"
                          msg:(assetRes[@"summary"] ?: @"未通过素材校验。")
                  actionTitle:@"查看排查"
                actionHandler:^{ [ws openGuideTopic:@"signing"]; }];
            });
        }
    });
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshBackupCardSummary];
    _networkInfo.delegate = self;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onRadioChange:)
        name:CTServiceRadioAccessTechnologyDidChangeNotification object:nil];
    [self refreshBothSlotsReadOnly];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    _networkInfo.delegate = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self name:CTServiceRadioAccessTechnologyDidChangeNotification object:nil];
    ++_refreshGeneration;
    [_backdrop stopAmbientMotion];
}

- (void)updateRadioLabel {
    NSDictionary *labels = @{CTRadioAccessTechnologyNR: @"5G NR",
                             CTRadioAccessTechnologyNRNSA: @"5G NSA",
                             CTRadioAccessTechnologyLTE: @"4G LTE"};
    NSString *before = _networkInfo.dataServiceIdentifier;
    NSDictionary *services = [_networkInfo.serviceCurrentRadioAccessTechnology copy];
    NSString *current = [before isEqual:_networkInfo.dataServiceIdentifier] ? before : nil;
    _radioLabel.text = CBNLineStatus(services, current, labels);
}

// CoreTelephony 回调不保证在主线程。重新取整组服务，避免沿用换卡前的数据线路。
- (void)onRadioChange:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.view.window) [self updateRadioLabel];
    });
}

- (void)dataServiceIdentifierDidChange:(NSString *)identifier {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.view.window) [self refreshBothSlotsReadOnly];
    });
}

- (void)onAppActive:(NSNotification *)note {
    if (self.view.window) [self refreshBothSlotsReadOnly];
}

- (void)onTapStatusLabel:(UITapGestureRecognizer *)gr {
    if (_isBusy) return;
    SimCardBox *b = (gr.view.tag == 11) ? _box2 : _box1;
    b.statusLabel.text = @"正在核对配置…";
    b.statusLabel.textColor = CBNBlue();
    [self refreshBothSlotsReadOnly];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onUsbTaskDone:(NSNotification *)note {
    [self refreshBothSlotsReadOnly];
}

- (void)onOpenNetworkGuide {
    [self openGuideTopic:@"no_5ga"];
}

- (void)buildSimpleUI {
    _scrollView = [[UIScrollView alloc] init];
    _scrollView.backgroundColor = [UIColor clearColor];
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_scrollView];
    [NSLayoutConstraint activateConstraints:@[
        [_scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    // 背景光晕视图占用了 subviews[0]，显式绑定滚动视图以便 iOS 15–27 正确联动大标题收起与导航栏材质
    [self setContentScrollView:_scrollView forEdge:NSDirectionalRectEdgeAll];

    _rootStack = [[UIStackView alloc] init];
    _rootStack.axis = UILayoutConstraintAxisVertical;
    _rootStack.spacing = 14;
    _rootStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:_rootStack];
    [NSLayoutConstraint activateConstraints:@[
        [_rootStack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor constant:14],
        [_rootStack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor constant:-24],
        [_rootStack.leadingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [_rootStack.trailingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    UIView *devicePill = [self buildDeviceModePill];
    [_rootStack addArrangedSubview:devicePill];
    [self applyCompatInfo:[eng deviceCompatibilityInfo]];

    UILabel *radio = nil;
    UIView *network = MKRowCard(@"antenna.radiowaves.left.and.right", CBNBlue(),
                                @"蜂窝网络 · 4G / 5G 指南", @"读取中…", &radio,
                                self, @selector(onOpenNetworkGuide));
    radio.numberOfLines = 0;
    radio.textColor = CBNInk();
    radio.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    radio.adjustsFontForContentSizeCategory = YES;
    _radioLabel = radio;
    network.accessibilityHint = @"查看如何选择 4G、启用 5G 或自动 5G";
    [_rootStack addArrangedSubview:network];

    _box1 = [self buildOneCardView:@"1"];
    _box2 = [self buildOneCardView:@"2"];
    [_rootStack addArrangedSubview:_box1.cardView];
    [_rootStack addArrangedSubview:_box2.cardView];

    UILabel *bkSub = nil;
    UIView *backupCard = MKRowCard(@"clock.arrow.circlepath", CBNBlue(),
                                   @"安全备份与恢复",
                                   @"删除 App 前请先导出备份",
                                   &bkSub, self, @selector(onOpenBackups));
    _backupSubLabel = bkSub;
    [_rootStack addArrangedSubview:backupCard];
    [self refreshBackupCardSummary];

    UIView *guideCard = MKRowCard(@"book.closed.fill", [UIColor systemIndigoColor],
                                  @"问题指南",
                                  @"掉 4G / 无 5GA / 无服务 / 通话排查",
                                  NULL, self, @selector(onOpenGuide));
    guideCard.accessibilityHint = @"点击查看常见问题与电话排查方法";
    [_rootStack addArrangedSubview:guideCard];

    UIView *donateCard = MKRowCard(@"cup.and.saucer.fill", [UIColor systemOrangeColor],
                                   @"赞赏支持",
                                   @"自愿请作者喝奶茶（支付宝 / 微信）",
                                   NULL, self, @selector(onOpenDonate));
    [_rootStack addArrangedSubview:donateCard];

    UIView *sponsorCard = [self buildSponsorPosterCard];
    if (sponsorCard) [_rootStack addArrangedSubview:sponsorCard];

    NSString *verText = [NSString stringWithFormat:@"v%@ (build %@) · 纯本地无联网\n开源免费 (GPL-3.0) · biglod · github.com/biglod/iphone18promax5ga",
                         [StandaloneEngine appVersionShort], [StandaloneEngine appBuildString]];
    UILabel *ver = MKLabel(verText, 12, UIFontWeightRegular, [UIColor tertiaryLabelColor]);
    ver.textAlignment = NSTextAlignmentCenter;
    [_rootStack addArrangedSubview:ver];

    UIButton *bLic = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *licCfg = [UIButtonConfiguration plainButtonConfiguration];
    licCfg.title = @"开源协议与版权声明";
    licCfg.baseForegroundColor = CBNBlue();
    licCfg.image = [UIImage systemImageNamed:@"checkmark.shield" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIFontWeightMedium]];
    licCfg.imagePadding = 4.0;
    licCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        return out;
    };
    bLic.configuration = licCfg;
    bLic.translatesAutoresizingMaskIntoConstraints = NO;
    [bLic.heightAnchor constraintEqualToConstant:30].active = YES;
    [bLic addTarget:self action:@selector(onOpenLicense) forControlEvents:UIControlEventTouchUpInside];
    [_rootStack addArrangedSubview:bLic];
}

- (SimCardBox *)buildOneCardView:(NSString *)slot {
    SimCardBox *box = [SimCardBox new];
    box.profileUncertain = YES;
    UIStackView *st = nil;
    UIView *card = MKCard(&st, 12, UIEdgeInsetsMake(18, 18, 18, 18));
    box.cardView = card;

    // 顶行：SIM 徽标 + 运营商名 + 原生 UIMenu「偏好」
    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintEqualToConstant:32].active = YES;

    UIView *slotPill = [[UIView alloc] init];
    slotPill.backgroundColor = [CBNBlue() colorWithAlphaComponent:0.14];
    SA_ApplySquircle(slotPill, 13.0);
    slotPill.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *simIc = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIFontWeightSemibold];
    UIImageView *simIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"simcard.fill" withConfiguration:simIc]];
    simIV.tintColor = CBNBlue();
    simIV.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *slotNum = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 13, UIFontWeightSemibold, CBNBlue());
    [slotPill addSubview:simIV];
    [slotPill addSubview:slotNum];
    [NSLayoutConstraint activateConstraints:@[
        [simIV.leadingAnchor constraintEqualToAnchor:slotPill.leadingAnchor constant:8],
        [simIV.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotNum.leadingAnchor constraintEqualToAnchor:simIV.trailingAnchor constant:4],
        [slotNum.trailingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:-8],
        [slotNum.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotPill.heightAnchor constraintEqualToConstant:26]
    ]];

    UILabel *titleL = MKLabel(@"识别中…", 20, UIFontWeightBold, CBNInk());
    box.titleLabel = titleL;

    UIButtonConfiguration *chgCfg = [UIButtonConfiguration plainButtonConfiguration];
    chgCfg.title = @"偏好";
    chgCfg.baseForegroundColor = CBNBlue();
    chgCfg.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIFontWeightBold]];
    chgCfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    chgCfg.imagePadding = 3.0;
    chgCfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 10, 6, 4);
    chgCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        return out;
    };
    UIButton *chg = [UIButton buttonWithConfiguration:chgCfg primaryAction:nil];
    chg.tag = [slot isEqualToString:@"1"] ? 101 : 102;
    chg.showsMenuAsPrimaryAction = YES;
    chg.menu = [self carrierMenuForSlot:slot];
    chg.translatesAutoresizingMaskIntoConstraints = NO;
    box.changeBtn = chg;

    for (UIView *v in @[slotPill, titleL, chg]) [headRow addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [slotPill.leadingAnchor constraintEqualToAnchor:headRow.leadingAnchor],
        [slotPill.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.leadingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:10],
        [titleL.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [chg.trailingAnchor constraintEqualToAnchor:headRow.trailingAnchor],
        [chg.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.trailingAnchor constraintLessThanOrEqualToAnchor:chg.leadingAnchor constant:-6]
    ]];
    [st addArrangedSubview:headRow];

    // 状态行：SF Symbol 图标 + 文字（整行点击强制刷新）
    UIStackView *stRow = [[UIStackView alloc] init];
    stRow.axis = UILayoutConstraintAxisHorizontal;
    stRow.alignment = UIStackViewAlignmentCenter;
    stRow.spacing = 6;
    stRow.tag = [slot isEqualToString:@"2"] ? 11 : 12;
    stRow.userInteractionEnabled = YES;
    [stRow addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapStatusLabel:)]];
    stRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    UIImageView *stIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"circle" withConfiguration:stIc]];
    stIV.tintColor = CBNSub();
    stIV.contentMode = UIViewContentModeScaleAspectFit;
    stIV.translatesAutoresizingMaskIntoConstraints = NO;
    [stIV.widthAnchor constraintEqualToConstant:17].active = YES;
    [stIV.heightAnchor constraintEqualToConstant:17].active = YES;
    box.statusIcon = stIV;

    UILabel *stL = MKLabel(@"查询中…", 15, UIFontWeightSemibold, CBNSub());
    box.statusLabel = stL;
    [stRow addArrangedSubview:stIV];
    [stRow addArrangedSubview:stL];

    UIStackView *statusGroup = [[UIStackView alloc] initWithArrangedSubviews:@[stRow]];
    statusGroup.axis = UILayoutConstraintAxisVertical;
    statusGroup.spacing = 3;
    statusGroup.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *subL = MKLabel(@"", 13, UIFontWeightRegular, CBNSub());
    box.subStatusLabel = subL;
    [statusGroup addArrangedSubview:subL];
    [st addArrangedSubview:statusGroup];

    // 按钮行：iOS 26+ 原生 Liquid Glass 按钮，低版本回退 filled + tinted 胶囊
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bInst = MKCfgBtn(@"更改配置", @"slider.horizontal.3", NO, CBNBlue(), CBNBlue(), 15);
    [bInst.heightAnchor constraintEqualToConstant:48].active = YES;
    bInst.tag = [slot isEqualToString:@"1"] ? 201 : 202;
    [bInst addTarget:self action:@selector(onInstallTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.installBtn = bInst;

    UIButton *bRest = MKCfgBtn(@"恢复配置", @"arrow.counterclockwise", NO, CBNBlue(), CBNBlue(), 15);
    [bRest.heightAnchor constraintEqualToConstant:48].active = YES;
    bRest.tag = [slot isEqualToString:@"1"] ? 301 : 302;
    [bRest addTarget:self action:@selector(onRestoreTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.restoreBtn = bRest;
    bInst.enabled = bRest.enabled = NO;

    [btnRow addArrangedSubview:bInst];
    [btnRow addArrangedSubview:bRest];
    [st addArrangedSubview:btnRow];

    // 进度区域（默认隐藏；权限等待阶段显示「取消」，开始写入后自动隐藏）
    UIView *pBox = [[UIView alloc] init];
    pBox.hidden = YES;
    pBox.translatesAutoresizingMaskIntoConstraints = NO;
    UIProgressView *pv = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    pv.progressTintColor = CBNBlue();
    pv.trackTintColor = [UIColor tertiarySystemFillColor];
    SA_ApplySquircle(pv, 3.0);
    pv.clipsToBounds = YES;
    pv.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *pL = MKLabel(@"", 12, UIFontWeightMedium, CBNSub());
    pL.numberOfLines = 1;
    pL.lineBreakMode = NSLineBreakByTruncatingTail;

    UIButtonConfiguration *cCfg = [UIButtonConfiguration plainButtonConfiguration];
    cCfg.title = @"取消";
    cCfg.baseForegroundColor = CBNBlue();
    cCfg.contentInsets = NSDirectionalEdgeInsetsMake(0, 8, 0, 0);
    cCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
        return out;
    };
    UIButton *cBtn = [UIButton buttonWithConfiguration:cCfg primaryAction:nil];
    cBtn.hidden = YES;
    cBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [cBtn addTarget:self action:@selector(onCancelAccessTapped) forControlEvents:UIControlEventTouchUpInside];

    [pBox addSubview:pv];
    [pBox addSubview:pL];
    [pBox addSubview:cBtn];
    [NSLayoutConstraint activateConstraints:@[
        [pv.topAnchor constraintEqualToAnchor:pBox.topAnchor constant:2],
        [pv.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pv.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pv.heightAnchor constraintEqualToConstant:6],
        [pL.topAnchor constraintEqualToAnchor:pv.bottomAnchor constant:7],
        [pL.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pL.bottomAnchor constraintEqualToAnchor:pBox.bottomAnchor],
        [cBtn.centerYAnchor constraintEqualToAnchor:pL.centerYAnchor],
        [cBtn.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pL.trailingAnchor constraintLessThanOrEqualToAnchor:cBtn.leadingAnchor constant:-6]
    ]];
    [cBtn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.progressBox = pBox;
    box.progressView = pv;
    box.progressLabel = pL;
    box.cancelBtn = cBtn;
    [st addArrangedSubview:pBox];

    return box;
}

#pragma mark - 状态刷新与运营商选择

- (SimCardBox *)boxForSlot:(NSString *)s { return [s isEqualToString:@"1"] ? _box1 : _box2; }
- (NSString *)manualTypeForSlot:(NSString *)s { return [s isEqualToString:@"1"] ? _manualType1 : _manualType2; }
- (void)setManualType:(NSString *)t forSlot:(NSString *)s {
    if ([s isEqualToString:@"1"]) _manualType1 = t; else _manualType2 = t;
}

// 只有主线程读写选择和刷新代号；后台只使用本轮的不可变快照。
- (void)refreshBothSlotsReadOnly {
    [self updateRadioLabel];
    if (_isBusy) return;
    NSUInteger generation = ++_refreshGeneration;
    NSString *first = _manualType1, *second = _manualType2;
    StandaloneEngine *engine = eng;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        NSDictionary *st1 = [engine statusWithSlot:@"1" carrierType:first];
        NSDictionary *st2 = [engine statusWithSlot:@"2" carrierType:second];
        NSDictionary *compat = [engine deviceCompatibilityInfo];
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s || generation != s->_refreshGeneration || s->_isBusy) return;
            [s applyCompatInfo:compat];
            [s applyStatus:st1 toSlot:@"1"];
            [s applyStatus:st2 toSlot:@"2"];
        });
    });
}

- (void)applyStatus:(NSDictionary *)st toSlot:(NSString *)slot {
    SimCardBox *b = [self boxForSlot:slot];
    b.detectedType = st[@"carrier_type"] ?: @"unknown";
    NSString *title = [b.detectedType isEqual:@"unknown"] ? @"未识别" : [eng carrierTitleForType:b.detectedType];
    BOOL ready = [st[@"ok"] boolValue];
    NSString *newStatusText = st[@"summary"] ?: @"当前配置无法核对";
    UIColor *newColor = ready ? CBNGreen() : [UIColor systemOrangeColor];
    NSString *newIcon = ready ? @"checkmark.circle.fill" : @"exclamationmark.circle";

    BOOL changed = ![b.titleLabel.text isEqualToString:title] || ![b.statusLabel.text isEqualToString:newStatusText];
    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    void (^applyText)(void) = ^{
        b.titleLabel.text = title;
        b.statusIcon.image = [UIImage systemImageNamed:newIcon withConfiguration:stIc];
        b.statusIcon.tintColor = newColor;
        b.statusLabel.text = newStatusText;
        b.statusLabel.textColor = CBNInk();
    };
    if (changed && !UIAccessibilityIsReduceMotionEnabled()) {
        [UIView transitionWithView:b.cardView duration:0.20 options:(UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction) animations:applyText completion:nil];
    } else {
        applyText();
    }

    b.profileUncertain = [st[@"uncertain"] boolValue];
    b.installBtn.enabled = b.restoreBtn.enabled = !b.profileUncertain;
    b.changeBtn.menu = [self carrierMenuForSlot:slot];

    NSMutableArray *notes = [NSMutableArray array];
    NSString *version = st[@"ov_version"];
    if (version.length && ![b.detectedType isEqual:@"unknown"]) [notes addObject:[@"配置 " stringByAppendingString:version]];
    if (ready) [notes addObject:@"4G / 5G 入口与自动 5G 声明齐全"];
    if (b.profileUncertain) [notes addObject:@"仅查看 · 点状态重新核对"];
    NSString *manual = [self manualTypeForSlot:slot];
    if (manual.length) [notes addObject:[@"手选 " stringByAppendingString:[eng carrierTitleForType:manual]]];
    NSString *pref = [NSUserDefaults.standardUserDefaults stringForKey:[@"plmn_pref_" stringByAppendingString:slot]];
    if (pref.length == 5) [notes addObject:[@"PLMN 偏好 " stringByAppendingString:pref]];
    b.subStatusLabel.text = [notes componentsJoinedByString:@" · "];
    b.subStatusLabel.hidden = !notes.count;
}

- (UIMenu *)carrierMenuForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    NSString *cType = manualNow.length ? manualNow : [self boxForSlot:slot].detectedType;
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    __weak typeof(self) ws = self;

    NSArray *pairs = @[
        @[@"自动识别", @""],
        @[@"中国移动", @"cmcc"],
        @[@"中国联通", @"unicom"],
        @[@"中国电信", @"telecom"],
        @[@"中国广电", @"cbn"]
    ];
    NSMutableArray<UIAction *> *carrierActions = [NSMutableArray array];
    for (NSArray *pair in pairs) {
        NSString *title = pair[0], *val = pair[1];
        UIAction *act = [UIAction actionWithTitle:title image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [s setManualType:(val.length ? val : nil) forSlot:slot];
            [s refreshBothSlotsReadOnly];
        }];
        act.state = [manualNow isEqualToString:val] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [carrierActions addObject:act];
    }

    NSMutableArray *entries = [NSMutableArray array];
    if ([cType isEqualToString:@"unicom"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"unicom"],
            @[@"46001（常用）", @"46001", @"unicom"],
            @[@"46009", @"46009", @"unicom"],
            @[@"46006", @"46006", @"unicom"],
            @[@"46010", @"46010", @"unicom"]
        ]];
    } else if ([cType isEqualToString:@"cmcc"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（推荐）", @"auto", @"cmcc"],
            @[@"46000", @"46000", @"cmcc"],
            @[@"46002", @"46002", @"cmcc"],
            @[@"46004", @"46004", @"cmcc"],
            @[@"46007", @"46007", @"cmcc"],
            @[@"46008", @"46008", @"cmcc"]
        ]];
    } else if ([cType isEqualToString:@"telecom"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（默认 mnc011）", @"auto", @"telecom"],
            @[@"46011", @"46011", @"telecom"],
            @[@"46003", @"46003", @"telecom"],
            @[@"46005", @"46005", @"telecom"]
        ]];
    } else if ([cType isEqualToString:@"cbn"]) {
        [entries addObject:@[@"46015（固定）", @"auto", @"cbn"]];
    } else {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @""],
            @[@"联通 46001", @"46001", @"unicom"],
            @[@"联通 46009", @"46009", @"unicom"],
            @[@"移动 46000", @"46000", @"cmcc"],
            @[@"移动 46002", @"46002", @"cmcc"],
            @[@"移动 46008", @"46008", @"cmcc"],
            @[@"电信 46011", @"46011", @"telecom"]
        ]];
    }
    NSMutableArray<UIAction *> *plmnActions = [NSMutableArray array];
    for (NSArray *e in entries) {
        NSString *baseTitle = e[0], *val = e[1], *ctRef = e[2];
        UIAction *act = [UIAction actionWithTitle:baseTitle image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [[NSUserDefaults standardUserDefaults] setObject:val forKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]];
            NSString *mType = [s manualTypeForSlot:slot];
            if (![val isEqualToString:@"auto"] && ctRef.length > 0 && mType.length && ![mType isEqualToString:ctRef]) {
                [s setManualType:ctRef forSlot:slot];
            }
            [s refreshBothSlotsReadOnly];
            NSString *tipMsg = [val isEqualToString:@"auto"]
                ? @"已保存自动偏好。手机当前的网络和语音配置没有改变。"
                : [NSString stringWithFormat:@"已保存 PLMN %@ 偏好，未修改系统配置。相同运营商的双卡可能共用设置。", val];
            [s showAlert:@"PLMN 设置已保存" msg:tipMsg];
        }];
        act.state = [val isEqualToString:curPlmn] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [plmnActions addObject:act];
    }

    UIImage *plmnIcon = [UIImage systemImageNamed:@"antenna.radiowaves.left.and.right"];
    NSString *plmnTitle = [NSString stringWithFormat:@"PLMN 归属域（%@）", [curPlmn isEqualToString:@"auto"] ? @"自动" : curPlmn];
    UIMenu *plmnMenu = [UIMenu menuWithTitle:plmnTitle image:plmnIcon identifier:nil options:0 children:plmnActions];
    UIMenu *carrierGroup = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:carrierActions];
    return [UIMenu menuWithTitle:[NSString stringWithFormat:@"卡 %@ 运营商与归属域", slot] children:@[carrierGroup, plmnMenu]];
}

#pragma mark - 开启 / 恢复 操作流（统一走 weakSelf + 共享权限等待）

- (void)setBusyUI:(BOOL)busy {
    _isBusy = busy;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.installBtn.enabled = b.restoreBtn.enabled = !busy && !b.profileUncertain;
        b.changeBtn.enabled = !busy;
        if (!busy) {
            UIButtonConfiguration *icfg = b.installBtn.configuration;
            if (icfg.showsActivityIndicator) { icfg.showsActivityIndicator = NO; b.installBtn.configuration = icfg; }
            UIButtonConfiguration *rcfg = b.restoreBtn.configuration;
            if (rcfg.showsActivityIndicator) { rcfg.showsActivityIndicator = NO; b.restoreBtn.configuration = rcfg; }
            b.cancelBtn.hidden = YES;
            b.progressBox.hidden = YES;
        }
    }
}

- (void)onCancelAccessTapped {
    self.cancelAccessRequested = YES;
    SimCardBox *b = [self boxForSlot:_activeSlot];
    if (b) {
        b.cancelBtn.enabled = NO;
        b.progressLabel.text = @"正在取消…";
    }
}

- (void)setButtonSpinner:(UIButton *)btn spinning:(BOOL)spinning {
    UIButtonConfiguration *cfg = btn.configuration;
    if (!cfg) return;
    cfg.showsActivityIndicator = spinning;
    btn.configuration = cfg;
}

- (void)updateProgressOnMainForSlot:(NSString *)slot fraction:(float)fraction text:(NSString *)text showCancel:(BOOL)showCancel {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b) return;
    b.progressBox.hidden = NO;
    b.cancelBtn.hidden = !showCancel;
    b.cancelBtn.enabled = showCancel && !self.cancelAccessRequested;
    float clamped = fmaxf(0.0f, fminf(1.0f, fraction));
    [b.progressView setProgress:clamped animated:YES];
    if (text.length) b.progressLabel.text = text;
}

- (NSString *)confirmedTypeForSlot:(NSString *)slot {
    NSString *type = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    if ([type isEqual:@"unknown"] || ![type isEqual:[self boxForSlot:slot].detectedType]) {
        [self showAlert:@"无法确认运营商" msg:@"手选或系统识别的运营商与当前配置无法相互核对。请保留原状。"];
        return nil;
    }
    return type;
}

- (void)onInstallTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSDictionary *compat = [eng deviceCompatibilityInfo];
    if (![compat[@"compatible"] boolValue]) {
        __weak typeof(self) ws = self;
        [self showAlert:@"当前机型暂不支持"
                    msg:[NSString stringWithFormat:@"%@\n\n请先保留现有配置并导出可用备份。", compat[@"reason"] ?: @"非支持基带机型"]
            actionTitle:@"查看支持机型"
          actionHandler:^{ [ws openGuideTopic:@"models"]; }];
        return;
    }
    NSString *slot = (sender.tag == 201) ? @"1" : @"2";
    NSString *cType = [self confirmedTypeForSlot:slot];
    if (!cType) return;
    NSString *title = [eng carrierTitleForType:cType];
    BOOL isLegacy = [compat[@"mode"] isEqualToString:@"legacy_overlay_only"];
    NSString *alertTitle = isLegacy
        ? [NSString stringWithFormat:@"老高通兼容模式 · 卡 %@（%@）", slot, title]
        : [NSString stringWithFormat:@"更改卡 %@（%@）的配置？", slot, title];
    NSString *alertMsg = @"这会更改运营商配置，可能影响同网的另一张卡。请先将可用备份导出到 App 之外。\n\n只想切换 4G 或 5G？请取消并使用系统的「语音与数据」。";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:alertTitle
        message:alertMsg
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"确认更改" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onRestoreTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 301) ? @"1" : @"2";
    NSString *otherSlot = [slot isEqualToString:@"1"] ? @"2" : @"1";
    NSString *cType = [self confirmedTypeForSlot:slot];
    if (!cType) return;
    NSString *otherType = [eng normalizeCarrierType:[self manualTypeForSlot:otherSlot] forSlot:otherSlot];
    NSString *title = [eng carrierTitleForType:cType];
    BOOL sameCarrier = [@[@"cmcc", @"unicom", @"telecom"] containsObject:cType] && [cType isEqualToString:otherType];
    __weak typeof(self) ws = self;
    if (sameCarrier) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@（%@）", slot, title ?: @""]
            message:[NSString stringWithFormat:@"两张卡可能共用%@的配置。恢复共享配置会影响两条线路，请先导出备份。", title ?: @""]
            preferredStyle:UIAlertControllerStyleActionSheet];
        [sheet addAction:[UIAlertAction actionWithTitle:@"连同双卡共享配置一起恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:YES];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"按当前卡恢复（不选共享项）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:NO];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = sender;
        sheet.popoverPresentationController.sourceRect = sender.bounds;
        [self presentViewController:sheet animated:YES completion:nil];
        return;
    }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"按卡 %@ 恢复备份？", slot]
        message:[NSString stringWithFormat:@"将按卡 %@（%@）恢复。共用的配置可能影响另一张卡，请先导出备份。", slot, title ?: @""]
        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"恢复本卡" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:NO];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runSlotOperation:(NSString *)slot isRestore:(BOOL)isRestore type:(NSString *)cType includeShared:(BOOL)includeShared {
    if (_isBusy) return;
    self.cancelAccessRequested = NO;
    self.inWritePhase = NO;
    [self setBusyUI:YES];
    _activeSlot = slot;
    SimCardBox *activeBox = [self boxForSlot:slot];
    [self setButtonSpinner:(isRestore ? activeBox.restoreBtn : activeBox.installBtn) spinning:YES];
    [self updateProgressOnMainForSlot:slot fraction:0.05f text:@"核对当前配置与双卡偏好…" showCancel:NO];

    __weak typeof(self) ws = self;
    if (!isRestore) {
        eng.progressHandler = ^(NSInteger step, NSInteger total, NSString *title) {
            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *s = ws;
                if (!s || !s->_isBusy) return;
                float ratio = (total > 0) ? ((float)step / (float)total) : 0.0f;
                [s updateProgressOnMainForSlot:slot fraction:(0.20f + 0.80f * ratio) text:title showCancel:NO];
            });
        };
    }

    dispatch_async(workQueue, ^{
        ViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->eng;
        @try {
            NSString *warning = [engRef profileWarningForSlot:slot carrierType:cType restoring:isRestore];
            if (warning.length) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [ws finishBusyAndRefresh];
                    [ws showAlert:@"已停止，未更改配置" msg:warning];
                });
                return;
            }
            BOOL accessOK = SA_EnsureAccessWithCancel(engRef, 3, 15.0, ^BOOL{
                ViewController *sChk = ws;
                return !sChk || sChk.cancelAccessRequested;
            }, ^(NSInteger attempt) {
                float frac = 0.08f + 0.04f * (float)attempt;
                NSString *txt = [NSString stringWithFormat:@"申请系统权限 (%ld/3)…", (long)attempt];
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (sMain && sMain->_isBusy && !sMain.inWritePhase) {
                        [sMain updateProgressOnMainForSlot:slot fraction:frac text:txt showCancel:YES];
                    }
                });
            });

            if (!accessOK) {
                BOOL cancelled = sBg.cancelAccessRequested;
                NSString *stTxt = [engRef accessStatusText];
                if (!isRestore) {
                    [engRef log:(cancelled ? @"已取消权限申请，未改动任何文件" : @"❌ 未取得系统读写权限（%@），未改动任何文件"), stTxt];
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (!sMain) return;
                    [sMain finishBusyAndRefresh];
                    if (cancelled) {
                        [sMain showAlert:@"已取消" msg:@"已取消申请权限，未对手机做任何改动。"];
                    } else if (isRestore) {
                        [sMain showAlert:@"恢复未执行" msg:[NSString stringWithFormat:@"未取得读写权限（%@），手机配置未改动。请稍等重试或重启手机。", stTxt]];
                    } else {
                        [sMain showAlert:@"未取得读写权限"
                                     msg:[NSString stringWithFormat:@"手机配置未被改动。\n\n状态：%@\n\n建议：保持前台亮屏、退出后台同类工具，稍等 10 秒重试或重启一次手机；仍卡住请点「查看日志摘要」排查。", stTxt]
                             actionTitle:@"查看日志摘要"
                           actionHandler:^{ [ws onOpenLogs]; }];
                    }
                });
                return;
            }

            sBg.inWritePhase = YES;
            if (isRestore) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (sMain && sMain->_isBusy) {
                        [sMain updateProgressOnMainForSlot:slot fraction:0.40f text:@"正在校验并还原本卡配置…" showCancel:NO];
                    }
                });
            }

            NSError *err = nil;
            BOOL ok = isRestore
                ? [engRef restoreForSlot:slot carrierType:cType includeSharedOverlay:includeShared error:&err]
                : [engRef installForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";

            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *sMain = ws;
                if (!sMain) return;
                [sMain finishBusyAndRefresh];
                UINotificationFeedbackGenerator *fb = [[UINotificationFeedbackGenerator alloc] init];
                [fb notificationOccurred:(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError)];
                if (isRestore) {
                    if (ok) {
                        [sMain showAlert:(includeShared ? @"本卡与共享配置已恢复" : @"恢复操作完成")
                                     msg:[NSString stringWithFormat:@"卡 %@ 已还原，并已自动保存 pre_restore_* 安全点。\n\n请【手动关机再开机】生效。", slot]];
                    } else {
                        [sMain showAlert:@"恢复未完成"
                                     msg:(reason.length ? reason : @"未找到本卡备份，或权限未就绪。")
                             actionTitle:@"查看日志摘要"
                           actionHandler:^{ [ws onOpenLogs]; }];
                    }
                } else if (ok) {
                    [sMain showAlert:[NSString stringWithFormat:@"卡 %@ 写入成功", slot]
                                 msg:@"请在「设置 → 蜂窝网络 → 语音与数据」选择所需模式。配置写入结果不能确认实际注册制式或 5G-A 聚合。"];
                } else {
                    [sMain showAlert:@"写入未完成"
                                 msg:[NSString stringWithFormat:@"原因：%@\n\n请核对两条线路的通话和数据。分享日志前请隐藏号码。", reason.length ? reason : @"未知原因"]
                         actionTitle:@"查看日志摘要"
                       actionHandler:^{ [ws onOpenLogs]; }];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runSlotOperation(%d) exception: %@", isRestore, ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *sMain = ws;
                if (!sMain) return;
                [sMain finishBusyAndRefresh];
                [sMain showAlert:(isRestore ? @"恢复已中止" : @"操作已中止") msg:[NSString stringWithFormat:@"捕获异常（未闪退）：%@", ex.reason ?: @"未知"]];
            });
        }
    });
}

- (void)finishBusyAndRefresh {
    eng.progressHandler = nil;
    self.inWritePhase = NO;
    self.cancelAccessRequested = NO;
    [self setBusyUI:NO];
    [self refreshBackupCardSummary];
    [self refreshBothSlotsReadOnly];
}

- (void)refreshBackupCardSummary {
    if (!_backupSubLabel) return;
    NSDictionary *sum = [eng backupCardSummary];
    NSUInteger totalCnt = [sum[@"total"] unsignedIntegerValue];
    _backupSubLabel.numberOfLines = 0;
    _backupSubLabel.text = totalCnt
        ? [NSString stringWithFormat:@"本机 %lu 份 · 删除 App 前先导出到「文件」", (unsigned long)totalCnt]
        : @"尚无本地备份";
}

- (void)onOpenBackups {
    if (_isBusy) return;
    BackupManagerViewController *vc = [[BackupManagerViewController alloc] init];
    __weak typeof(self) ws = self;
    vc.onBackupsChanged = ^{
        [ws refreshBackupCardSummary];
    };
    [self.navigationController pushViewController:vc animated:YES];
}

- (UIView *)buildDeviceModePill {
    SA_GlassCard *pill = [[SA_GlassCard alloc] initWithRadius:18.0 interactive:YES];
    pill.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *cv = pill.contentView;

    UIImageView *iv = [[UIImageView alloc] init];
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.userInteractionEnabled = NO;
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    _deviceIconView = iv;

    UILabel *lbl = MKLabel(@"正在检测机型…", 13, UIFontWeightSemibold, CBNInk());
    lbl.numberOfLines = 1;
    lbl.lineBreakMode = NSLineBreakByTruncatingTail;
    lbl.userInteractionEnabled = NO;
    _deviceModeLabel = lbl;

    UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIFontWeightSemibold];
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
    arrow.tintColor = [UIColor tertiaryLabelColor];
    arrow.contentMode = UIViewContentModeScaleAspectFit;
    arrow.userInteractionEnabled = NO;
    arrow.translatesAutoresizingMaskIntoConstraints = NO;

    for (UIView *v in @[iv, lbl, arrow]) [cv addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [pill.heightAnchor constraintGreaterThanOrEqualToConstant:40],
        [iv.leadingAnchor constraintEqualToAnchor:cv.leadingAnchor constant:14],
        [iv.centerYAnchor constraintEqualToAnchor:cv.centerYAnchor],
        [iv.widthAnchor constraintEqualToConstant:17],
        [iv.heightAnchor constraintEqualToConstant:17],
        [lbl.leadingAnchor constraintEqualToAnchor:iv.trailingAnchor constant:8],
        [lbl.centerYAnchor constraintEqualToAnchor:cv.centerYAnchor],
        [lbl.trailingAnchor constraintLessThanOrEqualToAnchor:arrow.leadingAnchor constant:-8],
        [arrow.trailingAnchor constraintEqualToAnchor:cv.trailingAnchor constant:-14],
        [arrow.centerYAnchor constraintEqualToAnchor:cv.centerYAnchor],
        [arrow.widthAnchor constraintEqualToConstant:10]
    ]];

    pill.userInteractionEnabled = YES;
    [pill addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapDevicePill)]];
    pill.accessibilityTraits = UIAccessibilityTraitButton;
    return pill;
}

- (void)applyCompatInfo:(NSDictionary *)compat {
    if (![compat isKindOfClass:[NSDictionary class]] || !_deviceModeLabel) return;
    _lastCompat = compat;
    NSString *mode = compat[@"mode"] ?: @"blocked";
    NSString *name = compat[@"friendlyName"] ?: compat[@"machine"] ?: @"未知机型";
    NSString *sym = @"xmark.octagon.fill";
    UIColor *col = [UIColor systemRedColor];
    NSString *badge = @"暂不支持";
    if ([mode isEqualToString:@"x80_full"]) {
        sym = @"checkmark.seal.fill";
        col = CBNGreen();
        badge = @"X80 配置模式";
    } else if ([mode isEqualToString:@"legacy_overlay_only"]) {
        sym = @"exclamationmark.triangle.fill";
        col = [UIColor systemOrangeColor];
        badge = @"兼容模式（原生 PRI）";
    }
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    _deviceIconView.image = [UIImage systemImageNamed:sym withConfiguration:ic];
    _deviceIconView.tintColor = col;
    _deviceModeLabel.text = [NSString stringWithFormat:@"%@ · %@", name, badge];
    _deviceModeLabel.textColor = [mode isEqualToString:@"blocked"] ? col : CBNInk();
}

- (void)onTapDevicePill {
    NSDictionary *c = _lastCompat ?: [eng deviceCompatibilityInfo];
    NSString *name = c[@"friendlyName"] ?: @"未知";
    NSString *machine = c[@"machine"] ?: @"-";
    NSString *board = [c[@"boardHint"] length] ? c[@"boardHint"] : @"未读到";
    NSString *priV = [c[@"priVersion"] length] ? c[@"priVersion"] : @"默认/未声明";
    NSString *priN = [c[@"priName"] isKindOfClass:[NSString class]] ? [(NSString *)c[@"priName"] lastPathComponent] : @"";
    NSString *priLine = priN.length ? [NSString stringWithFormat:@"%@（%@）", priV, priN] : priV;
    NSString *msg = [NSString stringWithFormat:@"设备：%@（%@）\n板号：%@ · PRI：%@\n\n%@",
                     name, machine, board, priLine, c[@"reason"] ?: @""];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"机型与基带识别" message:msg preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"查看支持机型" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws openGuideTopic:@"models"];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"查看日志摘要" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws onOpenLogs];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    [self showAlert:title msg:msg actionTitle:nil actionHandler:nil];
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg actionTitle:(nullable NSString *)actTitle actionHandler:(nullable void (^)(void))handler {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    if (actTitle.length && handler) {
        [a addAction:[UIAlertAction actionWithTitle:actTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            handler();
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - 问题指南 / 日志 / 赞赏 / 协议声明

- (UIView *)buildSponsorPosterCard {
    NSString *p = [[NSBundle mainBundle] pathForResource:@"sponsor_banner" ofType:@"jpg"];
    UIImage *img = p ? [UIImage imageWithContentsOfFile:p] : nil;
    if (!img) return nil;

    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:22.0 interactive:YES];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *cv = card.contentView;

    UIView *imgWrap = [[UIView alloc] init];
    SA_ApplySquircle(imgWrap, 16.0);
    imgWrap.clipsToBounds = YES;
    imgWrap.userInteractionEnabled = NO;
    imgWrap.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageView *imgV = [[UIImageView alloc] initWithImage:img];
    imgV.contentMode = UIViewContentModeScaleAspectFill;
    imgV.translatesAutoresizingMaskIntoConstraints = NO;
    [imgWrap addSubview:imgV];

    // 深色模式下轻度压暗白底海报，避免夜间刺眼
    UIView *dim = [[UIView alloc] init];
    dim.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return (tc.userInterfaceStyle == UIUserInterfaceStyleDark)
            ? [UIColor colorWithWhite:0.0 alpha:0.12]
            : [UIColor clearColor];
    }];
    dim.translatesAutoresizingMaskIntoConstraints = NO;
    [imgWrap addSubview:dim];

    UIView *badge = [[UIView alloc] init];
    badge.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.46];
    SA_ApplySquircle(badge, 10.0);
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *badgeL = MKLabel(@"赞助 · 第三方", 10, UIFontWeightSemibold, [UIColor whiteColor]);
    badgeL.numberOfLines = 1;
    [badge addSubview:badgeL];
    [imgWrap addSubview:badge];

    UILabel *capL = MKLabel(@"小钢科技 GSM · iPhone 解锁服务", 12, UIFontWeightMedium, CBNInk());
    capL.numberOfLines = 1;
    capL.userInteractionEnabled = NO;
    UILabel *ctaL = MKLabel(@"前往了解 ›", 12, UIFontWeightSemibold, CBNBlue());
    ctaL.numberOfLines = 1;
    ctaL.userInteractionEnabled = NO;
    [ctaL setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *capRow = [[UIStackView alloc] initWithArrangedSubviews:@[capL, ctaL]];
    capRow.axis = UILayoutConstraintAxisHorizontal;
    capRow.alignment = UIStackViewAlignmentCenter;
    capRow.spacing = 8;
    capRow.userInteractionEnabled = NO;
    capRow.translatesAutoresizingMaskIntoConstraints = NO;

    [cv addSubview:imgWrap];
    [cv addSubview:capRow];

    [NSLayoutConstraint activateConstraints:@[
        [imgWrap.topAnchor constraintEqualToAnchor:cv.topAnchor constant:8],
        [imgWrap.leadingAnchor constraintEqualToAnchor:cv.leadingAnchor constant:8],
        [imgWrap.trailingAnchor constraintEqualToAnchor:cv.trailingAnchor constant:-8],
        [imgWrap.heightAnchor constraintEqualToAnchor:imgWrap.widthAnchor multiplier:(2.0 / 3.0)],

        [imgV.topAnchor constraintEqualToAnchor:imgWrap.topAnchor],
        [imgV.bottomAnchor constraintEqualToAnchor:imgWrap.bottomAnchor],
        [imgV.leadingAnchor constraintEqualToAnchor:imgWrap.leadingAnchor],
        [imgV.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor],

        [dim.topAnchor constraintEqualToAnchor:imgWrap.topAnchor],
        [dim.bottomAnchor constraintEqualToAnchor:imgWrap.bottomAnchor],
        [dim.leadingAnchor constraintEqualToAnchor:imgWrap.leadingAnchor],
        [dim.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor],

        [badge.topAnchor constraintEqualToAnchor:imgWrap.topAnchor constant:10],
        [badge.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor constant:-10],
        [badge.heightAnchor constraintEqualToConstant:20],
        [badgeL.leadingAnchor constraintEqualToAnchor:badge.leadingAnchor constant:8],
        [badgeL.trailingAnchor constraintEqualToAnchor:badge.trailingAnchor constant:-8],
        [badgeL.centerYAnchor constraintEqualToAnchor:badge.centerYAnchor],

        [capRow.topAnchor constraintEqualToAnchor:imgWrap.bottomAnchor constant:8],
        [capRow.leadingAnchor constraintEqualToAnchor:cv.leadingAnchor constant:14],
        [capRow.trailingAnchor constraintEqualToAnchor:cv.trailingAnchor constant:-14],
        [capRow.bottomAnchor constraintEqualToAnchor:cv.bottomAnchor constant:-10]
    ]];

    card.userInteractionEnabled = YES;
    [card addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onOpenSponsor)]];
    card.accessibilityTraits = UIAccessibilityTraitLink;
    card.accessibilityLabel = @"第三方赞助商：小钢科技 GSM";
    return card;
}

- (void)onOpenSponsor {
    NSURL *url = [NSURL URLWithString:@"https://www.xgkjgsm.com"];
    if (!url) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"前往第三方赞助商官网"
                                                              message:@"将在 Safari 中打开 xgkjgsm.com。\n\n本广告为第三方赞助展示，与本开源工具无隶属关系；交易与服务风险请自行判断。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"打开 Safari" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onOpenLogs {
    [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
}

- (void)onOpenDonate {
    DonateViewController *vc = [[DonateViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.navigationBar.tintColor = CBNBlue();
    UISheetPresentationController *sheet = nav.sheetPresentationController;
    if (sheet) {
        sheet.detents = @[[UISheetPresentationControllerDetent largeDetent]];
        sheet.prefersGrabberVisible = YES;
        sheet.preferredCornerRadius = 28.0;
    }
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)openGuideTopic:(nullable NSString *)topicId {
    [self.navigationController pushViewController:[[GuideViewController alloc] initWithInitialTopicId:topicId] animated:YES];
}

- (void)onOpenGuide {
    [self openGuideTopic:nil];
}

- (void)onOpenLicense {
    NSString *notice = @"# 开源协议与版权声明\n\n"
        "本项目 iphone18promax5ga（运营商5GA助手）由 biglod 维护，唯一官方仓库：\n"
        "https://github.com/biglod/iphone18promax5ga\n"
        "联系邮箱：biglod@163.com\n\n"
        "## 许可证与反冒充声明\n"
        "• 本项目整体以 GNU GPL v3.0 或更高版本（GPL-3.0-or-later）开源发布，安装包内已随附 LICENSE、NOTICE.txt 与 STATEMENT.md。\n"
        "• 作者从未授权任何个人或商家以“原创”“独家破解”“官方合作”名义宣传、收费代刷或倒卖本工具。\n"
        "• 任何二次分发、修改、打包或商业分发（含随设备/服务附带交付安装包），须保留原版权声明、许可证文件与本界面声明，标注改动及日期，并按 GPL-3.0 第 6 条提供对应源代码；违约将按第 8 条自动终止授权。\n"
        "• 视频引用、演示或评测请显著标注项目名、作者 biglod 及仓库地址。\n\n"
        "## 第三方开源组件致谢\n"
        "1. hotd0g — Simon Münch (@lostfnm), GPL-3.0-or-later\n"
        "   https://github.com/lostfnm/hotd0g\n"
        "2. worse_query / WQ Files (WQAccess) — Taj C (@forcequitOS), GPL-3.0-or-later\n"
        "   https://github.com/forcequitOS/worse_query\n"
        "3. 配置适配思路参考自 CarrierLab 等社区开源项目。\n\n"
        "声明日期：2026年12月28日";
    [self.navigationController pushViewController:[[TextDetailViewController alloc] initWithTitle:@"开源协议与版权声明" reportText:notice] animated:YES];
}

@end
