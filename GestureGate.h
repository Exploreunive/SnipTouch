#pragma once
#include <stdbool.h>
#include <math.h>
#include <stdint.h>

typedef struct { double x,y; } Point2;
// Preset 0 is the original two-finger single press. One state machine runs.
typedef struct {
    Point2 origin[4], cursor, pairOrigin, downOrigin;
    int count;
    unsigned mode;
    bool blocked, owned, cancelled, reached, touchPress, repeatArmed;
    double lastFrame, downTime, lastShot, startTime, firstTime;
    uint64_t device, downDevice, firstDevice;
} Gate;
static inline int needed(const Gate *g) {return 2+(int)(g->mode/4);}
static inline bool light(const Gate *g) {return (g->mode&2)!=0;}
static inline bool twice(const Gate *g) {return (g->mode&1)!=0;}
static inline bool validContact(Point2 p) {
    return p.x>=0 && p.x<=1 && p.y>=0 && p.y<=1;
}
static inline double dist2(Point2 a,Point2 b) {
    return (a.x-b.x)*(a.x-b.x)+(a.y-b.y)*(a.y-b.y);
}
static inline void blockGesture(Gate *g) {
    if (g->count) g->blocked=true;
    // A trailing scroll during pressure release must not cancel the click.
    if (!g->owned) g->firstTime=0;
}
static inline void expireClick(Gate *g,double now) {
    if (g->owned && now-g->downTime>=1.1) {
        g->owned=false; g->cancelled=true;
        blockGesture(g);
    }
}
static inline bool readyForStroke(const Gate *g,double now,bool touch) {
    return g->lastShot==0 || now-g->lastShot>(g->mode==0 && touch ? .25 : .48);
}
static inline bool cooled(const Gate *g,double now) {
    return readyForStroke(g,now,g->touchPress);
}
// Position independent of the order of fingers reported in two separate taps.
static inline Point2 anchor(const Gate *g) {
    Point2 left=g->origin[0];
    for (int i=1;i<needed(g);i++) if (g->origin[i].x<left.x) left=g->origin[i];
    return left;
}
static inline bool completeStroke(Gate *g,double now,uint64_t device,Point2 start) {
    if (!cooled(g,now)) return false;
    if (twice(g)) {
        double dt=now-g->firstTime;
        if (g->firstTime==0 || dt>.48 || g->firstDevice!=device || dist2(g->pairOrigin,start)>.0225) {
            g->firstTime=now; g->firstDevice=device; g->pairOrigin=start;
            return false;
        }
        if (dt<.055) return false;
    }
    g->firstTime=0; g->lastShot=now;
    return true;
}
// An entire tap is represented by one touch sequence ending at zero contacts.
// A third/fourth finger arriving or leaving late cannot turn into a shorter tap.
static inline bool contactFrame(Gate *g,int count,const Point2 *points,uint64_t device,double now) {
    if (!isfinite(now) || now<g->lastFrame || count<0 || g->mode>=12) {
        g->blocked=g->cancelled=true; g->firstTime=0;
        return false;
    }
    const int wanted=needed(g);
    // Most frames are a moving pointer or an already recognized scroll.
    // Still observe every change of count/device, release and held click.
    if (!g->owned && count>0 && count==g->count && device==g->device &&
        (g->blocked || count<wanted)) {
        g->lastFrame=now;
        if (g->blocked) g->firstTime=0;
        return false;
    }
    expireClick(g,now);
    if (g->owned && count && device!=g->downDevice) return false;
    if (!count) {
        bool fire=false;
        if (light(g) && g->count) {
            if (g->reached && !g->blocked && now-g->startTime<=.29)
                fire=completeStroke(g,now,g->device,anchor(g));
            else g->firstTime=0;
        }
        g->count=0; g->blocked=g->reached=g->repeatArmed=false; g->device=0; g->lastFrame=now;
        return fire;
    }
    if (g->count && g->device!=device) {
        g->count=0; g->blocked=g->reached=g->repeatArmed=false; g->firstTime=0;
    }
    if (!g->count) g->startTime=now;
    if (count>wanted || (count==wanted && g->count>wanted)) g->blocked=true;
    if (count==wanted && !g->blocked) {
        if (light(g) && g->reached && g->count!=wanted) g->blocked=true;
        for (int i=0;i<wanted && !g->blocked;i++) {
            if (!validContact(points[i])) g->blocked=true;
            else if (g->count!=wanted) g->origin[i]=points[i];
            else if (dist2(points[i],g->origin[i])>.000625) g->blocked=true;
        }
        g->reached=true;
    }
    if (g->blocked && !g->owned) g->firstTime=0;
    g->count=count; g->lastFrame=now; g->device=device;
    if (g->owned && count>wanted) g->cancelled=true;
    return false;
}
static inline void contacts(Gate *g,int count,Point2 a,Point2 b,uint64_t device,double now) {
    Point2 points[4]={a,b};
    contactFrame(g,count,points,device,now);
}
// A stationary trackpad can stop reporting frames before the mechanical click.
// Only extend the window for a confirmed touch click with live, unmoved contacts.
static inline bool eligiblePress(const Gate *g,double now,bool touch,bool provisional) {
    if (light(g) || g->mode>=12 || g->blocked || g->owned ||
        !isfinite(now) || now<g->lastFrame) return false;
    if (provisional) {
        if (g->mode!=0 || !touch || g->count!=1 || !g->reached) return false;
    } else if (g->count!=needed(g)) return false;
    if (!readyForStroke(g,now,touch) || (g->repeatArmed && !touch)) return false;
    if (g->mode==0 && touch && g->reached) return now-g->lastFrame<=1.20;
    return now-g->lastFrame<.135 ||
        (twice(g) && g->firstTime>0 && now-g->firstTime<.48 && g->device==g->firstDevice);
}
static inline bool eligible(const Gate *g,double now) { return eligiblePress(g,now,false,false); }
static inline bool acquirePress(Gate *g,Point2 p,double now,bool touch,bool provisional) {
    if (!eligiblePress(g,now,touch,provisional) ||
        !isfinite(p.x) || !isfinite(p.y)) return false;
    g->touchPress=touch;
    g->cursor=p; g->owned=true; g->cancelled=false; g->downTime=now;
    g->downDevice=g->device; g->downOrigin=anchor(g);
    return true;
}
static inline bool acquireClick(Gate *g,Point2 p,double now,bool deviceOK,bool modifiers,bool running) {
    return deviceOK && !modifiers && running && acquirePress(g,p,now,false,false);
}
static inline void checkMovement(Gate *g,Point2 p) {
    if (g->owned && !(dist2(g->cursor,p)<=81)) g->cancelled=true;
}
static inline bool releaseClick(Gate *g,Point2 p,double now) {
    if (!g->owned) return false;
    checkMovement(g,p);
    bool completed=!g->cancelled && now>=g->downTime && now-g->downTime<.90;
    g->owned=false;
    bool fire=completed && completeStroke(g,now,g->downDevice,g->downOrigin);
    if (!completed) g->firstTime=0;
    g->repeatArmed=fire && g->mode==0 && g->touchPress && g->count==2 &&
                   g->reached && !g->blocked && g->device==g->downDevice;
    if (g->count && !g->repeatArmed && (fire || !completed || !twice(g))) g->blocked=true;
    return fire;
}
