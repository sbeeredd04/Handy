#import <AppKit/AppKit.h>

// WindowServer knows the foreground application even when its accessibility
// tree has not exposed a focused text control yet.
pid_t handy_frontmost_pid(void) {
    return NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
}
