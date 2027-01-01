#import <Cocoa/Cocoa.h>
#define main snipTouchMain
#include "SnipTouch.m"
#undef main
#include <assert.h>
int main(void) {
    @autoreleasepool {
        assert(matchesClick(5,5));
        assert(!matchesClick(5,6));
        assert(matchesClick(0,0));
        assert(!matchesClick(5,0));
        assert(!matchesClick(0,5));
        SnipTouch *s=[SnipTouch new];
        assert(![s suspended]);
        [s changed:[NSNotification notificationWithName:NSWorkspaceWillSleepNotification object:nil]];
        [s changed:[NSNotification notificationWithName:NSWorkspaceSessionDidResignActiveNotification object:nil]];
        [s changed:[NSNotification notificationWithName:NSWorkspaceDidWakeNotification object:nil]];
        assert([s suspended]); assert(!s->passive && !s->active);
        s->paused=true;
        [s changed:[NSNotification notificationWithName:NSWorkspaceSessionDidBecomeActiveNotification object:nil]];
        assert(!s->passive && !s->active);
        assert([s suspended]);
        s->paused=false;
        assert(![s suspended]);
        s->snipAvailable=true;
        s->busy=true;
        assert(![s canRequest]);
        s->busy=false;
        assert([s canRequest]);
        s->snipAvailable=false;
        assert(![s canRequest]);
        s->snipAvailable=true;
        s->gate.owned=true; s->gate.downTime=nowTime()-2.;
        [s checkRelease];
        assert(!s->gate.owned && !s->shots && !s.releaseTimer);
        s->gate.owned=true; s->gate.downTime=nowTime();
        [s armRelease]; assert(s.releaseTimer);
        [s shutdown]; assert(!s.releaseTimer && !s->gate.owned);
        for(int i=0;i<5;i++) {
            [s scheduleRetry]; assert(s.retryTimer);
            [s cancelRetry];
        }
        [s scheduleRetry]; assert(!s.retryTimer);
        s->quitting=true; assert([s suspended]);
        assert(!validTarget(getpid()));
        pid_t pid=targetPID();
        if (pid>0) {
            assert(validTarget(pid));
            assert(runningTarget(pid));
            assert(!runningTarget(getpid()) && !runningTarget(0));
            [s watchExit:pid];
            assert(s.exitWatch);
            [s watchExit:0]; assert(!s.exitWatch);
            assert(selectTarget(pid,0)==pid);
            assert(selectTarget(0,pid)==pid);
            assert(selectTarget(getpid(),pid)==pid);
            assert(selectTarget(getpid(),0)==0);
        }
        printf("Routing, suspension, retries, timers, target verification: PASS (Snipaste PID %d)\n",pid);
    }
}
