#import "FirstRun.h"
#import <ServiceManagement/ServiceManagement.h>
#include <assert.h>

// Inspect the detached page without exposing UI internals to the app.
@interface STSetupController (TestPage)
@property(readonly) NSWindow *window;
@property(readonly) NSButton *download, *access, *login;
@property(readonly) NSTextField *accessNote, *loginNote;
- (NSView *)buildPage;
- (void)toggleLogin:(NSButton *)sender;
@end

// Detached controls only. Never present a window, change login items,
// request system permissions or launch a browser.
@interface SetupFixture : STSetupController
@property BOOL installed, fail, chinese, systemTrusted;
@property(copy) NSString *managedLoginMarker;
@property SMAppServiceStatus status;
@property NSUInteger writes;
@property (strong) NSURL *opened;
@end
@implementation SetupFixture
- (BOOL)isTrustedForGestures { return self.systemTrusted; }
- (BOOL)usesChinese { return self.chinese; }
- (BOOL)snipasteInstalled { return self.installed; }
- (void)openURL:(NSURL *)url { self.opened=url; }
- (SMAppServiceStatus)loginStatus { return self.status; }
- (BOOL)setLoginEnabled:(BOOL)enable error:(NSError **)error {
    self.writes++;
    if (self.fail) {
        if (error) *error=[NSError errorWithDomain:@"Test" code:17 userInfo:nil];
        return NO;
    }
    self.status=enable ? SMAppServiceStatusEnabled : SMAppServiceStatusNotRegistered;
    return YES;
}
@end

static void checkLayout(NSView *view,BOOL chinese) {
    if (view.hidden) return;
    if ([view isKindOfClass:NSButton.class] || [view isKindOfClass:NSTextField.class]) {
        NSString *text=[view isKindOfClass:NSButton.class] ? ((NSButton *)view).title : ((NSTextField *)view).stringValue;
        if (text.length && ![text isEqual:@"Snipaste"] && ![text isEqual:@"SnipTouch"]) {
            BOOL hasChinese=[text rangeOfString:@"[一-鿿]" options:NSRegularExpressionSearch].location!=NSNotFound;
            assert(hasChinese==chinese);
        }
    }
    if ([view isKindOfClass:NSTextField.class]) {
        NSTextField *label=(NSTextField *)view;
        NSSize needed=[label.cell cellSizeForBounds:NSMakeRect(0,0,label.bounds.size.width,1000)];
        assert(label.intrinsicContentSize.width<=label.bounds.size.width+1);
        assert(needed.height<=label.bounds.size.height+1);
        assert(needed.width<=label.bounds.size.width+1);
    }
    for (NSView *child in view.subviews) checkLayout(child,chinese);
}

static void checkSetup(BOOL chinese) {
    @autoreleasepool {
        SetupFixture *c=[SetupFixture new];
        c.chinese=chinese;
        __block unsigned requests=0;
        c.requestAccess=^{ requests++; };
        [c refreshWithTrusted:NO snipaste:NO];
        assert(!c.visible && !c.window && !c.login && c.writes==0 && !requests);
        NSView *page=[c buildPage];
        assert(!page.window && !c.download.hidden && !c.access.hidden);
        NSString *accessName;
        if (@available(macOS 27.0,*)) accessName=chinese ? @"设备控制和数据访问" : @"Device Control";
        else accessName=chinese ? @"辅助功能" : @"Accessibility";
        assert([c.accessNote.stringValue containsString:accessName]);
        NSSize initialSize=page.fittingSize;
        [page setFrameSize:initialSize];
        assert(!c.opened && !requests && !c.writes && c.login.state==NSControlStateValueOff);
        [c.download sendAction:c.download.action to:c.download.target];
        assert([c.opened.absoluteString isEqual:chinese ? @"https://zh.snipaste.com/" : @"https://www.snipaste.com/"]);
        c.opened=nil;
        [c.access sendAction:c.access.action to:c.access.target];
        assert(requests==1);
        NSNotification *focus=[NSNotification notificationWithName:NSWindowDidBecomeKeyNotification object:nil];
        c.systemTrusted=YES;
        [c windowDidBecomeKey:focus];
        assert(c.access.hidden && requests==1);
        c.systemTrusted=NO;
        [c windowDidBecomeKey:focus];
        assert(!c.access.hidden && requests==1);
        c.installed=YES;
        [c refreshWithTrusted:NO snipaste:NO];
        assert(c.download.hidden && !c.access.hidden);
        [c refreshWithTrusted:YES snipaste:YES];
        [c.access sendAction:c.access.action to:c.access.target];
        [c.download sendAction:c.download.action to:c.download.target];
        assert(c.access.hidden && c.download.hidden && !c.opened && requests==1 && !c.writes);
        [c refreshWithTrusted:NO snipaste:YES];
        assert(!c.access.hidden && c.download.hidden);
        c.login.state=NSControlStateValueOn;
        [c.login sendAction:c.login.action to:c.login.target];
        assert(c.writes==1 && c.status==SMAppServiceStatusEnabled);
        NSString *enabledHint=c.loginNote.stringValue;
        c.fail=YES;
        c.login.state=NSControlStateValueOff;
        [c.login sendAction:c.login.action to:c.login.target];
        assert(c.writes==2 && c.login.state==NSControlStateValueOn && c.loginNote.stringValue.length);
        assert(![enabledHint isEqual:c.loginNote.stringValue] && c.loginNote.toolTip.length);
        [c refreshWithTrusted:YES snipaste:YES];
        [page layoutSubtreeIfNeeded];
        checkLayout(page,chinese);
        assert(c.loginNote.toolTip.length); // Unrelated permission updates must not erase an error.
        c.fail=NO;
        c.login.state=NSControlStateValueOff;
        [c.login sendAction:c.login.action to:c.login.target];
        assert(c.writes==3 && c.status==SMAppServiceStatusNotRegistered && !c.loginNote.toolTip);
        c.status=SMAppServiceStatusRequiresApproval;
        [c refreshWithTrusted:NO snipaste:NO];
        assert(c.login.enabled && c.login.state==NSControlStateValueOn);
        c.login.state=NSControlStateValueOff;
        [c.login sendAction:c.login.action to:c.login.target];
        assert(c.writes==4 && c.status==SMAppServiceStatusNotRegistered);
        c.status=SMAppServiceStatusNotFound;
        c.managedLoginMarker=@"0";
        [c refreshWithTrusted:NO snipaste:NO];
        assert(c.login.enabled && c.login.state==NSControlStateValueOff);
        assert(![c.loginNote.stringValue containsString:chinese ? @"移到" : @"Move"]);
        c.managedLoginMarker=@"1";
        [c refreshWithTrusted:NO snipaste:NO];
        assert(!c.login.enabled && c.login.state==NSControlStateValueOn);
        assert([c.loginNote.stringValue containsString:chinese ? @"外部" : @"external"]);
        c.login.state=NSControlStateValueOff;
        [c toggleLogin:c.login];
        assert(!c.login.enabled && c.login.state==NSControlStateValueOn && c.writes==4);
        for (unsigned i=0;i<64;i++) {
            c.managedLoginMarker=(i&32) ? @"1" : nil;
            c.installed=(i&1)!=0;
            c.status=(SMAppServiceStatus)((i>>3)&3);
            [c refreshWithTrusted:(i&2)!=0 snipaste:(i&4)!=0];
            if (i&32)
                assert(!c.login.enabled && c.login.state==NSControlStateValueOn);
            else if (c.status==SMAppServiceStatusRequiresApproval)
                assert(c.loginNote.stringValue.length && c.login.enabled);
            assert(page.fittingSize.width<=initialSize.width+1);
            [page layoutSubtreeIfNeeded];
            assert(page.frame.size.width>=350 && page.frame.size.width<640);
            assert(page.frame.size.height>=250 && page.frame.size.height<600);
            checkLayout(page,chinese);
        }
        assert(!c.window && !c.opened && requests==1 && c.writes==4);
    }
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        checkSetup(NO);
        checkSetup(YES);
        puts("First run: English and Chinese layouts, permission, download and managed/unmanaged login transitions PASS");
    }
}
