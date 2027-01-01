// Deterministic in-memory fixtures only. Never install taps or send input to the OS.
#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#include <assert.h>
static unsigned forwarded, failures, checks;
static uint64_t instant;
static void captureDown(CGEventTapProxy proxy, CGEventRef event) __attribute__((unused));
static void captureDown(CGEventTapProxy proxy, CGEventRef event) {
    assert(proxy && CGEventGetType(event)==kCGEventLeftMouseDown);
    assert(CGEventGetIntegerValueField(event,kCGMouseEventNumber)==31);
    assert(CGEventGetLocation(event).x==40 && CGEventGetLocation(event).y==70);
    forwarded++;
}
#define clock_gettime_nsec_np(clock) instant
#define CGEventTapPostEvent captureDown
#define main snipTouchMain
#import "SnipTouch.m"
#undef main
#undef CGEventTapPostEvent
#undef clock_gettime_nsec_np
#define CHECK(x) do {checks++; if (!(x)) {printf("FAIL line %d: %s\n",__LINE__,#x);failures++;}} while(0)
@interface PressFixture : SnipTouch
@property unsigned requests;
@end
@implementation PressFixture
-(void)snip {self.requests++;}
@end
static void frame(PressFixture *s, int n, double t) {
    Point2 p[4]={{.4,.4},{.56,.4},{.66,.4},{.76,.4}};
    processFrame(s,n,p,7,t);
}
static void start(PressFixture *s) {
    [s resetInput]; s.requests=0; s->snipAvailable=true; s->busy=false; s->gate.mode=0;
    forwarded=0; frame(s,1,9.92); frame(s,2,10);
}
static bool click(PressFixture *s,CGEventType type,double t,double x,int subtype,CGEventFlags flags) {
    instant=(uint64_t)(t*1e9);
    CGEventRef e=CGEventCreateMouseEvent(NULL,type,CGPointMake(x,70),kCGMouseButtonLeft);
    assert(e);
    CGEventSetFlags(e,flags);
    CGEventSetIntegerValueField(e,kCGMouseEventSubtype,subtype);
    CGEventSetIntegerValueField(e,kCGEventSourceUnixProcessID,0);
    CGEventSetIntegerValueField(e,kCGMouseEventNumber,type==kCGEventLeftMouseDragged?0:(t>=10.29 && t<10.90?32:31));
    CGEventRef out=intercept((CGEventTapProxy)&instant,type,e,(__bridge void *)s);
    assert(!out || out==e);
    CFRelease(e);
    return out==NULL;
}
static bool down(PressFixture *s,double t) {
    return click(s,kCGEventLeftMouseDown,t,40,NSEventSubtypeTouch,0);
}
static bool up(PressFixture *s,double t) {
    return click(s,kCGEventLeftMouseUp,t,40,NSEventSubtypeTouch,0);
}
static bool drag(PressFixture *s,double t,double x) {
    return click(s,kCGEventLeftMouseDragged,t,x,NSEventSubtypeTouch,0);
}
static void other(PressFixture *s,NSUInteger type,bool momentum) {
    CGEventRef e=CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,1,8);
    CGEventSetIntegerValueField(e,kCGScrollWheelEventIsContinuous,1);
    CGEventSetIntegerValueField(e,kCGScrollWheelEventMomentumPhase,momentum?1:0);
    CGEventSetIntegerValueField(e,kCGScrollWheelEventPointDeltaAxis1,8);
    assert(CGEventGetIntegerValueField(e,kCGScrollWheelEventIsContinuous)&&!!CGEventGetIntegerValueField(e,kCGScrollWheelEventMomentumPhase)==momentum);
    CHECK(intercept(NULL,(CGEventType)type,e,(__bridge void *)s)==e);
    CFRelease(e);
}
// Exercise the actual sampling path when an OS frame briefly ends
// one of the two touches just before the button goes down.
@interface Finger : NSObject
@property int tag;
@property CGFloat x;
@property BOOL resting;
@end
@implementation Finger
-(NSTouchType)type { return NSTouchTypeIndirect; }
-(id)device {return @7;}
-(id)identity {return @(self.tag);}
-(BOOL)isResting {return self.resting;}
-(NSPoint)normalizedPosition {return NSMakePoint(self.x,.4);}
@end
@interface TouchFrame : NSObject
@property(strong) NSSet *live,*ended,*cancelled;
@end
@implementation TouchFrame
-(NSSet *)touchesMatchingPhase:(NSTouchPhase)phase inView:(id)view {
    if (phase==NSTouchPhaseTouching) return self.live;
    if (phase==NSTouchPhaseCancelled) return self.cancelled;
    if (phase==NSTouchPhaseEnded) return self.ended;
    return nil;
}
@end
static void sendTouches(PressFixture *s,double t,unsigned live,unsigned end,unsigned cancel) {
    instant=(uint64_t)(t*1e9);
    TouchFrame *f=[TouchFrame new];
    NSMutableSet *sets[3]={[NSMutableSet set],[NSMutableSet set],[NSMutableSet set]};
    unsigned masks[3]={live,end,cancel};
    for (unsigned i=0;i<3;i++) for(unsigned j=0;j<4;j++) if (masks[i]&(1U<<j)) {
        Finger *touch=[Finger new]; touch.tag=(int)j; touch.x=.4+.12*j;
        [sets[i] addObject:touch];
    }
    f.live=sets[0]; f.ended=sets[1]; f.cancelled=sets[2];
    CGEventRef event=CGEventCreate(NULL); CGEventSetFlags(event,0);
    sample(s,event,(NSEvent *)f);
    CFRelease(event);
}
static void split(PressFixture *s) {
    start(s); [s resetInput];
    sendTouches(s,10,3,0,0); sendTouches(s,10.010,1,2,0);
}
static void flush(void) {
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.005]];
}
int main(void) {
    @autoreleasepool {
        PressFixture *s=[PressFixture new];
        for(int i=0;i<3;i++){
            start(s);
            double t=10+(double[]){.03,.20,.70}[i];
            CHECK(down(s,t)); CHECK(up(s,t+.08)); flush();
            CHECK(s.requests==1 && !s.releaseTimer && !forwarded);
        }
        start(s); CHECK(!down(s,11.8));
        start(s); CHECK(!click(s,kCGEventLeftMouseDown,10.2,40,0,0));
        start(s); CHECK(!click(s,kCGEventLeftMouseDown,10.05,40,NSEventSubtypeTouch,kCGEventFlagMaskShift));
        start(s); frame(s,1,10.01); CHECK(!down(s,10.02));
        frame(s,2,10.024); CHECK(!up(s,10.14)); flush(); CHECK(!s.requests);
        start(s); frame(s,3,10.01); frame(s,2,10.02); CHECK(!down(s,10.03));
        start(s); s->busy=true; CHECK(!down(s,10.07));
        start(s); CHECK(down(s,10.01)); CHECK(up(s,10.05)); flush();
        frame(s,0,10.08); frame(s,2,10.33); CHECK(down(s,10.35)); CHECK(up(s,10.40)); flush();
        CHECK(s.requests==2);
        start(s); CHECK(down(s,10.01)); CHECK(up(s,10.05)); flush();
        frame(s,0,10.07); frame(s,2,10.13); CHECK(!down(s,10.16));
        // A separate physical click can follow without lifting both fingers.
        start(s); CHECK(down(s,10.02)); CHECK(up(s,10.07)); flush();
        CHECK(!down(s,10.15)); CHECK(!up(s,10.19));
        frame(s,2,10.4);
        CHECK(!click(s,kCGEventLeftMouseDown,10.41,40,NSEventSubtypeMouseEvent,0));
        CHECK(down(s,10.49)); CHECK(up(s,10.54)); flush(); CHECK(s.requests==2);
        start(s); CHECK(down(s,10.02)); CHECK(up(s,10.07)); flush();
        other(s,NSEventTypeScrollWheel,false);
        frame(s,2,10.4); CHECK(!down(s,10.55)); CHECK(!up(s,10.59)); flush();
        CHECK(s.requests==1);
        start(s); CHECK(down(s,10.02)); CHECK(up(s,10.07)); flush();
        frame(s,2,10.9); CHECK(!down(s,10.99)); // same down number must not retrigger
        start(s); CHECK(down(s,10.02)); CHECK(drag(s,10.03,40.5)); CHECK(up(s,10.11));
        flush(); CHECK(s.requests==1 && !forwarded);
        for(int i=0;i<3;i++){
            start(s); CHECK(down(s,10.01));
            if(i==1) {instant=11200000000ULL; [s checkRelease];}
            if(i==2) {frame(s,2,11.2);}
            double t=i==0?10.06:11.28;
            CHECK(!drag(s,t,45)); CHECK(forwarded==1 && !s.releaseTimer);
            CHECK(!drag(s,t+.01,65)); CHECK(!up(s,t+.08)); flush();
            CHECK(!s.requests && forwarded==1 && !s->gate.owned);
        }
        start(s); CHECK(down(s,10.02)); [s resetInput];
        CHECK(!drag(s,10.04,100)); CHECK(!s.releaseTimer && !forwarded);
        for (unsigned i=0;i<4;i++) {
            NSUInteger type=(NSUInteger[]){NSEventTypeScrollWheel,NSEventTypeMagnify,NSEventTypeRotate,NSEventTypeSwipe}[i];
            start(s); other(s,type,false); CHECK(!down(s,10.04));
            start(s); CHECK(down(s,10.04)); other(s,type,false); CHECK(up(s,10.11)); flush();
            CHECK(!s.requests && !forwarded);
        }
        start(s);
        CGEventRef marker=CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,1,0);
        CGEventSetIntegerValueField(marker,kCGScrollWheelEventIsContinuous,1);
        CGEventSetIntegerValueField(marker,kCGScrollWheelEventScrollPhase,kCGScrollPhaseMayBegin);
        CHECK(intercept(NULL,kCGEventScrollWheel,marker,(__bridge void *)s)==marker);
        CHECK(down(s,10.07)); CHECK(up(s,10.15)); flush(); CHECK(s.requests==1);
        start(s);
        CGEventSetDoubleValueField(marker,kCGScrollWheelEventFixedPtDeltaAxis2,.5);
        CHECK(intercept(NULL,kCGEventScrollWheel,marker,(__bridge void *)s)==marker);
        CHECK(!down(s,10.08));
        CFRelease(marker);
        start(s); other(s,NSEventTypeScrollWheel,true);
        CHECK(down(s,10.05)); CHECK(up(s,10.08)); flush(); CHECK(s.requests==1);
        [s resetInput];
        for (int i=0;i<3;i++) {
            split(s);
            if (i>0) sendTouches(s,10.014,1,0,0);
            CHECK(down(s,10+(double[]){.012,.025,.040}[i]));
            sendTouches(s,10.130,3,0,0); CHECK(up(s,10.16)); flush();
            CHECK(s.requests==1 && !forwarded && !s.releaseTimer);
        }
        split(s); CHECK(!down(s,10.08));
        split(s); sendTouches(s,10.014,0,1,0); CHECK(!down(s,10.018));
        split(s); sendTouches(s,10.014,4,1,0); CHECK(!down(s,10.018));
        split(s); CHECK(!click(s,kCGEventLeftMouseDown,10.018,40,0,0));
        split(s); CHECK(!click(s,kCGEventLeftMouseDown,10.018,40,NSEventSubtypeTouch,kCGEventFlagMaskCommand));
        split(s); other(s,NSEventTypeScrollWheel,false); CHECK(!down(s,10.02));
        split(s); CHECK(down(s,10.024)); CHECK(!drag(s,10.03,44)); CHECK(!up(s,10.14));
        flush(); CHECK(!s.requests && forwarded==1);
        split(s); CHECK(down(s,10.024)); CHECK(!up(s,10.14));
        flush(); CHECK(!s.requests && forwarded==1); // no second contact returns
        split(s); CHECK(down(s,10.024)); other(s,NSEventTypeMagnify,false);
        sendTouches(s,10.09,3,0,0); CHECK(up(s,10.14)); flush(); CHECK(!s.requests && !forwarded);
        split(s); [s resetInput]; sendTouches(s,10,3,0,0);
        sendTouches(s,10.01,1,0,2); CHECK(!down(s,10.02));
        split(s); [s resetInput]; sendTouches(s,10,3,0,0);
        sendTouches(s,10.01,4,3,0); CHECK(!down(s,10.02));
        [s resetInput];
        printf("Press routing, stable contact, drag handoff, scroll & pinch: %u checks, %u failures\n",checks,failures);
    }
    return failures?1:0;
}
