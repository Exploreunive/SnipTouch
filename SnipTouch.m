#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import "FirstRun.h"
#import <mach/mach_time.h>
#import "GestureGate.h"

#import "Target.h"
#import <unistd.h>

static double nowTime(void) { return (double)clock_gettime_nsec_np(CLOCK_UPTIME_RAW)/1e9; }

// Quartz assigns the same event number to a matching mouse-down and mouse-up.
// This number identifies a click, not a physical device.
static uint64_t clickNumberOf(CGEventRef e) {
    return (uint64_t)CGEventGetIntegerValueField(e,kCGMouseEventNumber);
}
// AppKit also defines a trackpad-specific subtype outside the three Quartz
// constants. Both ordinary and touch clicks still require recent contacts.
static bool acceptClickSubtype(int64_t subtype) {
    return subtype==kCGEventMouseSubtypeDefault || subtype==NSEventSubtypeTouch;
}
@class SnipTouch;
static CGEventRef observe(CGEventTapProxy, CGEventType, CGEventRef, void *);
static CGEventRef intercept(CGEventTapProxy, CGEventType, CGEventRef, void *);
@interface SnipTouch : NSObject <NSApplicationDelegate,NSMenuDelegate> {
@public
    Gate gate;
    CFMachPortRef active;
    CFRunLoopSourceRef activeSource;
    // Only the current press, until release or drag handoff.
    CGEventRef savedDown;
    unsigned dragPasses, gestureCancels, stablePresses, shortPairs, latePairs;
    double lastShortPair, pairUntil;
    id remainingFinger;
    Point2 remainingOrigin;
    bool provisional;
    unsigned pairChecks, pairConfirmed, pairReturned;
    bool paused, snipAvailable;
    unsigned pairs,clicks,shots,errors,released,moved,held,missedUp,recovered,rejectedSource;
    unsigned modified,staleClicks,blockedClicks,touchClicks;
    uint64_t clickNumber,generation;
    uint64_t tailNumber;
    bool tail;
    bool asleep,inactive,quitting,busy,checking;
    unsigned retryStep, timeouts;
    pid_t target;
    struct stat verified;
    id identities[4];
    bool resting;
    unsigned taps, smart;
}
@property(strong) NSStatusItem *item;
@property(strong) STSetupController *setup;
@property(strong) NSMenuItem *presets;
@property(strong) NSMenuItem *hideIcon;
@property(strong) NSMenuItem *status;
@property(strong) NSMenuItem *toggle;
@property(strong) NSMenuItem *auth;
@property(strong) NSMenuItem *diag;
@property(strong) NSMenuItem *test;
@property(strong) dispatch_source_t statsSource;
@property(strong) dispatch_source_t releaseTimer;
@property(strong) dispatch_source_t retryTimer;
@property(strong) NSTask *task;
@property(strong) NSTask *stalled;
@property(strong) dispatch_source_t commandTimer;
@property(strong) dispatch_source_t exitWatch;
-(BOOL)acceptSmartAt:(double)now flags:(CGEventFlags)flags mouse:(BOOL)mouse;
-(BOOL)suspended;
-(BOOL)canRequest;
-(void)resetInput;
-(void)forgetPress;
-(void)checkRelease;
-(void)holdTail;
-(BOOL)consumeTail:(uint64_t)source type:(CGEventType)type;
-(void)armRelease;
-(void)cancelRelease;
-(void)cancelRetry;
-(void)scheduleRetry;
-(void)tapDisabled:(CGEventType)type;
-(void)snip;
-(void)update;
@end

static const CGEventFlags modifiers=kCGEventFlagMaskCommand|kCGEventFlagMaskControl|
    kCGEventFlagMaskShift|kCGEventFlagMaskAlternate|kCGEventFlagMaskSecondaryFn;
static void queueSnip(SnipTouch *app) {
    uint64_t current=app->generation;
    dispatch_async(dispatch_get_main_queue(),^{
        if (current==app->generation && [app canRequest]) [app snip];
    });
}
static bool processFrame(SnipTouch *app,int count,Point2 *points,uint64_t device,double now) {
    Gate *g=&app->gate;
    if (light(g) && ![app canRequest]) {
        blockGesture(g);
        contactFrame(g,count,points,device,now);
        blockGesture(g);
        return false;
    }
    if (app->lastShortPair && count==2) {
        if (now>=app->lastShortPair && now-app->lastShortPair<=.035) app->latePairs++;
        app->lastShortPair=0;
    }
    bool wasOwned=g->owned;
    bool fire=contactFrame(g,count,points,device,now);
    if (wasOwned && !g->owned) [app holdTail];
    return fire;
}
// A firm click can temporarily end one touch. Keep a short-lived hint
// only when the other contact is the same stationary finger on the same pad.
// A new one-finger click never waits for an extra finger. No timers or polling.
static void noteSplit(SnipTouch *app,NSEvent *event,NSTouch *one,uint64_t device,double now) {
    Gate *g=&app->gate;
    if (one && !g->blocked && !g->owned && !app->resting && g->reached &&
        device==g->device && now>=g->lastFrame && !one.isResting) {
        if (g->count==2 && now-g->lastFrame<=.055) {
            NSSet *ended=[event touchesMatchingPhase:NSTouchPhaseEnded inView:nil];
            NSTouch *end=ended.anyObject;
            if (ended.count==1 && [end.device isEqual:one.device] &&
                ![event touchesMatchingPhase:NSTouchPhaseCancelled inView:nil].count) {
                int i=[app->identities[0] isEqual:one.identity]?0:1;
                if ([app->identities[i] isEqual:one.identity] &&
                    [app->identities[1-i] isEqual:end.identity]) {
                    app->remainingFinger=one.identity;
                    app->remainingOrigin=g->origin[i];
                    app->pairUntil=fmin(now+.035,g->lastFrame+.055);
                }
            }
        }
        if (app->pairUntil && now<=app->pairUntil && [app->remainingFinger isEqual:one.identity]) {
            NSPoint p=one.normalizedPosition;
            if (dist2(app->remainingOrigin,(Point2){p.x,p.y})<=.000625) return;
        }
    }
    app->pairUntil=0;
    app->remainingFinger=nil;
}
static void sample(SnipTouch *app,CGEventRef e,NSEvent *native) {
    Gate *g=&app->gate;
    int count=0,wanted=needed(g);
    // The set owns these touches for the entire callback. No per-frame arrays on the heap.
    __attribute__((objc_precise_lifetime)) NSSet *touches=[native touchesMatchingPhase:NSTouchPhaseTouching inView:nil];
    __unsafe_unretained NSTouch *frame[4]={nil};
    for (NSTouch *t in touches) {
        if (t.type!=NSTouchTypeIndirect) continue;
        if (++count>wanted) break;
        frame[count-1]=t;
    }
    if (!count && !g->count) return;
    uint64_t device=count?[frame[0].device hash]:0;
    if (g->owned && count && g->downDevice!=device) return;
    double now=nowTime();
    if (g->mode==0 && (app->pairUntil || (count==1 && g->count==2))) {
        noteSplit(app,native,count==1?frame[0]:nil,device,now);
    }
    Point2 points[4]={{0}};
    bool invalid=false;
    if (count==wanted && !(g->blocked && g->device==device)) {
        bool newSet=g->count!=wanted || g->device!=device;
        if (newSet) {
            app->pairs++;
        }
        app->resting=false;
        for (int i=0;i<wanted;i++) {
            NSTouch *t=frame[i];
            if (i && ![frame[0].device isEqual:t.device]) {invalid=true;break;}
            if (newSet) app->identities[i]=t.identity;
            else if (![app->identities[i] isEqual:t.identity]) {
                int j=i+1;
                while (j<wanted && ![app->identities[i] isEqual:frame[j].identity]) j++;
                if (j==wanted) {invalid=true;break;}
                frame[i]=frame[j]; frame[j]=t; t=frame[i];
            }
            NSPoint p=t.normalizedPosition;
            points[i]=(Point2){p.x,p.y};
            app->resting|=t.isResting;
        }
    } else if (count!=wanted && app->identities[0]) {
        for (int i=0;i<wanted;i++) app->identities[i]=nil;
        app->resting=false;
    }
    if (light(g) && count<g->count && g->reached) {
        if ((CGEventGetFlags(e)&modifiers) ||
            [native touchesMatchingPhase:NSTouchPhaseCancelled inView:nil].count) blockGesture(g);
        if (!count) {
            NSTouch *end=[native touchesMatchingPhase:NSTouchPhaseEnded inView:nil].anyObject;
            if (end && [end.device hash]!=g->device) blockGesture(g);
        }
    }
    bool returned=app->provisional && g->owned && !g->cancelled && g->count==1 &&
                  count==2 && !app->resting && !invalid && device==g->downDevice;
    bool fire=processFrame(app,count,points,device,now);
    if (returned && g->owned && !g->blocked) {
        app->provisional=false; app->pairConfirmed++;
    }
    if (invalid || (light(g) && count && (app->resting || (CGEventGetFlags(e)&modifiers)))) blockGesture(g);
    if (g->owned && g->blocked && !g->cancelled) {
        g->cancelled=true; app->gestureCancels++;
    }
    if (fire && [app canRequest]) {app->taps++; queueSnip(app);}
}
static bool disabled(CGEventType t) {
    return t==kCGEventTapDisabledByTimeout || t==kCGEventTapDisabledByUserInput;
}
// A smart zoom from a mouse can arrive long after an incomplete trackpad tap.
static bool smartContact(const Gate *g,double now) {
    if (!isfinite(now) || g->blocked) return false;
    return (g->firstTime>0 && now>=g->firstTime && now-g->firstTime<=.48) ||
           (g->reached && now>=g->lastFrame && now-g->lastFrame<=.135 &&
            now>=g->startTime && now-g->startTime<=.29);
}
static CGEventRef observe(CGEventTapProxy proxy,CGEventType t,CGEventRef e,void *context) {
    SnipTouch *app=(__bridge SnipTouch *)context;
    if (disabled(t)) { [app tapDisabled:t]; return e; }
    if (app->paused || !app->snipAvailable || !e) return e;
    if ((NSUInteger)t==NSEventTypeGesture || (NSUInteger)t==NSEventTypeSmartMagnify) {
        @autoreleasepool {
            @try {
                NSEvent *native=[NSEvent eventWithCGEvent:e];
                if (app->gate.mode==3 && ((NSUInteger)t==NSEventTypeSmartMagnify || native.type==NSEventTypeSmartMagnify)) {
                    double now=nowTime();
                    BOOL unrelated=cooled(&app->gate,now) && !smartContact(&app->gate,now);
                    if (CGEventGetIntegerValueField(e,kCGEventSourceUnixProcessID)<=0 &&
                        [app acceptSmartAt:now flags:CGEventGetFlags(e) mouse:unrelated]) return NULL;
                } else if (native && native.type==NSEventTypeGesture) sample(app,e,native);
            } @catch (NSException *exception) {
                [app resetInput]; app->errors++;
            }
        }
    } else if ((app->gate.count && !app->gate.blocked) || (app->gate.owned && !app->gate.cancelled)) {
        if (t==kCGEventScrollWheel) {
            if (!CGEventGetIntegerValueField(e,kCGScrollWheelEventIsContinuous) ||
                CGEventGetIntegerValueField(e,kCGScrollWheelEventMomentumPhase)) return e;
            // MayBegin can arrive just from resting two fingers on the glass.
            if ((app->gate.owned ||
                 CGEventGetIntegerValueField(e,kCGScrollWheelEventScrollPhase)==kCGScrollPhaseMayBegin) &&
                !CGEventGetIntegerValueField(e,kCGScrollWheelEventPointDeltaAxis1) &&
                !CGEventGetIntegerValueField(e,kCGScrollWheelEventPointDeltaAxis2) &&
                !CGEventGetDoubleValueField(e,kCGScrollWheelEventFixedPtDeltaAxis1) &&
                !CGEventGetDoubleValueField(e,kCGScrollWheelEventFixedPtDeltaAxis2)) return e;
        }
        if (app->gate.owned && !app->gate.cancelled) {
            app->gestureCancels++; app->gate.cancelled=true;
        }
        blockGesture(&app->gate);
    }
    return e;
}
static void finishClick(SnipTouch *app,Point2 p,double now) {
    Gate *g=&app->gate;
    if (!g->owned) return;
    if (app->provisional) g->cancelled=true;
    [app cancelRelease]; [app forgetPress];
    app->released++;
    if (releaseClick(g,p,now)) {
        queueSnip(app);
    } else if (g->cancelled) app->moved++;
    else if (now-g->downTime>=.90) app->held++;
}
static bool matchesClick(uint64_t down,uint64_t next) { return down==next; }
static bool canRecoverSecondDown(SnipTouch *app,Point2 point,double now,uint64_t sender,CGEventFlags flags) {
    Gate *g=&app->gate;
    if (!g->owned || !twice(g) || light(g) || g->firstTime || g->blocked ||
        g->cancelled || app->resting || ![app canRequest] || (flags&modifiers) ||
        (sender && matchesClick(app->clickNumber,sender)) || g->count!=needed(g) ||
        g->device!=g->downDevice || now-g->downTime<.055 || now-g->downTime>.48 ||
        !(dist2(g->cursor,point)<=81)) return false;
    [app cancelRelease]; [app forgetPress];
    // No up arrived. A new physical down proves that the first press ended.
    // Use its original timestamp to avoid inventing a longer click interval.
    releaseClick(g,point,g->downTime);
    app->recovered++; app->released++;
    return g->firstTime>0;
}
static CGEventRef intercept(CGEventTapProxy proxy,CGEventType type,CGEventRef e,void *context) {
    SnipTouch *app=(__bridge SnipTouch *)context;
    Gate *g=&app->gate;
    if (disabled(type)) { [app tapDisabled:type]; return e; }
    if (!e || app->paused) return e;
    if (type!=kCGEventLeftMouseDown && type!=kCGEventLeftMouseUp && type!=kCGEventLeftMouseDragged)
        return observe(proxy,type,e,context);
    // If the missing contact never returns, restore the ordinary click.
    bool restoreClick=type==kCGEventLeftMouseUp && app->provisional && g->owned &&
                      !g->cancelled && matchesClick(app->clickNumber,clickNumberOf(e));
    // Quartz delivers a down sent via this proxy before the returned drag.
    // The event number only matches on down/up, not on the drag itself.
    if ((type==kCGEventLeftMouseDragged || restoreClick) && app->savedDown && (g->owned || app->tail) &&
        CGEventGetIntegerValueField(e,kCGEventSourceUnixProcessID)<=0) {
        CGPoint point=CGEventGetLocation(e);
        if (!restoreClick && dist2(g->cursor,(Point2){point.x,point.y})<4.) return NULL;
        CGEventRef down=app->savedDown; app->savedDown=NULL;
        [app cancelRelease];
        g->owned=false; g->cancelled=true; app->tail=false;
        app->provisional=false; blockGesture(g);
        if (restoreClick) app->pairReturned++; else app->dragPasses++;
        CGEventTapPostEvent(proxy,down);
        CFRelease(down);
        return e;
    }
    if (app->tail && CGEventGetIntegerValueField(e,kCGEventSourceUnixProcessID)<=0 &&
        [app consumeTail:clickNumberOf(e) type:type]) return NULL;
    if (type==kCGEventLeftMouseDown) {
        bool provisional=false;
        if (app->pairUntil) {
            provisional=!g->owned && g->mode==0 && g->count==1 && nowTime()<=app->pairUntil &&
                CGEventGetIntegerValueField(e,kCGMouseEventSubtype)==NSEventSubtypeTouch;
            app->pairUntil=0; app->remainingFinger=nil;
        }
        if (!g->owned && g->count!=needed(g) && !provisional) {
            // Never delay a single-finger click to wait for a second finger.
            if (g->mode==0 && g->count<2 &&
                CGEventGetIntegerValueField(e,kCGMouseEventSubtype)==NSEventSubtypeTouch &&
                CGEventGetIntegerValueField(e,kCGEventSourceUnixProcessID)<=0) {
                app->shortPairs++; app->lastShortPair=nowTime();
            }
            return e;
        }
        if (!g->owned && (g->blocked || app->resting || app->busy)) {app->blockedClicks++;return e;}
        if (CGEventGetIntegerValueField(e,kCGEventSourceUnixProcessID)>0) return e;
        double now=nowTime();
        if (g->owned) {
            uint64_t src=clickNumberOf(e);
            if (src && matchesClick(app->clickNumber,src)) return e;
            CGPoint q=CGEventGetLocation(e);
            if (!canRecoverSecondDown(app,(Point2){q.x,q.y},now,src,CGEventGetFlags(e))) {
                [app cancelRelease]; [app forgetPress]; g->owned=false; app->missedUp++;
                blockGesture(g); return e;
            }
        }
        if (![app canRequest]) return e;
        if (CGEventGetFlags(e)&modifiers) {app->modified++;return e;}
        uint64_t sender=clickNumberOf(e);
        int64_t subtype=CGEventGetIntegerValueField(e,kCGMouseEventSubtype);
        if (!acceptClickSubtype(subtype)) {app->rejectedSource++;return e;}
        bool touch=subtype==NSEventSubtypeTouch;
        if (g->repeatArmed && (!touch || !sender || sender==app->clickNumber)) return e;
        CGPoint p=CGEventGetLocation(e);
        if (!acquirePress(g,(Point2){p.x,p.y},now,touch,provisional)) {app->staleClicks++;return e;}
        app->savedDown=CGEventCreateCopy(e);
        if (!app->savedDown) {g->owned=false; blockGesture(g); return e;}
        app->provisional=provisional;
        if (provisional) app->pairChecks++;
        if (touch) {
            app->touchClicks++;
            if (g->mode==0 && now-g->lastFrame>=.135) app->stablePresses++;
        }
        app->clickNumber=sender;
        app->clicks++;
        [app armRelease];
        return NULL;
    }
    // Ordinary drags and releases don't require timestamps or HID lookup.
    if (!g->owned || CGEventGetIntegerValueField(e,kCGEventSourceUnixProcessID)>0 ||
        (type==kCGEventLeftMouseUp && !matchesClick(app->clickNumber,clickNumberOf(e)))) return e;
    CGPoint q=CGEventGetLocation(e);
    if (type==kCGEventLeftMouseDragged) {
        checkMovement(g,(Point2){q.x,q.y}); return NULL;
    }
    if (type==kCGEventLeftMouseUp) {
        finishClick(app,(Point2){q.x,q.y},nowTime()); return NULL;
    }
    return e;
}
static bool connected(CFMachPortRef port) {
    return port && CFMachPortIsValid(port) && CGEventTapIsEnabled(port);
}
static void removeTap(CFMachPortRef *port, CFRunLoopSourceRef *source) {
    if (*source) {
        CFRunLoopRemoveSource(CFRunLoopGetMain(),*source,kCFRunLoopCommonModes);
        CFRelease(*source); *source=NULL;
    }
    if (*port) { CFMachPortInvalidate(*port); CFRelease(*port); *port=NULL; }
}
static bool installTap(CFMachPortRef *port,CFRunLoopSourceRef *source, CGEventMask mask,CGEventTapCallBack callback,void *ctx,bool listenOnly) {
    *port=CGEventTapCreate(kCGSessionEventTap,listenOnly?kCGTailAppendEventTap:kCGHeadInsertEventTap,
        listenOnly?kCGEventTapOptionListenOnly:kCGEventTapOptionDefault,mask,callback,ctx);
    if (!*port) return false;
    *source=CFMachPortCreateRunLoopSource(kCFAllocatorDefault,*port,0);
    if (!*source) {removeTap(port,source);return false;}
    CFRunLoopAddSource(CFRunLoopGetMain(),*source,kCFRunLoopCommonModes);
    CGEventTapEnable(*port,true);
    return CGEventTapIsEnabled(*port);
}
@implementation SnipTouch
-(NSMenuItem *)entry:(NSString *)label action:(SEL)action {
    NSMenuItem *item=[[NSMenuItem alloc] initWithTitle:label action:action keyEquivalent:@""];
    item.target=self;
    [self.item.menu addItem:item];return item;
}
// Mode selection and icon visibility are the only persistent user choices.
static NSString *const presetNames[]={
    @"双指按压一次", @"双指按压两次", @"双指轻点一次", @"双指轻点两次",
    @"三指按压一次", @"三指按压两次", @"三指轻点一次", @"三指轻点两次",
    @"四指按压一次", @"四指按压两次", @"四指轻点一次", @"四指轻点两次"
};
static BOOL menuInChinese(void) {
    static BOOL zh;
    static dispatch_once_t once;
    dispatch_once(&once,^{ zh=[NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"]; });
    return zh;
}
static NSString *STText(NSString *zh, NSString *en) { return menuInChinese()?zh:en; }
static NSString *displayMode(unsigned index, BOOL zh) {
    static NSString *const names[]={
        @"2-finger click", @"2-finger double click", @"2-finger tap", @"2-finger double tap",
        @"3-finger click", @"3-finger double click", @"3-finger tap", @"3-finger double tap",
        @"4-finger click", @"4-finger double click", @"4-finger tap", @"4-finger double tap"
    };
    return zh?presetNames[index]:names[index];
}
-(NSUserDefaults *)preferences {return NSUserDefaults.standardUserDefaults;}
-(void)loadMode {
    NSString *name=[[self preferences] stringForKey:@"GesturePreset"];
    gate.mode=0;
    for (unsigned i=0;i<12;i++) if ([name isEqual:presetNames[i]]) { gate.mode=i; break; }
}
-(void)selectMode:(unsigned)mode {
    if (mode>=12 || mode==gate.mode) return;
    [self shutdown];
    gate.mode=mode; retryStep=0;
    [[self preferences] setObject:presetNames[mode] forKey:@"GesturePreset"];
    [self update];
}
-(void)choosePreset:(NSMenuItem *)sender { [self selectMode:(unsigned)sender.tag]; }
-(BOOL)acceptSmartAt:(double)now flags:(CGEventFlags)flags mouse:(BOOL)mouse {
    if (gate.mode!=3 || !snipAvailable || [self suspended] || mouse || (flags&modifiers)) return NO;
    // The raw lift and Apple's smartMagnify may describe the same gesture.
    // Suppress the native zoom once and never issue two commands for one tap.
    if (!cooled(&gate,now)) return YES;
    if (busy) return NO;
    gate.firstTime=0; gate.lastShot=now;
    smart++; queueSnip(self); return YES;
}
-(void)makePresetMenu {
    self.presets=[self entry:STText(@"截图手势",@"Screenshot Gesture") action:nil];
    NSMenu *menu=[[NSMenu alloc] initWithTitle:STText(@"截图手势",@"Screenshot Gesture")];
    menu.autoenablesItems=NO;
    self.presets.submenu=menu;
    NSArray *hints=@[STText(@"双指 · 注意智能缩放和辅助点按",@"Two fingers · Check Smart Zoom and secondary click"), STText(@"三指 · 注意三指拖移和查询",@"Three fingers · Check drag and Look Up"), STText(@"四指 · 注意切换桌面和调度中心",@"Four fingers · Check Spaces and Mission Control")];
    for (int i=0;i<12;i++) {
        if (i%4==0) {
            if (i) [menu addItem:NSMenuItem.separatorItem];
            NSMenuItem *header=[menu addItemWithTitle:hints[i/4] action:nil keyEquivalent:@""];
            header.enabled=NO; header.tag=-1;
        }
        NSString *name=displayMode(i,menuInChinese());
        if (i==0) name=[name stringByAppendingString:STText(@"  ·  默认",@"  ·  Default")];
        if (i==3) name=[name stringByAppendingString:STText(@"  ·  替代智能缩放",@"  ·  Replaces Smart Zoom")];
        NSMenuItem *option=[menu addItemWithTitle:name action:@selector(choosePreset:) keyEquivalent:@""];
        option.target=self; option.tag=i;
    }
}
-(void)setIconHidden:(BOOL)hidden {
    [[self preferences] setBool:hidden forKey:@"HideMenuIcon"];
    self.item.visible=!hidden;
    if (!hidden) [self refresh];
}
-(void)hideRequested:(id)sender {
    // Defer removing the status item until menu tracking has returned.
    dispatch_async(dispatch_get_main_queue(),^{ [self setIconHidden:YES]; });
}
-(BOOL)suspended { return paused || asleep || inactive || quitting; }
-(BOOL)canRequest { return snipAvailable && !busy && ![self suspended]; }
-(void)cancelRelease {
    if (_releaseTimer) {dispatch_source_cancel(_releaseTimer); self.releaseTimer=nil;}
}
-(void)armRelease {
    [self cancelRelease];
    self.releaseTimer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_main_queue());
    __weak SnipTouch *weakSelf=self;
    double started=gate.downTime;
    dispatch_source_set_event_handler(_releaseTimer,^{
        SnipTouch *s=weakSelf;
        if (s && s->gate.downTime==started) [s checkRelease];
    });
    dispatch_source_set_timer(_releaseTimer,dispatch_time(DISPATCH_TIME_NOW,150*NSEC_PER_MSEC),
                              DISPATCH_TIME_FOREVER,15*NSEC_PER_MSEC);
    dispatch_resume(_releaseTimer);
}
-(void)forgetPress {
    provisional=false;
    if (savedDown) {CFRelease(savedDown); savedDown=NULL;}
}
-(void)dealloc { if (savedDown) CFRelease(savedDown); }
-(void)holdTail {
    [self cancelRelease]; gate.owned=false;
    tail=true; tailNumber=clickNumber; missedUp++;
}
-(BOOL)consumeTail:(uint64_t)source type:(CGEventType)type {
    if (!tail) return NO;
    if (type==kCGEventLeftMouseDown) { tail=false; [self forgetPress]; return NO; }
    if (!matchesClick(tailNumber,source)) return NO;
    if (type==kCGEventLeftMouseDragged) return YES;
    tail=false; [self forgetPress];
    return type==kCGEventLeftMouseUp;
}
-(void)checkRelease {
    if (!gate.owned) { [self cancelRelease]; return; }
    double now=nowTime(), elapsed=now-gate.downTime;
    if (elapsed>=1.1 || elapsed<0.) {
        [self holdTail];
        blockGesture(&gate); return;
    }
    if (!CGEventSourceButtonState(kCGEventSourceStateHIDSystemState,kCGMouseButtonLeft)) {
        recovered++;
        CGEventRef snapshot=CGEventCreate(NULL);
        Point2 point={NAN,NAN};
        if (snapshot) {
            CGPoint p=CGEventGetLocation(snapshot);
            CFRelease(snapshot);
            point=(Point2){p.x,p.y};
        }
        finishClick(self,point,now); return;
    }
    // Only a click still physically held can request another one-shot check.
    int ms=elapsed<.30?200:elapsed<.60?320:500;
    if (_releaseTimer) dispatch_source_set_timer(_releaseTimer,dispatch_time(DISPATCH_TIME_NOW,ms*NSEC_PER_MSEC),
                                                  DISPATCH_TIME_FOREVER,20*NSEC_PER_MSEC);
}
-(void)resetInput {
    generation++;
    [self cancelRelease]; [self forgetPress]; lastShortPair=0;
    pairUntil=0; remainingFinger=nil;
    gate=(Gate){.mode=gate.mode};
    for (int i=0;i<4;i++) identities[i]=nil;
    resting=false; clickNumber=0;
    tail=false; tailNumber=0;
}
-(void)cancelRetry {
    if (_retryTimer) {dispatch_source_cancel(_retryTimer);self.retryTimer=nil;}
}
-(void)scheduleRetry {
    static const unsigned delay[]={1,2,4,8,16};
    if (_retryTimer || retryStep>=sizeof(delay)/sizeof(delay[0]) || [self suspended]) return;
    self.retryTimer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_main_queue());
    __weak SnipTouch *weakSelf=self;
    uint64_t token=generation;
    dispatch_source_set_event_handler(_retryTimer,^{
        SnipTouch *s=weakSelf;
        if (!s || s->generation!=token) return;
        [s cancelRetry]; [s update];
    });
    uint64_t ns=(uint64_t)delay[retryStep++]*NSEC_PER_SEC;
    dispatch_source_set_timer(_retryTimer,dispatch_time(DISPATCH_TIME_NOW,ns),
                              DISPATCH_TIME_FOREVER,150*NSEC_PER_MSEC);
    dispatch_resume(_retryTimer);
}
-(void)shutdown {
    [self cancelRetry];
    [self resetInput];
    removeTap(&active,&activeSource);
}
-(void)tapDisabled:(CGEventType)type {
    [self resetInput];
    if (type==kCGEventTapDisabledByUserInput) paused=true;
    else timeouts++;
    if (!active) return;
    if (![self suspended] && snipAvailable) {
        if (active && CFMachPortIsValid(active)) CGEventTapEnable(active,true);
    }
    uint64_t token=generation;
    dispatch_async(dispatch_get_main_queue(),^{ if (self->generation==token) [self update]; });
}
-(void)refresh {
    bool trusted=AXIsProcessTrusted();
    if (_setup.visible) [_setup refreshWithTrusted:trusted snipaste:snipAvailable];
    bool ready=connected(active);
    NSString *label=paused?STText(@"已暂停",@"Paused"):!trusted?STText(@"等待系统授权",@"Waiting for permission"):!snipAvailable?(target?STText(@"未通过 Snipaste 身份检查",@"Snipaste identity check failed"):STText(@"等待 Snipaste 启动",@"Waiting for Snipaste")):
        !ready?STText(@"未连接，点按下方重新检查",@"Disconnected. Recheck below."):busy && _stalled && !_commandTimer?
        STText(@"Snipaste 没有响应，请检查应用",@"Snipaste is not responding"):displayMode(gate.mode,menuInChinese());
    for (NSMenuItem *opt in self.presets.submenu.itemArray) {
        if (opt.action==@selector(choosePreset:)) opt.state=opt.tag==gate.mode?NSControlStateValueOn:NSControlStateValueOff;
    }
    self.status.title=label;
    self.toggle.title=paused?STText(@"恢复 SnipTouch",@"Resume SnipTouch"):STText(@"暂停 SnipTouch",@"Pause SnipTouch");
    self.auth.hidden=trusted && (ready||!snipAvailable||paused);
    self.auth.title=trusted?STText(@"重新检查权限和手势",@"Recheck Access and Gestures"):STText(@"允许设备控制并重新检查…",@"Request Access and Recheck…");
    self.test.title=STText(@"直接调用 Snipaste 测试",@"Test Snipaste");
    self.test.enabled=trusted && [self canRequest];
    self.diag.title=[NSString stringWithFormat:STText(@"识别 %u 次   调用 %u 次   失败 %u 次",@"Recognized %u   Launched %u   Errors %u"),clicks+taps+smart,shots,errors];
    self.item.button.toolTip=[STText(@"SnipTouch · ",@"SnipTouch · ") stringByAppendingString:label];
    self.item.button.image=[NSImage imageWithSystemSymbolName:paused?@"pause.circle":ready?@"camera.viewfinder":@"exclamationmark.circle" accessibilityDescription:STText(@"SnipTouch",@"SnipTouch")];
}
-(void)watchExit:(pid_t)pid {
    if (_exitWatch) {dispatch_source_cancel(_exitWatch); self.exitWatch=nil;}
    if (pid<=0) return;
    self.exitWatch=dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC,(uintptr_t)pid,
                                          DISPATCH_PROC_EXIT,dispatch_get_main_queue());
    if (!_exitWatch) return;
    __weak SnipTouch *weakSelf=self;
    dispatch_source_set_event_handler(_exitWatch,^{
        SnipTouch *s=weakSelf;
        if (!s || s->quitting || s->target!=pid) return;
        [s watchExit:0];
        s->target=0; s->snipAvailable=false;
        [s shutdown];
        [s update];
    });
    dispatch_resume(_exitWatch);
}
-(void)update {
    if (quitting) return;
    if ([self suspended]) { [self shutdown]; [self refresh]; return; }
    pid_t pid=selectTarget(snipAvailable?target:0,targetPID());
    if (pid!=target || !snipAvailable || !unchanged(&verified)) {
        [self shutdown];
        target=pid;
        snipAvailable=pid && fingerprint(&verified) && validTarget(pid) && unchanged(&verified) && runningTarget(pid);
        [self watchExit:snipAvailable?pid:0];
    }
    if (!snipAvailable || !AXIsProcessTrusted()) {
        [self shutdown];
        if (pid && !snipAvailable) [self scheduleRetry];
    } else if (!connected(active)) {
        [self shutdown];
        CGEventMask watches=NSEventMaskGesture|NSEventMaskMagnify|NSEventMaskSwipe|NSEventMaskRotate|NSEventMaskScrollWheel;
        CGEventMask clicksMask=NSEventMaskLeftMouseDown|NSEventMaskLeftMouseDragged|NSEventMaskLeftMouseUp;
        bool ok;
        if (light(&gate)) {
            watches|=NSEventMaskLeftMouseDown|NSEventMaskRightMouseDown;
            if (gate.mode==3) watches|=NSEventMaskSmartMagnify;
            ok=installTap(&active,&activeSource,watches,observe,(__bridge void *)self,gate.mode!=3);
        } else {
            // One FIFO for touch frames and presses preserves delivery order.
            ok=installTap(&active,&activeSource,watches|clicksMask,intercept,(__bridge void *)self,false);
        }
        if (!ok) {
            [self shutdown]; [self scheduleRetry];
        } else retryStep=0;
    }
    [self refresh];
}
-(void)cancelCommandTimer {
    if (_commandTimer) {dispatch_source_cancel(_commandTimer); self.commandTimer=nil;}
}
-(void)commandTimedOut:(NSTask *)task {
    if (!task || _task!=task) return;
    [self cancelCommandTimer];
    errors++;
    // Never kill Snipaste. The command can itself become the new resident
    // app if the existing instance exits just before launch.
    if (!_stalled) {
        self.stalled=task; self.task=nil; busy=false;
    }
}
-(void)commandFinished:(NSTask *)task failed:(BOOL)failed {
    if (!task) return;
    if (_stalled==task) {
        self.stalled=nil;
        if (_task && !_commandTimer) {
            self.stalled=_task; self.task=nil; busy=false;
        }
    } else if (task==_task) {
        if (failed && _commandTimer) errors++;
        [self cancelCommandTimer];
        self.task=nil; busy=false;
    }
}
-(void)startTracking:(NSTask *)task {
    self.task=task; busy=true;
    self.commandTimer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_main_queue());
    __weak SnipTouch *weakSelf=self;
    dispatch_source_set_event_handler(_commandTimer,^{ [weakSelf commandTimedOut:task]; });
    dispatch_source_set_timer(_commandTimer,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),
                              DISPATCH_TIME_FOREVER,250*NSEC_PER_MSEC);
    dispatch_resume(_commandTimer);
}
-(void)snip {
    if (![self canRequest]) return;
    if (!runningTarget(target) || !unchanged(&verified) || !AXIsProcessTrusted()) {
        [self update]; return;
    }
    NSTask *t=[NSTask new];
    t.executableURL=[NSURL fileURLWithPath:Executable];
    t.arguments=@[@"snip"];
    t.standardInput=NSFileHandle.fileHandleWithNullDevice;
    t.standardOutput=NSFileHandle.fileHandleWithNullDevice;
    t.standardError=NSFileHandle.fileHandleWithNullDevice;
    __weak SnipTouch *weakSelf=self;
    t.terminationHandler=^(NSTask *task) {
        dispatch_async(dispatch_get_main_queue(),^{
            [weakSelf commandFinished:task failed:task.terminationStatus!=0];
        });
    };
    if ([t launchAndReturnError:nil]) { [self startTracking:t]; shots++; }
    else { errors++; [self update]; }
}
-(void)showSetup:(id)sender {
    if (!_setup) {
        self.setup=[STSetupController new];
        __weak SnipTouch *weakSelf=self;
        _setup.requestAccess=^{ [weakSelf request:nil]; };
    }
    [_setup refreshWithTrusted:AXIsProcessTrusted() snipaste:snipAvailable];
    [_setup show];
}
-(void)showLicense:(id)sender {
    NSURL *file=[NSBundle.mainBundle URLForResource:@"License" withExtension:@"txt"];
    if (file) [NSWorkspace.sharedWorkspace openURL:file];
}
-(void)request:(id)sender {
    if (!AXIsProcessTrusted()) {
        NSDictionary *opt=@{(__bridge NSString *)kAXTrustedCheckOptionPrompt:@YES};
        AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)opt);
    }
    [self update];
}
-(void)trySnip:(id)sender {
    if (![self canRequest]) return;
    uint64_t token=generation;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,180*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if (token==self->generation && [self canRequest]) [self snip];
    });
}
-(void)togglePause:(id)sender {
    paused=!paused; retryStep=0;
    if (paused) { [self shutdown]; [self refresh]; }
    else [self update];
}
-(void)quitApp:(id)sender { [NSApp terminate:self]; }
-(void)menuWillOpen:(NSMenu *)menu { [self update]; }
-(BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)flag {
    if (!self.item.visible) [self setIconHidden:NO];
    retryStep=0; [self update];
    if (_item.visible && !flag && app==NSApp && NSApp != nil) [self showSetup:nil];
    return YES;
}
-(void)changed:(NSNotification *)note {
    NSString *name=note.name;
    if ([name isEqual:NSWorkspaceDidDeactivateApplicationNotification]) {
        NSRunningApplication *app=note.userInfo[NSWorkspaceApplicationKey];
        if (![app.bundleIdentifier isEqual:@"com.apple.systempreferences"]) return;
    } else if ([name isEqual:NSWorkspaceWillSleepNotification]) asleep=true;
    else if ([name isEqual:NSWorkspaceSessionDidResignActiveNotification]) inactive=true;
    else if ([name isEqual:NSWorkspaceDidWakeNotification]) asleep=false;
    else if ([name isEqual:NSWorkspaceSessionDidBecomeActiveNotification]) inactive=false;
    if ([self suspended]) { [self shutdown]; return; }
    retryStep=0; [self update];
}
static char workspaceContext;
-(void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object
                        change:(NSDictionary *)change context:(void *)context {
    if (context!=&workspaceContext) {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];return;
    }
    // UIElement apps (including Snipaste) do not post ordinary app launch notifications.
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(),^{ [self applicationsChanged]; });
    } else [self applicationsChanged];
}
-(void)applicationsChanged {
    if (checking || _exitWatch || [self suspended]) return;
    checking=true;
    dispatch_async(dispatch_get_main_queue(),^{
        self->checking=false;
        if (![self suspended] && targetPID()!=self->target) {
            self->retryStep=0; [self update];
        }
    });
}
-(void)applicationDidFinishLaunching:(NSNotification *)note {
    [self loadMode];
    self.item=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    self.item.menu=[NSMenu new];
    self.item.menu.delegate=self;
    self.item.menu.autoenablesItems=NO;
    self.status=[self entry:STText(@"SnipTouch",@"SnipTouch") action:nil];self.status.enabled=NO;
    self.diag=[self entry:STText(@"状态",@"Status") action:nil];self.diag.enabled=NO;
    [self.item.menu addItem:NSMenuItem.separatorItem];
    [self makePresetMenu];
    [self entry:STText(@"设置与使用说明…",@"Setup & Help…") action:@selector(showSetup:)];
    self.auth=[self entry:STText(@"权限",@"Access") action:@selector(request:)];
    self.test=[self entry:STText(@"测试",@"Test") action:@selector(trySnip:)];
    self.toggle=[self entry:STText(@"暂停",@"Pause") action:@selector(togglePause:)];
    [self.item.menu addItem:NSMenuItem.separatorItem];
    self.hideIcon=[self entry:STText(@"隐藏菜单栏图标",@"Hide Menu Bar Icon") action:@selector(hideRequested:)];
    NSMenuItem *hint=[self entry:STText(@"重新打开 SnipTouch 可显示图标",@"Reopen SnipTouch to restore the icon") action:nil]; hint.enabled=NO;
    [self.item.menu addItem:NSMenuItem.separatorItem];
    [self entry:STText(@"软件许可与限制…",@"License & Restrictions…") action:@selector(showLicense:)];
    [self entry:STText(@"退出 SnipTouch",@"Quit SnipTouch") action:@selector(quitApp:)];
    self.item.visible=![[self preferences] boolForKey:@"HideMenuIcon"];
    NSNotificationCenter *nc=NSWorkspace.sharedWorkspace.notificationCenter;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(changed:)
        name:NSApplicationDidBecomeActiveNotification object:NSApp];
    [NSWorkspace.sharedWorkspace addObserver:self forKeyPath:@"runningApplications" options:0 context:&workspaceContext];
    for (NSString *name in @[NSWorkspaceDidDeactivateApplicationNotification,NSWorkspaceDidWakeNotification,NSWorkspaceWillSleepNotification,
             NSWorkspaceSessionDidBecomeActiveNotification,NSWorkspaceSessionDidResignActiveNotification])
        [nc addObserver:self selector:@selector(changed:) name:name object:nil];
    // On-demand local diagnostics. No event stream or persistent history.
    signal(SIGUSR1,SIG_IGN);
    self.statsSource=dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL,SIGUSR1,0,dispatch_get_main_queue());
    __weak SnipTouch *weakSelf=self;
    dispatch_source_set_event_handler(self.statsSource,^{
        SnipTouch *s=weakSelf;
        if (!s) return;
        NSString *info=[NSString stringWithFormat:@"trusted=%d active=%d snipaste=%d paused=%d pairs=%u matched=%u requests=%u errors=%u released=%u moved=%u held=%u noUp=%u recovered=%u sourceSkipped=%u pending=%d busy=%d timeout=%u timer=%d retry=%d mode=%u taps=%u smart=%u icon=%d\n",
           AXIsProcessTrusted(),connected(s->active),s->snipAvailable,s->paused,s->pairs,s->clicks,s->shots,s->errors,
           s->released,s->moved,s->held,s->missedUp,s->recovered,s->rejectedSource,s->gate.owned,s->busy,s->timeouts,!!s.releaseTimer,!!s.retryTimer,s->gate.mode,s->taps,s->smart,s.item.visible];
        info=[info stringByAppendingFormat:@"touchClicks=%u modified=%u staleClicks=%u blockedClicks=%u dragPasses=%u gestureCancels=%u stablePresses=%u shortPairs=%u latePairs=%u\n",
              s->touchClicks,s->modified,s->staleClicks,s->blockedClicks,s->dragPasses,s->gestureCancels,s->stablePresses,s->shortPairs,s->latePairs];
        info=[info stringByAppendingFormat:@"pairChecks=%u pairConfirmed=%u pairReturned=%u\n",
              s->pairChecks,s->pairConfirmed,s->pairReturned];
        NSString *path=[NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"SnipTouch-%d.status",getpid()]];
        [info writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    });
    dispatch_resume(self.statsSource);
    [self update];
    NSUserDefaults *prefs=[self preferences];
    if (![prefs boolForKey:@"HasShownSetup"]) {
        [self showSetup:nil];
        [prefs setBool:YES forKey:@"HasShownSetup"];
    }
}
-(void)applicationWillTerminate:(NSNotification *)notification {
    quitting=true;
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [self watchExit:0];
    [self cancelCommandTimer];
    [self shutdown];
    [NSWorkspace.sharedWorkspace removeObserver:self forKeyPath:@"runningApplications" context:&workspaceContext];
    dispatch_source_cancel(self.statsSource);
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    [NSStatusBar.systemStatusBar removeStatusItem:self.item];
    NSString *infoPath=[NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"SnipTouch-%d.status",getpid()]];
    unlink(infoPath.fileSystemRepresentation);
}
@end
int main(int argc,const char *argv[]) {
    @autoreleasepool {
        NSApplication *app=[NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) SnipTouch *delegate=[SnipTouch new];
        app.delegate=delegate;
        [app run];
    }
    return 0;
}
