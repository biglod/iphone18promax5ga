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
#include <unistd.h>

#pragma mark - 单张 SIM 卡视图模型

@interface SimCardBox : NSObject
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *changeBtn;
@property (nonatomic, strong) UIButton *plmnBtn;
@property (nonatomic, strong) UIImageView *statusIcon;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *subStatusLabel;
@property (nonatomic, strong) UIButton *installBtn;
@property (nonatomic, strong) UIButton *restoreBtn;
@property (nonatomic, strong) UIView *progressBox;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) UIButton *cancelBtn;
@property (nonatomic, copy) NSString *changeMenuKey;
@property (nonatomic, copy) NSString *plmnMenuKey;
@end
@implementation SimCardBox
@end

#pragma mark - 主界面

@interface ViewController () <CTTelephonyNetworkInfoDelegate>
@property (atomic, assign) BOOL cancelAccessRequested;
@property (atomic, assign) BOOL inWritePhase;
@property (atomic, assign) BOOL lastGrantOK;
@property (atomic, assign) NSUInteger refreshGeneration;
@property (atomic, assign) BOOL refreshInFlight;
@property (atomic, assign) BOOL pendingRefresh;
@property (atomic, copy) NSString *manualType1;
@property (atomic, copy) NSString *manualType2;
@end

@implementation ViewController {
    StandaloneEngine *eng;
    dispatch_queue_t workQueue;
    SA_AmbientBackdropView *_backdrop;
    UIScrollView *_scrollView;
    UIStackView *_rootStack;
    SimCardBox *_box1;
    SimCardBox *_box2;
    BOOL _isBusy;
    NSString *_activeSlot;
    BOOL _autoWarmTried;
    BOOL _assetCheckDone;
    NSTimer *_statusTimer;
    CTTelephonyNetworkInfo *_networkInfo;
    UILabel *_radioLabel;
    UILabel *_backupSubLabel;
    UIImageView *_deviceIconView;
    UILabel *_deviceModeLabel;
    UISwitch *_dirLockSwitch;
    UILabel *_dirLockSubLabel;
    UISwitch *_wifiSASwitch;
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
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onUsbTaskDone) name:@"CBN5GSAUsbTaskDone" object:nil];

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

    // 启动后台自动做一次轻量授权读取真实状态 + 单次内置素材完整性自检
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        [s refreshBothSlotsReadOnly];
        if (!s->_assetCheckDone) {
            s->_assetCheckDone = YES;
            NSDictionary *assetRes = [s->eng verifyBundledAssets];
            if (![assetRes[@"ok"] boolValue]) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (!sMain) return;
                    [sMain showAlert:@"检测到安装包异常"
                                 msg:(assetRes[@"summary"] ?: @"请从官方 GitHub Release 重新下载自签。")
                         actionTitle:@"查看排查"
                       actionHandler:^{ [ws openGuideTopic:@"signing"]; }];
                });
            }
        }
    });
    [self startStatusTimer];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshBackupCardSummary];
    _networkInfo.delegate = self;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onRadioChange:)
        name:CTServiceRadioAccessTechnologyDidChangeNotification object:nil];
    [self updateRadioLabel];
    [self startStatusTimer];
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    _networkInfo.delegate = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self name:CTServiceRadioAccessTechnologyDidChangeNotification object:nil];
    [_statusTimer invalidate];
    _statusTimer = nil;
    [_backdrop stopAmbientMotion];
}

- (void)updateRadioLabel {
    if (!_radioLabel || !_networkInfo) return;
    NSDictionary *labels = @{CTRadioAccessTechnologyNR: @"5G NR",
                             CTRadioAccessTechnologyNRNSA: @"5G NSA",
                             CTRadioAccessTechnologyLTE: @"4G LTE"};
    NSString *before = _networkInfo.dataServiceIdentifier;
    NSDictionary *services = [_networkInfo.serviceCurrentRadioAccessTechnology copy];
    NSString *current = [before isEqual:_networkInfo.dataServiceIdentifier] ? before : nil;
    _radioLabel.text = CBNLineStatus(services, current, labels);
}

- (void)onRadioChange:(NSNotification *)note {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        ViewController *s = ws;
        if (s && s.view.window) [s updateRadioLabel];
    });
}

- (void)dataServiceIdentifierDidChange:(NSString *)identifier {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        ViewController *s = ws;
        if (s && s.view.window) [s updateRadioLabel];
    });
}

- (void)onAppActive:(NSNotification *)note {
    if (self.view.window) [self updateRadioLabel];
}

- (void)startStatusTimer {
    if (_statusTimer) { [_statusTimer invalidate]; _statusTimer = nil; }
    __weak typeof(self) ws = self;
    _statusTimer = [NSTimer scheduledTimerWithTimeInterval:3.0 repeats:YES block:^(NSTimer *t) {
        ViewController *s = ws;
        if (!s || s->_isBusy || s.refreshInFlight) return;
        if (s.view.window == nil) return;
        dispatch_async(s->workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
    }];
}

- (void)onTapStatusLabel:(UITapGestureRecognizer *)gr {
    if (_isBusy || self.refreshInFlight) return;
    SimCardBox *b = (gr.view.tag == 11) ? _box2 : _box1;
    b.statusLabel.text = @"正在刷新状态…";
    b.statusLabel.textColor = CBNBlue();
    self.lastGrantOK = NO;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        BOOL okA = NO;
        @try { okA = [s->eng ensureSystemAccessOnce]; } @catch (__unused NSException *e) {}
        s.lastGrantOK = okA;
        [s refreshBothSlotsReadOnly];
    });
}

- (void)dealloc {
    _networkInfo.delegate = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onUsbTaskDone {
    if (_isBusy) return;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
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
    _rootStack.spacing = 12;
    _rootStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:_rootStack];
    [NSLayoutConstraint activateConstraints:@[
        [_rootStack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor constant:8],
        [_rootStack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor constant:-24],
        [_rootStack.leadingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [_rootStack.trailingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    UIView *devicePill = [self buildDeviceModePill];
    [_rootStack addArrangedSubview:devicePill];
    [self applyCompatInfo:[eng deviceCompatibilityInfo]];
    [self updateRadioLabel];

    _box1 = [self buildOneCardView:@"1"];
    _box2 = [self buildOneCardView:@"2"];
    [_rootStack addArrangedSubview:_box1.cardView];
    [_rootStack addArrangedSubview:_box2.cardView];

    UILabel *bkSub = nil;
    UIView *backupRow = [self makeNavRowWithIcon:@"clock.arrow.circlepath" color:CBNBlue()
                                           title:@"安全备份与恢复"
                                        subtitle:@"手动备份 / 校验 / 兜底与强力重置"
                                          subOut:&bkSub action:@selector(onOpenBackups)];
    _backupSubLabel = bkSub;
    [self refreshBackupCardSummary];

    UIView *guideRow = [self makeNavRowWithIcon:@"book.closed.fill" color:[UIColor systemIndigoColor]
                                          title:@"问题指南"
                                       subtitle:@"掉 4G / 无 5GA / 无服务 / 通话排查"
                                         subOut:NULL action:@selector(onOpenGuide)];
    guideRow.accessibilityHint = @"点击查看常见问题与电话排查方法";

    UIView *donateRow = [self makeNavRowWithIcon:@"cup.and.saucer.fill" color:[UIColor systemOrangeColor]
                                           title:@"赞赏支持"
                                        subtitle:@"自愿请作者喝奶茶（支付宝 / 微信）"
                                          subOut:NULL action:@selector(onOpenDonate)];

    [_rootStack addArrangedSubview:[self makeGroupedCard:@[backupRow, guideRow, donateRow] interactive:YES]];
    [_rootStack addArrangedSubview:[self makeGroupedCard:@[[self buildDirLockToggleRow], [self buildWiFiSAToggleRow]] interactive:NO]];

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
    UIStackView *st = nil;
    UIView *card = MKCard(&st, 12, UIEdgeInsetsMake(18, 18, 18, 18));
    box.cardView = card;

    // 顶行：SIM 徽标 + 运营商名 + 原生 UIMenu「更改」
    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintGreaterThanOrEqualToConstant:32].active = YES;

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
    chgCfg.title = @"更改";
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
    box.changeMenuKey = [self menuKeyForSlot:slot];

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
    stL.numberOfLines = 1;
    stL.adjustsFontSizeToFitWidth = YES;
    stL.minimumScaleFactor = 0.85;
    box.statusLabel = stL;
    [stRow addArrangedSubview:stIV];
    [stRow addArrangedSubview:stL];

    UIStackView *statusGroup = [[UIStackView alloc] initWithArrangedSubviews:@[stRow]];
    statusGroup.axis = UILayoutConstraintAxisVertical;
    statusGroup.spacing = 4;
    statusGroup.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *subL = MKLabel(@"", 12, UIFontWeightRegular, CBNSub());
    subL.numberOfLines = 2;
    [subL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [subL setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    box.subStatusLabel = subL;

    UIButton *plmnBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    plmnBtn.showsMenuAsPrimaryAction = YES;
    plmnBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [plmnBtn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [plmnBtn setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.plmnBtn = plmnBtn;
    [self updatePLMNPillForBox:box slot:slot];

    UIStackView *subRow = [[UIStackView alloc] initWithArrangedSubviews:@[subL, plmnBtn]];
    subRow.axis = UILayoutConstraintAxisHorizontal;
    subRow.alignment = UIStackViewAlignmentCenter;
    subRow.spacing = 8;
    subRow.translatesAutoresizingMaskIntoConstraints = NO;

    [statusGroup addArrangedSubview:subRow];
    [st addArrangedSubview:statusGroup];

    // 按钮行：iOS 26+ 原生 Liquid Glass 按钮，低版本回退 filled + tinted 胶囊
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bInst = MKCfgBtn(@"开启 5G/5GA", @"bolt.fill", YES, CBNBlue(), [UIColor whiteColor], 15);
    [bInst.heightAnchor constraintEqualToConstant:48].active = YES;
    bInst.tag = [slot isEqualToString:@"1"] ? 201 : 202;
    [bInst addTarget:self action:@selector(onInstallTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.installBtn = bInst;

    UIButton *bRest = MKCfgBtn(@"恢复配置", @"arrow.counterclockwise", NO, CBNBlue(), CBNBlue(), 15);
    [bRest.heightAnchor constraintEqualToConstant:48].active = YES;
    bRest.tag = [slot isEqualToString:@"1"] ? 301 : 302;
    [bRest addTarget:self action:@selector(onRestoreTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.restoreBtn = bRest;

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

- (void)refreshBothSlotsReadOnly {
    if (self.refreshInFlight) {
        self.pendingRefresh = YES;
        return;
    }
    self.refreshInFlight = YES;
    @try {
        // 已成功授权且读取正常时复用进程级授权，避免每 3 秒重复调用 ensureSystemAccess
        BOOL accessOK = self.lastGrantOK;
        if (!accessOK) {
            @try { accessOK = [eng ensureSystemAccess]; } @catch (__unused NSException *e) { accessOK = NO; }
            if (!accessOK && !_autoWarmTried) {
                _autoWarmTried = YES;
                @try {
                    [eng warmHotdogServices];
                    usleep(1000000);
                    accessOK = [eng ensureSystemAccess];
                } @catch (__unused NSException *e) {}
            }
        }

        NSString *m1 = self.manualType1;
        NSString *m2 = self.manualType2;
        NSUInteger gen = self.refreshGeneration + 1;
        self.refreshGeneration = gen;
        NSDictionary *st1 = nil, *st2 = nil;
        @try {
            if (accessOK) {
                st1 = [eng statusWithSlot:@"1" carrierType:m1];
                st2 = [eng statusWithSlot:@"2" carrierType:m2];
                if (![st1[@"ov_readable"] boolValue] && ![st2[@"ov_readable"] boolValue]) {
                    accessOK = [eng ensureSystemAccess];
                    if (accessOK) {
                        st1 = [eng statusWithSystemGrantForSlot:@"1" carrierType:m1];
                        st2 = [eng statusWithSystemGrantForSlot:@"2" carrierType:m2];
                    }
                }
            } else {
                st1 = [eng statusWithSlot:@"1" carrierType:m1];
                st2 = [eng statusWithSlot:@"2" carrierType:m2];
            }
        } @catch (__unused NSException *e) {}
        self.lastGrantOK = accessOK;

        NSDictionary *compatNow = [eng deviceCompatibilityInfo];
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s) return;
            s.refreshInFlight = NO;
            BOOL replay = s.pendingRefresh;
            s.pendingRefresh = NO;
            if (!s->_isBusy && gen == s.refreshGeneration) {
                [s updateRadioLabel];
                if (compatNow) [s applyCompatInfo:compatNow];
                if (st1) [s applyStatus:st1 toSlot:@"1"];
                if (st2) [s applyStatus:st2 toSlot:@"2"];
                [s refreshDirLockCard];
            }
            if (replay && !s->_isBusy) {
                dispatch_async(s->workQueue, ^{
                    ViewController *s2 = ws;
                    if (s2) [s2 refreshBothSlotsReadOnly];
                });
            }
        });
    } @catch (__unused NSException *ex) {
        self.refreshInFlight = NO;
        self.pendingRefresh = NO;
    }
}

- (void)applyStatus:(NSDictionary *)st toSlot:(NSString *)slot {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b || ![st isKindOfClass:[NSDictionary class]]) return;

    NSString *cType = st[@"carrier_type"] ?: @"unknown";
    NSString *title = [eng carrierTitleForType:cType];
    if ([cType isEqualToString:@"unknown"]) title = @"未识别";

    BOOL ready = [st[@"ok"] boolValue];
    BOOL legacyReady = [st[@"legacy_compat"] boolValue];
    BOOL roamReady = [st[@"roam_sa"] boolValue];
    BOOL linkConflict = [st[@"link_conflict"] boolValue];
    BOOL priVerMissing = [st[@"pri_version_missing"] boolValue];
    BOOL ovRead = [st[@"ov_readable"] boolValue];
    NSString *newStatusText = ready
        ? (roamReady ? @"漫游 5G SA 已开启" : (legacyReady ? @"兼容模式已开启" : @"已开启 5G/5GA"))
        : (linkConflict ? @"主/副软链不一致" : (priVerMissing ? @"检测到配置（PRI 未声明）" : (!ovRead ? @"待授权读取（点此刷新）" : @"未开启")));
    UIColor *newColor = ready ? CBNGreen() : ((linkConflict || priVerMissing || !ovRead) ? [UIColor systemOrangeColor] : CBNSub());
    NSString *newIcon = ready ? @"checkmark.circle.fill" : (linkConflict ? @"exclamationmark.triangle.fill" : (priVerMissing ? @"exclamationmark.circle" : (!ovRead ? @"arrow.clockwise" : @"circle")));

    BOOL changed = ![b.titleLabel.text isEqualToString:title] || ![b.statusLabel.text isEqualToString:newStatusText];
    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    void (^applyText)(void) = ^{
        b.titleLabel.text = title;
        b.statusIcon.image = [UIImage systemImageNamed:newIcon withConfiguration:stIc];
        b.statusIcon.tintColor = newColor;
        b.statusLabel.text = newStatusText;
        b.statusLabel.textColor = newColor;
    };
    if (changed && !UIAccessibilityIsReduceMotionEnabled()) {
        [UIView transitionWithView:b.cardView duration:0.20 options:(UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction) animations:applyText completion:nil];
    } else {
        applyText();
    }

    NSString *newChangeKey = [self menuKeyForSlot:slot];
    if (!b.changeBtn.isHeld && ![newChangeKey isEqualToString:b.changeMenuKey]) {
        b.changeBtn.menu = [self carrierMenuForSlot:slot];
        b.changeMenuKey = newChangeKey;
    }
    NSString *newPlmnKey = [self plmnKeyForSlot:slot];
    if (!b.plmnBtn.isHeld && ![newPlmnKey isEqualToString:b.plmnMenuKey]) {
        [self updatePLMNPillForBox:b slot:slot];
    }

    NSString *ovVer = [st[@"ov_version"] isKindOfClass:[NSString class]] ? st[@"ov_version"] : @"";
    NSString *simMc = st[@"sim_mccmnc"] ?: @"";
    NSMutableString *sub = [NSMutableString string];
    if (ready) {
        if (legacyReady) [sub appendString:@"保留原生 PRI"];
        if (ovVer.length) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:ovVer];
        }
        if (st[@"sa_switch_on"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"sa_switch_on"] boolValue] ? @"独立 5G" : @"⚠️ 独立 5G 隐藏")];
        }
        if (st[@"vonr_on"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"vonr_on"] boolValue] ? @"VoNR" : @"VoNR 隐藏")];
        }
        if (st[@"dir_locked"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"dir_locked"] boolValue] ? @"已锁" : @"⚠️ 未锁")];
        }
        if ([st[@"sa_on_wifi"] boolValue]) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:@"Wi-Fi 保 SA"];
        }
        NSString *nrInd = [st[@"nr_indicator"] isKindOfClass:[NSString class]] ? st[@"nr_indicator"] : @"";
        if (nrInd.length && ![nrInd isEqualToString:@"NRCA"]) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([nrInd isEqualToString:@"NRPlus"] ? @"5G+" : ([nrInd isEqualToString:@"NRUC"] ? @"5G UC" : ([nrInd isEqualToString:@"NRUWB"] ? @"5G UW" : nrInd)))];
        }
    } else {
        if (priVerMissing) {
            NSString *expPri = [st[@"expected_pri_version"] isKindOfClass:[NSString class]] ? st[@"expected_pri_version"] : @"";
            if (expPri.length) [sub appendFormat:@"预期 %@", expPri];
        }
        if (simMc.length) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendFormat:@"识别码 %@", simMc];
        }
        if (ovVer.length) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:ovVer];
        }
        if (!simMc.length && ovRead) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:@"未读到 SIM 码可点「更改」"];
        }
    }
    if (![b.subStatusLabel.text isEqualToString:sub]) b.subStatusLabel.text = sub;
    b.subStatusLabel.hidden = NO;
}

- (NSString *)plmnKeyForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    NSString *cType = [eng normalizeCarrierType:(manualNow.length ? manualNow : nil) forSlot:slot];
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    return [NSString stringWithFormat:@"%@|%@|%@", manualNow, cType, curPlmn];
}

- (NSString *)menuKeyForSlot:(NSString *)slot {
    NSString *curIcon = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"] ?: @"NRCA";
    return [NSString stringWithFormat:@"%@|%@", [self plmnKeyForSlot:slot], curIcon];
}

- (void)updatePLMNPillForBox:(SimCardBox *)box slot:(NSString *)slot {
    if (!box || !box.plmnBtn) return;
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    BOOL isAuto = ![curPlmn length] || [curPlmn isEqualToString:@"auto"];
    UIColor *fg = isAuto ? CBNSub() : CBNBlue();
    UIButtonConfiguration *cfg = [UIButtonConfiguration plainButtonConfiguration];
    cfg.title = [NSString stringWithFormat:@"PLMN %@", isAuto ? @"自动" : curPlmn];
    cfg.baseForegroundColor = fg;
    cfg.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:8 weight:UIFontWeightBold]];
    cfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    cfg.imagePadding = 3.0;
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(2, 4, 2, 0);
    cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        return out;
    };
    box.plmnBtn.configuration = cfg;
    box.plmnBtn.menu = [self plmnMenuForSlot:slot];
    box.plmnMenuKey = [self plmnKeyForSlot:slot];
    box.plmnBtn.accessibilityLabel = [NSString stringWithFormat:@"卡 %@ PLMN 归属域，当前%@", slot, isAuto ? @"自动" : curPlmn];
}

- (UIMenu *)plmnMenuForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    NSString *cType = [eng normalizeCarrierType:(manualNow.length ? manualNow : nil) forSlot:slot];
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    __weak typeof(self) ws = self;

    NSMutableArray *entries = [NSMutableArray array];
    if ([cType isEqualToString:@"unicom"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"unicom"],
            @[@"46001（常用）", @"46001", @"unicom"],
            @[@"46009", @"46009", @"unicom"],
            @[@"46006", @"46006", @"unicom"],
            @[@"46010", @"46010", @"unicom"]
        ]];
    } else if ([cType isEqualToString:@"cuniq"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"cuniq"],
            @[@"45407（CUniq HK）", @"45407", @"cuniq"]
        ]];
    } else if ([cType isEqualToString:@"singtel"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"singtel"],
            @[@"52501（Singtel）", @"52501", @"singtel"]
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
    } else if ([cType isEqualToString:@"hkroam"]) {
        [entries addObject:@[@"自动（保留原卡归属域）", @"auto", @"hkroam"]];
    } else {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @""],
            @[@"联通 46001", @"46001", @"unicom"],
            @[@"联通 46009", @"46009", @"unicom"],
            @[@"CUniq HK 45407", @"45407", @"cuniq"],
            @[@"Singtel 52501", @"52501", @"singtel"],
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
            NSString *curTypeNow = [s->eng normalizeCarrierType:mType forSlot:slot];
            if (![val isEqualToString:@"auto"] && ctRef.length > 0 && mType.length && ![curTypeNow isEqualToString:ctRef]) {
                [s setManualType:ctRef forSlot:slot];
            }
            [[NSUserDefaults standardUserDefaults] synchronize];
            SimCardBox *curBox = [s boxForSlot:slot];
            curBox.changeMenuKey = nil;
            curBox.plmnMenuKey = nil;
            [s updatePLMNPillForBox:curBox slot:slot];
            curBox.changeBtn.menu = [s carrierMenuForSlot:slot];
            curBox.changeMenuKey = [s menuKeyForSlot:slot];
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
            NSString *tipMsg = [val isEqualToString:@"auto"]
                ? @"已恢复为「自动」归属域。若需要生效，请点「开启 5G/5GA」写入并关机等屏幕全黑约 10 秒再开机。"
                : [NSString stringWithFormat:@"已保存 PLMN %@ 并对齐 IMS 归属域。请点「开启 5G/5GA」写入并【手动关机等屏幕全黑约 10 秒再开机】测试。", val];
            [s showAlert:@"PLMN 设置已保存" msg:tipMsg];
        }];
        act.state = [val isEqualToString:curPlmn] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [plmnActions addObject:act];
    }
    UIImage *plmnIcon = [UIImage systemImageNamed:@"antenna.radiowaves.left.and.right"];
    NSString *plmnTitle = [NSString stringWithFormat:@"PLMN 归属域（%@）", [curPlmn isEqualToString:@"auto"] ? @"自动" : curPlmn];
    return [UIMenu menuWithTitle:plmnTitle image:plmnIcon identifier:nil options:0 children:plmnActions];
}

- (UIMenu *)carrierMenuForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    __weak typeof(self) ws = self;

    NSArray *mainlandPairs = @[
        @[@"自动识别", @""],
        @[@"中国移动", @"cmcc"],
        @[@"中国联通", @"unicom"],
        @[@"中国电信", @"telecom"],
        @[@"中国广电", @"cbn"]
    ];
    NSMutableArray<UIAction *> *carrierActions = [NSMutableArray array];
    for (NSArray *pair in mainlandPairs) {
        NSString *title = pair[0], *val = pair[1];
        UIAction *act = [UIAction actionWithTitle:title image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [s setManualType:(val.length ? val : nil) forSlot:slot];
            SimCardBox *curBox = [s boxForSlot:slot];
            curBox.changeMenuKey = nil;
            curBox.plmnMenuKey = nil;
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
        }];
        act.state = [manualNow isEqualToString:val] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [carrierActions addObject:act];
    }

    NSArray *hkPairs = @[
        @[@"CUniq HK（45407）", @"cuniq", @"贡献：PR #5 · chengbaojian6676-arch"],
        @[@"港澳漫游 5G SA（CMHK / CTM）", @"hkroam", @"方案致谢：taotao5/CarrierSA"],
        @[@"Singtel 新加坡（52501）", @"singtel", @"贡献：chengbaojian6676-arch · 测试：edwardluo2025-wq"]
    ];
    NSMutableArray<UIAction *> *hkActions = [NSMutableArray array];
    for (NSArray *pair in hkPairs) {
        NSString *title = pair[0], *val = pair[1], *credit = pair[2];
        UIAction *act = [UIAction actionWithTitle:title image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [s setManualType:val forSlot:slot];
            SimCardBox *curBox = [s boxForSlot:slot];
            curBox.changeMenuKey = nil;
            curBox.plmnMenuKey = nil;
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
        }];
        act.subtitle = credit;
        act.state = [manualNow isEqualToString:val] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [hkActions addObject:act];
    }
    UIMenu *hkGroup = [UIMenu menuWithTitle:@"港澳及海外运营商" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:hkActions];

    UIMenu *plmnMenu = [self plmnMenuForSlot:slot];
    NSString *curIcon = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"] ?: @"NRCA";
    NSArray *iconPairs = @[
        @[@"5GA（Singtel 默认 5G+）", @"NRCA"],
        @[@"5G+", @"NRPlus"],
        @[@"5G UC", @"NRUC"],
        @[@"5G UW", @"NRUWB"]
    ];
    NSMutableArray<UIAction *> *iconActions = [NSMutableArray array];
    for (NSArray *ip in iconPairs) {
        NSString *ititle = ip[0], *ival = ip[1];
        UIAction *iact = [UIAction actionWithTitle:ititle image:nil identifier:nil handler:^(__kindof UIAction * _) {
            [NSUserDefaults.standardUserDefaults setObject:ival forKey:@"nr_icon_pref"];
            ViewController *s = ws;
            if (s) {
                for (NSString *sl in @[@"1", @"2"]) {
                    SimCardBox *bx = [s boxForSlot:sl];
                    bx.changeMenuKey = [s menuKeyForSlot:sl];
                    bx.changeBtn.menu = [s carrierMenuForSlot:sl];
                }
                [s showAlert:@"5G 图标偏好已保存" msg:[NSString stringWithFormat:@"下次点「开启 5G/5GA」重新写入并关机重启后，状态栏将优先使用「%@」。", ititle]];
            }
        }];
        iact.state = [curIcon isEqualToString:ival] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [iconActions addObject:iact];
    }
    NSString *curIconLabel = [curIcon isEqualToString:@"NRPlus"] ? @"5G+" : ([curIcon isEqualToString:@"NRUC"] ? @"5G UC" : ([curIcon isEqualToString:@"NRUWB"] ? @"5G UW" : @"5GA"));
    UIMenu *iconMenu = [UIMenu menuWithTitle:[NSString stringWithFormat:@"5G 图标（%@）", curIconLabel]
                                       image:[UIImage systemImageNamed:@"5g.circle"]
                                  identifier:nil options:0 children:iconActions];
    UIMenu *carrierGroup = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:carrierActions];
    return [UIMenu menuWithTitle:[NSString stringWithFormat:@"卡 %@ 运营商与选项", slot] children:@[carrierGroup, hkGroup, plmnMenu, iconMenu]];
}

#pragma mark - 开启 / 恢复 操作流（统一走 weakSelf + 共享权限等待）

- (void)setBusyUI:(BOOL)busy {
    _isBusy = busy;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.installBtn.enabled = !busy;
        b.restoreBtn.enabled = !busy;
        b.changeBtn.enabled = !busy;
        b.plmnBtn.enabled = !busy;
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

- (void)onInstallTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSDictionary *compat = [eng deviceCompatibilityInfo];
    NSString *slot = (sender.tag == 201) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    if ([cType isEqualToString:@"unknown"]) {
        [self showAlert:@"未识别运营商" msg:@"请先点卡片右上角「更改」，选择对应运营商（移动 / 联通 / 电信 / 广电 / CUniq HK / Singtel）或「港澳漫游 5G SA」后再开启。"];
        return;
    }
    NSString *otherSlot = [slot isEqualToString:@"1"] ? @"2" : @"1";
    NSString *otherType = [eng normalizeCarrierType:[self manualTypeForSlot:otherSlot] forSlot:otherSlot];
    BOOL sameCarrier = (![cType isEqualToString:@"unknown"] && [cType isEqualToString:otherType]);
    NSString *pref1 = [NSUserDefaults.standardUserDefaults stringForKey:[@"plmn_pref_" stringByAppendingString:slot]];
    NSString *pref2 = [NSUserDefaults.standardUserDefaults stringForKey:[@"plmn_pref_" stringByAppendingString:otherSlot]];
    NSString *prefWarn = CBNPreferenceConflict(cType, otherType, pref1, pref2);

    NSString *title = [eng carrierTitleForType:cType];
    NSString *recMode = compat[@"recommendedMode"] ?: @"compat";
    NSString *risk = compat[@"riskLevel"] ?: @"high_risk";
    BOOL isHighRisk = [risk isEqualToString:@"high_risk"];
    BOOL isCaution = [risk isEqualToString:@"caution"];
    BOOL recFull = [recMode isEqualToString:@"full"];
    BOOL isRoam = [cType isEqualToString:@"hkroam"];
    NSString *friendly = compat[@"friendlyName"] ?: compat[@"machine"] ?: @"当前设备";
    NSString *machine = compat[@"machine"] ?: @"未知";
    NSString *reason = compat[@"reason"] ?: @"";
    NSString *sameNote = sameCarrier ? @"\n\n两张卡同属该运营商，更改可能同时影响两条线路，请先核对。" : @"";

    NSString *alertTitle = isRoam
        ? (isHighRisk
            ? [NSString stringWithFormat:@"⚠️ 高危机型 · 卡 %@ 港澳漫游 5G SA", slot]
            : [NSString stringWithFormat:@"开启卡 %@ 港澳漫游 5G SA？", slot])
        : (isHighRisk
            ? [NSString stringWithFormat:@"⚠️ 高危机型 · 卡 %@（%@）", slot, title]
            : [NSString stringWithFormat:@"开启卡 %@（%@）5G/5GA", slot, title]);

    NSString *baseMsg = nil;
    if (isRoam) {
        baseMsg = [NSString stringWithFormat:@"%@将保留原卡 Overlay（VoLTE / IMS / APN 不变），挂载系统内置 NonPublicNetwork.bundle 高通 PRI 并开启 SA on Wi-Fi。%@\n\n提示：漫游 VoNR 开关仅作 SA on Wi-Fi 前置项，通话仍走原卡 VoLTE。完成后请【手动关机等屏幕全黑约 10 秒再开机】。",
                   isHighRisk ? [NSString stringWithFormat:@"%@\n\n", reason] : @"",
                   sameNote];
    } else if (isHighRisk) {
        baseMsg = [NSString stringWithFormat:@"%@\n\n• 兼容模式（推荐）：保留本机原生 PRI 与软链不动，仅开启 5G / SA / VoNR / NRCA 开关。\n• 正常模式（高危）：强行写入高通 X80 官方 Overlay 与 PRI；对 C1/C1X/C2 等非高通基带极可能导致无服务！%@\n\n写入前自动备份；完成后请【手动关机等屏幕全黑约 10 秒再开机】。若异常请立即点「恢复配置」。",
                   reason, sameNote];
    } else if (isCaution) {
        baseMsg = [NSString stringWithFormat:@"%@\n\n• 兼容模式（推荐）：保留原生 PRI 与软链，仅开启 5G / SA / VoNR / NRCA 开关。\n• 正常模式（自选）：写入官方 Overlay 与 PRI（同 v1.4.5），部分机型速率更高，少数情况可能掉信号。%@\n\n写入前自动备份；完成后请【手动关机等屏幕全黑约 10 秒再开机】。若异常请点「恢复配置」还原快照。",
                   reason, sameNote];
    } else {
        baseMsg = [NSString stringWithFormat:@"%@\n\n• 正常模式（推荐）：写入官方 Overlay 与匹配 PRI。\n• 兼容模式（不动 PRI）：保留原生 PRI 与软链，仅开启 5G / SA / VoNR / NRCA 开关。%@\n\n写入前自动备份；完成后请【手动关机等屏幕全黑约 10 秒再开机】生效。",
                   reason, sameNote];
    }
    NSString *alertMsg = prefWarn.length ? [NSString stringWithFormat:@"⚠️ %@\n\n%@", prefWarn, baseMsg] : baseMsg;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:alertTitle
        message:alertMsg
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    if (isRoam) {
        [a addAction:[UIAlertAction actionWithTitle:(isHighRisk ? @"仍要尝试开启（高危）" : @"立即开启")
                                              style:(isHighRisk ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault)
                                            handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"auto"];
        }]];
    } else if (recFull) {
        [a addAction:[UIAlertAction actionWithTitle:@"正常模式开启（推荐）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"full"];
        }]];
        [a addAction:[UIAlertAction actionWithTitle:@"兼容模式开启（不动 PRI）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"compat"];
        }]];
    } else if (isHighRisk) {
        [a addAction:[UIAlertAction actionWithTitle:@"兼容模式开启（推荐，不动 PRI）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"compat"];
        }]];
        [a addAction:[UIAlertAction actionWithTitle:@"正常模式开启（高危）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            ViewController *s = ws;
            if (!s) return;
            UIAlertController *cf = [UIAlertController alertControllerWithTitle:@"确认强行写入正常模式？"
                message:[NSString stringWithFormat:@"当前设备为「%@」（%@），强行写入高通 X80 PRI 与官方 Overlay 极可能导致无服务或掉基带。\n\n写入前会自动备份；若异常请立即点「恢复配置」并手动关机等 10 秒再开机。", friendly, machine]
                preferredStyle:UIAlertControllerStyleAlert];
            [cf addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            [cf addAction:[UIAlertAction actionWithTitle:@"确认强行写入" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _2) {
                if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"full"];
            }]];
            [s presentViewController:cf animated:YES completion:nil];
        }]];
    } else {
        [a addAction:[UIAlertAction actionWithTitle:@"兼容模式开启（推荐）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"compat"];
        }]];
        [a addAction:[UIAlertAction actionWithTitle:@"正常模式开启（自选）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"full"];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onRestoreTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 301) ? @"1" : @"2";
    NSString *otherSlot = [slot isEqualToString:@"1"] ? @"2" : @"1";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    NSString *otherType = [eng normalizeCarrierType:[self manualTypeForSlot:otherSlot] forSlot:otherSlot];
    NSString *title = [eng carrierTitleForType:cType];
    BOOL sameCarrier = [@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"hkroam", @"telecom"] containsObject:cType] && [cType isEqualToString:otherType];
    __weak typeof(self) ws = self;
    if (sameCarrier) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@（%@）", slot, title ?: @""]
            message:[NSString stringWithFormat:@"两张卡均使用「%@」，恢复可能影响另一条线路，请选择范围（恢复前自动保存安全点）。", title ?: @""]
            preferredStyle:UIAlertControllerStyleActionSheet];
        [sheet addAction:[UIAlertAction actionWithTitle:@"连同双卡共享配置一起恢复（推荐）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:YES modeOverride:@"auto"];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"仅还原当前卡软链" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:NO modeOverride:@"auto"];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = sender;
        sheet.popoverPresentationController.sourceRect = sender.bounds;
        [self presentViewController:sheet animated:YES completion:nil];
        return;
    }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@ 原生配置？", slot]
        message:[NSString stringWithFormat:@"只还原卡 %@（%@）的软链与配置，不回滚另一张卡（恢复前自动保存安全点）。完成后请【手动关机再开机】。", slot, title ?: @""]
        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"恢复本卡" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:NO modeOverride:@"auto"];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runSlotOperation:(NSString *)slot isRestore:(BOOL)isRestore type:(NSString *)cType includeShared:(BOOL)includeShared modeOverride:(NSString *)modeOverride {
    self.cancelAccessRequested = NO;
    self.inWritePhase = NO;
    [self setBusyUI:YES];
    _activeSlot = slot;
    SimCardBox *activeBox = [self boxForSlot:slot];
    [self setButtonSpinner:(isRestore ? activeBox.restoreBtn : activeBox.installBtn) spinning:YES];
    [self updateProgressOnMainForSlot:slot fraction:0.05f text:(isRestore ? @"准备申请恢复权限…" : @"准备申请系统权限…") showCancel:YES];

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
                : [engRef installForSlot:slot carrierType:cType modeOverride:modeOverride error:&err];
            NSString *reason = err.localizedDescription ?: @"";

            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *sMain = ws;
                if (!sMain) return;
                [sMain finishBusyAndRefresh];
                UINotificationFeedbackGenerator *fb = [[UINotificationFeedbackGenerator alloc] init];
                [fb notificationOccurred:(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError)];
                if (isRestore) {
                    if (ok) {
                        [sMain showAlert:(includeShared ? @"本卡与共享配置已恢复" : @"本卡已恢复原生配置")
                                     msg:[NSString stringWithFormat:@"卡 %@ 已还原，并已自动保存 pre_restore_* 安全点。\n\n请【手动关机等屏幕全黑约 10 秒再开机】生效，等待 1～2 分钟注册网络。", slot]];
                    } else {
                        [sMain showAlert:@"恢复未完成"
                                     msg:(reason.length ? reason : @"未找到本卡备份，或权限未就绪。")
                             actionTitle:@"查看日志摘要"
                           actionHandler:^{ [ws onOpenLogs]; }];
                    }
                } else if (ok) {
                    [sMain showAlert:[NSString stringWithFormat:@"卡 %@ 写入成功", slot]
                                 msg:@"配置已写入并锁定。\n\n请【手动关机等屏幕全黑约 10 秒再开机】，并在「语音与数据」选「启用 5G」或「自动 5G」，等待 1～2 分钟注册网络。"];
                } else {
                    [sMain showAlert:@"写入未完成"
                                 msg:[NSString stringWithFormat:@"原因：%@\n\n如提示已恢复原状则配置未被改坏。可点「查看日志摘要」分享排查。", reason.length ? reason : @"未知原因"]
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
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        if (ws) [ws refreshBothSlotsReadOnly];
    });
}

- (void)refreshBackupCardSummary {
    if (!_backupSubLabel) return;
    NSDictionary *sum = [eng backupCardSummary];
    NSUInteger totalCnt = [sum[@"total"] unsignedIntegerValue];
    if (totalCnt == 0) {
        _backupSubLabel.text = @"点此创建备份，或使用官方纯净底稿兜底还原";
        return;
    }
    NSUInteger manualCnt = [sum[@"manual"] unsignedIntegerValue];
    NSString *latestAt = [sum[@"latestAt"] isKindOfClass:[NSString class]] ? sum[@"latestAt"] : @"";
    if (latestAt.length) {
        _backupSubLabel.text = [NSString stringWithFormat:@"共 %lu 份备份（手动 %lu）· 最近 %@",
            (unsigned long)totalCnt, (unsigned long)manualCnt, latestAt];
    } else {
        _backupSubLabel.text = [NSString stringWithFormat:@"共 %lu 份备份（手动 %lu）",
            (unsigned long)totalCnt, (unsigned long)manualCnt];
    }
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
    [iv.widthAnchor constraintEqualToConstant:18].active = YES;
    [iv.heightAnchor constraintEqualToConstant:18].active = YES;
    [iv setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [iv setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    _deviceIconView = iv;

    UILabel *lbl = MKLabel(@"正在检测机型…", 13, UIFontWeightSemibold, CBNInk());
    lbl.numberOfLines = 1;
    lbl.lineBreakMode = NSLineBreakByTruncatingTail;
    lbl.userInteractionEnabled = NO;
    _deviceModeLabel = lbl;

    UILabel *radioSub = MKLabel(@"正在读取实时制式…", 11.5, UIFontWeightRegular, CBNSub());
    radioSub.numberOfLines = 1;
    radioSub.lineBreakMode = NSLineBreakByTruncatingTail;
    radioSub.userInteractionEnabled = NO;
    _radioLabel = radioSub;

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[lbl, radioSub]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 2;
    textSt.userInteractionEnabled = NO;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIFontWeightSemibold];
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
    arrow.tintColor = [UIColor tertiaryLabelColor];
    arrow.contentMode = UIViewContentModeScaleAspectFit;
    arrow.userInteractionEnabled = NO;
    arrow.translatesAutoresizingMaskIntoConstraints = NO;
    [arrow.widthAnchor constraintEqualToConstant:10].active = YES;
    [arrow setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [arrow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iv, textSt, arrow]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 10;
    row.layoutMargins = UIEdgeInsetsMake(10, 14, 10, 14);
    row.layoutMarginsRelativeArrangement = YES;
    row.userInteractionEnabled = NO;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [cv addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:cv.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:cv.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:cv.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:cv.trailingAnchor]
    ]];

    pill.userInteractionEnabled = YES;
    [pill addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapDevicePill)]];
    pill.accessibilityTraits = UIAccessibilityTraitButton;
    return pill;
}

- (void)applyCompatInfo:(NSDictionary *)compat {
    if (![compat isKindOfClass:[NSDictionary class]] || !_deviceModeLabel) return;
    _lastCompat = compat;
    NSString *risk = compat[@"riskLevel"] ?: @"high_risk";
    NSString *name = compat[@"friendlyName"] ?: compat[@"machine"] ?: @"未知机型";
    NSString *sym = @"exclamationmark.octagon.fill";
    UIColor *col = [UIColor systemRedColor];
    NSString *badge = @"高危 · 推荐兼容模式";
    if ([risk isEqualToString:@"none"]) {
        sym = @"checkmark.seal.fill";
        col = CBNGreen();
        badge = @"推荐正常模式";
    } else if ([risk isEqualToString:@"caution"]) {
        sym = @"exclamationmark.triangle.fill";
        col = [UIColor systemOrangeColor];
        badge = @"推荐兼容模式";
    }
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    _deviceIconView.image = [UIImage systemImageNamed:sym withConfiguration:ic];
    _deviceIconView.tintColor = col;
    _deviceModeLabel.text = [NSString stringWithFormat:@"%@ · %@", name, badge];
    _deviceModeLabel.textColor = [risk isEqualToString:@"high_risk"] ? col : CBNInk();
}

- (void)onTapDevicePill {
    NSDictionary *c = _lastCompat ?: [eng deviceCompatibilityInfo];
    NSString *name = c[@"friendlyName"] ?: @"未知";
    NSString *machine = c[@"machine"] ?: @"-";
    NSString *board = [c[@"boardHint"] length] ? c[@"boardHint"] : @"待授权读取";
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

- (UIView *)makeGroupedCard:(NSArray<UIView *> *)rows interactive:(BOOL)interactive {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:22.0 interactive:interactive];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.alignment = UIStackViewAlignmentFill;
    st.spacing = 0;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSUInteger i = 0; i < rows.count; i++) {
        [st addArrangedSubview:rows[i]];
        if (i + 1 < rows.count) {
            UIView *wrap = [[UIView alloc] init];
            wrap.translatesAutoresizingMaskIntoConstraints = NO;
            UIView *sep = [[UIView alloc] init];
            sep.backgroundColor = [[UIColor separatorColor] colorWithAlphaComponent:0.45];
            sep.translatesAutoresizingMaskIntoConstraints = NO;
            [wrap addSubview:sep];
            [NSLayoutConstraint activateConstraints:@[
                [wrap.heightAnchor constraintEqualToConstant:0.5],
                [sep.topAnchor constraintEqualToAnchor:wrap.topAnchor],
                [sep.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
                [sep.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:58],
                [sep.trailingAnchor constraintEqualToAnchor:wrap.trailingAnchor]
            ]];
            [st addArrangedSubview:wrap];
        }
    }
    [card.contentView addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [st.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [st.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [st.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [st.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor]
    ]];
    return card;
}

- (UIView *)makeRowIcon:(NSString *)sym color:(UIColor *)tint {
    UIView *iconBg = [[UIView alloc] init];
    iconBg.backgroundColor = [tint colorWithAlphaComponent:0.16];
    SA_ApplySquircle(iconBg, 9.0);
    iconBg.userInteractionEnabled = NO;
    iconBg.translatesAutoresizingMaskIntoConstraints = NO;
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIFontWeightSemibold];
    UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:sym withConfiguration:ic]];
    iv.tintColor = tint;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    [iconBg addSubview:iv];
    [NSLayoutConstraint activateConstraints:@[
        [iconBg.widthAnchor constraintEqualToConstant:32],
        [iconBg.heightAnchor constraintEqualToConstant:32],
        [iv.centerXAnchor constraintEqualToAnchor:iconBg.centerXAnchor],
        [iv.centerYAnchor constraintEqualToAnchor:iconBg.centerYAnchor]
    ]];
    [iconBg setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [iconBg setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    return iconBg;
}

- (UIView *)makeNavRowWithIcon:(NSString *)sym color:(UIColor *)tint title:(NSString *)title subtitle:(NSString *)subtitle subOut:(UILabel **)subOut action:(SEL)action {
    UIView *wrap = [[UIView alloc] init];
    wrap.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *iconBg = [self makeRowIcon:sym color:tint];
    UILabel *tL = MKLabel(title, 15, UIFontWeightSemibold, CBNInk());
    tL.numberOfLines = 1;
    tL.userInteractionEnabled = NO;
    UILabel *sL = MKLabel(subtitle, 12, UIFontWeightRegular, CBNSub());
    sL.numberOfLines = 1;
    sL.lineBreakMode = NSLineBreakByTruncatingTail;
    sL.userInteractionEnabled = NO;

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[tL, sL]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 2;
    textSt.userInteractionEnabled = NO;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIFontWeightSemibold];
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
    arrow.tintColor = [UIColor tertiaryLabelColor];
    arrow.contentMode = UIViewContentModeScaleAspectFit;
    arrow.userInteractionEnabled = NO;
    arrow.translatesAutoresizingMaskIntoConstraints = NO;
    [arrow.widthAnchor constraintEqualToConstant:10].active = YES;
    [arrow setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [arrow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iconBg, textSt, arrow]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.layoutMargins = UIEdgeInsetsMake(11, 14, 11, 14);
    row.layoutMarginsRelativeArrangement = YES;
    row.userInteractionEnabled = NO;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:wrap.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:wrap.trailingAnchor],
        [wrap.heightAnchor constraintGreaterThanOrEqualToConstant:56]
    ]];

    wrap.userInteractionEnabled = YES;
    [wrap addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:action]];
    wrap.isAccessibilityElement = YES;
    wrap.accessibilityTraits = UIAccessibilityTraitButton;
    wrap.accessibilityLabel = [NSString stringWithFormat:@"%@，%@", title, subtitle];
    if (subOut) *subOut = sL;
    return wrap;
}

- (UIView *)buildSwitchRowWithIcon:(NSString *)sym color:(UIColor *)tint title:(NSString *)title subtitle:(NSString *)subtitle subOut:(UILabel **)subOut switchOut:(UISwitch **)swOut action:(SEL)action {
    UIView *wrap = [[UIView alloc] init];
    wrap.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *iconBg = [self makeRowIcon:sym color:tint];
    UILabel *tL = MKLabel(title, 15, UIFontWeightSemibold, CBNInk());
    tL.numberOfLines = 1;
    tL.lineBreakMode = NSLineBreakByTruncatingTail;
    [tL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UILabel *sL = MKLabel(subtitle, 12, UIFontWeightRegular, CBNSub());
    sL.numberOfLines = 2;
    sL.lineBreakMode = NSLineBreakByTruncatingTail;
    [sL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[tL, sL]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 2;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [textSt setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UISwitch *sw = [[UISwitch alloc] init];
    sw.onTintColor = tint;
    sw.accessibilityLabel = title;
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    [sw setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [sw setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [sw addTarget:self action:action forControlEvents:UIControlEventValueChanged];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iconBg, textSt, sw]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.layoutMargins = UIEdgeInsetsMake(11, 14, 11, 14);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:wrap.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:wrap.trailingAnchor],
        [wrap.heightAnchor constraintGreaterThanOrEqualToConstant:56]
    ]];
    if (subOut) *subOut = sL;
    if (swOut) *swOut = sw;
    return wrap;
}

- (UIView *)buildDirLockToggleRow {
    UILabel *sub = nil;
    UISwitch *sw = nil;
    UIView *row = [self buildSwitchRowWithIcon:@"lock.shield.fill" color:CBNGreen()
                                         title:@"目录防回写锁"
                                      subtitle:@"锁定保护配置 · 换卡或改卡贴前关闭"
                                        subOut:&sub switchOut:&sw action:@selector(onToggleDirLock:)];
    _dirLockSubLabel = sub;
    _dirLockSwitch = sw;
    return row;
}

- (UIView *)buildWiFiSAToggleRow {
    UISwitch *sw = nil;
    UIView *row = [self buildSwitchRowWithIcon:@"wifi" color:CBNBlue()
                                         title:@"连 Wi-Fi 保持 5G SA"
                                      subtitle:@"实验 · 重新点「开启 5G/5GA」生效（漫游默认开）"
                                        subOut:NULL switchOut:&sw action:@selector(onToggleWiFiSA:)];
    sw.on = [NSUserDefaults.standardUserDefaults boolForKey:@"sa_on_wifi_enabled"];
    _wifiSASwitch = sw;
    return row;
}

- (void)refreshDirLockCard {
    if (!_dirLockSwitch) return;
    NSDictionary *ls = [eng directoryLockStatus];
    BOOL readable = [ls[@"readable"] boolValue];
    BOOL allLocked = [ls[@"allLocked"] boolValue];
    NSInteger lc = [ls[@"lockedCount"] integerValue];
    NSInteger tot = [ls[@"total"] integerValue];
    if (_dirLockSwitch.isOn != allLocked) [_dirLockSwitch setOn:allLocked animated:YES];
    NSString *dirTxt = !readable
        ? @"待授权读取 · 换卡或改卡贴前关闭"
        : (allLocked
            ? [NSString stringWithFormat:@"%ld/%ld 已锁定 · 换卡或改卡贴前关闭", (long)lc, (long)tot]
            : [NSString stringWithFormat:@"%ld/%ld 锁定 · 已解锁可换卡或改卡贴", (long)lc, (long)tot]);
    if (![_dirLockSubLabel.text isEqualToString:dirTxt]) _dirLockSubLabel.text = dirTxt;
}

- (void)onToggleDirLock:(UISwitch *)sender {
    BOOL targetLocked = sender.isOn;
    if (_isBusy) {
        [sender setOn:!targetLocked animated:YES];
        return;
    }
    [self setBusyUI:YES];
    sender.enabled = NO;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        ViewController *sBg = ws;
        if (!sBg) return;
        NSError *err = nil;
        BOOL ok = [sBg->eng setCarrierDirectoriesLocked:targetLocked error:&err];
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s) return;
            [s setBusyUI:NO];
            sender.enabled = YES;
            [s refreshDirLockCard];
            if (!ok) {
                [s showAlert:(targetLocked ? @"锁定失败" : @"解锁失败") msg:(err.localizedDescription ?: @"未取得读写权限")];
            }
        });
    });
}

- (void)onToggleWiFiSA:(UISwitch *)sender {
    [NSUserDefaults.standardUserDefaults setBool:sender.isOn forKey:@"sa_on_wifi_enabled"];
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
        "## 第三方开源组件与社区贡献致谢\n"
        "1. hotd0g — Simon Münch (@lostfnm), GPL-3.0-or-later\n"
        "   https://github.com/lostfnm/hotd0g\n"
        "2. worse_query / WQ Files (WQAccess) — Taj C (@forcequitOS), GPL-3.0-or-later\n"
        "   https://github.com/forcequitOS/worse_query\n"
        "3. taotao5/CarrierSA（Fork 自 campsv/CarrierSwitch）, GPL-3.0-or-later\n"
        "   致谢港澳漫游 NonPublicNetwork.bundle 动态挂载、AllowSAOnWiFiAssociation、手动目录防回写锁开关与 5G 图标偏好思路\n"
        "4. @firstlightwcx (dawn) — PR #8 & Issue #9 / #10\n"
        "   状态核对、蜂窝制式分栏、_ID- 隐私脱敏、文件导出与离线复现反馈\n"
        "5. @chengbaojian6676-arch — PR #5 & BaoJian-Cheng\n"
        "   CUniq HK (45407) 与 Singtel 新加坡 (52501) 适配（原始资料源自 j6js/iOS-Carrier-Bundles）\n"
        "6. @edwardluo2025-wq — Issue #6\n"
        "   新加坡运营商适配需求与真机测试支持\n"
        "7. 配置适配思路参考自 CarrierLab 等社区开源项目。\n\n"
        "声明日期：2026年12月30日";
    [self.navigationController pushViewController:[[TextDetailViewController alloc] initWithTitle:@"开源协议与版权声明" reportText:notice] animated:YES];
}

@end
