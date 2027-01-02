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
@property (nonatomic, strong) UIButton *refreshBtn;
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

#pragma mark - 主界面（方案 A：冷静分组仪表盘）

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
    UIScrollView *_scrollView;
    UIRefreshControl *_refreshControl;
    UIStackView *_rootStack;
    SimCardBox *_box1;
    SimCardBox *_box2;
    BOOL _isBusy;
    NSString *_activeSlot;
    BOOL _autoWarmTried;
    BOOL _assetCheckDone;
    NSTimer *_statusTimer;
    CTTelephonyNetworkInfo *_networkInfo;
    SA_PressableRow *_devicePill;
    UIImageView *_deviceIconView;
    UILabel *_deviceModeLabel;
    UILabel *_radioPillLabel;
    UILabel *_backupCountLabel;
    UILabel *_backupSubLabel;
    UILabel *_advSubLabel;
    UISwitch *_dirLockSwitch;
    UILabel *_dirLockSubLabel;
    NSDictionary *_lastCompat;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CBNTraceLog(@"ViewController v%@ UI viewDidLoad enter", [StandaloneEngine appVersionDisplay]);
    self.title = @"5GA 助手";
    self.view.backgroundColor = CBNBg();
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

    eng = [StandaloneEngine sharedEngine];
    [eng startUsbPolling];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onUsbTaskDone) name:@"CBN5GSAUsbTaskDone" object:nil];

    workQueue = dispatch_queue_create("com.cbn5g.eng.work.v130", DISPATCH_QUEUE_SERIAL);

    UIBarButtonItem *moreItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] menu:[self buildTopMoreMenu]];
    moreItem.accessibilityLabel = @"更多操作";
    UIBarButtonItem *logsItem = [[UIBarButtonItem alloc] initWithTitle:@"日志" style:UIBarButtonItemStylePlain target:self action:@selector(onOpenLogs)];
    self.navigationItem.rightBarButtonItems = @[moreItem, logsItem];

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

- (UIMenu *)buildTopMoreMenu {
    __weak typeof(self) ws = self;
    UIAction *advAct = [UIAction actionWithTitle:@"高级选项"
                                           image:[UIImage systemImageNamed:@"gearshape"]
                                      identifier:nil
                                         handler:^(__kindof UIAction * _) { [ws onOpenAdvanced]; }];
    UIAction *chkAct = [UIAction actionWithTitle:@"素材自检（35 份 / 41 项）"
                                           image:[UIImage systemImageNamed:@"checkmark.shield"]
                                      identifier:nil
                                         handler:^(__kindof UIAction * _) { [ws onQuickVerifyAssets]; }];
    UIAction *guideAct = [UIAction actionWithTitle:@"问题指南"
                                             image:[UIImage systemImageNamed:@"book.closed"]
                                        identifier:nil
                                           handler:^(__kindof UIAction * _) { [ws onOpenGuide]; }];
    UIAction *licAct = [UIAction actionWithTitle:@"开源协议与版权声明"
                                           image:[UIImage systemImageNamed:@"info.circle"]
                                      identifier:nil
                                         handler:^(__kindof UIAction * _) { [ws onOpenLicense]; }];
    return [UIMenu menuWithTitle:@"" children:@[advAct, chkAct, guideAct, licAct]];
}

- (void)onQuickVerifyAssets {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        ViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *res = [sBg->eng verifyBundledAssets];
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s) return;
            BOOL ok = [res[@"ok"] boolValue];
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            [s showAlert:(ok ? @"内置素材完整（35 份 / 41 项）" : @"检测到素材异常")
                     msg:(res[@"summary"] ?: @"无结果")];
        });
    });
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshBackupCardSummary];
    [self refreshAdvancedSummary];
    _networkInfo.delegate = self;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onRadioChange:)
        name:CTServiceRadioAccessTechnologyDidChangeNotification object:nil];
    [self updateRadioLabel];
    [self startStatusTimer];
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    _networkInfo.delegate = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self name:CTServiceRadioAccessTechnologyDidChangeNotification object:nil];
    [_statusTimer invalidate];
    _statusTimer = nil;
}

- (void)updateRadioLabel {
    if (!_radioPillLabel || !_networkInfo) return;
    NSDictionary *labels = @{CTRadioAccessTechnologyNR: @"5G NR",
                             CTRadioAccessTechnologyNRNSA: @"5G NSA",
                             CTRadioAccessTechnologyLTE: @"4G LTE"};
    NSString *before = _networkInfo.dataServiceIdentifier;
    NSDictionary *services = [_networkInfo.serviceCurrentRadioAccessTechnology copy];
    NSString *current = [before isEqual:_networkInfo.dataServiceIdentifier] ? before : nil;
    NSString *full = CBNLineStatus(services, current, labels) ?: @"未知";
    NSString *shortText = full;
    if ([full containsString:@"5G NR"]) shortText = @"5G NR";
    else if ([full containsString:@"5G NSA"]) shortText = @"5G NSA";
    else if ([full containsString:@"4G LTE"]) shortText = @"4G LTE";
    else if (full.length > 10) shortText = [full substringToIndex:10];
    _radioPillLabel.text = shortText;
    [self updateDevicePillAccessibilityWithRadio:full];
}

- (void)updateDevicePillAccessibilityWithRadio:(NSString *)radioFull {
    if (!_devicePill) return;
    NSString *dev = _deviceModeLabel.text ?: @"机型检测中";
    _devicePill.accessibilityLabel = [NSString stringWithFormat:@"%@，当前蜂窝制式：%@", dev, radioFull ?: @"未知"];
    _devicePill.accessibilityHint = @"点击查看设备与基带详情";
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

- (void)onPullToRefresh:(UIRefreshControl *)sender {
    if (_isBusy) {
        [sender endRefreshing];
        return;
    }
    SA_HapticLight();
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

- (void)onRefreshSlotBtn:(UIButton *)sender {
    if (_isBusy || self.refreshInFlight) return;
    SA_HapticLight();
    SimCardBox *b = (sender.tag == 402) ? _box2 : _box1;
    b.statusLabel.text = @"正在刷新…";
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

- (void)onTapStatusLabel:(UITapGestureRecognizer *)gr {
    if (_isBusy || self.refreshInFlight) return;
    SA_HapticLight();
    SimCardBox *b = (gr.view.tag == 11) ? _box2 : _box1;
    b.statusLabel.text = @"正在刷新…";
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

- (UILabel *)makeSectionHeaderLabel:(NSString *)text {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightSemibold);
    l.adjustsFontForContentSizeCategory = YES;
    l.textColor = CBNSub();
    l.numberOfLines = 1;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

- (UIView *)wrapSectionHeader:(NSString *)text {
    UIView *v = [[UIView alloc] init];
    v.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *l = [self makeSectionHeaderLabel:text];
    [v addSubview:l];
    [NSLayoutConstraint activateConstraints:@[
        [l.topAnchor constraintEqualToAnchor:v.topAnchor constant:6],
        [l.bottomAnchor constraintEqualToAnchor:v.bottomAnchor constant:-2],
        [l.leadingAnchor constraintEqualToAnchor:v.leadingAnchor constant:6],
        [l.trailingAnchor constraintEqualToAnchor:v.trailingAnchor constant:-6]
    ]];
    return v;
}

- (void)buildSimpleUI {
    _scrollView = [[UIScrollView alloc] init];
    _scrollView.backgroundColor = [UIColor clearColor];
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_scrollView];

    _refreshControl = [[UIRefreshControl alloc] init];
    [_refreshControl addTarget:self action:@selector(onPullToRefresh:) forControlEvents:UIControlEventValueChanged];
    _scrollView.refreshControl = _refreshControl;

    [NSLayoutConstraint activateConstraints:@[
        [_scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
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

    [_rootStack addArrangedSubview:[self wrapSectionHeader:@"SIM 配置"]];
    _box1 = [self buildOneCardView:@"1"];
    _box2 = [self buildOneCardView:@"2"];
    [_rootStack addArrangedSubview:_box1.cardView];
    [_rootStack addArrangedSubview:_box2.cardView];

    [_rootStack addArrangedSubview:[self wrapSectionHeader:@"工具与设置"]];
    UILabel *bkSub = nil;
    UILabel *bkCount = nil;
    UIView *backupRow = [self makeNavRowWithIcon:@"clock.arrow.circlepath" color:CBNBlue()
                                           title:@"安全备份与恢复"
                                        subtitle:@"手动备份 / 校验 / 兜底与强力重置"
                                     trailingOut:&bkCount
                                          subOut:&bkSub action:@selector(onOpenBackups)];
    _backupSubLabel = bkSub;
    _backupCountLabel = bkCount;
    [self refreshBackupCardSummary];

    UIView *guideRow = [self makeNavRowWithIcon:@"book.closed.fill" color:[UIColor systemIndigoColor]
                                          title:@"问题指南"
                                       subtitle:@"支持搜索 · 掉 4G / 无服务 / 通话排查"
                                    trailingOut:NULL
                                         subOut:NULL action:@selector(onOpenGuide)];
    guideRow.accessibilityHint = @"点击查看常见问题与电话排查方法";

    UILabel *advSub = nil;
    UIView *advRow = [self makeNavRowWithIcon:@"gearshape.fill" color:[UIColor systemGrayColor]
                                        title:@"高级选项"
                                     subtitle:@"Wi-Fi 保 SA / 5G 图标 / USB 调试"
                                  trailingOut:NULL
                                       subOut:&advSub action:@selector(onOpenAdvanced)];
    _advSubLabel = advSub;
    [self refreshAdvancedSummary];

    [_rootStack addArrangedSubview:[self makeGroupedCard:@[[self buildDirLockToggleRow], backupRow, guideRow, advRow]]];

    UIView *sponsorCard = [self buildSponsorPosterCard];
    if (sponsorCard) [_rootStack addArrangedSubview:sponsorCard];

    UIView *donateRow = [self makeNavRowWithIcon:@"cup.and.saucer.fill" color:[UIColor systemOrangeColor]
                                           title:@"赞赏支持"
                                        subtitle:@"自愿请作者喝杯奶茶（支付宝 / 微信）"
                                     trailingOut:NULL
                                          subOut:NULL action:@selector(onOpenDonate)];
    donateRow.accessibilityHint = @"打开支付宝或微信收款码";
    [_rootStack addArrangedSubview:[self makeGroupedCard:@[donateRow]]];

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
    licCfg.imagePadding = 5.0;
    licCfg.contentInsets = NSDirectionalEdgeInsetsMake(10, 14, 10, 14);
    UIFont *licFont = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightMedium);
    licCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = licFont;
        return out;
    };
    bLic.configuration = licCfg;
    bLic.translatesAutoresizingMaskIntoConstraints = NO;
    [bLic.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [bLic addTarget:self action:@selector(onOpenLicense) forControlEvents:UIControlEventTouchUpInside];
    [_rootStack addArrangedSubview:bLic];
}

- (SimCardBox *)buildOneCardView:(NSString *)slot {
    SimCardBox *box = [SimCardBox new];
    UIStackView *st = nil;
    UIView *card = MKCard(&st, 11, UIEdgeInsetsMake(16, 16, 16, 16));
    box.cardView = card;

    // 顶行：SIM 徽标 + 运营商名 + 统一「配置 ⌄」UIMenu
    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintGreaterThanOrEqualToConstant:32].active = YES;

    UIView *slotPill = [[UIView alloc] init];
    slotPill.backgroundColor = [CBNBlue() colorWithAlphaComponent:0.13];
    SA_ApplyGlassCorners(slotPill, 13.0, YES);
    slotPill.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *simIc = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIFontWeightSemibold];
    UIImageView *simIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"simcard.fill" withConfiguration:simIc]];
    simIV.tintColor = CBNBlue();
    simIV.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *slotNum = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 12.5, UIFontWeightSemibold, CBNBlue());
    slotNum.numberOfLines = 1;
    [slotPill addSubview:simIV];
    [slotPill addSubview:slotNum];
    [NSLayoutConstraint activateConstraints:@[
        [simIV.leadingAnchor constraintEqualToAnchor:slotPill.leadingAnchor constant:8],
        [simIV.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotNum.leadingAnchor constraintEqualToAnchor:simIV.trailingAnchor constant:4],
        [slotNum.trailingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:-8],
        [slotNum.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotPill.heightAnchor constraintGreaterThanOrEqualToConstant:26]
    ]];

    UILabel *titleL = [[UILabel alloc] init];
    titleL.text = @"识别中…";
    titleL.font = SA_DynamicFont(UIFontTextStyleTitle3, 20.0, UIFontWeightBold);
    titleL.adjustsFontForContentSizeCategory = YES;
    titleL.textColor = CBNInk();
    titleL.numberOfLines = 1;
    titleL.translatesAutoresizingMaskIntoConstraints = NO;
    box.titleLabel = titleL;

    UIButtonConfiguration *chgCfg = [UIButtonConfiguration plainButtonConfiguration];
    chgCfg.title = @"配置";
    chgCfg.baseForegroundColor = CBNBlue();
    chgCfg.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIFontWeightBold]];
    chgCfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    chgCfg.imagePadding = 3.0;
    chgCfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 10, 6, 4);
    UIFont *chgFont = SA_DynamicFont(UIFontTextStyleFootnote, 13.5, UIFontWeightSemibold);
    chgCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = chgFont;
        return out;
    };
    UIButton *chg = [UIButton buttonWithConfiguration:chgCfg primaryAction:nil];
    chg.tag = [slot isEqualToString:@"1"] ? 101 : 102;
    chg.showsMenuAsPrimaryAction = YES;
    chg.menu = [self carrierMenuForSlot:slot];
    chg.translatesAutoresizingMaskIntoConstraints = NO;
    chg.accessibilityLabel = [NSString stringWithFormat:@"卡 %@ 运营商与 PLMN 配置", slot];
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

    // 状态行：状态图标 + 状态文本 + 右侧 PLMN 小胶囊 + 显式刷新按钮
    UIStackView *stLeft = [[UIStackView alloc] init];
    stLeft.axis = UILayoutConstraintAxisHorizontal;
    stLeft.alignment = UIStackViewAlignmentCenter;
    stLeft.spacing = 6;
    stLeft.tag = [slot isEqualToString:@"2"] ? 11 : 12;
    stLeft.userInteractionEnabled = YES;
    stLeft.isAccessibilityElement = YES;
    stLeft.accessibilityTraits = UIAccessibilityTraitButton;
    stLeft.accessibilityHint = @"点击刷新本卡状态";
    [stLeft addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapStatusLabel:)]];
    [stLeft setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [stLeft setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    UIImageView *stIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"circle" withConfiguration:stIc]];
    stIV.tintColor = CBNSub();
    stIV.contentMode = UIViewContentModeScaleAspectFit;
    stIV.translatesAutoresizingMaskIntoConstraints = NO;
    [stIV.widthAnchor constraintEqualToConstant:17].active = YES;
    [stIV.heightAnchor constraintEqualToConstant:17].active = YES;
    [stIV setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.statusIcon = stIV;

    UILabel *stL = [[UILabel alloc] init];
    stL.text = @"查询中…";
    stL.font = SA_DynamicFont(UIFontTextStyleSubheadline, 15.0, UIFontWeightSemibold);
    stL.adjustsFontForContentSizeCategory = YES;
    stL.textColor = CBNSub();
    stL.numberOfLines = 1;
    stL.adjustsFontSizeToFitWidth = YES;
    stL.minimumScaleFactor = 0.85;
    box.statusLabel = stL;
    [stLeft addArrangedSubview:stIV];
    [stLeft addArrangedSubview:stL];

    UIButton *plmnBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    plmnBtn.showsMenuAsPrimaryAction = YES;
    plmnBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [plmnBtn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [plmnBtn setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.plmnBtn = plmnBtn;
    [self updatePLMNPillForBox:box slot:slot];

    UIButtonConfiguration *rfCfg = [UIButtonConfiguration plainButtonConfiguration];
    rfCfg.image = [UIImage systemImageNamed:@"arrow.clockwise" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIFontWeightSemibold]];
    rfCfg.baseForegroundColor = CBNSub();
    rfCfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 6, 6, 2);
    UIButton *rfBtn = [UIButton buttonWithConfiguration:rfCfg primaryAction:nil];
    rfBtn.tag = [slot isEqualToString:@"2"] ? 402 : 401;
    rfBtn.translatesAutoresizingMaskIntoConstraints = NO;
    rfBtn.accessibilityLabel = [NSString stringWithFormat:@"刷新卡 %@ 状态", slot];
    [rfBtn addTarget:self action:@selector(onRefreshSlotBtn:) forControlEvents:UIControlEventTouchUpInside];
    [rfBtn setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [rfBtn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.refreshBtn = rfBtn;

    UIStackView *stRow = [[UIStackView alloc] initWithArrangedSubviews:@[stLeft, plmnBtn, rfBtn]];
    stRow.axis = UILayoutConstraintAxisHorizontal;
    stRow.alignment = UIStackViewAlignmentCenter;
    stRow.spacing = 4;

    // 副状态行（精简 ≤3 项，去掉与开关重复的锁/Wi-Fi 文案；接入 link_split_ready / link_note）
    UILabel *subL = [[UILabel alloc] init];
    subL.text = @"";
    subL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightRegular);
    subL.adjustsFontForContentSizeCategory = YES;
    subL.textColor = CBNSub();
    subL.numberOfLines = 2;
    box.subStatusLabel = subL;

    UIStackView *statusGroup = [[UIStackView alloc] initWithArrangedSubviews:@[stRow, subL]];
    statusGroup.axis = UILayoutConstraintAxisVertical;
    statusGroup.spacing = 3;
    [st addArrangedSubview:statusGroup];

    // 按钮行：主操作实心蓝（62%）+ 次操作轻量灰（38%），主次权重清晰
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFill;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bInst = MKCfgBtn(@"开启 5G/5GA", @"bolt.fill", YES, CBNBlue(), [UIColor whiteColor], 15.5);
    [bInst.heightAnchor constraintEqualToConstant:48].active = YES;
    bInst.tag = [slot isEqualToString:@"1"] ? 201 : 202;
    [bInst addTarget:self action:@selector(onInstallTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.installBtn = bInst;

    UIButton *bRest = MKSecondaryBtn(@"恢复", @"arrow.counterclockwise", 15.0);
    [bRest.heightAnchor constraintEqualToConstant:48].active = YES;
    bRest.tag = [slot isEqualToString:@"1"] ? 301 : 302;
    [bRest addTarget:self action:@selector(onRestoreTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.restoreBtn = bRest;

    [btnRow addArrangedSubview:bInst];
    [btnRow addArrangedSubview:bRest];
    NSLayoutConstraint *ratio = [bInst.widthAnchor constraintEqualToAnchor:btnRow.widthAnchor multiplier:0.62 constant:-5.0];
    ratio.priority = UILayoutPriorityDefaultHigh;
    ratio.active = YES;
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

    UILabel *pL = MKLabel(@"", 12.5, UIFontWeightMedium, CBNSub());
    pL.numberOfLines = 1;
    pL.lineBreakMode = NSLineBreakByTruncatingTail;

    UIButtonConfiguration *cCfg = [UIButtonConfiguration plainButtonConfiguration];
    cCfg.title = @"取消";
    cCfg.baseForegroundColor = CBNBlue();
    cCfg.contentInsets = NSDirectionalEdgeInsetsMake(4, 8, 4, 0);
    UIFont *cFont = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightSemibold);
    cCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = cFont;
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
            if (s->_refreshControl.isRefreshing) [s->_refreshControl endRefreshing];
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
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (s && s->_refreshControl.isRefreshing) [s->_refreshControl endRefreshing];
        });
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
    BOOL linkSplitReady = [st[@"link_split_ready"] boolValue];
    NSString *linkNote = [st[@"link_note"] isKindOfClass:[NSString class]] ? st[@"link_note"] : @"";
    BOOL priVerMissing = [st[@"pri_version_missing"] boolValue];
    BOOL ovRead = [st[@"ov_readable"] boolValue];

    NSString *newStatusText = ready
        ? (roamReady ? @"漫游 5G SA 已开启" : (legacyReady ? @"兼容模式已开启" : @"已开启 5G/5GA"))
        : (linkConflict ? @"主/副软链不一致" : (priVerMissing ? @"检测到配置（PRI 未声明）" : (!ovRead ? @"待授权读取" : @"未开启")));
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
        UIView *stContainer = b.statusLabel.superview;
        stContainer.accessibilityLabel = [NSString stringWithFormat:@"卡 %@ %@，%@", slot, title, newStatusText];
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
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    if (ready) {
        // 副行精简至核心 ≤3 项（不再重复下方「目录防回写锁」与高级选项「Wi-Fi 保 SA」）
        if (legacyReady) [parts addObject:@"原生 PRI"];
        else if (ovVer.length) [parts addObject:ovVer];
        if (st[@"sa_switch_on"] != nil) {
            [parts addObject:([st[@"sa_switch_on"] boolValue] ? @"独立 5G" : @"⚠️ 独立 5G 隐藏")];
        }
        if (st[@"vonr_on"] != nil) {
            [parts addObject:([st[@"vonr_on"] boolValue] ? @"VoNR" : @"VoNR 隐藏")];
        }
        if (linkSplitReady) {
            [parts addObject:(linkNote.length ? linkNote : @"主副文件不同")];
        }
    } else {
        if (linkConflict) {
            [parts addObject:(linkNote.length ? linkNote : @"主副配置差异")];
            [parts addObject:@"点「开启」同步写入"];
        } else {
            if (priVerMissing) {
                NSString *expPri = [st[@"expected_pri_version"] isKindOfClass:[NSString class]] ? st[@"expected_pri_version"] : @"";
                if (expPri.length) [parts addObject:[NSString stringWithFormat:@"预期 %@", expPri]];
            }
            if (simMc.length) [parts addObject:[NSString stringWithFormat:@"识别码 %@", simMc]];
            if (ovVer.length) [parts addObject:ovVer];
            if (!simMc.length && ovRead) [parts addObject:@"未读到 SIM 码可点「配置」"];
            if (!ovRead) [parts addObject:@"点右侧刷新按钮重试"];
        }
    }
    NSString *sub = [parts componentsJoinedByString:@" · "];
    if (![b.subStatusLabel.text isEqualToString:sub]) b.subStatusLabel.text = sub;
    b.subStatusLabel.hidden = (sub.length == 0);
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
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(4, 6, 4, 4);
    UIFont *pf = SA_DynamicFont(UIFontTextStyleCaption1, 12.0, UIFontWeightMedium);
    cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = pf;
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
            SA_HapticSelect();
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
            SA_HapticSelect();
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
            SA_HapticSelect();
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

    // 5G 状态栏图标为全局设置：保留清晰跳转入口，避免单卡菜单心智错位
    NSString *curIcon = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"] ?: @"NRCA";
    NSString *curIconLabel = [curIcon isEqualToString:@"NRPlus"] ? @"5G+" : ([curIcon isEqualToString:@"NRUC"] ? @"5G UC" : ([curIcon isEqualToString:@"NRUWB"] ? @"5G UW" : @"5GA"));
    UIAction *globalIconAct = [UIAction actionWithTitle:[NSString stringWithFormat:@"5G 图标偏好（全局 · %@）", curIconLabel]
                                                  image:[UIImage systemImageNamed:@"gearshape"]
                                             identifier:nil
                                                handler:^(__kindof UIAction * _) {
        [ws onOpenAdvanced];
    }];
    UIMenu *carrierGroup = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:carrierActions];
    return [UIMenu menuWithTitle:[NSString stringWithFormat:@"卡 %@ 运营商与选项", slot] children:@[carrierGroup, hkGroup, plmnMenu, globalIconAct]];
}

#pragma mark - 开启 / 恢复 操作流（半屏模式选择 Sheet + 弱引用安全）

- (void)setBusyUI:(BOOL)busy {
    _isBusy = busy;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.installBtn.enabled = !busy;
        b.restoreBtn.enabled = !busy;
        b.changeBtn.enabled = !busy;
        b.plmnBtn.enabled = !busy;
        b.refreshBtn.enabled = !busy;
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

- (void)presentModeSheet:(ModeSelectSheetController *)sheetVC {
    UISheetPresentationController *sheet = sheetVC.sheetPresentationController;
    if (sheet) {
        sheet.detents = @[
            [UISheetPresentationControllerDetent mediumDetent],
            [UISheetPresentationControllerDetent largeDetent]
        ];
        sheet.prefersGrabberVisible = YES;
        sheet.preferredCornerRadius = 28.0;
    }
    [self presentViewController:sheetVC animated:YES completion:nil];
}

- (void)onInstallTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSDictionary *compat = [eng deviceCompatibilityInfo];
    NSString *slot = (sender.tag == 201) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    if ([cType isEqualToString:@"unknown"]) {
        [self showAlert:@"未识别运营商" msg:@"请先点卡片右上角「配置」，选择对应运营商（移动 / 联通 / 电信 / 广电 / CUniq HK / Singtel）或「港澳漫游 5G SA」后再开启。"];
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

    NSMutableArray<NSString *> *warns = [NSMutableArray array];
    if (prefWarn.length) [warns addObject:[NSString stringWithFormat:@"⚠️ %@", prefWarn]];
    if (sameCarrier) [warns addObject:@"提示：两张卡同属该运营商，更改可能同时影响两条线路。"];
    NSString *warnText = warns.count ? [warns componentsJoinedByString:@"\n"] : nil;

    NSString *badgeText = isHighRisk ? @"高危机型 · 推荐兼容模式" : (isCaution ? @"推荐兼容模式" : @"推荐正常模式");
    UIColor *badgeColor = isHighRisk ? [UIColor systemRedColor] : (isCaution ? [UIColor systemOrangeColor] : CBNGreen());
    NSString *sheetTitle = isRoam
        ? [NSString stringWithFormat:@"卡 %@ · 港澳漫游 5G SA", slot]
        : [NSString stringWithFormat:@"开启卡 %@（%@）", slot, title];

    NSMutableArray<NSDictionary *> *options = [NSMutableArray array];
    if (isRoam) {
        [options addObject:@{
            @"key": @"auto",
            @"title": (isHighRisk ? @"仍要尝试开启港澳漫游" : @"立即开启港澳漫游 5G SA"),
            @"subtitle": @"保留原卡 Overlay（VoLTE/IMS/APN 不变），挂载 NonPublicNetwork.bundle 高通 PRI 并开启 SA on Wi-Fi。",
            @"tag": (isHighRisk ? @"高危" : @"推荐"),
            @"tagColor": (isHighRisk ? [UIColor systemRedColor] : CBNGreen()),
            @"accent": (isHighRisk ? [UIColor systemRedColor] : CBNBlue()),
            @"icon": @"globe.asia.australia.fill",
            @"destructive": @(isHighRisk)
        }];
    } else if (recFull) {
        [options addObject:@{
            @"key": @"full",
            @"title": @"正常模式开启",
            @"subtitle": @"写入官方 Overlay 与匹配 PRI，完整启用 5G/5GA、独立 5G 与 VoNR。",
            @"tag": @"推荐",
            @"tagColor": CBNGreen(),
            @"accent": CBNBlue(),
            @"icon": @"bolt.fill"
        }];
        [options addObject:@{
            @"key": @"compat",
            @"title": @"兼容模式开启",
            @"subtitle": @"保留原生 PRI 与软链不动，仅开启 5G / SA / VoNR / NRCA 开关。",
            @"tag": @"保守",
            @"tagColor": CBNSub(),
            @"accent": [UIColor systemTealColor],
            @"icon": @"shield.lefthalf.filled"
        }];
    } else if (isHighRisk) {
        [options addObject:@{
            @"key": @"compat",
            @"title": @"兼容模式开启",
            @"subtitle": @"保留本机原生 PRI 与软链不动，仅开启 5G / SA / VoNR / NRCA 开关。",
            @"tag": @"推荐",
            @"tagColor": CBNGreen(),
            @"accent": CBNBlue(),
            @"icon": @"shield.lefthalf.filled"
        }];
        [options addObject:@{
            @"key": @"full",
            @"title": @"正常模式开启",
            @"subtitle": @"强行写入高通 X80 官方 Overlay 与 PRI；对 C1/C1X/C2 等基带极可能导致无服务。",
            @"tag": @"高危",
            @"tagColor": [UIColor systemRedColor],
            @"accent": [UIColor systemRedColor],
            @"icon": @"exclamationmark.triangle.fill",
            @"destructive": @YES
        }];
    } else {
        [options addObject:@{
            @"key": @"compat",
            @"title": @"兼容模式开启",
            @"subtitle": @"保留原生 PRI 与软链不动，仅开启 5G / SA / VoNR / NRCA 开关。",
            @"tag": @"推荐",
            @"tagColor": CBNGreen(),
            @"accent": CBNBlue(),
            @"icon": @"shield.lefthalf.filled"
        }];
        [options addObject:@{
            @"key": @"full",
            @"title": @"正常模式开启",
            @"subtitle": @"写入官方 Overlay 与 PRI（同 v1.4.5），部分机型速率更高，少数情况可能掉信号。",
            @"tag": @"自选",
            @"tagColor": [UIColor systemOrangeColor],
            @"accent": [UIColor systemOrangeColor],
            @"icon": @"bolt.badge.a.fill"
        }];
    }

    __weak typeof(self) ws = self;
    ModeSelectSheetController *sheetVC = [[ModeSelectSheetController alloc] initWithTitle:sheetTitle
                                                                                badgeText:badgeText
                                                                               badgeColor:badgeColor
                                                                              summaryText:reason
                                                                              warningText:warnText
                                                                                  options:options
                                                                                 onSelect:^(NSString *modeKey) {
        ViewController *s = ws;
        if (!s) return;
        // 高危机型选择正常模式时，严格保留红字二次确认弹窗
        if (isHighRisk && !isRoam && [modeKey isEqualToString:@"full"]) {
            UIAlertController *cf = [UIAlertController alertControllerWithTitle:@"确认强行写入正常模式？"
                message:[NSString stringWithFormat:@"当前设备为「%@」（%@），强行写入高通 X80 PRI 与官方 Overlay 极可能导致无服务或掉基带。\n\n写入前会自动备份；若异常请立即点「恢复」并手动关机等 10 秒再开机。", friendly, machine]
                preferredStyle:UIAlertControllerStyleAlert];
            [cf addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            [cf addAction:[UIAlertAction actionWithTitle:@"确认强行写入" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _2) {
                if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"full"];
            }]];
            [s presentViewController:cf animated:YES completion:nil];
            return;
        }
        [s runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:modeKey];
    }];
    [self presentModeSheet:sheetVC];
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
                SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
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
    if (_backupCountLabel) {
        _backupCountLabel.text = totalCnt > 0 ? [NSString stringWithFormat:@"%lu 份", (unsigned long)totalCnt] : @"";
        _backupCountLabel.hidden = (totalCnt == 0);
    }
    if (totalCnt == 0) {
        _backupSubLabel.text = @"创建备份或官方纯净底稿兜底还原";
        return;
    }
    NSUInteger manualCnt = [sum[@"manual"] unsignedIntegerValue];
    NSString *latestAt = [sum[@"latestAt"] isKindOfClass:[NSString class]] ? sum[@"latestAt"] : @"";
    if (latestAt.length) {
        _backupSubLabel.text = [NSString stringWithFormat:@"手动 %lu · 最近 %@", (unsigned long)manualCnt, latestAt];
    } else {
        _backupSubLabel.text = [NSString stringWithFormat:@"手动 %lu 份 · 支持校验与导出", (unsigned long)manualCnt];
    }
}

- (void)refreshAdvancedSummary {
    if (!_advSubLabel) return;
    BOOL wifiOn = [NSUserDefaults.standardUserDefaults boolForKey:@"sa_on_wifi_enabled"];
    BOOL usbOn = [NSUserDefaults.standardUserDefaults boolForKey:@"usb_automation_enabled"];
    NSString *curIcon = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"] ?: @"NRCA";
    NSString *iconTxt = [curIcon isEqualToString:@"NRPlus"] ? @"5G+" : ([curIcon isEqualToString:@"NRUC"] ? @"5G UC" : ([curIcon isEqualToString:@"NRUWB"] ? @"5G UW" : @"5GA"));
    NSMutableArray<NSString *> *parts = [NSMutableArray arrayWithObject:[NSString stringWithFormat:@"图标 %@", iconTxt]];
    if (wifiOn) [parts addObject:@"Wi-Fi 保 SA"];
    if (usbOn) [parts addObject:@"USB 调试开"];
    else [parts addObject:@"USB 关"];
    _advSubLabel.text = [parts componentsJoinedByString:@" · "];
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

- (void)onOpenAdvanced {
    if (_isBusy) return;
    AdvancedOptionsViewController *vc = [[AdvancedOptionsViewController alloc] init];
    __weak typeof(self) ws = self;
    vc.onOptionsChanged = ^{
        ViewController *s = ws;
        if (!s) return;
        [s refreshAdvancedSummary];
        for (NSString *sl in @[@"1", @"2"]) {
            SimCardBox *bx = [s boxForSlot:sl];
            bx.changeMenuKey = [s menuKeyForSlot:sl];
            bx.changeBtn.menu = [s carrierMenuForSlot:sl];
        }
    };
    [self.navigationController pushViewController:vc animated:YES];
}

- (UIView *)buildDeviceModePill {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:18.0 interactive:NO];
    card.translatesAutoresizingMaskIntoConstraints = NO;

    SA_PressableRow *pill = [[SA_PressableRow alloc] init];
    pill.translatesAutoresizingMaskIntoConstraints = NO;
    [pill addTarget:self action:@selector(onTapDevicePill) forControlEvents:UIControlEventTouchUpInside];
    _devicePill = pill;

    UIImageView *iv = [[UIImageView alloc] init];
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    [iv.widthAnchor constraintEqualToConstant:18].active = YES;
    [iv.heightAnchor constraintEqualToConstant:18].active = YES;
    [iv setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [iv setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    _deviceIconView = iv;

    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = @"正在检测机型…";
    lbl.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.5, UIFontWeightSemibold);
    lbl.adjustsFontForContentSizeCategory = YES;
    lbl.textColor = CBNInk();
    lbl.numberOfLines = 1;
    lbl.lineBreakMode = NSLineBreakByTruncatingTail;
    [lbl setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    _deviceModeLabel = lbl;

    UILabel *radioLbl = nil;
    UIView *radioPill = SA_MakeBadgePill(@"…", CBNBlue(), [CBNBlue() colorWithAlphaComponent:0.12], &radioLbl);
    _radioPillLabel = radioLbl;

    UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIFontWeightSemibold];
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
    arrow.tintColor = [UIColor tertiaryLabelColor];
    arrow.translatesAutoresizingMaskIntoConstraints = NO;
    [arrow.widthAnchor constraintEqualToConstant:10].active = YES;
    [arrow setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [arrow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iv, lbl, radioPill, arrow]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 8;
    row.layoutMargins = UIEdgeInsetsMake(11, 14, 11, 14);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    [pill.contentView addSubview:row];
    [card.contentView addSubview:pill];
    [NSLayoutConstraint activateConstraints:@[
        [pill.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [pill.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [pill.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [pill.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor],
        [row.topAnchor constraintEqualToAnchor:pill.contentView.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:pill.contentView.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:pill.contentView.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:pill.contentView.trailingAnchor],
        [pill.heightAnchor constraintGreaterThanOrEqualToConstant:46]
    ]];
    return card;
}

- (void)applyCompatInfo:(NSDictionary *)compat {
    if (![compat isKindOfClass:[NSDictionary class]] || !_deviceModeLabel) return;
    _lastCompat = compat;
    NSString *risk = compat[@"riskLevel"] ?: @"high_risk";
    NSString *name = compat[@"friendlyName"] ?: compat[@"machine"] ?: @"未知机型";
    NSString *sym = @"exclamationmark.octagon.fill";
    UIColor *col = [UIColor systemRedColor];
    NSString *badge = @"高危 · 推荐兼容";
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
    [self updateDevicePillAccessibilityWithRadio:_radioPillLabel.text];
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

#pragma mark - 赞助商海报（原图零裁切 + 同心圆角 20 / pad 8 -> 12）

- (UIView *)buildSponsorPosterCard {
    NSString *p = [[NSBundle mainBundle] pathForResource:@"sponsor_banner" ofType:@"jpg"];
    UIImage *img = p ? [UIImage imageWithContentsOfFile:p] : nil;
    if (!img) return nil;

    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:20.0 interactive:NO];
    card.translatesAutoresizingMaskIntoConstraints = NO;

    SA_PressableRow *tap = [[SA_PressableRow alloc] init];
    tap.translatesAutoresizingMaskIntoConstraints = NO;
    tap.accessibilityTraits = UIAccessibilityTraitLink;
    tap.accessibilityLabel = @"第三方赞助商：小钢科技 GSM";
    [tap addTarget:self action:@selector(onOpenSponsor) forControlEvents:UIControlEventTouchUpInside];
    UIView *cv = tap.contentView;

    UIView *imgWrap = [[UIView alloc] init];
    // 同心圆角：外卡 20 - padding 8 = 内图 12
    SA_ApplySquircle(imgWrap, 12.0);
    imgWrap.clipsToBounds = YES;
    imgWrap.backgroundColor = [UIColor secondarySystemFillColor];
    imgWrap.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageView *imgV = [[UIImageView alloc] initWithImage:img];
    // 严格完整展示原版赞助商海报，不裁切任何边缘文字
    imgV.contentMode = UIViewContentModeScaleAspectFit;
    imgV.translatesAutoresizingMaskIntoConstraints = NO;
    [imgWrap addSubview:imgV];

    UIView *dim = [[UIView alloc] init];
    dim.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return (tc.userInterfaceStyle == UIUserInterfaceStyleDark)
            ? [UIColor colorWithWhite:0.0 alpha:0.10]
            : [UIColor clearColor];
    }];
    dim.translatesAutoresizingMaskIntoConstraints = NO;
    [imgWrap addSubview:dim];

    UIView *badge = SA_MakeBadgePill(@"赞助 · 第三方", [UIColor whiteColor], [UIColor colorWithWhite:0.0 alpha:0.50], NULL);

    UILabel *capL = MKLabel(@"小钢科技 GSM · iPhone 解锁服务", 12.5, UIFontWeightMedium, CBNInk());
    capL.numberOfLines = 1;
    capL.lineBreakMode = NSLineBreakByTruncatingTail;
    [capL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UILabel *ctaL = MKLabel(@"前往了解 ›", 12.5, UIFontWeightSemibold, CBNBlue());
    ctaL.numberOfLines = 1;
    [ctaL setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [ctaL setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *capRow = [[UIStackView alloc] initWithArrangedSubviews:@[capL, ctaL]];
    capRow.axis = UILayoutConstraintAxisHorizontal;
    capRow.alignment = UIStackViewAlignmentCenter;
    capRow.spacing = 8;
    capRow.translatesAutoresizingMaskIntoConstraints = NO;

    [cv addSubview:imgWrap];
    [imgWrap addSubview:badge];
    [cv addSubview:capRow];

    [card.contentView addSubview:tap];

    CGFloat ratio = (img.size.width > 0.0) ? (img.size.height / img.size.width) : (2.0 / 3.0);
    [NSLayoutConstraint activateConstraints:@[
        [tap.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [tap.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [tap.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [tap.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor],

        [imgWrap.topAnchor constraintEqualToAnchor:cv.topAnchor constant:8],
        [imgWrap.leadingAnchor constraintEqualToAnchor:cv.leadingAnchor constant:8],
        [imgWrap.trailingAnchor constraintEqualToAnchor:cv.trailingAnchor constant:-8],
        [imgWrap.heightAnchor constraintEqualToAnchor:imgWrap.widthAnchor multiplier:ratio],

        [imgV.topAnchor constraintEqualToAnchor:imgWrap.topAnchor],
        [imgV.bottomAnchor constraintEqualToAnchor:imgWrap.bottomAnchor],
        [imgV.leadingAnchor constraintEqualToAnchor:imgWrap.leadingAnchor],
        [imgV.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor],

        [dim.topAnchor constraintEqualToAnchor:imgWrap.topAnchor],
        [dim.bottomAnchor constraintEqualToAnchor:imgWrap.bottomAnchor],
        [dim.leadingAnchor constraintEqualToAnchor:imgWrap.leadingAnchor],
        [dim.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor],

        [badge.topAnchor constraintEqualToAnchor:imgWrap.topAnchor constant:8],
        [badge.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor constant:-8],

        [capRow.topAnchor constraintEqualToAnchor:imgWrap.bottomAnchor constant:8],
        [capRow.leadingAnchor constraintEqualToAnchor:cv.leadingAnchor constant:12],
        [capRow.trailingAnchor constraintEqualToAnchor:cv.trailingAnchor constant:-12],
        [capRow.bottomAnchor constraintEqualToAnchor:cv.bottomAnchor constant:-10]
    ]];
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

#pragma mark - 冷静分组容器与行构建（28×28 r=7 图标 + 0.12s 按压态）

- (UIView *)makeGroupedCard:(NSArray<UIView *> *)rows {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:20.0 interactive:NO];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.alignment = UIStackViewAlignmentFill;
    st.spacing = 0;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSUInteger i = 0; i < rows.count; i++) {
        [st addArrangedSubview:rows[i]];
        if (i + 1 < rows.count) {
            [st addArrangedSubview:SA_MakeHairlineSeparator(54.0)];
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

- (UIView *)makeNavRowWithIcon:(NSString *)sym
                         color:(UIColor *)tint
                         title:(NSString *)title
                      subtitle:(NSString *)subtitle
                   trailingOut:(UILabel **)trailingOut
                        subOut:(UILabel **)subOut
                        action:(SEL)action {
    SA_PressableRow *wrap = [[SA_PressableRow alloc] init];
    wrap.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];

    UIView *iconBg = SA_MakeIconBadge(sym, tint, 28.0, 7.0);
    UILabel *tL = [[UILabel alloc] init];
    tL.text = title;
    tL.font = SA_DynamicFont(UIFontTextStyleSubheadline, 15.5, UIFontWeightSemibold);
    tL.adjustsFontForContentSizeCategory = YES;
    tL.textColor = CBNInk();
    tL.numberOfLines = 1;

    UILabel *sL = [[UILabel alloc] init];
    sL.text = subtitle;
    sL.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
    sL.adjustsFontForContentSizeCategory = YES;
    sL.textColor = CBNSub();
    sL.numberOfLines = 1;
    sL.lineBreakMode = NSLineBreakByTruncatingTail;

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[tL, sL]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 2;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [textSt setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    NSMutableArray<UIView *> *items = [NSMutableArray arrayWithObjects:iconBg, textSt, nil];
    if (trailingOut) {
        UILabel *trL = [[UILabel alloc] init];
        trL.text = @"";
        trL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightRegular);
        trL.adjustsFontForContentSizeCategory = YES;
        trL.textColor = [UIColor tertiaryLabelColor];
        trL.numberOfLines = 1;
        [trL setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [trL setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [items addObject:trL];
        *trailingOut = trL;
    }

    UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIFontWeightSemibold];
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
    arrow.tintColor = [UIColor tertiaryLabelColor];
    arrow.contentMode = UIViewContentModeScaleAspectFit;
    arrow.translatesAutoresizingMaskIntoConstraints = NO;
    [arrow.widthAnchor constraintEqualToConstant:10].active = YES;
    [arrow setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [arrow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [items addObject:arrow];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:items];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.layoutMargins = UIEdgeInsetsMake(11, 14, 11, 14);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:wrap.contentView.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:wrap.contentView.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:wrap.contentView.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:wrap.contentView.trailingAnchor],
        [wrap.heightAnchor constraintGreaterThanOrEqualToConstant:56]
    ]];

    wrap.accessibilityLabel = [NSString stringWithFormat:@"%@，%@", title, subtitle];
    if (subOut) *subOut = sL;
    return wrap;
}

- (UIView *)buildDirLockToggleRow {
    UIView *wrap = [[UIView alloc] init];
    wrap.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *iconBg = SA_MakeIconBadge(@"lock.shield.fill", CBNGreen(), 28.0, 7.0);
    UILabel *tL = [[UILabel alloc] init];
    tL.text = @"目录防回写锁";
    tL.font = SA_DynamicFont(UIFontTextStyleSubheadline, 15.5, UIFontWeightSemibold);
    tL.adjustsFontForContentSizeCategory = YES;
    tL.textColor = CBNInk();
    tL.numberOfLines = 1;
    tL.lineBreakMode = NSLineBreakByTruncatingTail;
    [tL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UILabel *sL = [[UILabel alloc] init];
    sL.text = @"锁定保护配置 · 改卡贴或换卡前关闭";
    sL.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
    sL.adjustsFontForContentSizeCategory = YES;
    sL.textColor = CBNSub();
    sL.numberOfLines = 2;
    sL.lineBreakMode = NSLineBreakByTruncatingTail;
    [sL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[tL, sL]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 2;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [textSt setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UISwitch *sw = [[UISwitch alloc] init];
    sw.onTintColor = CBNGreen();
    sw.accessibilityLabel = @"目录防回写锁";
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    [sw setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [sw setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [sw addTarget:self action:@selector(onToggleDirLock:) forControlEvents:UIControlEventValueChanged];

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
    _dirLockSubLabel = sL;
    _dirLockSwitch = sw;
    return wrap;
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
        ? @"待授权读取 · 改卡贴或换卡前关闭"
        : (allLocked
            ? [NSString stringWithFormat:@"%ld/%ld 已锁定 · 改卡贴或换卡前关闭", (long)lc, (long)tot]
            : [NSString stringWithFormat:@"%ld/%ld 锁定 · 已解锁可改卡贴或换卡", (long)lc, (long)tot]);
    if (![_dirLockSubLabel.text isEqualToString:dirTxt]) _dirLockSubLabel.text = dirTxt;
}

- (void)onToggleDirLock:(UISwitch *)sender {
    BOOL targetLocked = sender.isOn;
    if (_isBusy) {
        [sender setOn:!targetLocked animated:YES];
        return;
    }
    SA_HapticSelect();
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
                SA_HapticNotify(UINotificationFeedbackTypeError);
                [s showAlert:(targetLocked ? @"锁定失败" : @"解锁失败") msg:(err.localizedDescription ?: @"未取得读写权限")];
            }
        });
    });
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
