#pragma once
#import <Cocoa/Cocoa.h>
#import <ServiceManagement/ServiceManagement.h>
#import <ApplicationServices/ApplicationServices.h>

@interface STSetupController : NSObject <NSWindowDelegate>
@property(copy) void (^requestAccess)(void);
@property(readonly) BOOL visible;
- (void)show;
- (void)refreshWithTrusted:(BOOL)trusted snipaste:(BOOL)available;
@end

@interface STSetupController ()
@property(strong) NSWindow *window;
@property BOOL trusted, available;
@property SMAppServiceStatus lastLoginStatus;
@property(strong) NSError *loginError;
@property(weak) NSButton *download, *access, *login;
@property(weak) NSTextField *snipNote, *accessNote, *loginNote;
@property(weak) NSImageView *snipIcon, *accessIcon;
@end

@implementation STSetupController

- (BOOL)usesChinese { return [NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"]; }
- (BOOL)isTrustedForGestures { return AXIsProcessTrusted(); }
- (BOOL)visible { return self.window.visible; }
- (BOOL)snipasteInstalled {
    return [NSFileManager.defaultManager fileExistsAtPath:@"/Applications/Snipaste.app"];
}
- (void)openURL:(NSURL *)url { [NSWorkspace.sharedWorkspace openURL:url]; }
- (void)visitSite:(id)sender {
    if (!self.download.hidden && !self.available)
        [self openURL:[NSURL URLWithString:self.usesChinese ? @"https://zh.snipaste.com/" : @"https://www.snipaste.com/"]];
}
- (void)request:(id)sender {
    if (!self.trusted && self.requestAccess) self.requestAccess();
}
- (NSString *)managedLoginMarker {
    return NSProcessInfo.processInfo.environment[@"SNIPTOUCH_MANAGED_LOGIN"];
}
- (BOOL)managedLogin { return [self.managedLoginMarker isEqualToString:@"1"]; }
- (SMAppServiceStatus)loginStatus { return SMAppService.mainAppService.status; }
- (BOOL)setLoginEnabled:(BOOL)enable error:(NSError **)error {
    SMAppService *service=SMAppService.mainAppService;
    return enable ? [service registerAndReturnError:error] : [service unregisterAndReturnError:error];
}
- (void)refreshLogin {
    BOOL zh=self.usesChinese;
    self.login.enabled=!self.managedLogin;
    self.loginNote.textColor=NSColor.secondaryLabelColor;
    if (!self.login.enabled) {
        self.login.state=NSControlStateValueOn;
        self.loginNote.toolTip=nil;
        self.loginNote.stringValue=zh ? @"由外部启动代理管理。" : @"Managed by an external launch agent.";
        return;
    }
    SMAppServiceStatus status=self.loginStatus;
    if (self.lastLoginStatus!=status) self.loginError=nil;
    self.lastLoginStatus=status;
    BOOL pending=status==SMAppServiceStatusRequiresApproval;
    self.login.state=(pending || status==SMAppServiceStatusEnabled) ? NSControlStateValueOn : NSControlStateValueOff;
    self.loginNote.toolTip=self.loginError.localizedDescription;
    if (self.loginError) {
        self.loginNote.textColor=NSColor.systemRedColor;
        self.loginNote.stringValue=zh ? @"无法更改，请检查「系统设置 → 通用 → 登录项」。"
            : @"Change failed. Check Login Items in System Settings.";
        return;
    }
    if (pending)
        self.loginNote.stringValue=zh ? @"请在「系统设置 → 通用 → 登录项」中允许 SnipTouch。"
            : @"Allow SnipTouch in System Settings → General → Login Items.";
    else if (status==SMAppServiceStatusNotFound)
        self.loginNote.stringValue=zh ? @"暂时无法获取登录项状态。"
            : @"Login item status is currently unavailable.";
    else self.loginNote.stringValue=zh ? @"可随时在这里更改。" : @"You can change this here at any time.";
}
- (void)toggleLogin:(NSButton *)sender {
    if (self.managedLogin) { [self refreshLogin]; return; }
    NSError *error=nil;
    BOOL success=[self setLoginEnabled:sender.state==NSControlStateValueOn error:&error];
    self.lastLoginStatus=self.loginStatus;
    self.loginError=success ? nil : error;
    [self refreshLogin];
}

static NSString *STAccessName(BOOL zh) {
    if (@available(macOS 27.0,*)) return zh ? @"设备控制和数据访问" : @"Device Control & Data Access";
    return zh ? @"辅助功能" : @"Accessibility";
}

static void STIndicator(NSImageView *icon,BOOL ready,BOOL zh) {
    NSString *summary=ready ? (zh ? @"已就绪" : @"Ready") : (zh ? @"待设置" : @"Setup required");
    icon.image=[NSImage imageWithSystemSymbolName:ready ? @"checkmark.circle.fill" : @"circle.dashed"
                         accessibilityDescription:summary];
    icon.contentTintColor=ready ? NSColor.systemGreenColor : NSColor.secondaryLabelColor;
}
- (void)refreshWithTrusted:(BOOL)trusted snipaste:(BOOL)available {
    self.trusted=trusted;
    self.available=available;
    if (!self.login) return;
    BOOL installed=available || self.snipasteInstalled;
    self.download.hidden=installed;
    self.access.hidden=trusted;
    BOOL zh=self.usesChinese;
    if (available)
        self.snipNote.stringValue=zh ? @"已连接，请保持 Snipaste 运行。" : @"Connected. Keep Snipaste running.";
    else if (installed)
        self.snipNote.stringValue=zh ? @"尚未连接，请打开「应用程序」中的 Snipaste。"
            : @"Open Snipaste from Applications to connect.";
    else self.snipNote.stringValue=zh ? @"请先安装到「应用程序」，然后打开。"
        : @"Install Snipaste in Applications, then open it.";
    if (trusted)
        self.accessNote.stringValue=zh ? @"已授权，可识别触控板手势。" : @"Trackpad gesture access granted.";
    else self.accessNote.stringValue=[NSString stringWithFormat:
        zh ? @"请在「%@」中允许 SnipTouch。" : @"Allow SnipTouch in %@.",STAccessName(zh)];
    STIndicator(self.snipIcon,available,zh);
    STIndicator(self.accessIcon,trusted,zh);
    [self refreshLogin];
}

static NSTextField *STLabel(NSString *text, CGFloat size, BOOL bold) {
    NSTextField *label=[NSTextField labelWithString:text];
    label.font=[NSFont systemFontOfSize:size weight:bold ? NSFontWeightSemibold : NSFontWeightRegular];
    if (!bold) label.textColor=NSColor.secondaryLabelColor;
    [label setContentCompressionResistancePriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
    return label;
}
static NSStackView *STStack(NSArray<NSView *> *views,BOOL vertical,CGFloat spacing) {
    NSStackView *stack=[NSStackView stackViewWithViews:views];
    stack.orientation=vertical ? NSUserInterfaceLayoutOrientationVertical : NSUserInterfaceLayoutOrientationHorizontal;
    stack.alignment=vertical ? NSLayoutAttributeLeading : NSLayoutAttributeCenterY;
    stack.spacing=spacing;
    return stack;
}
static NSView *STRow(NSImageView *icon,NSString *title,NSTextField *note,NSButton *button) {
    [icon.widthAnchor constraintEqualToConstant:22].active=YES;
    [icon.heightAnchor constraintEqualToConstant:22].active=YES;
    NSStackView *copy=STStack(@[STLabel(title,14,YES),note],YES,4);
    return STStack(@[icon,copy,[NSView new],button],NO,12);
}
static NSBox *STLine(void) {
    NSBox *box=[NSBox new];
    box.boxType=NSBoxSeparator;
    return box;
}
- (NSView *)buildPage {
    BOOL zh=self.usesChinese;
    NSImageView *appIcon=[NSImageView imageViewWithImage:NSApp.applicationIconImage];
    appIcon.imageScaling=NSImageScaleProportionallyUpOrDown;
    [appIcon.widthAnchor constraintEqualToConstant:70].active=YES;
    [appIcon.heightAnchor constraintEqualToConstant:70].active=YES;
    NSStackView *intro=STStack(@[appIcon,STStack(@[STLabel(@"SnipTouch",24,YES),
        STLabel(zh ? @"默认手势 · 双指按下触控板，感到“咔哒”一下就松开。"
            : @"Press the trackpad with two fingers until it clicks, then release.",13,NO),
        STLabel(zh ? @"拖动选择截图区域，按 Esc 取消。" : @"Drag to select an area. Press Esc to cancel.",13,NO)],YES,4)],NO,14);

    NSButton *download=[NSButton buttonWithTitle:zh ? @"访问官网 ↗" : @"Visit Website ↗" target:self action:@selector(visitSite:)];
    NSButton *access=[NSButton buttonWithTitle:zh ? @"请求授权" : @"Request Access" target:self action:@selector(request:)];
    NSButton *login=[NSButton checkboxWithTitle:zh ? @"登录时启动 SnipTouch" : @"Open SnipTouch at login" target:self action:@selector(toggleLogin:)];
    NSButton *close=[NSButton buttonWithTitle:zh ? @"完成" : @"Done" target:self action:@selector(done:)];
    close.keyEquivalent=@"\r";
    [close.widthAnchor constraintGreaterThanOrEqualToConstant:84].active=YES;
    self.download=download;
    self.access=access;
    self.login=login;
    NSImageView *snipIcon=[NSImageView new], *accessIcon=[NSImageView new];
    self.snipIcon=snipIcon;
    self.accessIcon=accessIcon;
    NSTextField *snip=STLabel(@"",13,NO), *permission=STLabel(@"",13,NO), *hint=STLabel(@"",12,NO);
    self.snipNote=snip;
    self.accessNote=permission;
    self.loginNote=hint;
    NSStackView *help=STStack(@[STLabel(zh ? @"关闭窗口后，在屏幕顶部菜单栏找到 SnipTouch。"
        : @"Find SnipTouch in the menu bar after you close this window.",13,YES),
        STLabel(zh ? @"点图标可更换手势或隐藏图标。重新打开 SnipTouch 可恢复图标。"
            : @"Click its icon to change gestures or hide it. Reopen SnipTouch to restore the icon.",12,NO),
        STLabel(zh ? @"本应用独立开发，需配合 Snipaste 使用。使用限制请见菜单「软件许可与限制」。"
            : @"This independent app requires Snipaste. See License & Restrictions in the menu.",12,NO)],YES,4);
    NSStackView *page=STStack(@[intro,STLine(),STRow(snipIcon,@"Snipaste",snip,download),
        STRow(accessIcon,STAccessName(zh),permission,access),STLine(),help,
        STStack(@[STStack(@[login,hint],YES,4),[NSView new],close],NO,10)],YES,18);
    page.edgeInsets=NSEdgeInsetsMake(12,26,24,26);
    for (NSView *row in page.arrangedSubviews)
        [row.widthAnchor constraintEqualToAnchor:page.widthAnchor constant:-52].active=YES;
    [page.widthAnchor constraintGreaterThanOrEqualToConstant:zh ? 484 : 542].active=YES;
    [self refreshWithTrusted:self.trusted snipaste:self.available];
    return page;
}

- (void)show {
    if (!self.window) {
        NSView *page=[self buildPage];
        NSSize size=page.fittingSize;
        self.window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,size.width,size.height)
            styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable
            backing:NSBackingStoreBuffered defer:NO];
        self.window.releasedWhenClosed=NO;
        self.window.delegate=self;
        self.window.title=@"SnipTouch";
        self.window.titleVisibility=NSWindowTitleHidden;
        self.window.titlebarAppearsTransparent=YES;
        self.window.contentView=page;
        [self.window center];
    }
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}
- (void)windowDidBecomeKey:(NSNotification *)note {
    [self refreshWithTrusted:self.isTrustedForGestures snipaste:self.available];
}
- (void)done:(id)sender { [self.window performClose:sender]; }
- (void)windowWillClose:(NSNotification *)note {
    self.loginError=nil;
    self.window.delegate=nil;
    self.window=nil;
}
@end
