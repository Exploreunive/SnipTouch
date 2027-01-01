#pragma once
#import <AppKit/AppKit.h>
#import <Security/Security.h>
#import <sys/stat.h>
#import <libproc.h>

static NSString *const SnipID=@"com.Snipaste";
static NSString *const Executable=@"/Applications/Snipaste.app/Contents/MacOS/Snipaste";

static bool runningTarget(pid_t pid) {
    char path[PROC_PIDPATHINFO_MAXSIZE];
    return pid>0 && proc_pidpath(pid,path,sizeof path)>0 &&
        strcmp(path,Executable.fileSystemRepresentation)==0;
}
static pid_t selectTarget(pid_t verifiedPID,pid_t reported) {
    if (runningTarget(verifiedPID)) return verifiedPID;
    return runningTarget(reported)?reported:0;
}

static pid_t targetPID(void) {
    for (NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:SnipID]) {
        if (!app.terminated && app.processIdentifier>0 &&
            [app.executableURL.path isEqualToString:Executable]) return app.processIdentifier;
    }
    return 0;
}
static bool fingerprint(struct stat *st) {
    return !lstat(Executable.fileSystemRepresentation,st) && S_ISREG(st->st_mode);
}
static bool unchanged(const struct stat *known) {
    struct stat st;
    return fingerprint(&st) && st.st_dev==known->st_dev && st.st_ino==known->st_ino &&
        st.st_size==known->st_size && st.st_ctimespec.tv_sec==known->st_ctimespec.tv_sec &&
        st.st_ctimespec.tv_nsec==known->st_ctimespec.tv_nsec;
}
// Scope: the running process and the on-disk main executable. This is not a
// notarization or a full audit of third-party resource files. Never run in a tap.
static bool validTarget(pid_t pid) {
    if (pid<=0) return false;
    SecCodeRef running=NULL;
    SecStaticCodeRef disk=NULL;
    SecRequirementRef req=NULL;
    NSDictionary *attrs=@{(__bridge id)kSecGuestAttributePid:@(pid)};
    NSURL *url=[NSURL fileURLWithPath:Executable];
    bool ok=SecRequirementCreateWithString(CFSTR("identifier \"com.Snipaste\" and anchor apple generic and certificate leaf[subject.OU] = \"NGTL73P583\""),kSecCSDefaultFlags,&req)==errSecSuccess &&
        SecCodeCopyGuestWithAttributes(NULL,(__bridge CFDictionaryRef)attrs,kSecCSDefaultFlags,&running)==errSecSuccess &&
        SecCodeCheckValidity(running,kSecCSDefaultFlags,req)==errSecSuccess &&
        SecStaticCodeCreateWithPath((__bridge CFURLRef)url,kSecCSDefaultFlags,&disk)==errSecSuccess &&
        SecStaticCodeCheckValidity(disk,kSecCSDoNotValidateResources,req)==errSecSuccess;
    if (running) CFRelease(running);
    if (disk) CFRelease(disk);
    if (req) CFRelease(req);
    return ok;
}
