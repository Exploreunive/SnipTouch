#pragma once
#import <Cocoa/Cocoa.h>

@interface STSetupController : NSObject <NSWindowDelegate>
@property(copy) void (^requestAccess)(void);
@property(readonly) BOOL visible;
- (void)show;
- (void)refreshWithTrusted:(BOOL)trusted snipaste:(BOOL)available;
@end
