// SPDX-License-Identifier: GPL-3.0-or-later
//
//  WorseQuery.h
//  Second access channel: worse_query by Taj C (forcequit),
//  https://github.com/forcequitOS/worse_query, as adapted by WQ Files /
//  missuo/aircard-ios (GPL-3.0-or-later). Only the minimal grant subset is
//  vendored here; see NOTICE.md. The general file-manager layer is not.
//

#ifndef WorseQuery_h
#define WorseQuery_h

#import <Foundation/Foundation.h>

#define WQ_SWIFT_NONISOLATED __attribute__((swift_attr("nonisolated")))

NS_ASSUME_NONNULL_BEGIN

typedef void (*WQLogCallback)(void * _Nullable context, const char * _Nullable message);

WQ_SWIFT_NONISOLATED
void wq_set_logger(WQLogCallback _Nullable log);

/// True when worse_query is eligible here: iOS 26 up to 27.3 beta 1
/// (patched in 27.3 beta 2) and the exact App Group
/// group.org.aircards.next survived signing with a matching container.
/// Eligibility performs no filesystem mutation; a grant can still fail,
/// e.g. on an ambiguous access-cache state.
WQ_SWIFT_NONISOLATED
BOOL wq_available(void);

/// group.org.aircards.next when it is the sole entitled group with a
/// matching container, otherwise nil. No other group is ever used.
WQ_SWIFT_NONISOLATED
NSString * _Nullable wq_app_group(void);

/// Grants sandbox access to `path` via worse_query, verifying the token
/// actually opens the target (trying the other query flags once on a
/// token-level failure). An ambiguous access-cache state is a hard
/// stop; nothing is reset automatically.
/// Returns @{ @"ok": @YES/@NO, @"detail": NSString }.
WQ_SWIFT_NONISOLATED
NSDictionary<NSString *, id> *wq_grant_path(NSString *path);

NS_ASSUME_NONNULL_END

#endif /* WorseQuery_h */
