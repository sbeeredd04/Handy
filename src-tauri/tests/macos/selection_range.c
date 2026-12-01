// clang -framework ApplicationServices src-tauri/tests/macos/selection_range.c -o /tmp/handy-range && /tmp/handy-range
#include <ApplicationServices/ApplicationServices.h>
#include <assert.h>
#include <unistd.h>

// Model the accessibility attributes of a field with two identical words.
// The production code takes, validates and replaces the snapshot.
static CFMutableStringRef document;
static CFRange selected;
static AXUIElementRef editor;
static bool secure;
static bool copy_enabled;
static CFStringRef copied_value;
CFStringRef handy_copy_selected_text(pid_t pid) {
    assert(pid == getpid());
    return copy_enabled ? CFRetain(copied_value) : NULL;
}
static bool tree_hidden;
static bool app_focus_only;
static pid_t foreground_pid;
pid_t handy_frontmost_pid(void) { return foreground_pid; }

static AXError read_attribute(AXUIElementRef element, CFStringRef key, CFTypeRef *out) {
    if (CFEqual(key, kAXFocusedUIElementAttribute)) {
        pid_t pid = 0;
        if (tree_hidden || (app_focus_only &&
            (AXUIElementGetPid(element, &pid) != kAXErrorSuccess || pid != getpid())))
            return kAXErrorNoValue;
        *out = CFRetain(editor);
    } else if (element != editor) {
        return kAXErrorInvalidUIElement;
    } else if (CFEqual(key, kAXSubroleAttribute) && secure) {
        *out = CFRetain(kAXSecureTextFieldSubrole);
    } else if (CFEqual(key, kAXSelectedTextRangeAttribute)) {
        *out = AXValueCreate(kAXValueCFRangeType, &selected);
    } else if (CFEqual(key, kAXSelectedTextAttribute)) {
        *out = CFStringCreateWithSubstring(NULL, document, selected);
    } else {
        return kAXErrorAttributeUnsupported;
    }
    return kAXErrorSuccess;
}

static AXError write_attribute(AXUIElementRef element, CFStringRef key, CFTypeRef value) {
    if (CFEqual(key, CFSTR("AXManualAccessibility"))) {
        tree_hidden = false;
        return kAXErrorAttributeUnsupported;
    }
    assert(element == editor && CFEqual(key, kAXSelectedTextAttribute));
    CFStringReplace(document, selected, (CFStringRef)value);
    return kAXErrorSuccess;
}

#define AXUIElementCopyAttributeValue read_attribute
#define AXUIElementSetAttributeValue write_attribute
#include "../../native/selection_edit.c"

int main(void) {
    editor = AXUIElementCreateApplication(getppid());
    foreground_pid = getpid();
    document = CFStringCreateMutableCopy(NULL, 0, CFSTR("Tuesday. Meet Tuesday afternoon."));
    selected = CFRangeMake(14, 7);
    tree_hidden = true;
    app_focus_only = true;
    AXUIElementRef anchor = handy_focused_editor();
    assert(anchor);
    pid_t owner = 0;
    assert(AXUIElementGetPid(anchor, &owner) == kAXErrorSuccess && owner == foreground_pid);
    foreground_pid = getppid();
    assert(!handy_rewrite_selection(anchor));
    foreground_pid = getpid();
    HandySelection *target = handy_rewrite_selection(anchor);
    tree_hidden = true;
    assert(!handy_capture_by_copy(anchor, getpid()));
    copy_enabled = true;
    copied_value = CFSTR("terminal selection");
    HandySelection *copied = handy_capture_by_copy(anchor, getpid());
    assert(copied && CFEqual(copied->text, CFSTR("terminal selection")));
    assert(handy_selection_is_current(copied));
    assert(!handy_selection_replace(copied, "never auto-paste into a terminal"));
    foreground_pid = getppid();
    assert(!handy_selection_is_current(copied));
    assert(!handy_capture_by_copy(anchor, getpid()));
    foreground_pid = getpid();
    handy_selection_drop(copied);
    tree_hidden = false;
    handy_editor_drop(anchor);
    assert(target && CFEqual(target->text, CFSTR("Tuesday")));
    selected.location = 0;
    assert(!handy_selection_replace(target, "Friday"));
    selected.location = 14;
    secure = true;
    assert(!handy_selection_replace(target, "Friday"));
    secure = false;
    assert(handy_selection_replace(target, "Friday"));
    assert(CFEqual(document, CFSTR("Tuesday. Meet Friday afternoon.")));
    assert(!handy_selection_prepare(target, false));
    assert(!handy_selection_prepare(target, true));
    copied_value = CFSTR("Tuesday");
    assert(handy_selection_prepare(target, true));
    assert(!handy_selection_replace(target, "Friday"));
    handy_selection_drop(target);
    CFRelease(document);
    CFRelease(editor);
}
