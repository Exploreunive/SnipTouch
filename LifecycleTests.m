// In-process test. No hooks installed and no keyboard, screenshot or mouse events posted.
#define main snipTouchMain
#import "SnipTouch.m"
#undef main
#include <assert.h>
static unsigned n,failures;
#define CHECK(x) do { n++; if (!(x)) {printf("FAIL line %d: %s\n",__LINE__,#x); failures++;} } while(0)
@interface Fixture : SnipTouch
@property int commands;
@property int checks;
@end
@implementation Fixture
- (void)snip {self.commands++;}
- (void)update {self.checks++;}
@end
static void runFor(double interval) {
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:interval]];
}
static void sendNote(Fixture *s, NSString *name) {
    [s changed:[NSNotification notificationWithName:name object:nil]];
}
static void beginClick(Fixture *s) {
    s->gate=(Gate){0}; s->snipAvailable=true;
    double t=nowTime();
    contacts(&s->gate,2,(Point2){.3,.4},(Point2){.5,.4},22,t);
    assert(acquireClick(&s->gate,(Point2){45,65},t,true,false,true));
}
int main(void) {
    @autoreleasepool {
        Fixture *s=[Fixture new];
        beginClick(s); finishClick(s,(Point2){45,65},nowTime());
        sendNote(s,NSWorkspaceWillSleepNotification);
        sendNote(s,NSWorkspaceDidWakeNotification);
        runFor(.04);
        CHECK(s.commands==0);
        s.commands=0;
        [s trySnip:nil]; [s togglePause:nil]; [s togglePause:nil]; runFor(.22);
        CHECK(s.commands==0);
        s.commands=0; beginClick(s);
        observe(NULL,kCGEventTapDisabledByTimeout,NULL,(__bridge void *)s);
        CHECK(!s->gate.owned);
        finishClick(s,(Point2){45,65},nowTime()); runFor(.04);
        CHECK(s.commands==0);
        s.commands=0; beginClick(s); finishClick(s,(Point2){45,65},nowTime());
        runFor(.04); CHECK(s.commands==1);
        printf("Lifecycle tests: %u checks, %u failures\n",n,failures);
    }
    return failures ? 1 : 0;
}
