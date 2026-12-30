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

#import "StandaloneEngine+Internal.h"

static NSString * const kSAUsbDoneNotif = @"CBN5GSAUsbTaskDone";

@implementation StandaloneEngine (DiagnosticsAndUSB)

#pragma mark - 内置官方素材完整性自检

- (NSDictionary *)verifyBundledAssets {
    NSUInteger okCnt = 0, failCnt = 0;
    NSMutableArray<NSString *> *failLines = [NSMutableArray array];
    for (NSString *ct in @[@"cbn", @"cmcc", @"unicom", @"telecom"]) {
        for (NSDictionary *item in [self bundledAssetsSpecForCarrierType:ct]) {
            NSString *ae = nil;
            if (SA_LoadAndVerifyBundledAsset(item[@"src"], item[@"sha"], &ae)) {
                okCnt++;
            } else {
                failCnt++;
                [failLines addObject:[NSString stringWithFormat:@"[%@] %@", [self carrierTitleForType:ct], ae ?: item[@"src"]]];
            }
        }
    }
    NSString *summary = (failCnt == 0)
        ? [NSString stringWithFormat:@"安装包自检通过 ✅\n四家共 %lu 项内置官方素材全部完整且 SHA-256 一致。", (unsigned long)okCnt]
        : [NSString stringWithFormat:@"检测到 %lu 项内置素材异常 ❌（通过 %lu 项）：\n%@",
           (unsigned long)failCnt, (unsigned long)okCnt, [failLines componentsJoinedByString:@"\n"]];
    return @{@"ok": @(failCnt == 0), @"passed": @(okCnt), @"failed": @(failCnt), @"errors": failLines, @"summary": summary};
}

#pragma mark - USB 数据线电脑指令轮询（支持前后台挂起/恢复）

- (void)startUsbPolling {
    if ([NSThread isMainThread]) {
        self.usbPaused = NO;
        if (self.usbTimer) return;
        __weak typeof(self) ws = self;
        self.usbTimer = [NSTimer scheduledTimerWithTimeInterval:1.2 repeats:YES block:^(NSTimer * _) {
            [ws pollUsbTaskTick];
        }];
        [[NSRunLoop mainRunLoop] addTimer:self.usbTimer forMode:NSRunLoopCommonModes];
    } else {
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [ws startUsbPolling]; });
    }
}

- (void)pauseUsbPolling {
    if ([NSThread isMainThread]) {
        self.usbPaused = YES;
        [self.usbTimer invalidate];
        self.usbTimer = nil;
    } else {
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [ws pauseUsbPolling]; });
    }
}

- (void)resumeUsbPolling {
    [self startUsbPolling];
}

- (void)pollUsbTaskTick {
    if (self.usbPaused || self.usbTaskRunning) return;
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        StandaloneEngine *s = ws;
        if (!s || s.usbPaused || s.usbTaskRunning) return;

        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        if (!docs.length) return;
        NSString *taskPath = [docs stringByAppendingPathComponent:@"task.json"];
        NSData *td = [NSData dataWithContentsOfFile:taskPath];
        if (!td.length) return;
        NSDictionary *task = [NSJSONSerialization JSONObjectWithData:td options:0 error:nil];
        if (![task isKindOfClass:[NSDictionary class]]) return;
        NSString *tid = [task[@"id"] isKindOfClass:[NSString class]] ? task[@"id"] : nil;
        if (!tid.length || [tid isEqualToString:s.lastUsbTaskId]) return;

        NSString *op = [task[@"op"] isKindOfClass:[NSString class]] ? task[@"op"] : @"status";
        NSString *slot = [task[@"slot"] isKindOfClass:[NSString class]] ? task[@"slot"] : @"1";
        NSString *ct = [task[@"carrier_type"] isKindOfClass:[NSString class]] ? task[@"carrier_type"] : nil;

        // 消费即移除 task.json：避免 App 重启后重复执行旧的 install/restore 指令
        [[NSFileManager defaultManager] removeItemAtPath:taskPath error:nil];
        s.usbTaskRunning = YES;
        s.lastUsbTaskId = tid;
        [s log:@"📱 收到电脑 USB 指令：op=%@, id=%@", op, tid];

        NSMutableDictionary *res = [NSMutableDictionary dictionary];
        res[@"id"] = tid;
        res[@"op"] = op;
        NSDateFormatter *df = [[NSDateFormatter alloc] init];
        df.dateFormat = @"HH:mm:ss";
        res[@"finished_at"] = [df stringFromDate:[NSDate date]];
        @try {
            if ([op isEqualToString:@"diag"] || [op isEqualToString:@"deep_diag"]) {
                BOOL doGrant = task[@"grant"] ? [task[@"grant"] boolValue] : YES;
                NSDictionary *dr = [s deepDiagnosticSnapshotGrant:doGrant];
                res[@"ok"] = @YES;
                res[@"report_text"] = dr[@"report_text"] ?: @"";
            } else if ([op isEqualToString:@"status"]) {
                NSDictionary *st = [s statusWithSlot:slot carrierType:ct];
                res[@"ok"] = st[@"ok"] ?: @NO;
                res[@"report_text"] = st[@"report_text"] ?: st[@"summary"] ?: @"";
            } else if ([op isEqualToString:@"install"]) {
                NSError *e = nil;
                BOOL ok = [s installForSlot:slot carrierType:ct error:&e];
                res[@"ok"] = @(ok);
                if (e) res[@"error"] = e.localizedDescription ?: @"未知错误";
                res[@"report_text"] = ok ? @"USB 远程写入成功，请手动关机再开机生效。" : (e.localizedDescription ?: @"USB 远程写入未完成");
            } else if ([op isEqualToString:@"restore"]) {
                NSError *e = nil;
                BOOL ok = [s restoreForSlot:slot carrierType:ct error:&e];
                res[@"ok"] = @(ok);
                if (e) res[@"error"] = e.localizedDescription ?: @"未知错误";
                res[@"report_text"] = ok ? @"恢复操作完成。请分别核对两条线路。" : (e.localizedDescription ?: @"USB 远程恢复未完成");
            } else {
                res[@"ok"] = @NO;
                res[@"error"] = [NSString stringWithFormat:@"不支持的 op：%@", op];
            }
        } @catch (NSException *ex) {
            res[@"ok"] = @NO;
            res[@"error"] = [NSString stringWithFormat:@"执行异常：%@", ex.reason ?: @""];
        }

        NSData *outJ = [NSJSONSerialization dataWithJSONObject:res options:NSJSONWritingPrettyPrinted error:nil];
        if (outJ) [outJ writeToFile:[docs stringByAppendingPathComponent:@"result.json"] atomically:YES];
        s.usbTaskRunning = NO;
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:kSAUsbDoneNotif object:res];
        });
    });
}

@end
