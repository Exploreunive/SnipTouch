#import "TargetMonitor.h"

static char listContext;
static NSString *const listKey=@"runningApplications";

@implementation STTargetMonitor {
    NSObject *_workspace;
    pid_t (^_lookup)(void);
    BOOL (^_running)(pid_t);
    dispatch_block_t _change;
    dispatch_source_t _exitWatch;
    pid_t _pid;
    BOOL _observing, _queued;
    uint64_t _generation;
}
- (instancetype)initWithWorkspace:(NSObject *)workspace
                           lookup:(pid_t (^)(void))lookup
                        isRunning:(BOOL (^)(pid_t))running
                         onChange:(dispatch_block_t)handler {
    if ((self=[super init])) {
        _workspace=workspace;
        _lookup=[lookup copy];
        _running=[running copy];
        _change=[handler copy];
    }
    return self;
}
- (void)observeList:(BOOL)enable {
    if (_observing==enable) return;
    _observing=enable;
    if (enable) [_workspace addObserver:self forKeyPath:listKey options:0 context:&listContext];
    else [_workspace removeObserver:self forKeyPath:listKey context:&listContext];
}
- (void)stop {
    _generation++;
    if (_exitWatch) {dispatch_source_cancel(_exitWatch); _exitWatch=nil;}
    _pid=0; _queued=NO;
    [self observeList:NO];
}
- (void)dealloc {
    if (_exitWatch) dispatch_source_cancel(_exitWatch);
    if (_observing) [_workspace removeObserver:self forKeyPath:listKey context:&listContext];
}
- (void)targetExited:(uint64_t)token {
    if (token!=_generation || !_exitWatch) return;
    [self stop];
    [self observeList:YES];
    _change();
}
- (pid_t)resolve {
    if (_exitWatch && _running(_pid)) return _pid;
    if (_exitWatch) [self stop];
    // Subscribe before lookup so a menu bar app starting now cannot be missed.
    [self observeList:YES];
    _pid=_lookup();
    if (_pid<=0) return 0;
    _exitWatch=dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC,(uintptr_t)_pid,
                                      DISPATCH_PROC_EXIT,dispatch_get_main_queue());
    if (!_exitWatch) return _pid; // Keep the list observer as the fallback.
    uint64_t token=++_generation;
    _queued=NO;
    __weak STTargetMonitor *weakSelf=self;
    dispatch_source_set_event_handler(_exitWatch,^{[weakSelf targetExited:token];});
    // Registration is asynchronous. Only retire the broad subscription after
    // the per-process watcher is ready and the target still has the expected path.
    dispatch_source_set_registration_handler(_exitWatch,^{
        STTargetMonitor *s=weakSelf;
        if (!s || token!=s->_generation) return;
        if (s->_running(s->_pid)) [s observeList:NO];
        else [s targetExited:token];
    });
    dispatch_resume(_exitWatch);
    return _pid;
}
- (void)listChanged {
    if (!_observing || _exitWatch || _queued) return;
    _queued=YES;
    uint64_t token=_generation;
    dispatch_async(dispatch_get_main_queue(),^{
        if (self->_generation!=token) return;
        self->_queued=NO;
        if (self->_observing && !self->_exitWatch && self->_lookup()!=self->_pid)
            self->_change();
    });
}
- (void)observeValueForKeyPath:(NSString *)key ofObject:(id)obj
                        change:(NSDictionary *)change context:(void *)context {
    if (context!=&listContext) {
        [super observeValueForKeyPath:key ofObject:obj change:change context:context];
        return;
    }
    if (NSThread.isMainThread) [self listChanged];
    else dispatch_async(dispatch_get_main_queue(),^{[self listChanged];});
}
@end
