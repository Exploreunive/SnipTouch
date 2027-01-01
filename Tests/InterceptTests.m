// In-memory mouse records only. Nothing is posted or attached to the OS.
#define main snipTouchMain
#import "SnipTouch.m"
#undef main
#include <assert.h>
@interface MouseTest : SnipTouch
@end
@implementation MouseTest
-(void)snip {abort();}
@end
int main(void) {
  @autoreleasepool {
    assert(acceptClickSubtype(NSEventSubtypeTouch));
    assert(acceptClickSubtype(kCGEventMouseSubtypeDefault));
    assert(!acceptClickSubtype(kCGEventMouseSubtypeTabletPoint));
    assert(!acceptClickSubtype(kCGEventMouseSubtypeTabletProximity));
    assert(!acceptClickSubtype(99));
    MouseTest *s=[MouseTest new];
    s->snipAvailable=true;
    s->gate.owned=true;
    s->gate.downTime=nowTime()-2;
    s->gate.cursor=(Point2){120,115};
    s->clickNumber=47;
    [s checkRelease];
    assert(!s->gate.owned && !s.releaseTimer);
    assert(![s consumeTail:52 type:kCGEventLeftMouseDragged]);
    assert([s consumeTail:47 type:kCGEventLeftMouseDragged]);
    assert([s consumeTail:47 type:kCGEventLeftMouseUp]);
    assert(![s consumeTail:47 type:kCGEventLeftMouseUp]);
    s->gate.owned=true; s->gate.downTime=nowTime()-2;
    [s checkRelease];
    assert(![s consumeTail:48 type:kCGEventLeftMouseDown]);
    assert(![s consumeTail:47 type:kCGEventLeftMouseUp]);
    s->gate.owned=true; s->gate.downTime=nowTime()-2;
    [s checkRelease]; [s resetInput];
    assert(![s consumeTail:47 type:kCGEventLeftMouseUp]);
    s->gate.owned=true; s->gate.downTime=nowTime(); s->gate.cursor=(Point2){130,120};
    finishClick(s,(Point2){150,155},nowTime());
    assert(!s->gate.owned && s->moved==1 && !s->shots);
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.02]];
    puts("Late drag, paired release, lost up, interrupted release, recovery motion: PASS");
  }
}
