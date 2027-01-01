#pragma once
#import <Foundation/Foundation.h>

// Main queue only. The owner authenticates the reported executable before use.
// The workspace supplies KVO notifications for runningApplications.
@interface STTargetMonitor : NSObject
- (instancetype)initWithWorkspace:(NSObject *)workspace
                           lookup:(pid_t (^)(void))lookup
                        isRunning:(BOOL (^)(pid_t))running
                         onChange:(dispatch_block_t)handler;
- (pid_t)resolve;
- (void)stop;
@end
