// SPDX-License-Identifier: GPL-3.0-or-later
// 2026-12-30 · 数据服务标识是字典键，不是卡槽序号。
#import <Foundation/Foundation.h>

static inline NSString *CBNLineStatus(NSDictionary<NSString *, NSString *> *services,
                                       NSString *dataID, NSDictionary<NSString *, NSString *> *labels) {
    if (!services.count) return @"系统暂未报告蜂窝制式";
    NSString *active = dataID.length ? services[dataID] : nil;
    NSMutableArray *rest = [NSMutableArray array];
    for (NSString *key in services) {
        if ([key isEqual:dataID]) continue;
        [rest addObject:labels[services[key]] ?: @"其他制式"];
    }
    NSString *data = active ? (labels[active] ?: @"其他制式") : @"待确认";
    NSString *headline = [@"数据线路 · " stringByAppendingString:data];
    if (!rest.count) return headline;
    // 排序的是展示文字，不是服务 ID；未知时不把可见服务自动当作数据线路。
    [rest sortUsingSelector:@selector(compare:)];
    return [NSString stringWithFormat:@"%@\n%@ · %@", headline, active ? @"其他线路" : @"已报告",
            [rest componentsJoinedByString:@"、"]];
}

static inline NSString *CBNPreferenceConflict(NSString *carrier, NSString *otherCarrier,
                                              NSString *pref, NSString *otherPref) {
    if ([carrier isEqual:@"unknown"] || ![carrier isEqual:otherCarrier]) return nil;
    if (![(pref ?: @"auto") isEqual:(otherPref ?: @"auto")])
        return @"同一运营商的两条线路可能共用配置，当前 PLMN 偏好不同。";
    return nil;
}
