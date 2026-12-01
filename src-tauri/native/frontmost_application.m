#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>

// WindowServer knows the foreground application even when its accessibility
// tree has not exposed a focused text control yet.
pid_t handy_frontmost_pid(void) {
    return NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
}

// Send to the owning process so a focus change cannot redirect the shortcut.
static void send_copy(pid_t pid) {
    CGEventRef down = CGEventCreateKeyboardEvent(NULL, kVK_ANSI_C, true);
    CGEventRef up = CGEventCreateKeyboardEvent(NULL, kVK_ANSI_C, false);
    if (down && up) {
        CGEventSetFlags(down, kCGEventFlagMaskCommand);
        CGEventSetFlags(up, kCGEventFlagMaskCommand);
        CGEventPostToPid(pid, down);
        CGEventPostToPid(pid, up);
    }
    if (down) CFRelease(down);
    if (up) CFRelease(up);
}

static bool copy_allowed(pid_t pid) {
    return pid > 0 && pid == handy_frontmost_pid() && !IsSecureEventInputEnabled();
}

static NSString *fresh_copy(NSPasteboard *board, pid_t pid, void (*copy)(pid_t)) {
    if (!copy_allowed(pid)) return nil;
    NSInteger before = board.changeCount;
    copy(pid);
    for (int attempt = 0; attempt < 30 && copy_allowed(pid); attempt++) {
        NSInteger generation = board.changeCount;
        if (generation != before) {
            if ([board.types containsObject:@"org.nspasteboard.ConcealedType"]) return nil;
            NSString *value = [board stringForType:NSPasteboardTypeString];
            if (value.length && board.changeCount == generation && copy_allowed(pid))
                return value;
        }
        [NSThread sleepForTimeInterval:0.01];
    }
    return nil;
}

// Require matching text from two fresh Copy actions. A stale clipboard or an
// unrelated clipboard change during a single poll is insufficient.
static CFStringRef copy_selection(NSPasteboard *board, pid_t pid, void (*copy)(pid_t)) {
    NSString *first = fresh_copy(board, pid, copy);
    if (!first || ![first isEqualToString:fresh_copy(board, pid, copy)]) return NULL;
    return CFStringCreateCopy(NULL, (__bridge CFStringRef)first);
}

CFStringRef handy_copy_selected_text(pid_t pid) {
    @autoreleasepool {
        return copy_selection(NSPasteboard.generalPasteboard, pid, send_copy);
    }
}
