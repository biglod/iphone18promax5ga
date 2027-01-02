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

#pragma mark - 可复用原生分组列表单元格（零滚动重建，Apple 设置风实底圆角白图标）

@interface SA_SettingsRowCell : UITableViewCell
- (void)configureIcon:(NSString *)sym
                color:(UIColor *)tint
                title:(NSString *)title
           titleColor:(nullable UIColor *)titleColor
             subtitle:(nullable NSString *)subtitle
        subtitleColor:(nullable UIColor *)subColor
            badgeText:(nullable NSString *)badgeText
           badgeColor:(nullable UIColor *)badgeColor;
@end

@implementation SA_SettingsRowCell {
    UIView *_iconBg;
    UIImageView *_iconView;
    UILabel *_titleLabel;
    UILabel *_subLabel;
    UIView *_pillView;
    UILabel *_pillLabel;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        _iconBg = [[UIView alloc] init];
        SA_ApplySquircle(_iconBg, 7.5);
        _iconBg.userInteractionEnabled = NO;
        _iconBg.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconBg.widthAnchor constraintEqualToConstant:30.0].active = YES;
        [_iconBg.heightAnchor constraintEqualToConstant:30.0].active = YES;
        [_iconBg setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_iconBg setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        _iconView = [[UIImageView alloc] init];
        _iconView.tintColor = [UIColor whiteColor];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.userInteractionEnabled = NO;
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconBg addSubview:_iconView];
        [NSLayoutConstraint activateConstraints:@[
            [_iconView.centerXAnchor constraintEqualToAnchor:_iconBg.centerXAnchor],
            [_iconView.centerYAnchor constraintEqualToAnchor:_iconBg.centerYAnchor]
        ]];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.font = SA_DynamicFont(UIFontTextStyleBody, 15.5, UIFontWeightMedium);
        _titleLabel.adjustsFontForContentSizeCategory = YES;
        _titleLabel.textColor = CBNInk();
        _titleLabel.numberOfLines = 0;

        _subLabel = [[UILabel alloc] init];
        _subLabel.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
        _subLabel.adjustsFontForContentSizeCategory = YES;
        _subLabel.textColor = CBNSub();
        _subLabel.numberOfLines = 2;

        UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _subLabel]];
        textSt.axis = UILayoutConstraintAxisVertical;
        textSt.spacing = 2;
        [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        [textSt setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UILabel *pLbl = nil;
        _pillView = SA_MakeBadgePill(@"", CBNBlue(), [CBNBlue() colorWithAlphaComponent:0.13], &pLbl);
        _pillLabel = pLbl;
        _pillView.hidden = YES;

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[_iconBg, textSt, _pillView]];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 12;
        row.layoutMargins = UIEdgeInsetsMake(10, 14, 10, 10);
        row.layoutMarginsRelativeArrangement = YES;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:row];
        NSLayoutConstraint *botC = [row.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor];
        botC.priority = 999;
        [NSLayoutConstraint activateConstraints:@[
            [row.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
            botC,
            [row.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [row.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor]
        ]];
    }
    return self;
}

- (void)configureIcon:(NSString *)sym
                color:(UIColor *)tint
                title:(NSString *)title
           titleColor:(nullable UIColor *)titleColor
             subtitle:(nullable NSString *)subtitle
        subtitleColor:(nullable UIColor *)subColor
            badgeText:(nullable NSString *)badgeText
           badgeColor:(nullable UIColor *)badgeColor {
    UIColor *icCol = tint ?: CBNBlue();
    _iconBg.backgroundColor = icCol;
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:15.5 weight:UIFontWeightSemibold];
    _iconView.image = [UIImage systemImageNamed:sym withConfiguration:ic];

    _titleLabel.text = title ?: @"";
    _titleLabel.textColor = titleColor ?: CBNInk();

    BOOL hasSub = (subtitle.length > 0);
    _subLabel.hidden = !hasSub;
    _subLabel.text = subtitle ?: @"";
    _subLabel.textColor = subColor ?: CBNSub();

    BOOL hasBadge = (badgeText.length > 0);
    _pillView.hidden = !hasBadge;
    if (hasBadge) {
        UIColor *bc = badgeColor ?: CBNBlue();
        _pillLabel.text = badgeText;
        _pillLabel.textColor = bc;
        _pillView.backgroundColor = [bc colorWithAlphaComponent:0.13];
    }
}

@end

@interface SA_BackupRowCell : UITableViewCell
- (void)configureWithBackup:(NSDictionary *)bk sizeString:(NSString *)szStr;
@end

@implementation SA_BackupRowCell {
    UIView *_iconBg;
    UIImageView *_iconView;
    UILabel *_titleLabel;
    UIView *_tagPill;
    UILabel *_tagLabel;
    UILabel *_metaLabel;
    UIStackView *_warnRow;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        _iconBg = [[UIView alloc] init];
        SA_ApplySquircle(_iconBg, 7.5);
        _iconBg.userInteractionEnabled = NO;
        _iconBg.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconBg.widthAnchor constraintEqualToConstant:30.0].active = YES;
        [_iconBg.heightAnchor constraintEqualToConstant:30.0].active = YES;
        [_iconBg setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_iconBg setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        _iconView = [[UIImageView alloc] init];
        _iconView.tintColor = [UIColor whiteColor];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.userInteractionEnabled = NO;
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconBg addSubview:_iconView];
        [NSLayoutConstraint activateConstraints:@[
            [_iconView.centerXAnchor constraintEqualToAnchor:_iconBg.centerXAnchor],
            [_iconView.centerYAnchor constraintEqualToAnchor:_iconBg.centerYAnchor]
        ]];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.font = SA_DynamicFont(UIFontTextStyleSubheadline, 15.0, UIFontWeightSemibold);
        _titleLabel.adjustsFontForContentSizeCategory = YES;
        _titleLabel.textColor = CBNInk();
        _titleLabel.numberOfLines = 1;
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [_titleLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UILabel *tLbl = nil;
        _tagPill = SA_MakeBadgePill(@"", CBNBlue(), [CBNBlue() colorWithAlphaComponent:0.13], &tLbl);
        _tagLabel = tLbl;

        UIStackView *titleRow = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _tagPill]];
        titleRow.axis = UILayoutConstraintAxisHorizontal;
        titleRow.alignment = UIStackViewAlignmentCenter;
        titleRow.spacing = 6;

        _metaLabel = [[UILabel alloc] init];
        _metaLabel.font = SA_DynamicFont(UIFontTextStyleCaption1, 12.0, UIFontWeightRegular);
        _metaLabel.adjustsFontForContentSizeCategory = YES;
        _metaLabel.textColor = CBNSub();
        _metaLabel.numberOfLines = 2;

        UIImageSymbolConfiguration *wc = [UIImageSymbolConfiguration configurationWithPointSize:11.0 weight:UIFontWeightSemibold];
        UIImageView *wIv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"exclamationmark.triangle.fill" withConfiguration:wc]];
        wIv.tintColor = [UIColor systemOrangeColor];
        wIv.contentMode = UIViewContentModeScaleAspectFit;
        [wIv setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [wIv setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        UILabel *wLbl = [[UILabel alloc] init];
        wLbl.text = @"基线可能已被旧版改动，请优先使用兜底还原";
        wLbl.font = SA_DynamicFont(UIFontTextStyleCaption1, 11.5, UIFontWeightMedium);
        wLbl.adjustsFontForContentSizeCategory = YES;
        wLbl.textColor = [UIColor systemOrangeColor];
        wLbl.numberOfLines = 1;

        _warnRow = [[UIStackView alloc] initWithArrangedSubviews:@[wIv, wLbl]];
        _warnRow.axis = UILayoutConstraintAxisHorizontal;
        _warnRow.alignment = UIStackViewAlignmentCenter;
        _warnRow.spacing = 4;
        _warnRow.hidden = YES;

        UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[titleRow, _metaLabel, _warnRow]];
        textSt.axis = UILayoutConstraintAxisVertical;
        textSt.spacing = 3;
        [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        [textSt setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[_iconBg, textSt]];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 12;
        row.layoutMargins = UIEdgeInsetsMake(10, 14, 10, 8);
        row.layoutMarginsRelativeArrangement = YES;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:row];
        NSLayoutConstraint *botC = [row.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor];
        botC.priority = 999;
        [NSLayoutConstraint activateConstraints:@[
            [row.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
            botC,
            [row.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [row.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor]
        ]];
        self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return self;
}

- (void)configureWithBackup:(NSDictionary *)bk sizeString:(NSString *)szStr {
    NSString *kind = bk[@"kind"] ?: @"auto";
    NSString *symName = @"clock.fill";
    UIColor *symColor = [UIColor systemGrayColor];
    NSString *kindTag = @"自动";
    if ([kind isEqualToString:@"baseline"]) {
        symName = @"shield.lefthalf.filled";
        symColor = CBNGreen();
        kindTag = @"基线";
    } else if ([kind isEqualToString:@"manual"]) {
        symName = @"bookmark.fill";
        symColor = CBNBlue();
        kindTag = @"手动";
    } else if ([kind isEqualToString:@"pre_restore"]) {
        symName = @"clock.arrow.circlepath";
        symColor = [UIColor systemOrangeColor];
        kindTag = @"安全点";
    }
    _iconBg.backgroundColor = symColor;
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:15.0 weight:UIFontWeightSemibold];
    _iconView.image = [UIImage systemImageNamed:symName withConfiguration:ic];

    _titleLabel.text = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    _tagLabel.text = kindTag;
    _tagLabel.textColor = symColor;
    _tagPill.backgroundColor = [symColor colorWithAlphaComponent:0.14];

    NSMutableString *line1 = [NSMutableString stringWithFormat:@"%@ · %@ · 软链 %@ / OV %@ / 素材 %@",
        bk[@"createdAt"] ?: @"", szStr ?: @"", bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    if (![bk[@"canDelete"] boolValue]) [line1 appendString:@" · 受保护"];
    _metaLabel.text = line1;
    _warnRow.hidden = ![bk[@"isDirtyBaseline"] boolValue];
}

@end

#pragma mark - 原生自适应模式选择 Sheet（带导航顶栏关闭键与上下文脚注）

@implementation ModeSelectSheetController {
    NSString *_headerTitle;
    NSString *_badgeText;
    UIColor *_badgeColor;
    NSString *_summaryText;
    NSString *_warningText;
    NSString *_footerText;
    NSArray<NSDictionary *> *_options;
    void (^_onSelect)(NSString *modeKey);
}

- (instancetype)initWithTitle:(NSString *)title
                    badgeText:(NSString *)badgeText
                   badgeColor:(UIColor *)badgeColor
                  summaryText:(NSString *)summaryText
                  warningText:(nullable NSString *)warningText
                      options:(NSArray<NSDictionary *> *)options
                     onSelect:(void (^)(NSString *modeKey))onSelect {
    return [self initWithTitle:title
                     badgeText:badgeText
                    badgeColor:badgeColor
                   summaryText:summaryText
                   warningText:warningText
                    footerText:@"写入前自动保存备份；完成后请【手动关机等屏幕全黑约 10 秒再开机】生效。"
                       options:options
                      onSelect:onSelect];
}

- (instancetype)initWithTitle:(NSString *)title
                    badgeText:(NSString *)badgeText
                   badgeColor:(UIColor *)badgeColor
                  summaryText:(NSString *)summaryText
                  warningText:(nullable NSString *)warningText
                   footerText:(nullable NSString *)footerText
                      options:(NSArray<NSDictionary *> *)options
                     onSelect:(void (^)(NSString *modeKey))onSelect {
    self = [super init];
    if (self) {
        _headerTitle = title ?: @"选择运行模式";
        _badgeText = badgeText ?: @"";
        _badgeColor = badgeColor ?: CBNBlue();
        _summaryText = summaryText ?: @"";
        _warningText = warningText;
        _footerText = footerText;
        _options = options ?: @[];
        _onSelect = [onSelect copy];
    }
    return self;
}

+ (void)presentFromViewController:(UIViewController *)vc
                            title:(NSString *)title
                        badgeText:(NSString *)badgeText
                       badgeColor:(UIColor *)badgeColor
                      summaryText:(NSString *)summaryText
                      warningText:(nullable NSString *)warningText
                       footerText:(nullable NSString *)footerText
                          options:(NSArray<NSDictionary *> *)options
                         onSelect:(void (^)(NSString *modeKey))onSelect {
    if (!vc) return;
    ModeSelectSheetController *sheetVC = [[ModeSelectSheetController alloc] initWithTitle:title
                                                                                badgeText:badgeText
                                                                               badgeColor:badgeColor
                                                                              summaryText:summaryText
                                                                              warningText:warningText
                                                                               footerText:footerText
                                                                                  options:options
                                                                                 onSelect:onSelect];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:sheetVC];
    nav.navigationBar.tintColor = CBNBlue();
    CGFloat estH = 220.0 + (CGFloat)options.count * 94.0 + (warningText.length ? 64.0 : 0.0) + (summaryText.length > 60 ? 44.0 : 18.0);
    SA_ConfigureSheet(nav, estH, YES);
    SA_PresentSafely(vc, nav);
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.title = _headerTitle;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.view.backgroundColor = CBNBg();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(onCancelSheet)];

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.backgroundColor = [UIColor clearColor];
    scroll.alwaysBounceVertical = YES;
    scroll.showsVerticalScrollIndicator = NO;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:12],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-16]
    ]];
    [self setContentScrollView:scroll forEdge:NSDirectionalRectEdgeAll];

    if (_badgeText.length) {
        UIView *pill = SA_MakeBadgePill(_badgeText, _badgeColor, [_badgeColor colorWithAlphaComponent:0.14], NULL);
        UIStackView *pillRow = [[UIStackView alloc] initWithArrangedSubviews:@[pill, [UIView new]]];
        pillRow.axis = UILayoutConstraintAxisHorizontal;
        [stack addArrangedSubview:pillRow];
    }

    if (_warningText.length) {
        SA_ContentCard *warnCard = [[SA_ContentCard alloc] initWithRadius:14.0 elevated:NO];
        warnCard.contentView.backgroundColor = [[UIColor systemOrangeColor] colorWithAlphaComponent:0.12];
        UIImageSymbolConfiguration *wc = [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIFontWeightSemibold];
        UIImageView *wIv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"exclamationmark.triangle.fill" withConfiguration:wc]];
        wIv.tintColor = [UIColor systemOrangeColor];
        wIv.contentMode = UIViewContentModeScaleAspectFit;
        [wIv setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [wIv setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        UILabel *wL = [[UILabel alloc] init];
        wL.text = _warningText;
        wL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightMedium);
        wL.adjustsFontForContentSizeCategory = YES;
        wL.textColor = [UIColor systemOrangeColor];
        wL.numberOfLines = 0;

        UIStackView *wRow = [[UIStackView alloc] initWithArrangedSubviews:@[wIv, wL]];
        wRow.axis = UILayoutConstraintAxisHorizontal;
        wRow.alignment = UIStackViewAlignmentTop;
        wRow.spacing = 8;
        wRow.translatesAutoresizingMaskIntoConstraints = NO;
        [warnCard.contentView addSubview:wRow];
        [NSLayoutConstraint activateConstraints:@[
            [wRow.topAnchor constraintEqualToAnchor:warnCard.contentView.topAnchor constant:10],
            [wRow.bottomAnchor constraintEqualToAnchor:warnCard.contentView.bottomAnchor constant:-10],
            [wRow.leadingAnchor constraintEqualToAnchor:warnCard.contentView.leadingAnchor constant:12],
            [wRow.trailingAnchor constraintEqualToAnchor:warnCard.contentView.trailingAnchor constant:-12]
        ]];
        [stack addArrangedSubview:warnCard];
    }

    if (_summaryText.length) {
        UILabel *sumL = [[UILabel alloc] init];
        sumL.text = _summaryText;
        sumL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightRegular);
        sumL.adjustsFontForContentSizeCategory = YES;
        sumL.textColor = CBNSub();
        sumL.numberOfLines = 0;
        [stack addArrangedSubview:sumL];
    }

    UIStackView *optList = [[UIStackView alloc] init];
    optList.axis = UILayoutConstraintAxisVertical;
    optList.spacing = 10;
    for (NSUInteger i = 0; i < _options.count; i++) {
        NSDictionary *opt = _options[i];
        SA_ContentCard *card = [[SA_ContentCard alloc] initWithRadius:16.0 elevated:YES];
        SA_PressableRow *btn = [[SA_PressableRow alloc] init];
        btn.tag = (NSInteger)i;
        btn.highlightCornerRadius = 16.0;
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        [btn addTarget:self action:@selector(onOptionTapped:) forControlEvents:UIControlEventTouchUpInside];

        UIColor *accent = opt[@"accent"] ?: CBNBlue();
        NSString *sym = opt[@"icon"] ?: @"bolt.fill";
        UIView *iconBg = SA_MakeIconBadge(sym, accent, 34.0, 9.0);

        NSString *optTitle = opt[@"title"] ?: @"";
        NSString *optSub = opt[@"subtitle"] ?: @"";
        NSString *tagTxt = opt[@"tag"] ?: @"";
        UIColor *tagCol = opt[@"tagColor"] ?: accent;

        UILabel *tL = [[UILabel alloc] init];
        tL.text = optTitle;
        tL.font = SA_DynamicFont(UIFontTextStyleHeadline, 16.0, UIFontWeightSemibold);
        tL.adjustsFontForContentSizeCategory = YES;
        tL.textColor = [opt[@"destructive"] boolValue] ? [UIColor systemRedColor] : CBNInk();
        tL.numberOfLines = 0;
        [tL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UIStackView *titleRow = [[UIStackView alloc] initWithArrangedSubviews:@[tL]];
        titleRow.axis = UILayoutConstraintAxisHorizontal;
        titleRow.alignment = UIStackViewAlignmentCenter;
        titleRow.spacing = 6;
        if (tagTxt.length) {
            UIView *tagPill = SA_MakeBadgePill(tagTxt, tagCol, [tagCol colorWithAlphaComponent:0.15], NULL);
            [titleRow addArrangedSubview:tagPill];
        }
        [titleRow addArrangedSubview:[UIView new]];

        UILabel *sL = [[UILabel alloc] init];
        sL.text = optSub;
        sL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightRegular);
        sL.adjustsFontForContentSizeCategory = YES;
        sL.textColor = CBNSub();
        sL.numberOfLines = 0;

        UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[titleRow, sL]];
        textSt.axis = UILayoutConstraintAxisVertical;
        textSt.spacing = 4;
        [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:12.5 weight:UIFontWeightSemibold];
        UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
        arrow.tintColor = [UIColor tertiaryLabelColor];
        arrow.translatesAutoresizingMaskIntoConstraints = NO;
        [arrow.widthAnchor constraintEqualToConstant:10].active = YES;
        [arrow setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [arrow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iconBg, textSt, arrow]];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 12;
        row.layoutMargins = UIEdgeInsetsMake(14, 14, 14, 14);
        row.layoutMarginsRelativeArrangement = YES;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [btn.contentView addSubview:row];
        [card.contentView addSubview:btn];
        [NSLayoutConstraint activateConstraints:@[
            [btn.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
            [btn.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
            [btn.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
            [btn.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor],
            [row.topAnchor constraintEqualToAnchor:btn.contentView.topAnchor],
            [row.bottomAnchor constraintEqualToAnchor:btn.contentView.bottomAnchor],
            [row.leadingAnchor constraintEqualToAnchor:btn.contentView.leadingAnchor],
            [row.trailingAnchor constraintEqualToAnchor:btn.contentView.trailingAnchor],
            [btn.heightAnchor constraintGreaterThanOrEqualToConstant:62]
        ]];
        btn.accessibilityLabel = tagTxt.length
            ? [NSString stringWithFormat:@"%@，%@，%@", optTitle, tagTxt, optSub]
            : [NSString stringWithFormat:@"%@，%@", optTitle, optSub];
        [optList addArrangedSubview:card];
    }
    [stack addArrangedSubview:optList];

    if (_footerText.length) {
        UILabel *foot = [[UILabel alloc] init];
        foot.text = _footerText;
        foot.font = SA_DynamicFont(UIFontTextStyleCaption1, 12.0, UIFontWeightRegular);
        foot.adjustsFontForContentSizeCategory = YES;
        foot.textColor = [UIColor tertiaryLabelColor];
        foot.textAlignment = NSTextAlignmentCenter;
        foot.numberOfLines = 0;
        [stack addArrangedSubview:foot];
    }
}

- (void)onOptionTapped:(UIControl *)sender {
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)_options.count) return;
    NSString *key = _options[idx][@"key"] ?: @"auto";
    void (^cb)(NSString *) = _onSelect;
    SA_HapticSelect();
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) cb(key);
    }];
}

- (void)onCancelSheet {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end

#pragma mark - Tab 2「工具」页（原生 InsetGrouped 分组表 + 真一步 UIMenu + 后台状态同步）

@implementation ToolsViewController {
    StandaloneEngine *_eng;
    dispatch_queue_t _workQueue;
    BOOL _lockBusy;
    BOOL _assetCheckBusy;
    UISwitch *_dirLockSwitch;
    UISwitch *_wifiSwitch;
    UISwitch *_usbSwitch;
    UIActivityIndicatorView *_assetSpinner;
    UIButton *_nrIconBtn;
    NSDictionary *_dirLockState;
    NSDictionary *_backupSummary;
    NSString *_lastAssetCheckSub;
    UIColor *_lastAssetCheckColor;
}

- (BOOL)isOperationBusy {
    return _lockBusy || (_eng && [_eng isOperationBusy]);
}

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        self.navigationItem.title = @"工具";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _eng = [StandaloneEngine sharedEngine];
    _workQueue = dispatch_queue_create("com.cbn5g.tools.work", DISPATCH_QUEUE_SERIAL);
    self.navigationItem.title = @"工具";
    self.view.backgroundColor = CBNBg();
    self.tableView.backgroundColor = CBNBg();
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 60.0;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    if (self.navigationController) {
        self.navigationController.navigationBar.prefersLargeTitles = YES;
        self.navigationController.navigationBar.tintColor = CBNBlue();
    }
    if (!SA_IsLiquidGlassAvailable()) {
        UINavigationBarAppearance *stdNav = [[UINavigationBarAppearance alloc] init];
        [stdNav configureWithDefaultBackground];
        UINavigationBarAppearance *edgeNav = [[UINavigationBarAppearance alloc] init];
        [edgeNav configureWithTransparentBackground];
        self.navigationItem.standardAppearance = stdNav;
        self.navigationItem.compactAppearance = stdNav;
        self.navigationItem.scrollEdgeAppearance = edgeNav;
    }

    [self.tableView registerClass:[SA_SettingsRowCell class] forCellReuseIdentifier:@"ToolsRow"];

    _dirLockSwitch = [[UISwitch alloc] init];
    _dirLockSwitch.onTintColor = CBNGreen();
    _dirLockSwitch.accessibilityLabel = @"目录防回写锁";
    [_dirLockSwitch addTarget:self action:@selector(onToggleDirLock:) forControlEvents:UIControlEventValueChanged];

    _wifiSwitch = [[UISwitch alloc] init];
    _wifiSwitch.onTintColor = CBNBlue();
    _wifiSwitch.accessibilityLabel = @"连 Wi-Fi 保持 5G SA";
    [_wifiSwitch addTarget:self action:@selector(onToggleWiFiSASetting:) forControlEvents:UIControlEventValueChanged];

    _usbSwitch = [[UISwitch alloc] init];
    _usbSwitch.onTintColor = [UIColor systemOrangeColor];
    _usbSwitch.accessibilityLabel = @"USB 调试通道";
    [_usbSwitch addTarget:self action:@selector(onToggleUsbSetting:) forControlEvents:UIControlEventValueChanged];

    _assetSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _assetSpinner.hidesWhenStopped = YES;

    _nrIconBtn = [self makeNRIconMenuButton];

    _lastAssetCheckSub = @"35 份素材 / 41 项校验 · 点即检测";
    _lastAssetCheckColor = CBNSub();
    [self syncAllStateAsync];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self syncAllStateAsync];
}

- (UIButton *)makeNRIconMenuButton {
    UIButtonConfiguration *popCfg = [UIButtonConfiguration tintedButtonConfiguration];
    popCfg.title = [self currentNRIconLabel];
    popCfg.baseForegroundColor = CBNBlue();
    popCfg.baseBackgroundColor = CBNBlue();
    popCfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    popCfg.image = [UIImage systemImageNamed:@"chevron.up.chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10.0 weight:UIFontWeightSemibold]];
    popCfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    popCfg.imagePadding = 4.0;
    popCfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 11, 6, 9);
    UIFont *pf = SA_DynamicFont(UIFontTextStyleFootnote, 13.5, UIFontWeightSemibold);
    popCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = pf;
        return out;
    };
    UIButton *btn = [UIButton buttonWithConfiguration:popCfg primaryAction:nil];
    btn.titleLabel.adjustsFontForContentSizeCategory = YES;
    btn.showsMenuAsPrimaryAction = YES;
    btn.menu = [self buildNRIconMenu];
    CGSize fit = [btn sizeThatFits:CGSizeMake(220.0, 44.0)];
    btn.frame = CGRectMake(0, 0, ceil(fit.width), MAX(34.0, ceil(fit.height)));
    return btn;
}

- (void)refreshNRIconButtonAppearance {
    if (!_nrIconBtn) return;
    UIButtonConfiguration *cfg = _nrIconBtn.configuration;
    cfg.title = [self currentNRIconLabel];
    _nrIconBtn.configuration = cfg;
    _nrIconBtn.menu = [self buildNRIconMenu];
    _nrIconBtn.accessibilityLabel = [NSString stringWithFormat:@"5G 状态栏图标，当前 %@", [self currentNRIconLabel]];
    CGSize fit = [_nrIconBtn sizeThatFits:CGSizeMake(220.0, 44.0)];
    _nrIconBtn.frame = CGRectMake(0, 0, ceil(fit.width), MAX(34.0, ceil(fit.height)));
}

- (void)syncAllStateAsync {
    [_wifiSwitch setOn:[NSUserDefaults.standardUserDefaults boolForKey:@"sa_on_wifi_enabled"] animated:NO];
    [_usbSwitch setOn:[NSUserDefaults.standardUserDefaults boolForKey:@"usb_automation_enabled"] animated:NO];
    [self refreshNRIconButtonAppearance];

    __weak typeof(self) ws = self;
    dispatch_async(_workQueue, ^{
        ToolsViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *bak = [sBg->_eng backupCardSummary];
        NSDictionary *lck = [sBg->_eng directoryLockStatus];
        dispatch_async(dispatch_get_main_queue(), ^{
            ToolsViewController *s = ws;
            if (!s) return;
            s->_backupSummary = bak;
            s->_dirLockState = lck;
            [s applySyncedControls];
            [s.tableView reloadData];
        });
    });
}

- (void)applySyncedControls {
    BOOL anyLocked = [_dirLockState[@"anyLocked"] boolValue];
    [_dirLockSwitch setOn:anyLocked animated:NO];
    _dirLockSwitch.enabled = !_lockBusy;
    [_wifiSwitch setOn:[NSUserDefaults.standardUserDefaults boolForKey:@"sa_on_wifi_enabled"] animated:NO];
    [_usbSwitch setOn:[NSUserDefaults.standardUserDefaults boolForKey:@"usb_automation_enabled"] animated:NO];
    [self refreshNRIconButtonAppearance];
    if (_assetCheckBusy) [_assetSpinner startAnimating];
    else [_assetSpinner stopAnimating];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 5; }

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"排查与诊断";
        case 1: return @"备份与恢复";
        case 2: return @"保护与日常开关";
        case 3: return @"开发者调试";
        default: return @"关于与支持";
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 2) return @"换卡（含 eSIM）或进卡贴菜单前关闭「目录防回写锁」即可，不会删除已写配置；图标与 Wi-Fi SA 偏好需重新写入后生效。";
    if (section == 3) return @"仅连接电脑通过 Documents/task.json 自动化排障时临时开启，用完请关闭。";
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 3;
        case 1: return 1;
        case 2: return 3;
        case 3: return 1;
        default: return 2;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    SA_SettingsRowCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ToolsRow" forIndexPath:indexPath];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            [cell configureIcon:@"book.closed.fill" color:[UIColor systemIndigoColor]
                          title:@"问题指南" titleColor:nil
                       subtitle:@"常见故障排查 · 机型说明 · 搜索" subtitleColor:nil
                      badgeText:nil badgeColor:nil];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else if (indexPath.row == 1) {
            [cell configureIcon:@"doc.text.magnifyingglass" color:[UIColor systemPurpleColor]
                          title:@"运行日志与报告" titleColor:nil
                       subtitle:@"摘要 / 报告 / 执行 / 启动 / 异常" subtitleColor:nil
                      badgeText:nil badgeColor:nil];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            [cell configureIcon:@"checkmark.shield.fill" color:CBNGreen()
                          title:@"素材完整性自检" titleColor:nil
                       subtitle:_lastAssetCheckSub subtitleColor:_lastAssetCheckColor
                      badgeText:nil badgeColor:nil];
            if (_assetCheckBusy) {
                cell.accessoryView = _assetSpinner;
            } else {
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
        }
        return cell;
    }

    if (indexPath.section == 1) {
        NSUInteger totalCnt = [_backupSummary[@"total"] unsignedIntegerValue];
        NSUInteger manualCnt = [_backupSummary[@"manual"] unsignedIntegerValue];
        NSString *latestAt = [_backupSummary[@"latestAt"] isKindOfClass:[NSString class]] ? _backupSummary[@"latestAt"] : @"";
        NSString *bakSub = (totalCnt == 0)
            ? @"支持直存文件与官方纯净底稿兜底"
            : (latestAt.length
                ? [NSString stringWithFormat:@"手动 %lu · 最近 %@", (unsigned long)manualCnt, latestAt]
                : [NSString stringWithFormat:@"手动 %lu 份 · 支持校验与导出", (unsigned long)manualCnt]);
        NSString *badge = (totalCnt > 0) ? [NSString stringWithFormat:@"%lu 份", (unsigned long)totalCnt] : nil;
        [cell configureIcon:@"clock.arrow.circlepath" color:CBNBlue()
                      title:@"安全备份与恢复" titleColor:nil
                   subtitle:bakSub subtitleColor:nil
                  badgeText:badge badgeColor:CBNBlue()];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            BOOL readable = [_dirLockState[@"readable"] boolValue];
            BOOL allLocked = [_dirLockState[@"allLocked"] boolValue];
            BOOL anyLocked = [_dirLockState[@"anyLocked"] boolValue];
            NSInteger lc = [_dirLockState[@"lockedCount"] integerValue];
            NSInteger tot = [_dirLockState[@"total"] integerValue];
            NSString *lockSub = !readable
                ? @"待授权读取 · 换卡/改卡贴前关闭"
                : (allLocked
                    ? [NSString stringWithFormat:@"%ld/%ld 已锁定 · 换卡/改卡贴前关闭", (long)lc, (long)tot]
                    : (anyLocked
                        ? [NSString stringWithFormat:@"%ld/%ld 部分已锁 · 关闭可全部解锁", (long)lc, (long)tot]
                        : @"已解锁 · 可安全换卡或进卡贴菜单"));
            UIColor *subCol = (readable && anyLocked && !allLocked) ? [UIColor systemOrangeColor] : CBNSub();
            [cell configureIcon:@"lock.shield.fill" color:CBNGreen()
                          title:@"目录防回写锁" titleColor:nil
                       subtitle:lockSub subtitleColor:subCol
                      badgeText:nil badgeColor:nil];
            cell.accessoryView = _dirLockSwitch;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else if (indexPath.row == 1) {
            [cell configureIcon:@"wifi" color:CBNBlue()
                          title:@"连 Wi-Fi 保持 5G SA" titleColor:nil
                       subtitle:@"实验 · 重新写入后生效" subtitleColor:nil
                      badgeText:nil badgeColor:nil];
            cell.accessoryView = _wifiSwitch;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else {
            [cell configureIcon:@"antenna.radiowaves.left.and.right" color:[UIColor systemIndigoColor]
                          title:@"5G 状态栏图标" titleColor:nil
                       subtitle:@"全局偏好 · 点击右侧一步切换" subtitleColor:nil
                      badgeText:nil badgeColor:nil];
            CGSize fit = [_nrIconBtn sizeThatFits:CGSizeMake(220.0, 44.0)];
            _nrIconBtn.frame = CGRectMake(0, 0, ceil(fit.width), MAX(34.0, ceil(fit.height)));
            cell.accessoryView = _nrIconBtn;
        }
        return cell;
    }

    if (indexPath.section == 3) {
        [cell configureIcon:@"terminal.fill" color:[UIColor systemOrangeColor]
                      title:@"USB 调试通道（task.json）" titleColor:nil
                   subtitle:@"默认关闭 · 仅排障临时开启" subtitleColor:nil
                  badgeText:nil badgeColor:nil];
        cell.accessoryView = _usbSwitch;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    if (indexPath.row == 0) {
        [cell configureIcon:@"cup.and.saucer.fill" color:[UIColor systemOrangeColor]
                      title:@"赞赏支持" titleColor:nil
                   subtitle:@"自愿请作者喝奶茶 · 支付宝 / 微信" subtitleColor:nil
                  badgeText:nil badgeColor:nil];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        NSString *verSub = [NSString stringWithFormat:@"v%@ (build %@) · GPL-3.0 · biglod",
                            [StandaloneEngine appVersionShort], [StandaloneEngine appBuildString]];
        [cell configureIcon:@"info.circle.fill" color:CBNBlue()
                      title:@"开源协议与版权声明" titleColor:nil
                   subtitle:verSub subtitleColor:nil
                  badgeText:nil badgeColor:nil];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (indexPath.row == 0) [self openGuideTopic:nil];
        else if (indexPath.row == 1) [self openLogs];
        else [self onRunVerifyAssets];
    } else if (indexPath.section == 1) {
        [self onTapBackups];
    } else if (indexPath.section == 2 && indexPath.row == 2) {
        [self presentNRIconPickerFromView:_nrIconBtn ?: self.view];
    } else if (indexPath.section == 4) {
        if (indexPath.row == 0) [DonateViewController presentSheetFromViewController:self];
        else [self.navigationController pushViewController:[ToolsViewController makeLicenseViewController] animated:YES];
    }
}

- (void)openGuideTopic:(nullable NSString *)topicId {
    if (self.navigationController) {
        [self.navigationController popToRootViewControllerAnimated:NO];
        [self.navigationController pushViewController:[[GuideViewController alloc] initWithInitialTopicId:topicId] animated:YES];
    }
}

- (void)openLogs {
    if (self.navigationController) {
        [self.navigationController popToRootViewControllerAnimated:NO];
        [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
    }
}

- (void)onTapBackups {
    BackupManagerViewController *vc = [[BackupManagerViewController alloc] init];
    __weak typeof(self) ws = self;
    vc.onBackupsChanged = ^{
        ToolsViewController *s = ws;
        if (s) [s syncAllStateAsync];
    };
    [self.navigationController pushViewController:vc animated:YES];
}

+ (UIViewController *)makeLicenseViewController {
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
    return [[TextDetailViewController alloc] initWithTitle:@"开源协议与版权声明" reportText:notice];
}

- (NSString *)currentNRIconPref {
    NSString *curIcon = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"];
    return curIcon.length ? curIcon : @"auto";
}

- (NSString *)currentNRIconLabel {
    NSString *curIcon = [self currentNRIconPref];
    if ([curIcon isEqualToString:@"auto"]) return @"默认";
    if ([curIcon isEqualToString:@"NRPlus"]) return @"5G+";
    if ([curIcon isEqualToString:@"NRUC"]) return @"5G UC";
    if ([curIcon isEqualToString:@"NRUWB"]) return @"5G UW";
    return @"5GA";
}

- (UIMenu *)buildNRIconMenu {
    NSString *curIcon = [self currentNRIconPref];
    NSArray *iconPairs = @[
        @[@"默认（5GA · Singtel 保持 5G+）", @"auto"],
        @[@"5GA（全局 NRCA）", @"NRCA"],
        @[@"5G+（全局 NRPlus）", @"NRPlus"],
        @[@"5G UC（全局 NRUC）", @"NRUC"],
        @[@"5G UW（全局 NRUWB）", @"NRUWB"]
    ];
    __weak typeof(self) ws = self;
    NSMutableArray<UIAction *> *actions = [NSMutableArray array];
    for (NSArray *pair in iconPairs) {
        NSString *ititle = pair[0], *ival = pair[1];
        UIAction *act = [UIAction actionWithTitle:ititle image:nil identifier:nil handler:^(__kindof UIAction * _) {
            [ws applyNRIconPref:ival];
        }];
        act.state = [curIcon isEqualToString:ival] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [actions addObject:act];
    }
    return [UIMenu menuWithTitle:@"5G 状态栏图标（全局）" children:actions];
}

- (void)applyNRIconPref:(NSString *)ival {
    if (!ival.length || [ival isEqualToString:@"auto"]) {
        [NSUserDefaults.standardUserDefaults setObject:@"auto" forKey:@"nr_icon_pref"];
    } else {
        [NSUserDefaults.standardUserDefaults setObject:ival forKey:@"nr_icon_pref"];
    }
    [NSUserDefaults.standardUserDefaults synchronize];
    SA_HapticSelect();
    [self refreshNRIconButtonAppearance];
    [self.tableView reloadData];
    if (self.onOptionsChanged) self.onOptionsChanged();
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    SA_PresentSafely(self, a);
}

- (void)onRunVerifyAssets {
    if (_assetCheckBusy) return;
    _assetCheckBusy = YES;
    _lastAssetCheckSub = @"正在校验 35 份素材 / 41 项哈希…";
    _lastAssetCheckColor = CBNBlue();
    [_assetSpinner startAnimating];
    [self.tableView reloadData];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        ToolsViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *res = [sBg->_eng verifyBundledAssets];
        dispatch_async(dispatch_get_main_queue(), ^{
            ToolsViewController *s = ws;
            if (!s) return;
            s->_assetCheckBusy = NO;
            [s->_assetSpinner stopAnimating];
            BOOL ok = [res[@"ok"] boolValue];
            s->_lastAssetCheckSub = ok ? @"上次通过 · 35 份素材 / 41 项校验完整" : @"检测到异常 · 点此重新校验";
            s->_lastAssetCheckColor = ok ? CBNGreen() : [UIColor systemRedColor];
            [s.tableView reloadData];
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            [s showAlert:(ok ? @"内置素材完整（35 份 / 41 项）" : @"检测到素材异常")
                     msg:(res[@"summary"] ?: @"无结果")];
        });
    });
}

- (void)presentNRIconPickerFromView:(UIView *)anchor {
    NSString *curIcon = [self currentNRIconPref];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"5G 状态栏图标（全局）"
                                                                  message:@"同时作用于两张卡；重新点「开启 5G/5GA」并关机重启后生效。"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *iconPairs = @[
        @[@"默认（5GA · Singtel 保持 5G+）", @"auto"],
        @[@"5GA（全局 NRCA）", @"NRCA"],
        @[@"5G+（全局 NRPlus）", @"NRPlus"],
        @[@"5G UC（全局 NRUC）", @"NRUC"],
        @[@"5G UW（全局 NRUWB）", @"NRUWB"]
    ];
    __weak typeof(self) ws = self;
    for (NSArray *pair in iconPairs) {
        NSString *ititle = pair[0], *ival = pair[1];
        NSString *label = [curIcon isEqualToString:ival] ? [NSString stringWithFormat:@"✓ %@", ititle] : ititle;
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws applyNRIconPref:ival];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = anchor ?: self.view;
    sheet.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    SA_PresentSafely(self, sheet);
}

- (void)onToggleDirLock:(UISwitch *)sender {
    BOOL targetLocked = sender.isOn;
    if (_lockBusy || [_eng isOperationBusy] || (self.isHomeBusy && self.isHomeBusy())) {
        [sender setOn:!targetLocked animated:YES];
        SA_HapticNotify(UINotificationFeedbackTypeWarning);
        [self showAlert:@"操作进行中" msg:@"当前有写入或恢复任务正在执行，请等待完成后再切换目录锁。"];
        return;
    }
    SA_HapticSelect();
    _lockBusy = YES;
    sender.enabled = NO;
    __weak typeof(self) ws = self;
    dispatch_async(_workQueue, ^{
        ToolsViewController *sBg = ws;
        if (!sBg) return;
        NSError *err = nil;
        BOOL ok = [sBg->_eng setCarrierDirectoriesLocked:targetLocked error:&err];
        NSDictionary *latest = [sBg->_eng directoryLockStatus];
        dispatch_async(dispatch_get_main_queue(), ^{
            ToolsViewController *s = ws;
            if (!s) return;
            s->_lockBusy = NO;
            s->_dirLockState = latest;
            [s applySyncedControls];
            [s.tableView reloadData];
            if (!ok) {
                SA_HapticNotify(UINotificationFeedbackTypeError);
                [s showAlert:(targetLocked ? @"锁定失败" : @"解锁失败") msg:(err.localizedDescription ?: @"未取得读写权限")];
            }
        });
    });
}

- (void)onToggleWiFiSASetting:(UISwitch *)sender {
    [NSUserDefaults.standardUserDefaults setBool:sender.isOn forKey:@"sa_on_wifi_enabled"];
    [NSUserDefaults.standardUserDefaults synchronize];
    SA_HapticSelect();
    if (self.onOptionsChanged) self.onOptionsChanged();
}

- (void)onToggleUsbSetting:(UISwitch *)sender {
    if (!sender.isOn) {
        [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"usb_automation_enabled"];
        [NSUserDefaults.standardUserDefaults synchronize];
        [_eng pauseUsbPolling];
        SA_HapticSelect();
        return;
    }
    [sender setOn:NO animated:NO];
    __weak typeof(self) ws = self;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"开启 USB 调试通道？"
                                                              message:@"开启后，任何可访问「文件」或数据线共享目录（Documents）的工具向 task.json 写入指令时，本 App 在前台会自动执行诊断、开启或恢复等操作。\n\n仅建议调试时临时开启，用完请及时关闭。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认开启" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        ToolsViewController *s = ws;
        if (!s) return;
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"usb_automation_enabled"];
        [NSUserDefaults.standardUserDefaults synchronize];
        [s->_usbSwitch setOn:YES animated:YES];
        SA_HapticSelect();
        [s->_eng startUsbPolling];
    }]];
    SA_PresentSafely(self, a);
}

@end

#pragma mark - 文本详情页（纯净阅读表面 + 底部液态玻璃悬浮胶囊操作键）

@implementation TextDetailViewController {
    NSString *_contentText;
    NSString *_actionTitle;
    void (^_actionHandler)(UIViewController *vc);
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
    self.view.backgroundColor = [UIColor systemBackgroundColor];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    if (self.presentingViewController && self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(onCloseModal)];
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShare)];

    UITextView *tv = [[UITextView alloc] init];
    tv.editable = NO;
    tv.alwaysBounceVertical = YES;
    tv.backgroundColor = [UIColor systemBackgroundColor];
    tv.adjustsFontForContentSizeCategory = YES;
    tv.textContainerInset = UIEdgeInsetsMake(18, 20, (_actionTitle.length ? 96 : 32), 20);
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tv];
    [NSLayoutConstraint activateConstraints:@[
        [tv.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [tv.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [tv.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [tv.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    [self setContentScrollView:tv forEdge:NSDirectionalRectEdgeAll];

    if (_actionTitle.length && _actionHandler) {
        // 浮动液态玻璃 / 高对比胶囊按钮，遵循 iOS 26 悬浮控制层设计
        UIButton *actBtn = MKCfgBtn(_actionTitle, @"arrow.right.circle.fill", YES, CBNBlue(), [UIColor whiteColor], 16.0);
        [actBtn.heightAnchor constraintGreaterThanOrEqualToConstant:50].active = YES;
        [actBtn addTarget:self action:@selector(onBottomAction) forControlEvents:UIControlEventTouchUpInside];
        if (!SA_IsLiquidGlassAvailable()) {
            actBtn.layer.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.14].CGColor;
            actBtn.layer.shadowOpacity = 1.0f;
            actBtn.layer.shadowRadius = 12.0;
            actBtn.layer.shadowOffset = CGSizeMake(0, 4);
        }
        [self.view addSubview:actBtn];
        [NSLayoutConstraint activateConstraints:@[
            [actBtn.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
            [actBtn.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
            [actBtn.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12]
        ]];
    }

    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] init];
    UIFont *titleF = SA_DynamicFont(UIFontTextStyleTitle3, 20.0, UIFontWeightBold);
    UIFont *headF  = SA_DynamicFont(UIFontTextStyleHeadline, 16.0, UIFontWeightSemibold);
    UIFont *bodyF  = SA_DynamicFont(UIFontTextStyleBody, 15.0, UIFontWeightRegular);
    for (NSString *line in [_contentText componentsSeparatedByString:@"\n"]) {
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.lineSpacing = 5.5;
        if ([line hasPrefix:@"# "]) {
            ps.paragraphSpacing = 10;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", [line substringFromIndex:2]] attributes:@{NSFontAttributeName: titleF, NSForegroundColorAttributeName: CBNInk(), NSParagraphStyleAttributeName: ps}]];
        } else if ([line hasPrefix:@"## "]) {
            ps.paragraphSpacingBefore = 14;
            ps.paragraphSpacing = 4;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", [line substringFromIndex:3]] attributes:@{NSFontAttributeName: headF, NSForegroundColorAttributeName: CBNBlue(), NSParagraphStyleAttributeName: ps}]];
        } else {
            ps.paragraphSpacing = 4;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", line] attributes:@{NSFontAttributeName: bodyF, NSForegroundColorAttributeName: CBNInk(), NSParagraphStyleAttributeName: ps}]];
        }
    }
    tv.attributedText = attr;
}

- (void)onCloseModal {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)onShare {
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[_contentText] applicationActivities:nil];
    av.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    SA_PresentSafely(self, av);
}

- (void)onBottomAction {
    if (_actionHandler) _actionHandler(self);
}

@end

#pragma mark - 分类问题指南（原生 InsetGrouped + 复用行 + 异步机型信息）

@implementation GuideViewController {
    NSString *_initialTopicId;
    BOOL _didAutoOpen;
    NSArray<NSDictionary *> *_sections;
    NSArray<NSDictionary *> *_filteredSections;
    UISearchController *_searchController;
    NSString *_curModelLine;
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
    self.view.backgroundColor = CBNBg();
    self.tableView.backgroundColor = CBNBg();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 62;
    [self.tableView registerClass:[SA_SettingsRowCell class] forCellReuseIdentifier:@"GuideRow"];

    _searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    _searchController.searchResultsUpdater = self;
    _searchController.obscuresBackgroundDuringPresentation = NO;
    _searchController.searchBar.placeholder = @"搜索症状、机型或操作（如 无服务 / 电话）";
    self.navigationItem.searchController = _searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;

    _curModelLine = @"当前设备：后台读取中…";
    [self rebuildGuideSections];

    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *compat = [[StandaloneEngine sharedEngine] deviceCompatibilityInfo];
        NSString *line = [NSString stringWithFormat:@"当前设备：%@（%@）\n当前模式：%@",
                          compat[@"friendlyName"] ?: compat[@"machine"] ?: @"未知",
                          compat[@"machine"] ?: @"-",
                          compat[@"reason"] ?: @"-"];
        dispatch_async(dispatch_get_main_queue(), ^{
            GuideViewController *s = ws;
            if (!s) return;
            s->_curModelLine = line;
            [s rebuildGuideSections];
            [s updateSearchResultsForSearchController:s->_searchController];
        });
    });
}

- (void)rebuildGuideSections {
    NSString *curModelLine = _curModelLine ?: @"";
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
                    @"body": @"# 刷完没生效 / 掉 4G / 无 5GA\n\n## 1. 必须手动关机再开机\n长按电源键 + 音量键滑动关机，等屏幕全黑约 10 秒再开机。只开关飞行模式不会重读 PRI。\n\n## 2. 检查蜂窝选项\n请从主屏幕手动打开「设置 → 蜂窝网络 → 对应 SIM → 蜂窝数据选项（语音与数据）」，选「启用 5G」或「自动 5G」，等待 1～2 分钟注册网络。\n\n## 3. 分开看「配置状态」与「蜂窝制式」\n主页上方显示的是 iOS 系统实时报告的当前数据线路制式（4G LTE / 5G NSA / 5G NR），不代表物理卡槽序号；即使写入完成或显示 5G NR，是否显示 5GA 仍取决于当地基站是否开通 3CC / 5G-A（如 n41 / n79 多载波聚合）。"
                },
                @{
                    @"id": @"no_service",
                    @"title": @"某张卡突然「无服务」",
                    @"sub": @"开关号码、卡贴重启或恢复本卡",
                    @"icon": @"exclamationmark.triangle.fill",
                    @"color": [UIColor systemOrangeColor],
                    @"actionTitle": @"前往运行日志排查",
                    @"actionKind": @"logs",
                    @"body": @"# 某张卡突然「无服务」\n\n## 排查顺序\n• 第一步：请从主屏幕手动打开「设置 → 蜂窝网络 → 对应号码」，关闭再打开「启用此号码」。\n• 第二步：进入「SIM 卡应用程序（卡贴菜单）」点一次「重启 SIM 卡」，等待 10～20 秒。\n• 第三步：仍无服务，回本 App 主页点对应卡片「恢复」，关机等屏幕全黑约 10 秒再开机，等待 1～2 分钟注册网络。"
                },
                @{
                    @"id": @"no_call",
                    @"title": @"能上网但打不了电话",
                    @"sub": @"VoLTE / VoNR 与 PLMN 归属域",
                    @"icon": @"phone.down.fill",
                    @"color": [UIColor systemRedColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 能上网但打不了电话\n\n## 原因\n上网与通话走不同通道，通话需要注册 IMS 语音网，归属域与号码 PLMN 绑定。\n\n## 解决办法\n• 默认自动适配号码归属域（请先保持「自动」模式重新写入并关机等屏幕全黑约 10 秒再开机）。\n• 仍打不了：点卡片副行右侧「PLMN 自动 ⌄」或右上角「更改」→「PLMN 归属域」，选对应号段（联通 46001/46009，移动 46000/46002/46004/46007/46008，电信 46011/46003/46005），重刷并关机重启测试。\n• 同时确认号码已开通 VoLTE 高清通话业务。"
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
                    @"actionTitle": @"一键运行 35 份素材 / 41 项校验",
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
                    @"body": @"# 卡贴菜单改不动配置\n\n## 原因\n开启 5G/5GA 后会给运营商目录加防回写锁（0555 + uchg），防止系统后台把 5GA 参数覆盖。\n\n## 操作顺序\n需要进卡贴菜单切换运营商或换卡（含 eSIM）时，先切到「工具」页关闭「目录防回写锁」开关（自动解锁为 0755，不会删除已写配置），操作完再重新开启即可；如需彻底回退，再回「5GA」页对那张卡点「恢复」。"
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
                    @"body": [NSString stringWithFormat:@"# 支持机型与推荐模式说明\n\n%@\n\n现已开放全部机型在点「开启 5G/5GA」半屏面板内自选「正常模式」或「兼容模式」，系统只按硬件与基带特征给出推荐与风险提示：\n\n## 1. 推荐正常模式（X80 完整）\n• iPhone 17（18,3）、17 Pro（18,1）、17 Pro Max（18,2）、美版 iPhone 18 Pro Max（19,3，A3473）\n• 写入对应官方 PRI（大陆 6.2.162 / CUniq HK 0.1.161 / Singtel 6.2.161）及各版本官方 Overlay。若某张卡检测到非常规 PRI/板号，会自动改推兼容模式，仍可自选正常模式。\n\n## 2. 推荐兼容模式（老高通 / 非常规 PRI）\n• iPhone 14/14 Plus（14,7/14,8）、14 Pro/PM（15,2/15,3）、15/15 Plus（15,4/15,5）、15 Pro/PM（16,1/16,2）、16/Plus/Pro/PM（17,1..17,4）\n• 兼容模式保留原生 DerPri 与软链，仅开启 5G / SA / VoNR / NRCA；也可自选正常模式（同 v1.4.5）。\n\n## 3. 高危机型（推荐兼容模式，强行正常模式需二次确认）\n• iPhone 16e（17,5 C1）、iPhone Air（18,4 C1X）、iPhone 18 Pro（19,2 C2）、非美版 iPhone 18 Pro Max（19,7 C2）、iPhone 13 及更早与未核验机型。\n• 对非高通基带强行写入 X80 PRI 极可能导致无服务，请务必先留好备份。", curModelLine]
                },
                @{
                    @"id": @"backup",
                    @"title": @"备份失效 / 重装丢失 / 兜底还原",
                    @"sub": @"安全点机制、导出与官方纯净底稿",
                    @"icon": @"clock.arrow.circlepath",
                    @"color": [UIColor systemOrangeColor],
                    @"actionTitle": @"前往安全备份与恢复",
                    @"actionKind": @"backups",
                    @"body": @"# 备份失效 / 重装丢失 / 兜底还原\n\n## 1. 区分「卸载 App」与「删除 App」\niOS 的「卸载 App」会保留文稿与数据；「删除 App」或更换签名工具（Bundle ID 变更）会直接清空 Documents 里的所有本地备份。重要配置请先点选备份 →「导出到文件」，存到 iCloud 云盘或其他独立位置（备份含线路信息，请勿公开分享）。\n\n## 2. 恢复前自动留安全点\n无论主页「恢复」、备份页整包恢复还是兜底还原，都会先自动保存 pre_restore_* 安全点，选错可随时反悔。\n\n## 3. 官方纯净底稿（兜底）\n仅限 X80 完整模式机型：旧基线被废弃版本污染时可用「常规还原」，仍无效再用「强力重置」（有锁卡贴机慎用）。"
                },
                @{
                    @"id": @"logs",
                    @"title": @"怎么导出日志与一屏摘要",
                    @"sub": @"发微信 / 酷安不截断，一键导出完整包",
                    @"icon": @"doc.text.magnifyingglass",
                    @"color": [UIColor systemPurpleColor],
                    @"actionTitle": @"前往运行日志（摘要）",
                    @"actionKind": @"logs",
                    @"body": @"# 怎么导出日志与一屏摘要\n\n## 无需数据线（推荐）\n• 切到「工具」页 →「运行日志与报告」→ 点右上「⋯」菜单选「运行体检」，自动生成 15～22 行「摘要」（含机型、模式、双卡 PRI / SA / VoNR / CarrierDomain、锁状态与素材自检）。\n• 发微信 / 酷安点右上分享按钮选「复制当前内容」即可不截断。\n• 需要完整日志时，点右上分享按钮选「导出完整诊断包（推荐）」。\n\n## 数据线 USB 调试通道（默认关闭）\n可在「工具」页的「开发者调试」中手动开启「USB 调试通道」（开启前需确认）。开启并保持 App 前台亮屏时，可通过「文件」或数据线读取日志及投递 task.json 指令。"
                }
            ]
        }
    ];
    _filteredSections = _sections;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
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

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *q = [searchController.searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!q.length) {
        _filteredSections = _sections;
    } else {
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *sec in _sections) {
            NSMutableArray *matched = [NSMutableArray array];
            for (NSDictionary *item in sec[@"items"]) {
                NSString *hay = [NSString stringWithFormat:@"%@ %@ %@", item[@"title"] ?: @"", item[@"sub"] ?: @"", item[@"body"] ?: @""];
                if ([hay rangeOfString:q options:NSCaseInsensitiveSearch].location != NSNotFound) {
                    [matched addObject:item];
                }
            }
            if (matched.count > 0) {
                [out addObject:@{@"header": sec[@"header"], @"items": matched}];
            }
        }
        _filteredSections = out;
    }
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return MAX((NSInteger)1, (NSInteger)_filteredSections.count);
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (_filteredSections.count == 0) return nil;
    return _filteredSections[section][@"header"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (_filteredSections.count == 0) return 1;
    return [(NSArray *)_filteredSections[section][@"items"] count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (_filteredSections.count == 0) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        UIListContentConfiguration *ecfg = [UIListContentConfiguration cellConfiguration];
        ecfg.text = @"未找到匹配的问题，请换个关键词试试";
        ecfg.textProperties.font = SA_DynamicFont(UIFontTextStyleSubheadline, 14.0, UIFontWeightRegular);
        ecfg.textProperties.color = CBNSub();
        ecfg.textProperties.alignment = UIListContentTextAlignmentCenter;
        empty.contentConfiguration = ecfg;
        empty.selectionStyle = UITableViewCellSelectionStyleNone;
        return empty;
    }

    SA_SettingsRowCell *cell = [tableView dequeueReusableCellWithIdentifier:@"GuideRow" forIndexPath:indexPath];
    NSDictionary *item = _filteredSections[indexPath.section][@"items"][indexPath.row];
    [cell configureIcon:item[@"icon"] color:item[@"color"]
                  title:item[@"title"] titleColor:nil
               subtitle:item[@"sub"] subtitleColor:nil
              badgeText:nil badgeColor:nil];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_filteredSections.count == 0) return;
    [self openTopic:_filteredSections[indexPath.section][@"items"][indexPath.row]];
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
                vc.view.userInteractionEnabled = NO;
                dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                    NSDictionary *res = [[StandaloneEngine sharedEngine] verifyBundledAssets];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        UIViewController *s = wvc;
                        if (!s) return;
                        s.view.userInteractionEnabled = YES;
                        BOOL ok = [res[@"ok"] boolValue];
                        SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
                        UIAlertController *a = [UIAlertController alertControllerWithTitle:(ok ? @"内置素材完整（35 份 / 41 项）" : @"检测到素材异常")
                                                                                  message:(res[@"summary"] ?: @"无结果")
                                                                           preferredStyle:UIAlertControllerStyleAlert];
                        [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
                        SA_PresentSafely(s, a);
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

#pragma mark - 相册保存安全回调代理（避免快速关闭 Sheet 后 UIImageWriteToSavedPhotosAlbum 向已释放 VC 发消息崩溃）

@interface SA_PhotoSaveRelay : NSObject
+ (void)saveImage:(UIImage *)image completion:(void (^)(NSError *_Nullable error))completion;
@end

@implementation SA_PhotoSaveRelay {
    void (^_completion)(NSError *_Nullable error);
}

+ (void)saveImage:(UIImage *)image completion:(void (^)(NSError *_Nullable error))completion {
    if (!image) return;
    SA_PhotoSaveRelay *relay = [[SA_PhotoSaveRelay alloc] init];
    relay->_completion = [completion copy];
    void *ctx = (void *)CFBridgingRetain(relay);
    UIImageWriteToSavedPhotosAlbum(image, relay, @selector(image:didFinishSavingWithError:contextInfo:), ctx);
}

- (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo {
    SA_PhotoSaveRelay *retainedSelf = contextInfo ? (SA_PhotoSaveRelay *)CFBridgingRelease(contextInfo) : self;
    void (^cb)(NSError *_Nullable) = retainedSelf->_completion;
    retainedSelf->_completion = nil;
    if (cb) {
        dispatch_async(dispatch_get_main_queue(), ^{
            cb(error);
        });
    }
}

@end

#pragma mark - 赞赏页（支付宝 / 微信收款码切换）

@implementation DonateViewController {
    UISegmentedControl *_paySeg;
    UIImageView *_qrView;
    UIButton *_saveBtn;
}

+ (void)presentSheetFromViewController:(UIViewController *)vc {
    if (!vc) return;
    DonateViewController *donate = [[DonateViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:donate];
    nav.navigationBar.tintColor = CBNBlue();
    SA_ConfigureSheet(nav, 580.0, YES);
    SA_PresentSafely(vc, nav);
}

- (UIImage *)currentQRImage {
    NSString *res = (_paySeg.selectedSegmentIndex == 1) ? @"donate_wechat" : @"donate_qr";
    NSString *p = [[NSBundle mainBundle] pathForResource:res ofType:@"jpg"];
    return p ? [UIImage imageWithContentsOfFile:p] : nil;
}

- (NSString *)currentSaveTitle:(BOOL)hasImage {
    if (!hasImage) return @"未找到收款码图片";
    return (_paySeg.selectedSegmentIndex == 1) ? @"保存微信收款码到相册" : @"保存支付宝收款码到相册";
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.title = @"赞赏支持";
    self.view.backgroundColor = CBNBg();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    if (self.presentingViewController) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(onCloseSheet)];
    }

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.backgroundColor = [UIColor clearColor];
    scroll.alwaysBounceVertical = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];

    UILabel *tip = MKLabel(@"自愿赞赏，请作者喝杯奶茶（不影响任何功能）", 13.0, UIFontWeightMedium, CBNSub());
    tip.textAlignment = NSTextAlignmentCenter;

    _paySeg = [[UISegmentedControl alloc] initWithItems:@[@"支付宝", @"微信"]];
    _paySeg.selectedSegmentIndex = 0;
    [_paySeg addTarget:self action:@selector(onPayChannelChanged) forControlEvents:UIControlEventValueChanged];
    _paySeg.translatesAutoresizingMaskIntoConstraints = NO;

    UIImage *img = [self currentQRImage];
    // 同心连续圆角：外卡 22 - 内边距 10 = 内框 12；深色模式保持纯白扫码底
    SA_ContentCard *qrCard = [[SA_ContentCard alloc] initWithRadius:22.0 elevated:YES];
    qrCard.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *qrWrap = [[UIView alloc] init];
    qrWrap.backgroundColor = [UIColor whiteColor];
    SA_ApplySquircle(qrWrap, 12.0);
    qrWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [qrCard.contentView addSubview:qrWrap];

    _qrView = [[UIImageView alloc] initWithImage:img];
    _qrView.contentMode = UIViewContentModeScaleAspectFit;
    _qrView.clipsToBounds = YES;
    _qrView.translatesAutoresizingMaskIntoConstraints = NO;
    [qrWrap addSubview:_qrView];

    NSLayoutConstraint *sqH = [qrWrap.heightAnchor constraintEqualToAnchor:qrWrap.widthAnchor];
    sqH.priority = UILayoutPriorityDefaultHigh;
    NSLayoutConstraint *maxH = [qrWrap.heightAnchor constraintLessThanOrEqualToConstant:310.0];
    maxH.priority = UILayoutPriorityRequired;

    [NSLayoutConstraint activateConstraints:@[
        [qrWrap.topAnchor constraintEqualToAnchor:qrCard.contentView.topAnchor constant:10],
        [qrWrap.bottomAnchor constraintEqualToAnchor:qrCard.contentView.bottomAnchor constant:-10],
        [qrWrap.leadingAnchor constraintEqualToAnchor:qrCard.contentView.leadingAnchor constant:10],
        [qrWrap.trailingAnchor constraintEqualToAnchor:qrCard.contentView.trailingAnchor constant:-10],
        sqH,
        maxH,
        [_qrView.topAnchor constraintEqualToAnchor:qrWrap.topAnchor constant:10],
        [_qrView.bottomAnchor constraintEqualToAnchor:qrWrap.bottomAnchor constant:-10],
        [_qrView.leadingAnchor constraintEqualToAnchor:qrWrap.leadingAnchor constant:10],
        [_qrView.trailingAnchor constraintEqualToAnchor:qrWrap.trailingAnchor constant:-10]
    ]];

    _saveBtn = MKCfgBtn([self currentSaveTitle:(img != nil)], @"square.and.arrow.down", YES, CBNBlue(), [UIColor whiteColor], 16.0);
    _saveBtn.enabled = (img != nil);
    [_saveBtn.heightAnchor constraintGreaterThanOrEqualToConstant:48].active = YES;
    [_saveBtn addTarget:self action:@selector(onSave:) forControlEvents:UIControlEventTouchUpInside];

    UILabel *hint = MKLabel(@"也可直接截屏保存", 12.0, UIFontWeightRegular, [UIColor tertiaryLabelColor]);
    hint.textAlignment = NSTextAlignmentCenter;

    UIStackView *st = [[UIStackView alloc] initWithArrangedSubviews:@[tip, _paySeg, qrCard, _saveBtn, hint]];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = 12;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [st.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:14],
        [st.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [st.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:20],
        [st.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-20]
    ]];
    [self setContentScrollView:scroll forEdge:NSDirectionalRectEdgeAll];
}

- (void)onCloseSheet {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)onPayChannelChanged {
    SA_HapticSelect();
    UIImage *img = [self currentQRImage];
    [UIView transitionWithView:_qrView duration:0.18 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
        self->_qrView.image = img;
    } completion:nil];
    UIColor *accent = (_paySeg.selectedSegmentIndex == 1) ? [UIColor systemGreenColor] : CBNBlue();
    UIButtonConfiguration *cfg = _saveBtn.configuration;
    cfg.title = [self currentSaveTitle:(img != nil)];
    cfg.baseBackgroundColor = accent;
    _saveBtn.configuration = cfg;
    _saveBtn.enabled = (img != nil);
}

- (void)onSave:(UIButton *)sender {
    UIImage *img = [self currentQRImage];
    if (!img) return;
    _saveBtn.enabled = NO;
    __weak typeof(self) ws = self;
    [SA_PhotoSaveRelay saveImage:img completion:^(NSError * _Nullable error) {
        DonateViewController *s = ws;
        if (!s) return;
        s->_saveBtn.enabled = YES;
        SA_HapticNotify(error ? UINotificationFeedbackTypeError : UINotificationFeedbackTypeSuccess);
        if (!s.view.window) return;
        UIAlertController *a = [UIAlertController alertControllerWithTitle:(error ? @"保存未成功" : @"已保存到相册")
                                                                  message:(error ? error.localizedDescription : @"可在相册中查看收款码。")
                                                           preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
        SA_PresentSafely(s, a);
    }];
}

@end

#pragma mark - 日志页（精简原生顶栏菜单 + 后台尾读与 Latin-1 回退 + 精确自动滚底）

static NSAttributedString *SA_HighlightLogText(NSString *raw) {
    UIFont *font = SA_MonoFont(11.5);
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
        NSData *allData = [NSData dataWithContentsOfFile:path];
        if (!allData.length) return @"";
        NSString *s = [[NSString alloc] initWithData:allData encoding:NSUTF8StringEncoding];
        return s ?: [[NSString alloc] initWithData:allData encoding:NSISOLatin1StringEncoding];
    }
    NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:path];
    if (!fh) return nil;
    [fh seekToFileOffset:(fSize - maxBytes)];
    NSData *tail = [fh readDataToEndOfFile];
    [fh closeFile];
    if (!tail.length) return @"";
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
    UIActivityIndicatorView *_metaSpinner;
    UIBarButtonItem *_shareItem;
    UIBarButtonItem *_moreItem;
    NSTimer *_timer;
    NSArray<NSDictionary *> *_sources;
    dispatch_queue_t _ioQueue;
    NSString *_lastLoadedKey;
    BOOL _busyDiag;
    BOOL _loading;
    BOOL _pendingReload;
    BOOL _pendingForce;
    BOOL _switchedTab;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.title = @"运行日志";
    self.view.backgroundColor = CBNBg();
    _ioQueue = dispatch_queue_create("com.cbn5g.logs.io", DISPATCH_QUEUE_SERIAL);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    // 原生顶栏两颗菜单键（均使用 iOS 14+ 原生 API，兼容 iOS 15–26）：分享/复制一步直达，更多菜单集中体检/自检/刷新
    _shareItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction menu:[self buildShareMenu]];
    _shareItem.accessibilityLabel = @"导出或复制日志";
    _moreItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] style:UIBarButtonItemStylePlain target:nil action:nil];
    _moreItem.menu = [self buildToolsMenu];
    _moreItem.accessibilityLabel = @"体检与日志操作";
    self.navigationItem.rightBarButtonItems = @[_shareItem, _moreItem];

    _sources = @[
        @{@"file": @"diag_summary_latest.txt"},
        @{@"file": @"deep_diag_latest.txt"},
        @{@"file": @"engine_log.txt"},
        @{@"file": @"boot_trace.log"},
        @{@"file": @"exception_last.txt"}
    ];

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"摘要", @"报告", @"执行", @"启动", @"异常"]];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    BOOL hasSummary = docs && [NSFileManager.defaultManager fileExistsAtPath:[docs stringByAppendingPathComponent:@"diag_summary_latest.txt"]];
    _seg.selectedSegmentIndex = hasSummary ? 0 : 2;
    [_seg addTarget:self action:@selector(onSegChanged) forControlEvents:UIControlEventValueChanged];
    _seg.translatesAutoresizingMaskIntoConstraints = NO;

    _metaLabel = MKLabel(@"", 12.0, UIFontWeightMedium, CBNSub());
    _metaLabel.numberOfLines = 1;
    _metaLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [_metaLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_metaLabel setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    _metaSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _metaSpinner.hidesWhenStopped = YES;
    [_metaSpinner setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *metaRow = [[UIStackView alloc] initWithArrangedSubviews:@[_metaLabel, _metaSpinner]];
    metaRow.axis = UILayoutConstraintAxisHorizontal;
    metaRow.alignment = UIStackViewAlignmentCenter;
    metaRow.spacing = 8;
    metaRow.translatesAutoresizingMaskIntoConstraints = NO;

    SA_ContentCard *logCard = [[SA_ContentCard alloc] initWithRadius:16.0 elevated:YES];
    logCard.translatesAutoresizingMaskIntoConstraints = NO;

    _tv = [[UITextView alloc] init];
    _tv.editable = NO;
    _tv.alwaysBounceVertical = YES;
    _tv.backgroundColor = [UIColor clearColor];
    _tv.adjustsFontForContentSizeCategory = YES;
    _tv.textContainerInset = UIEdgeInsetsMake(14, 14, 16, 14);
    _tv.translatesAutoresizingMaskIntoConstraints = NO;
    [logCard.contentView addSubview:_tv];

    [self.view addSubview:_seg];
    [self.view addSubview:metaRow];
    [self.view addSubview:logCard];

    [NSLayoutConstraint activateConstraints:@[
        [_seg.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:10],
        [_seg.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [_seg.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [metaRow.topAnchor constraintEqualToAnchor:_seg.bottomAnchor constant:8],
        [metaRow.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:18],
        [metaRow.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-18],
        [metaRow.heightAnchor constraintGreaterThanOrEqualToConstant:20],

        [logCard.topAnchor constraintEqualToAnchor:metaRow.bottomAnchor constant:8],
        [logCard.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12],
        [logCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [logCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [_tv.topAnchor constraintEqualToAnchor:logCard.contentView.topAnchor],
        [_tv.bottomAnchor constraintEqualToAnchor:logCard.contentView.bottomAnchor],
        [_tv.leadingAnchor constraintEqualToAnchor:logCard.contentView.leadingAnchor],
        [_tv.trailingAnchor constraintEqualToAnchor:logCard.contentView.trailingAnchor]
    ]];
}

- (UIMenu *)buildShareMenu {
    __weak typeof(self) ws = self;
    UIAction *copyAct = [UIAction actionWithTitle:@"复制当前内容"
                                            image:[UIImage systemImageNamed:@"doc.on.doc"]
                                       identifier:nil
                                          handler:^(__kindof UIAction * _) { [ws onCopy]; }];
    UIAction *curFileAct = [UIAction actionWithTitle:@"分享当前页文件"
                                               image:[UIImage systemImageNamed:@"doc.text"]
                                          identifier:nil
                                             handler:^(__kindof UIAction * _) { [ws shareCurrentPageFile]; }];
    UIAction *bundleAct = [UIAction actionWithTitle:@"导出完整诊断包（推荐）"
                                              image:[UIImage systemImageNamed:@"shippingbox"]
                                         identifier:nil
                                            handler:^(__kindof UIAction * _) { [ws exportDiagnosticsBundleAsync]; }];
    return [UIMenu menuWithTitle:@"导出与分享" children:@[bundleAct, curFileAct, copyAct]];
}

- (UIMenu *)buildToolsMenu {
    __weak typeof(self) ws = self;
    UIAction *diagAct = [UIAction actionWithTitle:@"运行体检（生成摘要）"
                                            image:[UIImage systemImageNamed:@"waveform.path.ecg"]
                                       identifier:nil
                                          handler:^(__kindof UIAction * _) { [ws onRunDeepDiag]; }];
    UIAction *chkAct = [UIAction actionWithTitle:@"素材自检（35 份 / 41 项）"
                                           image:[UIImage systemImageNamed:@"checkmark.shield"]
                                      identifier:nil
                                         handler:^(__kindof UIAction * _) { [ws onVerifyAssets]; }];
    UIAction *refAct = [UIAction actionWithTitle:@"立即刷新"
                                           image:[UIImage systemImageNamed:@"arrow.clockwise"]
                                      identifier:nil
                                         handler:^(__kindof UIAction * _) {
        SA_HapticLight();
        [ws reloadCurrentLogForce:YES];
    }];
    return [UIMenu menuWithTitle:@"" children:@[diagAct, chkAct, refAct]];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadCurrentLogForce:YES];
    [_timer invalidate];
    __weak typeof(self) ws = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:2.0 repeats:YES block:^(NSTimer * _) {
        LogsViewController *s = ws;
        if (!s || s->_busyDiag) return;
        [s reloadCurrentLogForce:NO];
    }];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_timer invalidate];
    _timer = nil;
}

- (void)dealloc { [_timer invalidate]; }

- (void)onSegChanged {
    SA_HapticSelect();
    _switchedTab = YES;
    _lastLoadedKey = nil;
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
                ? @"（暂无一屏摘要，点右上「⋯ → 运行体检」即可自动生成，发微信 / 酷安不截断）"
                : @"（暂无内容，执行一次操作或点「⋯ → 运行体检」后这里会有记录）";
        } else if (trunc) {
            raw = [@"（文件较大，仅预览末尾 256 KB；点右上角分享可导出完整文件）\n\n" stringByAppendingString:raw];
        }
        NSAttributedString *attr = SA_HighlightLogText(raw);
        NSString *timeTag = @"";
        if (attrs && attrs.fileModificationDate) {
            NSDateFormatter *mdf = [[NSDateFormatter alloc] init];
            mdf.dateFormat = @"MM-dd HH:mm";
            timeTag = [NSString stringWithFormat:@" · %@", [mdf stringFromDate:attrs.fileModificationDate]];
        }
        NSString *meta = (sz >= 1024)
            ? [NSString stringWithFormat:@"%.1f KB%@ · %@", (double)sz / 1024.0, timeTag, fileName]
            : [NSString stringWithFormat:@"%llu B%@ · %@", sz, timeTag, fileName];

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
                if (!s->_busyDiag) s->_metaLabel.text = meta;
                s->_tv.attributedText = attr;
                [s->_tv layoutIfNeeded];
                if (scrollTop) {
                    [s->_tv setContentOffset:CGPointMake(0, 0) animated:NO];
                } else if (atBottom && s->_tv.contentSize.height > s->_tv.bounds.size.height) {
                    CGFloat bottomY = MAX(0.0, s->_tv.contentSize.height - s->_tv.bounds.size.height + s->_tv.adjustedContentInset.bottom);
                    [s->_tv setContentOffset:CGPointMake(0, bottomY) animated:NO];
                }
            }
            if (runPending) [s reloadCurrentLogForce:pf];
        });
    });
}

- (void)onCopy {
    NSString *txt = _tv.text ?: @"";
    [UIPasteboard generalPasteboard].string = txt;
    SA_HapticNotify(UINotificationFeedbackTypeSuccess);
    BOOL isSum = (_seg.selectedSegmentIndex == 0);
    NSString *tip = isSum
        ? [NSString stringWithFormat:@"已复制一屏摘要（%lu 字），可直接发微信 / 酷安不截断。", (unsigned long)txt.length]
        : [NSString stringWithFormat:@"已复制当前内容（%lu 字）。若发微信/酷安被截断，请切到「摘要」复制或点右上角分享。", (unsigned long)txt.length];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"已复制" message:tip preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    SA_PresentSafely(self, a);
}

- (void)shareCurrentPageFile {
    NSInteger idx = _seg.selectedSegmentIndex;
    if (idx < 0 || idx >= (NSInteger)_sources.count) return;
    NSDictionary *src = _sources[idx];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *path = [docs stringByAppendingPathComponent:src[@"file"]];
    NSArray *items = [NSFileManager.defaultManager fileExistsAtPath:path]
        ? @[[NSURL fileURLWithPath:path]]
        : @[_tv.text ?: @""];
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
    av.popoverPresentationController.barButtonItem = _shareItem;
    SA_PresentSafely(self, av);
}

- (void)exportDiagnosticsBundleAsync {
    if (_busyDiag) return;
    _busyDiag = YES;
    _shareItem.enabled = NO;
    _moreItem.enabled = NO;
    _metaLabel.text = @"正在后台打包完整诊断包…";
    [_metaSpinner startAnimating];
    __weak typeof(self) ws = self;
    dispatch_async(_ioQueue, ^{
        NSString *bundlePath = nil;
        @try { bundlePath = CBNExportDiagnostics(); } @catch (__unused NSException *ex) { bundlePath = nil; }
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_shareItem.enabled = YES;
            s->_moreItem.enabled = YES;
            [s->_metaSpinner stopAnimating];
            [s reloadCurrentLogForce:YES];
            if (!bundlePath.length) {
                SA_HapticNotify(UINotificationFeedbackTypeError);
                UIAlertController *a = [UIAlertController alertControllerWithTitle:@"导出未完成" message:@"未能生成完整诊断包文件，请稍后重试。" preferredStyle:UIAlertControllerStyleAlert];
                [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
                SA_PresentSafely(s, a);
                return;
            }
            UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[[NSURL fileURLWithPath:bundlePath]] applicationActivities:nil];
            av.popoverPresentationController.barButtonItem = s->_shareItem;
            SA_PresentSafely(s, av);
        });
    });
}

- (void)onRunDeepDiag {
    if (_busyDiag) return;
    _busyDiag = YES;
    _moreItem.enabled = NO;
    _shareItem.enabled = NO;
    _metaLabel.text = @"正在后台生成一屏摘要与体检报告…";
    [_metaSpinner startAnimating];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *res = nil;
        NSString *exReason = nil;
        @try {
            res = [[StandaloneEngine sharedEngine] deepDiagnosticSnapshotGrant:YES];
        } @catch (NSException *ex) {
            exReason = ex.reason ?: @"体检过程异常";
        }
        BOOL ok = (exReason == nil) && [res[@"ok"] boolValue];
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_moreItem.enabled = YES;
            s->_shareItem.enabled = YES;
            [s->_metaSpinner stopAnimating];
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            if (ok) {
                s->_switchedTab = YES;
                s->_seg.selectedSegmentIndex = 0;
                s->_lastLoadedKey = nil;
                [s reloadCurrentLogForce:YES];
            } else {
                [s reloadCurrentLogForce:YES];
                UIAlertController *a = [UIAlertController alertControllerWithTitle:@"体检未完成"
                                                                          message:(exReason ?: @"未能生成体检摘要，请重试。")
                                                                   preferredStyle:UIAlertControllerStyleAlert];
                [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
                SA_PresentSafely(s, a);
            }
        });
    });
}

- (void)onVerifyAssets {
    if (_busyDiag) return;
    _busyDiag = YES;
    _moreItem.enabled = NO;
    _shareItem.enabled = NO;
    _metaLabel.text = @"正在自检 35 份素材 / 41 项哈希…";
    [_metaSpinner startAnimating];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *res = [[StandaloneEngine sharedEngine] verifyBundledAssets];
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_moreItem.enabled = YES;
            s->_shareItem.enabled = YES;
            [s->_metaSpinner stopAnimating];
            [s reloadCurrentLogForce:YES];
            BOOL ok = [res[@"ok"] boolValue];
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            UIAlertController *a = [UIAlertController alertControllerWithTitle:(ok ? @"内置素材完整（35 份 / 41 项）" : @"检测到素材异常")
                                                                      message:(res[@"summary"] ?: @"无结果")
                                                               preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
            SA_PresentSafely(s, a);
        });
    });
}

@end

#pragma mark - 备份详情 Sheet（替代 7 行超长 ActionSheet）

@interface SA_BackupDetailSheetController : UITableViewController
- (instancetype)initWithBackup:(NSDictionary *)backup
                    sizeString:(NSString *)sizeString
                      onAction:(void (^)(NSString *actionKey))onAction;
@end

@implementation SA_BackupDetailSheetController {
    NSDictionary *_backup;
    NSString *_sizeString;
    NSArray<NSArray<NSString *> *> *_metaRows;
    BOOL _canDelete;
    void (^_onAction)(NSString *actionKey);
}

- (instancetype)initWithBackup:(NSDictionary *)backup
                    sizeString:(NSString *)sizeString
                      onAction:(void (^)(NSString *actionKey))onAction {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _backup = backup ?: @{};
        _sizeString = sizeString ?: @"-";
        _canDelete = [_backup[@"canDelete"] boolValue];
        _onAction = [onAction copy];
        self.navigationItem.title = _backup[@"title"] ?: _backup[@"id"] ?: @"备份详情";

        NSMutableArray *rows = [NSMutableArray array];
        [rows addObject:@[@"目录名", _backup[@"id"] ?: @"-"]];
        [rows addObject:@[@"创建时间", _backup[@"createdAt"] ?: @"-"]];
        [rows addObject:@[@"占用空间", _sizeString]];
        [rows addObject:@[@"记录内容", [NSString stringWithFormat:@"软链 %@ · Overlay %@ · 素材 %@",
            _backup[@"linkCount"] ?: @0, _backup[@"overlayCount"] ?: @0, _backup[@"extraFileCount"] ?: @0]]];
        NSString *verStr = [_backup[@"appVersion"] isKindOfClass:[NSString class]] ? _backup[@"appVersion"] : @"";
        NSString *hwStr = [_backup[@"hwMachine"] isKindOfClass:[NSString class]] ? _backup[@"hwMachine"] : @"";
        if (verStr.length) [rows addObject:@[@"创建版本", verStr]];
        if (hwStr.length) [rows addObject:@[@"设备机型", hwStr]];
        _metaRows = rows;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    self.tableView.backgroundColor = CBNBg();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(onCloseDetailSheet)];
}

- (void)onCloseDetailSheet {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return _canDelete ? 3 : 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"备份信息";
    if (section == 1) return @"操作";
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0 && [_backup[@"isDirtyBaseline"] boolValue]) {
        return @"此原始基线创建时检测到目录锁或自建目录特征，可能已被旧版改动，请优先考虑「官方纯净底稿（兜底）」。";
    }
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return (NSInteger)_metaRows.count;
    if (section == 1) return 3;
    return 1;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"MetaVal"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"MetaVal"];
        NSArray<NSString *> *pair = _metaRows[indexPath.row];
        UIListContentConfiguration *cfg = [UIListContentConfiguration valueCellConfiguration];
        cfg.text = pair[0];
        cfg.secondaryText = pair[1];
        cfg.textProperties.font = SA_DynamicFont(UIFontTextStyleSubheadline, 14.5, UIFontWeightRegular);
        cfg.secondaryTextProperties.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.5, UIFontWeightRegular);
        cfg.secondaryTextProperties.color = CBNSub();
        cell.contentConfiguration = cfg;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ActRow"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"ActRow"];
    UIListContentConfiguration *cfg = [UIListContentConfiguration cellConfiguration];
    cfg.textProperties.font = SA_DynamicFont(UIFontTextStyleBody, 16.0, UIFontWeightMedium);
    if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cfg.text = @"完整性校验（SHA-256）";
            cfg.image = [UIImage systemImageNamed:@"checkmark.shield"];
            cfg.imageProperties.tintColor = CBNGreen();
            cfg.textProperties.color = CBNInk();
        } else if (indexPath.row == 1) {
            cfg.text = @"从该备份完整恢复";
            cfg.image = [UIImage systemImageNamed:@"arrow.counterclockwise.circle"];
            cfg.imageProperties.tintColor = CBNBlue();
            cfg.textProperties.color = CBNBlue();
        } else {
            cfg.text = @"导出到「文件」";
            cfg.image = [UIImage systemImageNamed:@"square.and.arrow.up"];
            cfg.imageProperties.tintColor = CBNBlue();
            cfg.textProperties.color = CBNInk();
        }
    } else {
        cfg.text = @"删除此备份";
        cfg.image = [UIImage systemImageNamed:@"trash"];
        cfg.imageProperties.tintColor = [UIColor systemRedColor];
        cfg.textProperties.color = [UIColor systemRedColor];
    }
    cell.contentConfiguration = cfg;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) return;
    NSString *key = nil;
    if (indexPath.section == 1) {
        if (indexPath.row == 0) key = @"verify";
        else if (indexPath.row == 1) key = @"restore";
        else key = @"export";
    } else {
        key = @"delete";
    }
    void (^cb)(NSString *) = _onAction;
    SA_HapticSelect();
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb && key) cb(key);
    }];
}

@end

#pragma mark - 官方纯净底稿兜底选择 Sheet（单页选方式 + 选目标，消灭三层嵌套弹窗）

@interface SA_OfficialFallbackSheetController : UITableViewController
- (instancetype)initWithDetectedSlots:(NSArray<NSDictionary *> *)slotItems
                             onSelect:(void (^)(NSString *carrierType, NSString *_Nullable slot, NSString *title, BOOL deepReset))onSelect;
@end

@implementation SA_OfficialFallbackSheetController {
    NSArray<NSDictionary *> *_slotItems;
    NSArray<NSArray<NSString *> *> *_manualItems;
    BOOL _deepReset;
    void (^_onSelect)(NSString *carrierType, NSString *_Nullable slot, NSString *title, BOOL deepReset);
}

- (instancetype)initWithDetectedSlots:(NSArray<NSDictionary *> *)slotItems
                             onSelect:(void (^)(NSString *carrierType, NSString *_Nullable slot, NSString *title, BOOL deepReset))onSelect {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _slotItems = slotItems ?: @[];
        _deepReset = NO;
        _onSelect = [onSelect copy];
        _manualItems = @[
            @[@"中国移动（全部匹配）", @"cmcc"],
            @[@"中国联通（全部匹配）", @"unicom"],
            @[@"CUniq HK（全部匹配）", @"cuniq"],
            @[@"Singtel 新加坡（全部匹配）", @"singtel"],
            @[@"中国电信（全部匹配）", @"telecom"],
            @[@"中国广电（全部匹配）", @"cbn"]
        ];
        self.navigationItem.title = @"官方纯净底稿（兜底）";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    self.tableView.backgroundColor = CBNBg();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(onCloseFallbackSheet)];
}

- (void)onCloseFallbackSheet {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (_slotItems.count > 0) ? 3 : 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"第一步：选择还原力度";
    if (_slotItems.count > 0 && section == 1) return @"第二步：按当前卡槽还原";
    return @"按运营商匹配还原";
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"执行前会自动保存 pre_restore_* 安全点；建议先用「常规还原」，仅在重启后仍无效时再用「强力重置」。";
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 2;
    if (_slotItems.count > 0 && section == 1) return (NSInteger)_slotItems.count;
    return (NSInteger)_manualItems.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"FbRow"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"FbRow"];
    UIListContentConfiguration *cfg = [UIListContentConfiguration subtitleCellConfiguration];
    cfg.textProperties.font = SA_DynamicFont(UIFontTextStyleBody, 15.5, UIFontWeightMedium);
    cfg.secondaryTextProperties.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
    cfg.secondaryTextProperties.color = CBNSub();
    cfg.secondaryTextProperties.numberOfLines = 2;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cfg.text = @"常规还原（推荐）";
            cfg.secondaryText = @"写回官方原生参数、归位自建软链并解锁目录，保留卡贴其它软链。";
            cfg.image = [UIImage systemImageNamed:@"arrow.triangle.2.circlepath"];
            cfg.imageProperties.tintColor = CBNBlue();
            cell.accessoryType = (!_deepReset) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        } else {
            cfg.text = @"强力重置（有锁卡贴机慎用）";
            cfg.secondaryText = @"在常规还原基础上，清除本运营商自建 PRI 目录与失效/自建软链。";
            cfg.image = [UIImage systemImageNamed:@"exclamationmark.arrow.triangle.2.circlepath"];
            cfg.imageProperties.tintColor = [UIColor systemOrangeColor];
            cell.accessoryType = _deepReset ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        }
        cell.contentConfiguration = cfg;
        return cell;
    }

    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    if (_slotItems.count > 0 && indexPath.section == 1) {
        NSDictionary *it = _slotItems[indexPath.row];
        cfg.text = it[@"title"] ?: @"";
        cfg.secondaryText = _deepReset ? @"将执行强力重置（先存安全点）" : @"将执行常规还原（先存安全点）";
        cfg.image = [UIImage systemImageNamed:@"simcard.fill"];
        cfg.imageProperties.tintColor = CBNBlue();
    } else {
        NSArray<NSString *> *pair = _manualItems[indexPath.row];
        cfg.text = pair[0];
        cfg.secondaryText = @"仅还原该运营商匹配项，绝不跨网影响另一张卡";
        cfg.image = [UIImage systemImageNamed:@"antenna.radiowaves.left.and.right"];
        cfg.imageProperties.tintColor = CBNSub();
    }
    cell.contentConfiguration = cfg;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        BOOL newDeep = (indexPath.row == 1);
        if (_deepReset != newDeep) {
            _deepReset = newDeep;
            SA_HapticSelect();
            [tableView reloadData];
        }
        return;
    }
    NSString *cType = nil;
    NSString *slot = nil;
    NSString *title = nil;
    if (_slotItems.count > 0 && indexPath.section == 1) {
        NSDictionary *it = _slotItems[indexPath.row];
        cType = it[@"type"];
        slot = it[@"slot"];
        title = it[@"title"];
    } else {
        NSArray<NSString *> *pair = _manualItems[indexPath.row];
        title = pair[0];
        cType = pair[1];
    }
    BOOL deep = _deepReset;
    void (^cb)(NSString *, NSString *_Nullable, NSString *, BOOL) = _onSelect;
    SA_HapticSelect();
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb && cType.length) cb(cType, slot, title ?: @"", deep);
    }];
}

@end

#pragma mark - 安全备份管理页（原生 InsetGrouped + 后台加载 + 详情/兜底 Sheet + 左滑操作）

@interface BackupManagerViewController ()
@property (atomic, assign) BOOL cancelRequested;
@end

@implementation BackupManagerViewController {
    StandaloneEngine *_eng;
    dispatch_queue_t _ioQueue;
    NSUInteger _reloadGen;
    NSArray<NSDictionary *> *_manualBackups;
    NSArray<NSDictionary *> *_autoBackups;
    __weak UIDocumentPickerViewController *_exportPicker;
    NSURL *_exportTempURL;
    BOOL _busy;
    UIActivityIndicatorView *_spinner;
}

- (BOOL)isOperationBusy {
    return _busy;
}

- (void)dealloc {
    if (_exportTempURL) [NSFileManager.defaultManager removeItemAtURL:_exportTempURL error:NULL];
}

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        self.navigationItem.title = @"安全备份与恢复";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    self.tableView.backgroundColor = CBNBg();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    _eng = [StandaloneEngine sharedEngine];
    _ioQueue = dispatch_queue_create("com.cbn5g.backup.io", DISPATCH_QUEUE_SERIAL);
    _manualBackups = @[];
    _autoBackups = @[];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 66;
    [self.tableView registerClass:[SA_SettingsRowCell class] forCellReuseIdentifier:@"BackupQuickRow"];
    [self.tableView registerClass:[SA_BackupRowCell class] forCellReuseIdentifier:@"BackupItemRow"];

    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(onCreateBackupTapped)];
    addBtn.accessibilityLabel = @"新建安全备份";
    self.navigationItem.rightBarButtonItem = addBtn;

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.hidesWhenStopped = YES;
    [self reloadBackups];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadBackups];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    // 保底恢复侧滑返回手势，防止任何路径离栈后导致工具栈侧滑永久失灵
    if (self.isMovingFromParentViewController || !_busy) {
        self.navigationController.interactivePopGestureRecognizer.enabled = YES;
    }
}

- (void)reloadBackups {
    _reloadGen++;
    NSUInteger gen = _reloadGen;
    __weak typeof(self) ws = self;
    dispatch_async(_ioQueue, ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSArray<NSDictionary *> *all = [sBg->_eng listAllBackups] ?: @[];
        NSMutableArray *manual = [NSMutableArray array];
        NSMutableArray *autos = [NSMutableArray array];
        for (NSDictionary *bk in all) {
            if ([bk[@"kind"] isEqualToString:@"manual"]) [manual addObject:bk];
            else [autos addObject:bk];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s || gen != s->_reloadGen) return;
            s->_manualBackups = manual;
            s->_autoBackups = autos;
            [s.tableView reloadData];
            if (s.onBackupsChanged) s.onBackupsChanged();
        });
    });
}

- (void)setBusyState:(BOOL)busy title:(NSString *)title cancellable:(BOOL)cancellable {
    _busy = busy;
    if (!busy) self.cancelRequested = NO;
    self.navigationItem.hidesBackButton = busy;
    self.navigationController.interactivePopGestureRecognizer.enabled = !busy;
    self.tableView.userInteractionEnabled = !busy;
    if (busy) {
        self.navigationItem.title = title ?: @"处理中…";
        [_spinner startAnimating];
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:_spinner];
        if (cancellable) {
            self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"取消" style:UIBarButtonItemStylePlain target:self action:@selector(onCancelBusyTapped)];
        } else {
            UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(onCreateBackupTapped)];
            addBtn.enabled = NO;
            self.navigationItem.rightBarButtonItem = addBtn;
        }
    } else {
        self.navigationItem.title = @"安全备份与恢复";
        [_spinner stopAnimating];
        self.navigationItem.leftBarButtonItem = nil;
        UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(onCreateBackupTapped)];
        addBtn.accessibilityLabel = @"新建安全备份";
        self.navigationItem.rightBarButtonItem = addBtn;
    }
}

- (void)onCancelBusyTapped {
    self.cancelRequested = YES;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    self.navigationItem.title = @"正在取消…";
}

- (void)showSimpleAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    SA_PresentSafely(self, a);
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
                s.navigationItem.title = [NSString stringWithFormat:@"申请权限 (%ld/3)…", (long)attempt];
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
    if (_busy || [_eng isOperationBusy]) return;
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
    SA_PresentSafely(self, a);
}

- (void)runCreateBackupWithNote:(NSString *)note {
    if (_busy || [_eng isOperationBusy]) return;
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
            SA_HapticNotify(created ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            if (created) {
                [s showSimpleAlert:@"安全备份成功"
                               msg:[NSString stringWithFormat:@"备注：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个\n已通过 SHA-256 完整性校验，保存在「文件」App → 我的 iPhone → 运营商5GA助手 → SafeBackups。",
                                    created[@"title"] ?: @"手动备份", created[@"linkCount"] ?: @0, created[@"overlayCount"] ?: @0, created[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : @"备份未完成") msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onImportBackupTapped {
    if (_busy || [_eng isOperationBusy]) return;
    @try {
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.json", @"public.data"] inMode:UIDocumentPickerModeImport];
        picker.delegate = self;
        picker.allowsMultipleSelection = NO;
        SA_PresentSafely(self, picker);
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
    if (_busy || [_eng isOperationBusy]) return;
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
            SA_HapticNotify(imp ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            if (imp) {
                [s showSimpleAlert:@"导入成功"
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
    if (section == 2) return @"左滑备份可快速导出或删除；恢复或兜底前自动保存安全点，删除 App 或换签名工具会清空本地备份。";
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 4;
    if (section == 1) return MAX((NSInteger)1, (NSInteger)_manualBackups.count);
    return MAX((NSInteger)1, (NSInteger)_autoBackups.count);
}

- (NSDictionary *)backupForIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1 && _manualBackups.count > 0 && indexPath.row < (NSInteger)_manualBackups.count) return _manualBackups[indexPath.row];
    if (indexPath.section == 2 && _autoBackups.count > 0 && indexPath.row < (NSInteger)_autoBackups.count) return _autoBackups[indexPath.row];
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        SA_SettingsRowCell *cell = [tableView dequeueReusableCellWithIdentifier:@"BackupQuickRow" forIndexPath:indexPath];
        NSArray *titles = @[@"立即创建安全备份", @"导入外部备份", @"官方纯净底稿（兜底）", @"清理旧自动快照"];
        NSArray *subs = @[
            @"保存双卡软链、Overlay 与六家 PRI（SHA-256）",
            @"导入 .cbnbackup.json 备份包",
            @"常规还原或强力重置（不依赖旧备份）",
            @"保留原始基线、全部手动备份与最近 3 份自动快照"
        ];
        NSArray *syms = @[@"plus", @"square.and.arrow.down", @"arrow.triangle.2.circlepath", @"trash.fill"];
        NSArray *colors = @[CBNBlue(), [UIColor systemIndigoColor], [UIColor systemOrangeColor], [UIColor systemGrayColor]];
        NSArray *titleColors = @[CBNBlue(), CBNInk(), [UIColor systemOrangeColor], CBNInk()];

        [cell configureIcon:syms[indexPath.row] color:colors[indexPath.row]
                      title:titles[indexPath.row] titleColor:titleColors[indexPath.row]
                   subtitle:subs[indexPath.row] subtitleColor:nil
                  badgeText:nil badgeColor:nil];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return cell;
    }

    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        UIListContentConfiguration *ecfg = [UIListContentConfiguration cellConfiguration];
        ecfg.text = (indexPath.section == 1) ? @"暂无手动备份，点右上角「+」创建" : @"暂无自动快照或原始基线";
        ecfg.textProperties.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.5, UIFontWeightRegular);
        ecfg.textProperties.color = CBNSub();
        ecfg.textProperties.alignment = UIListContentTextAlignmentCenter;
        empty.contentConfiguration = ecfg;
        empty.selectionStyle = UITableViewCellSelectionStyleNone;
        return empty;
    }

    SA_BackupRowCell *cell = [tableView dequeueReusableCellWithIdentifier:@"BackupItemRow" forIndexPath:indexPath];
    NSString *szStr = [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]];
    [cell configureWithBackup:bk sizeString:szStr];
    return cell;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (_busy || indexPath.section == 0) return nil;
    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) return nil;
    NSString *path = bk[@"path"];
    NSString *title = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    __weak typeof(self) ws = self;

    NSMutableArray<UIContextualAction *> *actions = [NSMutableArray array];
    if ([bk[@"canDelete"] boolValue]) {
        UIContextualAction *del = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                          title:@"删除"
                                                                        handler:^(UIContextualAction * _, UIView * _v, void (^done)(BOOL)) {
            [ws confirmDeleteBackupAtPath:path title:title];
            done(YES);
        }];
        [actions addObject:del];
    }
    UIContextualAction *exp = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                                      title:@"导出"
                                                                    handler:^(UIContextualAction * _, UIView * _v, void (^done)(BOOL)) {
        [ws runExportBackupAtPath:path];
        done(YES);
    }];
    exp.backgroundColor = CBNBlue();
    [actions addObject:exp];
    return [UISwipeActionsConfiguration configurationWithActions:actions];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_busy || [_eng isOperationBusy]) return;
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
    NSString *szStr = [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]];
    __weak typeof(self) ws = self;
    SA_BackupDetailSheetController *detail = [[SA_BackupDetailSheetController alloc] initWithBackup:bk
                                                                                         sizeString:szStr
                                                                                           onAction:^(NSString *actionKey) {
        BackupManagerViewController *s = ws;
        if (!s || s->_busy) return;
        if ([actionKey isEqualToString:@"verify"]) [s runVerifyBackupAtPath:path title:title];
        else if ([actionKey isEqualToString:@"restore"]) [s confirmRestoreBackupAtPath:path title:title];
        else if ([actionKey isEqualToString:@"export"]) [s runExportBackupAtPath:path];
        else if ([actionKey isEqualToString:@"delete"]) [s confirmDeleteBackupAtPath:path title:title];
    }];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:detail];
    nav.navigationBar.tintColor = CBNBlue();
    SA_ConfigureSheet(nav, 560.0, YES);
    SA_PresentSafely(self, nav);
}

- (void)runVerifyBackupAtPath:(NSString *)path title:(NSString *)title {
    if (_busy) return;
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
    if (_busy || [_eng isOperationBusy]) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"从「%@」完整恢复？", title]
                                                              message:@"恢复前会自动校验 SHA-256，并先保存当前状态为 pre_restore_* 安全点（选错也能随时还原）。\n\n恢复完成后需【手动关机再开机】生效。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runRestoreBackupAtPath:path title:title];
    }]];
    SA_PresentSafely(self, a);
}

- (void)runRestoreBackupAtPath:(NSString *)path title:(NSString *)title {
    if (_busy || [_eng isOperationBusy]) return;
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
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            if (ok) {
                [s showSimpleAlert:@"恢复完成"
                               msg:[NSString stringWithFormat:@"已还原备份「%@」，恢复前状态已自动保存为 pre_restore_* 安全点。\n\n请【手动关机再开机】使配置生效。", title]];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : @"恢复未完成") msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)runExportBackupAtPath:(NSString *)path {
    if (_busy) return;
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
                picker.popoverPresentationController.barButtonItem = s.navigationItem.rightBarButtonItem;
                SA_PresentSafely(s, picker);
            } else {
                [s showSimpleAlert:@"导出未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onOfficialFallbackTapped:(UIView *)anchor {
    (void)anchor;
    if (_busy || [_eng isOperationBusy]) return;
    [self setBusyState:YES title:@"读取机型…" cancellable:NO];
    __weak typeof(self) ws = self;
    dispatch_async(_ioQueue, ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *compat = [sBg->_eng deviceCompatibilityInfo];
        NSMutableArray<NSDictionary *> *slotItems = [NSMutableArray array];
        if ([compat[@"canUseOfficialFallback"] boolValue]) {
            for (NSString *sl in @[@"1", @"2"]) {
                NSString *ct = [sBg->_eng normalizeCarrierType:nil forSlot:sl];
                if (![@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"] containsObject:ct]) continue;
                NSString *cTitle = [sBg->_eng carrierTitleForType:ct];
                [slotItems addObject:@{
                    @"slot": sl,
                    @"type": ct,
                    @"title": [NSString stringWithFormat:@"卡 %@ · %@", sl, cTitle]
                }];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            if (![compat[@"canUseOfficialFallback"] boolValue]) {
                [s showSimpleAlert:@"当前机型不支持官方兜底"
                               msg:[NSString stringWithFormat:@"%@\n\n兜底底稿为 X80 / iPhone 17 / 74.0.2 参数，不适用于非 X80 机型。如需还原请直接点主页「恢复」或从下方备份列表还原最早快照。", compat[@"reason"] ?: @"非 X80 机型"]];
                return;
            }
            SA_OfficialFallbackSheetController *fb = [[SA_OfficialFallbackSheetController alloc] initWithDetectedSlots:slotItems
                                                                                                              onSelect:^(NSString *carrierType, NSString * _Nullable slot, NSString *title, BOOL deepReset) {
                [ws confirmOfficialFallbackForCarrierType:carrierType slot:slot title:title deepReset:deepReset];
            }];
            UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:fb];
            nav.navigationBar.tintColor = CBNBlue();
            SA_ConfigureSheet(nav, 620.0, YES);
            SA_PresentSafely(s, nav);
        });
    });
}

- (void)confirmOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    if (_busy || [_eng isOperationBusy]) return;
    NSString *head = deep ? [NSString stringWithFormat:@"强力重置「%@」？", title] : [NSString stringWithFormat:@"常规还原「%@」？", title];
    NSString *msg = deep
        ? @"执行前会自动保存安全点。将先写回对应官方原生参数（大陆 / CUniq 74.0.2 · Singtel 74.0）、解锁目录，再清除本运营商自建 PRI 目录与失效/自建 prefs 软链（绝不误动另一运营商）。\n\n美版有锁卡贴机慎用（若卡贴失效需进卡贴菜单重刷）。完成后需【手动关机等屏幕全黑约 10 秒再开机】。"
        : @"执行前会自动保存安全点（可随时反悔）。还原后将写回对应官方原生参数（大陆 / CUniq 74.0.2 · Singtel 74.0）、归位本运营商自建目录软链并解锁目录（保留卡贴原有其它软链）。\n\n完成后需【手动关机等屏幕全黑约 10 秒再开机】生效。";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:head message:msg preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:(deep ? @"确认强力重置" : @"确认还原") style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:deep];
    }]];
    SA_PresentSafely(self, a);
}

- (void)runOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    if (_busy || [_eng isOperationBusy]) return;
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
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            if (ok) {
                NSString *okTitle = deep ? @"强力重置完成" : @"官方兜底恢复完成";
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
    if (_busy || [_eng isOperationBusy]) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"清理旧自动快照？"
                                                              message:@"将删除较早的自动快照（install_* / pre_restore_*），始终保留原始基线、全部手动备份和最近 3 份自动快照。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即清理" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        BackupManagerViewController *s0 = ws;
        if (!s0 || s0->_busy || [s0->_eng isOperationBusy]) return;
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
    SA_PresentSafely(self, a);
}

- (void)confirmDeleteBackupAtPath:(NSString *)path title:(NSString *)title {
    if (_busy || [_eng isOperationBusy]) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"删除此备份？"
                                                              message:[NSString stringWithFormat:@"删除「%@」后不可撤销（不影响手机当前已生效的配置）。", title]
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        BackupManagerViewController *s0 = ws;
        if (!s0 || s0->_busy || [s0->_eng isOperationBusy]) return;
        [s0 setBusyState:YES title:@"删除中…" cancellable:NO];
        dispatch_async(s0->_ioQueue, ^{
            BackupManagerViewController *sBg = ws;
            if (!sBg) return;
            NSError *err = nil;
            BOOL ok = [sBg->_eng deleteBackupAtPath:path error:&err];
            dispatch_async(dispatch_get_main_queue(), ^{
                BackupManagerViewController *s = ws;
                if (!s) return;
                [s setBusyState:NO title:nil cancellable:NO];
                [s reloadBackups];
                if (!ok) [s showSimpleAlert:@"删除失败" msg:(err.localizedDescription ?: @"未知错误")];
            });
        });
    }]];
    SA_PresentSafely(self, a);
}

@end
