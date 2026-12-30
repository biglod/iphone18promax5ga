// SPDX-License-Identifier: GPL-3.0-or-later
// macOS Foundation only. Run from repository root with scripts/test_network_status.sh.
#import "../CBN5GTool/CBNProfileCheck.h"
#import "../CBN5GTool/CBNLineStatus.h"

static NSString *const matched = @"当前配置字段匹配";
static NSUInteger extra = 0;

static void check(BOOL ok, NSString *description) {
    if (!ok) [NSException raise:@"Regression" format:@"%@", description];
}

static void edge(BOOL ok, NSString *description) {
    check(ok, description);
    ++extra;
}

static NSString *samplePath(NSString *dir, NSString *key, NSString *version) {
    return [dir stringByAppendingPathComponent:
        [NSString stringWithFormat:@"device+carrier+%@+V64+%@.plist", key, version]];
}

static NSDictionary *sample(NSString *path, NSString *op, NSString *type, NSString *pri, NSDictionary *fields) {
    if (fields) check([fields writeToFile:path atomically:YES], @"无法创建临时样本");
    return CBNProfileCheck(path, op, type, nil, @"x80_full", @[pri], @"6.2.162");
}

static void profiles(NSString *dir, NSMutableArray *rows) {
    for (NSArray *line in @[@[@"cmcc", @"46000", @"CMCC5GA"], @[@"unicom", @"46001", @"Unicom5GA"],
                            @[@"telecom", @"46011", @"Telecom5GA"], @[@"cbn", @"46015", @"CarrierLab"]]) {
        NSString *type = line[0], *code = line[1];
        NSString *asset = [type isEqual:@"cbn"] ? @"cbn_official_base" : [type stringByAppendingString:@"_official_742_clean"];
        NSMutableDictionary *good = [NSMutableDictionary dictionaryWithContentsOfFile:
            [NSString stringWithFormat:@"Resources/%@.plist", asset]];
        check(good.count > 0, asset);
        NSString *pri = [NSString stringWithFormat:@"SAMPLE/%@.bundle/overrides_V53_V54_V57.der.pri", line[2]];
        good[@"DerPriFileName"] = pri;
        good[@"DerPriFileVersion"] = @"6.2.162";
        NSMutableDictionary *plain = good.mutableCopy;
        plain[@"DerPriFileName"] = @"overrides_V53_V54_V57.der.pri";
        plain[@"Show5GStandaloneSwitch"] = @NO;
        plain[@"ShowVoNRSwitch"] = @NO;
        NSString *normal = samplePath(dir, code, @"74.0.2");
        NSString *old = samplePath(dir, code, @"73.0");
        NSString *other = samplePath(dir, code, @"74.0");
        NSString *future = samplePath(dir, code, @"75.0");
        NSString *custom = samplePath(dir, [code stringByAppendingString:@"000_ID-TEST_ID-.bundle"], @"74.0.2");
        void (^run)(NSString *, NSString *, NSDictionary *, NSString *) =
        ^(NSString *path, NSString *op, NSDictionary *fields, NSString *expected) {
            NSDictionary *res = sample(path, op, type, pri, fields);
            check([res[@"summary"] isEqual:expected], [NSString stringWithFormat:@"%@ %@ → %@", type, expected, res]);
            check([res[@"ok"] boolValue] == [expected isEqual:matched], expected);
            check([res[@"ov_version"] isEqual:([path isEqual:future] ? @"75.0" : @"74.0.2")], path);
            check([res[@"pri_version"] isEqual:(!op && fields ? (fields[@"DerPriFileVersion"] ?: @"") : @"")], @"虚构 PRI 版本");
            check([res[@"nrca_on"] boolValue] == (!op && [fields[@"DataIndicatorOverrideForNRMmwave"] isEqual:@"NRCA"]), @"NRCA");
            check(![res[@"report_text"] containsString:@"_ID-"], @"号码进入报告");
            [rows addObject:res];
        };
        run(normal, nil, good, matched);
        run(normal, nil, plain, @"当前未匹配工具配置");
        check([good writeToFile:old atomically:YES], old);
        run(normal, nil, plain, @"当前未匹配工具配置");
        check([NSFileManager.defaultManager removeItemAtPath:normal error:NULL], normal);
        run(normal, nil, nil, @"当前配置不可读");
        check([plain writeToFile:other atomically:YES], other);
        run(normal, other, good, @"两处引用不一致");
        for (NSString *n in @[@"4G", @"5G"]) {
            NSMutableDictionary *m = good.mutableCopy;
            [m removeObjectForKey:[NSString stringWithFormat:@"Show%@Switch", n]];
            run(normal, nil, m, [NSString stringWithFormat:@"缺少 %@ 入口声明", n]);
        }
        NSMutableDictionary *m = good.mutableCopy;
        m[@"DataIndicatorOverrideForNRMmwave"] = @"TEST";
        run(normal, nil, m, @"NRCA 标识字段异常");
        m = good.mutableCopy;
        NSMutableDictionary *ims = [m[@"IMSConfig"] mutableCopy];
        [ims removeObjectForKey:@"Signaling"];
        m[@"IMSConfig"] = ims;
        run(normal, nil, m, @"缺少 IMS Signaling");
        m = good.mutableCopy;
        [m removeObjectForKey:@"DerPriFileVersion"];
        run(normal, nil, m, @"缺少 PRI 版本");
        edge([sample(normal, nil, type, pri, m)[@"uncertain"] boolValue], @"目标 PRI 缺版本必须拦截");
        run(future, nil, good, @"当前版本未验证");
        run(custom, nil, good, matched);

        edge([CBNProfileIdentity(custom)[@"code"] isEqual:code], @"长名归属");
        edge([sample(normal, normal, type, pri, good)[@"ok"] boolValue], @"两处引用同一文件");
        edge(![CBNProfileCheck(normal, nil, type, nil, @"legacy_overlay_only", @[pri], @"6.2.162")[@"ok"] boolValue], @"兼容模式不误认工具 PRI");
        edge([sample(normal, @"", type, pri, good)[@"uncertain"] boolValue], @"第二处不可核对");
        edge(![CBNProfileCheck(normal, nil, type, @"other", @"x80_full", @[pri], @"6.2.162")[@"ok"] boolValue], @"手选冲突");
        edge(![sample(normal, nil, @"unknown", pri, good)[@"ok"] boolValue], @"未知归属");
        edge(![CBNProfileCheck(normal, nil, type, nil, @"blocked", @[pri], @"6.2.162")[@"ok"] boolValue], @"未确认模式");
        edge(CBNVersionWarning(@[normal, custom]) == nil && CBNVersionWarning(@[normal, future]).length > 0, @"同网版本混用");
        for (NSDictionary *change in @[@{@"Show5GSwitch": @1}, @{@"Show4GSwitch": @"YES"},
                @{@"Enable5GAutoByDefault": @NO}, @{@"Show5GStandaloneSwitch": @NO},
                @{@"Enable5GStandaloneByDefault": @NO}, @{@"SupportsVoNR": @NO}, @{@"ShowVoNRSwitch": @NO},
                @{@"apns": @[]}, @{@"apns": @[@{@"configuration": @"invalid"}]}, @{@"IMSConfig": @[]},
                @{@"DerPriFileName": [pri stringByAppendingString:@".bak"]}, @{@"DerPriFileVersion": @"0.0"}]) {
            m = good.mutableCopy;
            [m addEntriesFromDictionary:change];
            edge(![sample(normal, nil, type, pri, m)[@"ok"] boolValue], change.description);
        }
        m = good.mutableCopy;
        [m removeObjectsForKeys:@[@"DerPriFileName", @"DerPriFileVersion"]];
        check([m writeToFile:normal atomically:YES], normal);
        edge([CBNProfileCheck(normal, nil, type, nil, @"legacy_overlay_only", @[pri], @"6.2.162")[@"ok"] boolValue], @"兼容模式不要求 X80 PRI");
    }
    NSString *shortFile = @"Resources/cbn_73_fallback.plist";
    NSDictionary *fallback = [NSDictionary dictionaryWithContentsOfFile:shortFile];
    check(fallback.count > 0, shortFile);
    NSDictionary *result = sample(samplePath(dir, @"46015", @"74.0.2"), nil, @"cbn", fallback[@"DerPriFileName"], fallback);
    edge([result[@"summary"] isEqual:@"缺少 IMS Signaling"], @"精简广电内容不能冒充完整底稿");
    edge([CBNProfileCheck(nil, nil, @"unknown", nil, @"x80_full", @[], @"")[@"no_references"] boolValue], @"未发现引用");
    edge(![CBNProfileCheck(@"", nil, @"unknown", nil, @"x80_full", @[], @"")[@"no_references"] boolValue], @"访问失败不能当成无卡");
    edge(!CBNProfileIdentity(@"device+carrier+46000+V64+74.0.2.plist.bak").count, @"伪后缀");
    edge(!CBNProfileIdentity(@"device+carrier+46000+V64+74x0.plist").count, @"畸形版本");
    edge(CBNVersionWarning(nil).length && CBNVersionWarning(@[]).length, @"无法核对其他版本");
}

static void radio(NSMutableArray *maps) {
    NSDictionary *labels = @{@"A": @"5G NR", @"B": @"4G LTE", @"C": @"5G NSA"};
    for (NSArray *pair in @[@[@"1", @"2"], @[@"0", @"1"], @[@"service-A", @"service-B"], @[@"1", @""], @[@"", @"2"]]) {
        NSMutableDictionary *services = [NSMutableDictionary dictionary];
        if ([pair[0] length]) services[pair[0]] = @"A";
        if ([pair[1] length]) services[pair[1]] = @"B";
        NSString *key = [pair[0] length] ? pair[0] : pair[1];
        NSString *text = CBNLineStatus(services, key, labels);
        NSString *want = services.count == 2 ? @"数据线路 · 5G NR\n其他线路 · 4G LTE"
            : ([pair[0] length] ? @"数据线路 · 5G NR" : @"数据线路 · 4G LTE");
        check([text isEqual:want], text);
        if (services.count == 2) check([CBNLineStatus(services, pair[1], labels) isEqual:@"数据线路 · 4G LTE\n其他线路 · 5G NR"], @"数据卡切换");
        [maps addObject:text];
    }
    edge([CBNLineStatus(@{@"a": @"C"}, @"a", labels) isEqual:@"数据线路 · 5G NSA"], @"NSA");
    edge([CBNLineStatus(@{@"a": @"A"}, nil, labels) hasPrefix:@"数据线路 · 待确认"], @"无数据标识");
    edge([CBNLineStatus(@{@"a": @"B"}, @"b", labels) hasPrefix:@"数据线路 · 待确认"], @"数据标识已变更");
    edge([CBNLineStatus(nil, nil, labels) isEqual:@"系统暂未报告蜂窝制式"], @"空服务");
    edge([CBNLineStatus(@{@"a": @"future"}, @"a", labels) isEqual:@"数据线路 · 其他制式"], @"未知制式");
    edge(CBNPreferenceConflict(@"cmcc", @"cmcc", nil, @"46002").length > 0, @"同网偏好冲突");
    edge(CBNPreferenceConflict(@"cmcc", @"cmcc", nil, @"auto") == nil, @"自动偏好");
    edge(CBNPreferenceConflict(@"cmcc", @"telecom", nil, @"46011") == nil, @"异网");
}

int main(void) {
    @autoreleasepool {
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSFileManager *fm = NSFileManager.defaultManager;
        check([fm createDirectoryAtPath:dir withIntermediateDirectories:NO attributes:nil error:NULL], dir);
        @try {
            NSMutableArray *rows = [NSMutableArray array], *maps = [NSMutableArray array];
            profiles(dir, rows);
            radio(maps);
            check(rows.count == 48 && maps.count == 5, @"样本数");
            fprintf(stderr, "PASS: %lu profiles, %lu service maps, %lu edge cases\n",
                    (unsigned long)rows.count, (unsigned long)maps.count, (unsigned long)extra);
            NSData *result = [NSJSONSerialization dataWithJSONObject:@{@"rows":rows, @"services":maps, @"extra":@(extra)}
                                                             options:NSJSONWritingPrettyPrinted error:NULL];
            fwrite(result.bytes, 1, result.length, stdout);
        } @finally {
            [fm removeItemAtPath:dir error:NULL];
        }
    }
    return 0;
}
