// SPDX-License-Identifier: GPL-3.0-only
#pragma once
#import <Foundation/Foundation.h>

// Leave the personal FEX/Wasm installation in its documented location.
// Only redirect the classic package when a prepared image is present.
static inline NSString *windows_documents(void) {
    return NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES)[0];
}
static inline NSString *personal_windows(void) {
    return [windows_documents() stringByAppendingPathComponent:@"windows"];
}
static inline bool prepared_windows(void) {
    return [NSFileManager.defaultManager fileExistsAtPath:[personal_windows() stringByAppendingPathComponent:@"aarch64-windows/code.dylib"]];
}
static inline NSString *classic_windows(void) {
    if (!prepared_windows()) return personal_windows();
    return [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES)[0] stringByAppendingPathComponent:@"windows-classic"];
}
