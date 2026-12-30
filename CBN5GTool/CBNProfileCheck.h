// SPDX-License-Identifier: GPL-3.0-or-later
// 2026-12-30 · 只读配置诊断。结果不参与生成、选择或修改任何文件。
#import <Foundation/Foundation.h>

// 只提取运营商前缀和版本，不把改卡长名中的号码带入状态或摘要。
static inline NSDictionary *CBNProfileIdentity(NSString *path) {
    NSString *name = path.lastPathComponent;
    if (!name.length) return @{};
    static NSRegularExpression *pattern;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        pattern = [NSRegularExpression regularExpressionWithPattern:
            @"^device[+]carrier[+]([0-9]{5})(?:[0-9]+_ID-[^+/]+_ID-[.]bundle)?(?:[+][^+/]+)?[+]([0-9]+(?:[.][0-9]+)+)[.]plist\\z"
            options:0 error:NULL];
    });
    NSTextCheckingResult *m = [pattern firstMatchInString:name options:0 range:NSMakeRange(0, name.length)];
    if (!m) return @{};
    return @{@"code": [name substringWithRange:[m rangeAtIndex:1]],
             @"version": [name substringWithRange:[m rangeAtIndex:2]]};
}

static inline BOOL CBNTrue(id field) {
    // NSNumber 1 和字符串 "YES" 不是 plist 布尔值。
    return [field isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)field) == CFBooleanGetTypeID()
        && [field boolValue];
}

static inline BOOL CBNHasIMSAccessPoint(id apns) {
    if (![apns isKindOfClass:NSArray.class]) return NO;
    for (id group in apns) {
        if (![group isKindOfClass:NSDictionary.class]) continue;
        id entries = group[@"configuration"] ?: @[group];  // 同时接受平铺和分组的 APN。
        if (![entries isKindOfClass:NSArray.class]) continue;
        for (id entry in entries) {
            if (![entry isKindOfClass:NSDictionary.class]) continue;
            id apn = entry[@"apn"];
            if ([apn isKindOfClass:NSString.class] && [[apn lowercaseString] isEqual:@"ims"]) return YES;
        }
    }
    return NO;
}

// operator 缺失用 nil；存在但无法解析用空串。不同目标即使内容相同也不足以判定当前生效项。
static inline NSDictionary *CBNProfileCheck(NSString *carrierPath, NSString *operatorPath,
                                            NSString *detected, NSString *selected, NSString *mode,
                                            NSArray<NSString *> *expectedNames, NSString *expectedPRI) {
    NSString *version = CBNProfileIdentity(carrierPath)[@"version"] ?: @"";
    BOOL conflict = operatorPath.length && carrierPath.length && ![operatorPath isEqual:carrierPath];
    BOOL legacy = [mode isEqual:@"legacy_overlay_only"];
    BOOL known = detected.length && ![detected isEqual:@"unknown"];
    BOOL wrongCarrier = selected.length && ![selected isEqual:detected];
    BOOL supported = legacy || [mode isEqual:@"x80_full"];
    BOOL versionOK = version.length && (legacy || [version isEqual:@"74.0.2"]);
    NSDictionary *d = (version.length && !conflict) ? [NSDictionary dictionaryWithContentsOfFile:carrierPath] : nil;
    NSString *pri = [d[@"DerPriFileVersion"] isKindOfClass:NSString.class] ? d[@"DerPriFileVersion"] : @"";
    NSString *name = [d[@"DerPriFileName"] isKindOfClass:NSString.class] ? d[@"DerPriFileName"] : @"";
    BOOL named = [expectedNames containsObject:name];
    BOOL nrca = [d[@"DataIndicatorOverrideForNRMmwave"] isEqual:@"NRCA"];
    NSDictionary *ims = [d[@"IMSConfig"] isKindOfClass:NSDictionary.class] ? d[@"IMSConfig"] : nil;
    NSString *issue = nil;
    if (conflict) issue = @"两处引用不一致";
    else if (operatorPath && !operatorPath.length) issue = @"无法核对第二处引用";
    else if (carrierPath.length && !version.length) issue = @"文件名或版本无法识别";
    else if (!d.count) issue = @"当前配置不可读";
    else if (!known) issue = @"无法确认配置运营商";
    else if (wrongCarrier) issue = @"所选运营商与当前引用不符";
    else if (!supported) issue = @"机型模式未确认";
    else if (!versionOK) issue = @"当前版本未验证";
    else if (legacy && named) issue = @"PRI 与兼容模式不符";
    else if (!legacy && !named) issue = @"当前未匹配工具配置";
    else if (!legacy && !pri.length) issue = @"缺少 PRI 版本";
    else if (!legacy && ![pri isEqual:expectedPRI]) issue = @"PRI 版本不符";
    else if (!CBNTrue(d[@"Show4GSwitch"])) issue = @"缺少 4G 入口声明";
    else if (!CBNTrue(d[@"Show5GSwitch"])) issue = @"缺少 5G 入口声明";
    else if (!CBNTrue(d[@"Enable5GAutoByDefault"])) issue = @"自动 5G 默认值需核对";
    else if (!CBNTrue(d[@"Show5GStandaloneSwitch"]) || !CBNTrue(d[@"Enable5GStandaloneByDefault"]))
        issue = @"独立 5G 声明需核对";
    else if (!CBNTrue(d[@"ShowVoNRSwitch"]) || !CBNTrue(d[@"SupportsVoNR"]))
        issue = @"VoNR 声明需核对";
    else if (!nrca) issue = @"NRCA 标识字段异常";
    else {
        for (NSString *key in @[@"Signaling", @"Voice", @"Media", @"SMS", @"ConferenceCalling", @"XCAP"]) {
            if (![ims[key] isKindOfClass:NSDictionary.class] || ![ims[key] count]) {
                issue = [@"缺少 IMS " stringByAppendingString:key];
                break;
            }
        }
        if (!issue && !CBNHasIMSAccessPoint(d[@"apns"])) issue = @"缺少 IMS 接入点";
    }

    // 归属、可读性和版本检查与字段匹配是不同判断；未匹配不等于原生或无信号。
    BOOL uncertain = !d.count || conflict || (operatorPath && !operatorPath.length)
        || !known || wrongCarrier || !supported || !versionOK || (legacy && named)
        || (!legacy && (named || pri.length) && ![pri isEqual:expectedPRI]);
    NSString *summary = issue ?: (legacy ? @"兼容模式字段匹配" : @"当前配置字段匹配");
    NSString *report = [NSString stringWithFormat:@"%@ · %@\n配置版本：%@ · PRI：%@\n检查结果不代表网络注册或 5G-A 聚合。",
                        conflict ? @"unknown" : (detected ?: @"unknown"), summary, version.length ? version : @"未知", pri.length ? pri : @"未读取"];
    return @{@"ok": @((BOOL)!issue), @"uncertain": @(uncertain), @"ov_readable": @((BOOL)(d.count > 0)),
             @"no_references": @((BOOL)(!carrierPath && !operatorPath)),
             @"carrier_type": conflict ? @"unknown" : (detected ?: @"unknown"), @"ov_version": version, @"pri_version": pri,
             @"nrca_on": @(nrca), @"summary": summary, @"report_text": report};
}

// 非当前文件只用于风险拦截，绝不能作为首页状态的证据。
static inline NSString *CBNVersionWarning(NSArray<NSString *> *names) {
    if (!names.count) return @"无法核对其他配置版本。";
    for (NSString *name in names) {
        NSString *version = CBNProfileIdentity(name)[@"version"];
        if (![version isEqual:@"74.0.2"]) return @"存在其他版本或无法识别的配置，不能确认与当前底稿一致。";
    }
    return nil;
}
