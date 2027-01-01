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
    bool blocked, owned, cancelled, reached;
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
static inline bool cooled(const Gate *g,double now) {
    return g->lastShot==0 || now-g->lastShot>0.48;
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
    expireClick(g,now);
    if (g->owned && count && device!=g->downDevice) return false;
    const int wanted=needed(g);
    if (!count) {
        bool fire=false;
        if (light(g) && g->count) {
            if (g->reached && !g->blocked && now-g->startTime<=.29)
                fire=completeStroke(g,now,g->device,anchor(g));
            else g->firstTime=0;
        }
        g->count=0; g->blocked=g->reached=false; g->device=0; g->lastFrame=now;
        return fire;
    }
    if (g->count && g->device!=device) {
        g->count=0; g->blocked=g->reached=false; g->firstTime=0;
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
static inline bool eligible(const Gate *g,double now) {
    if (light(g) || g->mode>=12 || g->count!=needed(g) || g->blocked || g->owned ||
        !isfinite(now) || now<g->lastFrame || !cooled(g,now)) return false;
    return now-g->lastFrame<.135 ||
        (twice(g) && g->firstTime>0 && now-g->firstTime<.48 && g->device==g->firstDevice);
}
static inline bool acquireClick(Gate *g,Point2 p,double now,bool deviceOK,bool modifiers,bool running) {
    if (!eligible(g,now) || !deviceOK || modifiers || !running ||
        !isfinite(p.x) || !isfinite(p.y)) return false;
    g->cursor=p; g->owned=true; g->cancelled=false; g->downTime=now;
    g->downDevice=g->device; g->downOrigin=anchor(g);
    return true;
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
    if (g->count && (fire || !completed || !twice(g))) g->blocked=true;
    return fire;
}
