// clang -fobjc-arc -framework Cocoa -framework Carbon src-tauri/tests/macos/clipboard_selection.m -o /tmp/handy-copy && /tmp/handy-copy
#import "../../native/frontmost_application.m"
#include <assert.h>

// Exercise real pasteboard generations without sending keys or touching the
// system clipboard. Each callback stands in for the source editor's Copy action.
static NSPasteboard *board;
static NSUInteger calls;

static void ignores_copy(pid_t pid) {}
static void copies_selection(pid_t pid) {
    [board clearContents];
    [board setString:@"Tuesday" forType:NSPasteboardTypeString];
    calls++;
}
static void changes_selection(pid_t pid) {
    [board clearContents];
    [board setString:calls++ ? @"Friday" : @"Tuesday" forType:NSPasteboardTypeString];
}
int main(void) {
    @autoreleasepool {
        board = [NSPasteboard pasteboardWithUniqueName];
        pid_t host = handy_frontmost_pid();
        assert(host > 0);
        [board setString:@"old clipboard" forType:NSPasteboardTypeString];
        assert(!copy_selection(board, host, ignores_copy));
        assert(!copy_selection(board, -1, copies_selection));
        assert(!copy_selection(board, host, changes_selection));
        calls = 0;
        CFStringRef result = copy_selection(board, host, copies_selection);
        assert(result && calls == 2 && CFEqual(result, CFSTR("Tuesday")));
        CFRelease(result);
        [board releaseGlobally];
    }
}
