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

static AXError read_attribute(AXUIElementRef element, CFStringRef key, CFTypeRef *out) {
    if (CFEqual(key, kAXFocusedUIElementAttribute)) {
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
    assert(element == editor && CFEqual(key, kAXSelectedTextAttribute));
    CFStringReplace(document, selected, (CFStringRef)value);
    return kAXErrorSuccess;
}

#define AXUIElementCopyAttributeValue read_attribute
#define AXUIElementSetAttributeValue write_attribute
#include "../../native/selection_edit.c"

int main(void) {
    editor = AXUIElementCreateApplication(getpid());
    document = CFStringCreateMutableCopy(NULL, 0, CFSTR("Tuesday. Meet Tuesday afternoon."));
    selected = CFRangeMake(14, 7);
    HandySelection *target = handy_selection_capture_from(editor);
    assert(target && CFEqual(target->text, CFSTR("Tuesday")));
    selected.location = 0;
    assert(!handy_selection_replace(target, "Friday"));
    selected.location = 14;
    secure = true;
    assert(!handy_selection_replace(target, "Friday"));
    secure = false;
    assert(handy_selection_replace(target, "Friday"));
    assert(CFEqual(document, CFSTR("Tuesday. Meet Friday afternoon.")));
    handy_selection_drop(target);
    CFRelease(document);
    CFRelease(editor);
}
