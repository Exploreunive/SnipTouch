// Stand-in task objects only. No child process is spawned.
#define main snipTouchMain
#import "SnipTouch.m"
#undef main
#include <assert.h>
int main(void) {
    @autoreleasepool {
        SnipTouch *s=[SnipTouch new];
        s->snipAvailable=true;
        NSTask *a=[NSTask new], *b=[NSTask new], *c=[NSTask new];
        [s startTracking:a];
        assert(s.commandTimer && ![s canRequest]);
        [s commandTimedOut:a];
        assert(!s.commandTimer && [s canRequest]);
        [s startTracking:b];
        [s commandFinished:a failed:NO];
        assert(s.task==b && ![s canRequest]);
        [s commandTimedOut:a];
        assert(s.task==b && s.commandTimer);
        [s commandTimedOut:b];
        assert([s canRequest]);
        [s startTracking:c]; [s commandTimedOut:c];
        assert(![s canRequest]); // no unbounded launches when two real children stall
        [s commandFinished:b failed:NO];
        assert([s canRequest]);
        [s commandFinished:c failed:NO];
        assert(!s.task && !s.stalled && !s.commandTimer);
        for (unsigned i=0;i<10000;i++) @autoreleasepool {
            NSTask *job=[NSTask new];
            [s startTracking:job];
            [s commandFinished:job failed:NO];
            assert(!s.commandTimer && !s.task && [s canRequest]);
            s->gate.downTime=nowTime(); s->gate.owned=true;
            [s armRelease]; [s shutdown];
            assert(!s->gate.owned && !s.releaseTimer);
        }
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.25]];
        assert(!s->gate.owned && !s.releaseTimer && !s.commandTimer && !s->shots);
        puts("Command timeouts, late completion, bounded retries and 10000 cleanups: PASS");
    }
}
