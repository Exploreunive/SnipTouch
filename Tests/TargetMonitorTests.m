// A fake application list and a short-lived child process, never the user's apps.
#import "TargetMonitor.h"
#include <assert.h>
#include <unistd.h>

@interface AppList : NSObject
@property NSUInteger runningApplications, subscriptions, removals;
@end
@implementation AppList
- (void)addObserver:(NSObject *)observer forKeyPath:(NSString *)path options:(NSKeyValueObservingOptions)opts context:(void *)context {
    assert([path isEqual:@"runningApplications"]);
    self.subscriptions++;
    [super addObserver:observer forKeyPath:path options:opts context:context];
}
- (void)removeObserver:(NSObject *)observer forKeyPath:(NSString *)path context:(void *)context {
    self.removals++;
    [super removeObserver:observer forKeyPath:path context:context];
}
@end

static void drain(void) {
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.025]];
}
static void until(BOOL (^ready)(void)) {
    for (int i=0;i<100 && !ready();i++) drain();
    assert(ready());
}
int main(void) {
    @autoreleasepool {
        AppList *list=[AppList new];
        __block unsigned changes=0,lookups=0;
        __block pid_t reported=0;
        STTargetMonitor *monitor=[[STTargetMonitor alloc] initWithWorkspace:list
            lookup:^pid_t{ lookups++; return reported; }
            isRunning:^BOOL(pid_t pid){ return pid>0 && pid==reported; }
            onChange:^{ changes++; }];
        assert(![monitor resolve] && ![monitor resolve] && list.subscriptions==1);
        for(int i=0;i<50;i++) list.runningApplications++;
        drain(); assert(changes==0 && lookups==3);
        reported=getpid(); list.runningApplications++; drain();
        assert(changes==1 && [monitor resolve]==getpid());
        until(^BOOL{ return list.removals==1; });
        unsigned before=lookups;
        for(int i=0;i<1000;i++) { list.runningApplications++; assert([monitor resolve]==getpid()); }
        drain(); assert(lookups==before && changes==1);
        [monitor stop]; [monitor stop];
        reported=0; list.runningApplications++; drain();
        assert(changes==1 && ![monitor resolve]);
        reported=getpid(); list.runningApplications++; [monitor stop]; drain();
        assert(changes==1 && list.subscriptions==list.removals);
        // Stop while the process event source is still registering.
        for(int i=0;i<100;i++) {assert([monitor resolve]==getpid()); [monitor stop];}
        drain(); assert(changes==1 && list.subscriptions==list.removals);
        // A target that exits during registration cannot leave us disconnected.
        assert([monitor resolve]==getpid()); reported=0;
        until(^BOOL{ return changes==2; });
        assert(![monitor resolve]);
        NSTask *child=[NSTask new];
        child.executableURL=[NSURL fileURLWithPath:@"/bin/sleep"];
        child.arguments=@[@".4"];
        assert([child launchAndReturnError:NULL]); reported=child.processIdentifier;
        assert([monitor resolve]==reported);
        until(^BOOL{ return list.subscriptions==list.removals; });
        until(^BOOL{ return changes==3; });
        [child waitUntilExit]; reported=0;
        assert(![monitor resolve]);
        reported=getpid(); list.runningApplications++;
        until(^BOOL{ return changes==4; });
        assert([monitor resolve]==getpid());
        until(^BOOL{ return list.subscriptions==list.removals; });
        [monitor stop];
        assert(list.subscriptions==list.removals);
        puts("Target discovery, quiet steady state, cancellation, exit and relaunch: PASS");
    }
    return 0;
}
