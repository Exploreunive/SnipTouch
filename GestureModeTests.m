#define main snipTouchMain
#import "SnipTouch.m"
#undef main
#include <assert.h>
// No real clicks, permissions, screenshots or user defaults during this test.
@interface MemoryDefaults : NSObject
@property (copy) NSString *saved;
@property BOOL hidden;
@end
@implementation MemoryDefaults
-(NSString *)stringForKey:(NSString *)key {return self.saved;}
-(void)setObject:(NSString *)value forKey:(NSString *)key {self.saved=value;}
-(void)setBool:(BOOL)value forKey:(NSString *)key {self.hidden=value;}
@end
@interface FakeIcon : NSObject
@property(getter=isVisible) BOOL visible;
@end
@implementation FakeIcon
@end
@interface ModeFixture : SnipTouch
@property int requests;
@property int checks;
@property (strong) MemoryDefaults *settings;
@end
@implementation ModeFixture
-(void)snip { self.requests++; }
-(void)update { self.checks++; }
-(void)refresh {}
-(NSUserDefaults *)preferences {return (NSUserDefaults *)self.settings;}
@end
static void flush(void) {
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.03]];
}
int main(void) {
    @autoreleasepool {
        for (unsigned i=0;i<12;i++) {
            assert([displayMode(i,YES) isEqual:presetNames[i]]);
            assert(([displayMode(i,NO) hasPrefix:[NSString stringWithFormat:@"%u-finger",2+i/4]]));
        }
        Gate stale={.mode=3,.firstTime=4};
        assert(smartContact(&stale,4.15));
        assert(!smartContact(&stale,5));
        stale.firstTime=0; stale.reached=true; stale.lastFrame=5; stale.startTime=4.9;
        assert(smartContact(&stale,5.05));
        assert(!smartContact(&stale,7));
        stale.blocked=true; assert(!smartContact(&stale,5.05));
        ModeFixture *s=[ModeFixture new]; s.settings=[MemoryDefaults new];
        [s loadMode]; s->snipAvailable=true;
        assert(s->gate.mode==0 && ![s acceptSmartAt:10 flags:0 mouse:NO]);
        s.settings.saved=@"not-a-choice"; [s loadMode]; assert(s->gate.mode==0);
        s->gate.owned=true; s->gate.downTime=nowTime(); [s armRelease];
        [s selectMode:3]; assert(!s->gate.owned && !s.releaseTimer);
        assert(s->gate.mode==3 && s.checks==1);
        ModeFixture *next=[ModeFixture new]; next.settings=s.settings;
        [next loadMode]; assert(next->gate.mode==3);
        FakeIcon *fake=[FakeIcon new]; s.item=(NSStatusItem *)fake;
        [s setIconHidden:YES]; assert(s.settings.hidden && !fake.visible);
        [s applicationShouldHandleReopen:(NSApplication *)fake hasVisibleWindows:NO];
        assert(!s.settings.hidden && fake.visible && s->gate.mode==3);
        Point2 points[4]={{.3,.7},{.4,.7},{.5,.7},{.6,.7}};
        s->busy=true;
        for(int i=0;i<2;i++) {
            assert(!processFrame(s,2,points,1,5+.2*i));
            assert(!processFrame(s,0,points,1,5.05+.2*i));
        }
        assert(!s->gate.lastShot && !s->gate.firstTime);
        assert(![s acceptSmartAt:5.3 flags:0 mouse:NO]);
        s->busy=false;
        assert(![s acceptSmartAt:11 flags:kCGEventFlagMaskControl mouse:NO]);
        assert(![s acceptSmartAt:11 flags:0 mouse:YES]);
        s->busy=true; assert(![s acceptSmartAt:11 flags:0 mouse:NO]); s->busy=false;
        s->paused=true; assert(![s acceptSmartAt:11 flags:0 mouse:NO]); s->paused=false;
        s->snipAvailable=false; assert(![s acceptSmartAt:11 flags:0 mouse:NO]); s->snipAvailable=true;
        assert([s acceptSmartAt:11 flags:0 mouse:NO]);
        assert([s acceptSmartAt:11.02 flags:0 mouse:NO]); flush(); assert(s.requests==1);
        assert([s acceptSmartAt:12 flags:0 mouse:NO]);
        [s selectMode:0]; flush(); assert(s.requests==1);
        assert(s->gate.mode==0 && ![s acceptSmartAt:14 flags:0 mouse:NO]);
        [next loadMode]; assert(next->gate.mode==0);
        for(unsigned m=1;m<=9;m+=4) {
            [s selectMode:m];
            Point2 p={20,25};
            processFrame(s,needed(&s->gate),points,42,15);
            assert(acquireClick(&s->gate,p,15.01,true,false,true));
            s->clickNumber=99;
            assert(!canRecoverSecondDown(s,p,15.14,99,0));
            assert(!canRecoverSecondDown(s,p,15.14,100,kCGEventFlagMaskControl));
            assert(canRecoverSecondDown(s,p,15.14,100,0));
            assert(acquireClick(&s->gate,p,15.14,true,false,true));
            assert(releaseClick(&s->gate,p,15.21));
        }
        for (unsigned i=0;i<12;i++) {
            [s selectMode:i]; [next loadMode]; assert(next->gate.mode==i);
            [s resetInput]; assert(s->gate.mode==i);
            [s selectMode:999]; assert(s->gate.mode==i);
        }
        for(int i=0;i<10000;i++) {
            [s selectMode:3]; [s selectMode:0];
            assert(s->gate.mode==0 && !s.releaseTimer && !s.retryTimer);
        }
        puts("Gesture selection, default, saved choice, modifiers, cancellation and 20000 switches: PASS");
    }
}
