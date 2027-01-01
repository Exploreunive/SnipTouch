#pragma once
#import <Foundation/Foundation.h>
#include <stdbool.h>
#include <sys/stat.h>

// Discovery is separate from authorizing a command against an on-disk binary.
extern NSString *const Executable;
pid_t targetPID(void);
pid_t selectTarget(pid_t verifiedPID,pid_t reported);
bool runningTarget(pid_t pid);
bool fingerprint(struct stat *st);
bool unchanged(const struct stat *known);
bool validTarget(pid_t pid);
