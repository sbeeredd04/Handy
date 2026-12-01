// Accessible selections retain their control and range for in-place edits.
// Selections recovered through Copy can only produce a clipboard result.
#include <ApplicationServices/ApplicationServices.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    AXUIElementRef element;
    CFRange range;
    CFStringRef text;
    pid_t host_pid;
    bool clipboard_only;
} HandySelection;

static CFTypeRef attribute(AXUIElementRef element, CFStringRef key, CFTypeID type) {
    CFTypeRef value = NULL;
    if (AXUIElementCopyAttributeValue(element, key, &value) != kAXErrorSuccess || !value)
        return NULL;
    if (CFGetTypeID(value) == type) return value;
    CFRelease(value);
    return NULL;
}

void handy_selection_drop(HandySelection *selection) {
    if (!selection) return;
    if (selection->text) CFRelease(selection->text);
    if (selection->element) CFRelease(selection->element);
    free(selection);
}

static bool secure_editor(AXUIElementRef element) {
    CFStringRef subrole = attribute(element, kAXSubroleAttribute, CFStringGetTypeID());
    Boolean secure = subrole && CFEqual(subrole, kAXSecureTextFieldSubrole);
    if (subrole) CFRelease(subrole);
    return secure;

}

extern pid_t handy_frontmost_pid(void);

AXUIElementRef handy_focused_editor(void) {
    AXUIElementRef system = AXUIElementCreateSystemWide();
    if (!system) return NULL;
    AXUIElementRef element = (AXUIElementRef)attribute(system,
        kAXFocusedUIElementAttribute, AXUIElementGetTypeID());
    CFRelease(system);
    if (!element) {
        pid_t pid = handy_frontmost_pid();
        if (pid <= 0) return NULL;
        AXUIElementRef app = AXUIElementCreateApplication(pid);
        if (!app) return NULL;
        element = (AXUIElementRef)attribute(app, kAXFocusedUIElementAttribute, AXUIElementGetTypeID());
        // Keep the app as an anchor until the user explicitly chooses Rewrite.
        if (!element) return app;
        CFRelease(app);
    }
    if (secure_editor(element)) { CFRelease(element); return NULL; }
    return element;
}

void handy_editor_drop(AXUIElementRef element) { CFRelease(element); }

HandySelection *handy_selection_capture_from(AXUIElementRef element) {
    if (!element || secure_editor(element)) return NULL;
    CFRetain(element);
    HandySelection *snapshot = calloc(1, sizeof(HandySelection));
    if (!snapshot) { CFRelease(element); return NULL; }
    snapshot->element = element;
    snapshot->host_pid = handy_frontmost_pid();
    AXValueRef range = (AXValueRef)attribute(element, kAXSelectedTextRangeAttribute, AXValueGetTypeID());
    bool valid_range = range && AXValueGetValue(range, kAXValueCFRangeType, &snapshot->range);
    if (!valid_range) snapshot->range = CFRangeMake(kCFNotFound, 0);
    snapshot->text = attribute(element, kAXSelectedTextAttribute, CFStringGetTypeID());
    if (snapshot->text && CFStringGetLength(snapshot->text) == 0) {
        CFRelease(snapshot->text);
        snapshot->text = NULL;
    }
    if (!snapshot->text && valid_range && snapshot->range.length > 0) {
        CFTypeRef selected = NULL;
        if (AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute, range, &selected) == kAXErrorSuccess && selected) {
            if (CFGetTypeID(selected) == CFStringGetTypeID()) snapshot->text = selected;
            else CFRelease(selected);
        }
    }
    if (range) CFRelease(range);
    if ((valid_range && snapshot->range.length <= 0) || !snapshot->text || CFStringGetLength(snapshot->text) == 0) {
        handy_selection_drop(snapshot);
        return NULL;
    }
    return snapshot;
}

// Electron can expose only a window until an assistive client asks for its
// accessibility tree. Resolve the editor in the original application only.
HandySelection *handy_rewrite_selection(AXUIElementRef original) {
    if (!original || secure_editor(original)) return NULL;
    HandySelection *selection = handy_selection_capture_from(original);
    if (selection) return selection;
    pid_t pid = 0;
    if (AXUIElementGetPid(original, &pid) != kAXErrorSuccess || pid != handy_frontmost_pid() || pid <= 0) return NULL;
    AXUIElementRef app = AXUIElementCreateApplication(pid);
    if (!app) return NULL;
    AXUIElementSetAttributeValue(app, CFSTR("AXManualAccessibility"), kCFBooleanTrue);
    AXUIElementRef editor = (AXUIElementRef)attribute(app, kAXFocusedUIElementAttribute, AXUIElementGetTypeID());
    if (editor) {
        selection = handy_selection_capture_from(editor);
        CFRelease(editor);
    }
    CFRelease(app);
    return selection;
}

extern CFStringRef handy_copy_selected_text(pid_t pid);

// A copied selection has no reliable writable range. Its result is delivered
// through the clipboard, including when the source is terminal scrollback.
HandySelection *handy_capture_by_copy(AXUIElementRef original, pid_t host) {
    if (!original || secure_editor(original) || host <= 0 || host != handy_frontmost_pid()) return NULL;
    // A Chromium accessibility object can belong to a helper process. Copy
    // goes to the original foreground application, which routes it to its editor.
    AXUIElementRef current = handy_focused_editor();
    if (!current) return NULL;
    CFRelease(current);
    HandySelection *snapshot = calloc(1, sizeof(*snapshot));
    if (!snapshot) return NULL;
    snapshot->text = handy_copy_selected_text(host);
    if (!snapshot->text) { free(snapshot); return NULL; }
    snapshot->host_pid = host;
    snapshot->clipboard_only = true;
    snapshot->range = CFRangeMake(kCFNotFound, 0);
    return snapshot;
}

HandySelection *handy_selection_capture(void) {
    AXUIElementRef editor = handy_focused_editor();
    if (!editor) return NULL;
    HandySelection *selection = handy_selection_capture_from(editor);
    CFRelease(editor);
    return selection;
}

char *handy_selection_text(const HandySelection *snapshot) {
    CFIndex size = CFStringGetMaximumSizeForEncoding(CFStringGetLength(snapshot->text), kCFStringEncodingUTF8) + 1;
    char *out = malloc(size);
    if (out && CFStringGetCString(snapshot->text, out, size, kCFStringEncodingUTF8)) {
        // Reject embedded NUL rather than editing a truncated source.
        CFStringRef decoded = CFStringCreateWithCString(NULL, out, kCFStringEncodingUTF8);
        bool exact = decoded && CFEqual(decoded, snapshot->text);
        if (decoded) CFRelease(decoded);
        if (exact) return out;
    }
    free(out);
    return NULL;
}

void handy_selection_free_text(char *text) { free(text); }

bool handy_selection_is_current(const HandySelection *snapshot) {
    if (snapshot->host_pid != handy_frontmost_pid()) return false;
    if (snapshot->clipboard_only) return true;
    HandySelection *current = handy_selection_capture();
    if (!current) return false;
    bool same = CFEqual(snapshot->element, current->element)
        && snapshot->range.location == current->range.location
        && snapshot->range.length == current->range.length
        && CFEqual(snapshot->text, current->text);
    handy_selection_drop(current);
    return same;
}

// A range can disappear between recording and transcription. Recover only
// if Copy still returns exactly the source the user originally selected.
bool handy_selection_prepare(HandySelection *snapshot, bool allow_copy) {
    if (handy_selection_is_current(snapshot)) return true;
    if (!allow_copy || snapshot->clipboard_only) return false;
    HandySelection *copied = handy_capture_by_copy(snapshot->element, snapshot->host_pid);
    bool matches = copied && CFEqual(snapshot->text, copied->text);
    handy_selection_drop(copied);
    if (matches) snapshot->clipboard_only = true;
    return matches;
}

bool handy_selection_replace(const HandySelection *snapshot, const char *replacement) {
    // Some editors expose the selection as text only. It can be rewritten
    // for the clipboard, but identical text can occur in multiple ranges.
    if (snapshot->clipboard_only || snapshot->range.location == kCFNotFound || !handy_selection_is_current(snapshot)) return false;

    CFStringRef value = CFStringCreateWithCString(NULL, replacement, kCFStringEncodingUTF8);
    if (!value) return false;
    AXError result = AXUIElementSetAttributeValue(snapshot->element, kAXSelectedTextAttribute, value);
    CFRelease(value);
    return result == kAXErrorSuccess;
}
