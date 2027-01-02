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

#import <UIKit/UIKit.h>

@class StandaloneEngine;

NS_ASSUME_NONNULL_BEGIN

UIColor *CBNBlue(void);
UIColor *CBNBg(void);
UIColor *CBNCardBg(void);
UIColor *CBNInk(void);
UIColor *CBNSub(void);
UIColor *CBNGreen(void);

BOOL SA_IsLiquidGlassAvailable(void);
BOOL SA_ReduceTransparency(void);
UIVisualEffect *SA_MakeGlassEffect(BOOL interactive);
void SA_ApplySquircle(UIView *v, CGFloat radius);
void SA_ApplyGlassCorners(UIView *v, CGFloat radius, BOOL capsule);

/// 动态字体与等宽字体辅助（自动随系统文字大小缩放）
UIFont *SA_DynamicFont(UIFontTextStyle style, CGFloat baseSize, UIFontWeight weight);
UIFont *SA_MonoFont(CGFloat baseSize);

/// 轻量触觉反馈辅助（预热后触发，避免首次失灵）
void SA_HapticLight(void);
void SA_HapticSelect(void);
void SA_HapticNotify(UINotificationFeedbackType type);

/// 共享视觉令牌构建器
CGFloat SA_HairlineHeight(void);
UIView *SA_MakeHairlineSeparator(CGFloat leadingInset);
/// Apple 设置风格实底连续圆角白图标徽章
UIView *SA_MakeIconBadge(NSString *symName, UIColor *tint, CGFloat size, CGFloat radius);
/// 柔和浅底彩色图标徽章（用于轻量化状态指示）
UIView *SA_MakeSoftIconBadge(NSString *symName, UIColor *tint, CGFloat size, CGFloat radius);
UIView *SA_MakeBadgePill(NSString *text, UIColor *fg, UIColor *bg, UILabel *_Nullable *_Nullable outLabel);

/// 高对比原生内容卡片（连续圆角、浅色微投影、深色细高光边、内层严密裁切）
@interface SA_ContentCard : UIView
@property (nonatomic, strong, readonly) UIView *contentView;
- (instancetype)initWithRadius:(CGFloat)radius;
- (instancetype)initWithRadius:(CGFloat)radius elevated:(BOOL)elevated;
@end

/// 控制层真液态玻璃容器（仅用于浮动控制胶囊；遵循 iOS 26 Liquid Glass HIG，不在内容层滥用）
@interface SA_GlassCard : UIView
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign, readonly) BOOL usesNativeInteractiveGlass;
- (instancetype)initWithRadius:(CGFloat)radius interactive:(BOOL)interactive;
@end

/// 带圆角裁切按压高亮与无障碍语义的原生点击行容器
@interface SA_PressableRow : UIControl
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign) BOOL usesSubtleScale;
@property (nonatomic, assign) CGFloat highlightCornerRadius;
@property (nonatomic, weak, nullable) SA_GlassCard *hostGlassCard;
@end

/// 轻量系统分组底板（零全屏常驻模糊、零无限动画，保持内容层纯净高对比）
@interface SA_AmbientBackdropView : UIView
- (void)startAmbientMotion;
- (void)stopAmbientMotion;
@end

SA_AmbientBackdropView *SA_MakeAmbientBackdropView(void);
SA_AmbientBackdropView *SA_InstallAmbientBackdrop(UIView *hostView);

UILabel *MKLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color);
UIView *MKCard(UIStackView *_Nullable *_Nullable outStack, CGFloat spacing, UIEdgeInsets insets);
UIButton *MKCfgBtn(NSString *title, NSString *_Nullable symName, BOOL filled, UIColor *_Nullable tint, UIColor *fg, CGFloat fontSize);
UIButton *MKSecondaryBtn(NSString *title, NSString *_Nullable symName, CGFloat fontSize);

/// 安全弹窗辅助：避免已有 presentedViewController 时被 UIKit 静默丢弃
void SA_PresentSafely(UIViewController *host, UIViewController *vcToPresent);
/// 配置自适应原生 Sheet（iOS 16–26 运行时探测 customDetent 贴合内容，iOS 15 回退 medium/large）
void SA_ConfigureSheet(UIViewController *vc, CGFloat preferredHeight, BOOL allowLarge);

/// 共享有界权限获取 helper（最多 maxRetries 次、100ms 取消切片）
BOOL SA_EnsureAccessWithCancel(StandaloneEngine *eng,
                               NSInteger maxRetries,
                               double budgetSeconds,
                               BOOL (^_Nullable isCancelled)(void),
                               void (^_Nullable onAttempt)(NSInteger attempt));

NS_ASSUME_NONNULL_END
