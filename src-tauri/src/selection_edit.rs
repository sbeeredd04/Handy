//! Explicit selection edits use a separate user payload, and never send a paste
//! shortcut. A native snapshot either still matches its control or fails closed.
use crate::settings::{
    get_settings, AppSettings, PostProcessApiFormat, APPLE_INTELLIGENCE_PROVIDER_ID,
};
use std::time::Duration;
use tauri::AppHandle;

pub(crate) const PRESET_ID: &str = "rewrite_selected_text";
pub(crate) fn is_action(id: &str) -> bool {
    cfg!(target_os = "macos") && id == PRESET_ID
}

pub(crate) const INSTRUCTIONS: &str = "Revise selected_text according to edit_instruction. When the selection is a prompt, edit the prompt itself. Preserve the speaker's goal, constraints, names, and uncertainty. Resolve clear self-corrections and remove repetition. Add requirements only when the speaker asks for them. Return only the complete revised text, ready to paste.";

pub(crate) fn system_instruction(settings: &AppSettings) -> &str {
    settings
        .post_process_prompts
        .iter()
        .find(|prompt| prompt.id == PRESET_ID && !prompt.prompt.trim().is_empty())
        .map(|p| p.prompt.as_str())
        .filter(|text| *text != "Edit the selected text according to the spoken instruction. Preserve facts and return only the revised text.\n\n${output}")
        .unwrap_or(INSTRUCTIONS)
}

fn payload(source: &str, instruction: &str) -> Result<String, String> {
    if source.trim().is_empty() || instruction.trim().is_empty() {
        return Err("Provide both source text and an editing instruction.".into());
    }
    Ok(serde_json::json!({"selected_text":source, "edit_instruction":instruction}).to_string())
}

pub(crate) async fn rewrite(
    settings: &AppSettings,
    source: &str,
    instruction: &str,
) -> Result<String, String> {
    let content = payload(source, instruction)?;
    let system = system_instruction(settings).replace("${output}", "");
    let provider = settings
        .active_post_process_provider()
        .ok_or("Choose a provider.")?;
    let model = settings
        .post_process_models
        .get(&provider.id)
        .filter(|m| !m.trim().is_empty())
        .ok_or("Choose a model.")?;
    let request = async {
        if provider.id == APPLE_INTELLIGENCE_PROVIDER_ID {
            #[cfg(all(target_os = "macos", target_arch = "aarch64"))]
            {
                let limit = model.parse().unwrap_or(0);
                return tauri::async_runtime::spawn_blocking(move || {
                    crate::apple_intelligence::process_text_with_system_prompt(
                        &system, &content, limit,
                    )
                })
                .await
                .map_err(|e| e.to_string())?;
            }
            #[cfg(not(all(target_os = "macos", target_arch = "aarch64")))]
            return Err("Apple Intelligence is unavailable.".into());
        }
        let api_key = settings
            .post_process_api_keys
            .get(&provider.id)
            .cloned()
            .unwrap_or_default();
        let result = if provider.api_format == PostProcessApiFormat::Anthropic {
            crate::llm_client::send_anthropic_message(
                provider,
                api_key,
                model,
                content,
                Some(system),
            )
            .await?
        } else {
            crate::llm_client::send_chat_completion_with_schema(
                provider,
                api_key,
                model,
                content,
                Some(system),
                None,
                matches!(provider.id.as_str(), "custom" | "openrouter"),
            )
            .await?
        };
        result.ok_or_else(|| "The provider returned no replacement text.".to_string())
    };
    let text = tokio::time::timeout(Duration::from_secs(60), request)
        .await
        .map_err(|_| "The provider timed out.")??;
    let text = crate::actions::strip_invisible_chars(crate::actions::strip_think_block(&text));
    if text.trim().is_empty() {
        return Err("The provider returned empty replacement text.".into());
    }
    Ok(text)
}

/// Preview an edit on the text supplied by the user; this command has no access
/// to the clipboard or application focus.
#[tauri::command]
#[specta::specta]
pub async fn preview_selection_edit(
    app: AppHandle,
    source: String,
    instruction: String,
) -> Result<String, String> {
    rewrite(&get_settings(&app), &source, &instruction).await
}

pub(crate) fn capture_for_binding(
    binding: &str,
    allow_copy: bool,
) -> Option<Result<Target, String>> {
    (binding.strip_prefix(crate::settings::PROMPT_BINDING_PREFIX) == Some(PRESET_ID))
        .then(|| Target::capture(allow_copy))
}

#[cfg(target_os = "macos")]
mod native {
    use std::ffi::{c_char, c_void, CStr, CString};
    use std::ptr::NonNull;
    extern "C" {
        fn AXIsProcessTrusted() -> u8;
        fn handy_focused_editor() -> *mut c_void;
        fn handy_editor_drop(editor: *mut c_void);
        fn handy_selection_capture_from(editor: *mut c_void) -> *mut c_void;
        fn handy_frontmost_pid() -> i32;
        fn handy_capture_by_copy(editor: *mut c_void, host: i32) -> *mut c_void;
        fn handy_rewrite_selection(editor: *mut c_void) -> *mut c_void;

        fn handy_selection_drop(target: *mut c_void);
        fn handy_selection_text(target: *mut c_void) -> *mut c_char;
        fn handy_selection_free_text(text: *mut c_char);
        fn handy_selection_prepare(target: *mut c_void, allow_copy: bool) -> bool;
        fn handy_selection_replace(target: *mut c_void, replacement: *const c_char) -> bool;
    }
    pub(crate) struct FocusedEditor {
        handle: NonNull<c_void>,
        host: i32,
    }
    unsafe impl Send for FocusedEditor {}
    impl FocusedEditor {
        pub fn capture() -> Result<Self, String> {
            if crate::secure_input::is_enabled_now() {
                return Err("Secure input is active.".into());
            }
            if unsafe { AXIsProcessTrusted() } == 0 {
                return Err("Allow Handy in System Settings → Privacy & Security → Accessibility, then select the text and try again.".into());
            }
            let host = unsafe { handy_frontmost_pid() };
            NonNull::new(unsafe { handy_focused_editor() })
                .filter(|_| host > 0 && host == unsafe { handy_frontmost_pid() })
                .map(|handle| Self { handle, host })
                .ok_or_else(|| "Select editable text in the frontmost app before recording.".into())
        }
        pub fn selected_range(&self) -> Option<Target> {
            if crate::secure_input::is_enabled_now() {
                return None;
            }
            let raw = unsafe { handy_selection_capture_from(self.handle.as_ptr()) };
            NonNull::new(raw).and_then(|handle| Target::from_handle(handle.as_ptr()).ok())
        }
        pub fn selection(&self, allow_copy: bool) -> Result<Target, String> {
            if crate::secure_input::is_enabled_now() {
                return Err("Secure input is active.".into());
            }
            let native = unsafe { handy_rewrite_selection(self.handle.as_ptr()) };
            if !native.is_null() || !allow_copy || crate::secure_input::is_enabled_now() {
                return Target::from_handle(native);
            }
            let copied = unsafe { handy_capture_by_copy(self.handle.as_ptr(), self.host) };
            log::debug!(
                "Rewrite Copy fallback captured a fresh selection: {}",
                !copied.is_null()
            );
            Target::from_handle(copied)
        }
    }
    impl Drop for FocusedEditor {
        fn drop(&mut self) {
            unsafe { handy_editor_drop(self.handle.as_ptr()) }
        }
    }
    pub(crate) struct Target {
        handle: NonNull<c_void>,
        pub text: String,
    }
    // Ownership moves with the recording's finalization task. The immutable
    // snapshot owns its CoreFoundation references and never shares its handle.
    unsafe impl Send for Target {}
    impl Drop for Target {
        fn drop(&mut self) {
            unsafe {
                handy_selection_drop(self.handle.as_ptr());
            }
        }
    }
    impl Target {
        pub fn capture(allow_copy: bool) -> Result<Self, String> {
            FocusedEditor::capture()?.selection(allow_copy)
        }
        fn from_handle(raw_handle: *mut c_void) -> Result<Self, String> {
            if raw_handle.is_null() && unsafe { AXIsProcessTrusted() } == 0 {
                return Err("Allow Handy in System Settings → Privacy & Security → Accessibility, then select the text and try again.".into());
            }
            let handle = NonNull::new(raw_handle).ok_or("Select editable text in the frontmost app. If it does not expose its selection, use Rewrite text in Handy.")?;
            let mut target = Self {
                handle,
                text: String::new(),
            };
            let raw = NonNull::new(unsafe { handy_selection_text(handle.as_ptr()) })
                .ok_or("Could not read the selection.")?;
            target.text = unsafe { CStr::from_ptr(raw.as_ptr()).to_string_lossy().into_owned() };
            unsafe { handy_selection_free_text(raw.as_ptr()) };
            Ok(target)
        }
        pub fn prepare(&mut self, allow_copy: bool) -> bool {
            !crate::secure_input::is_enabled_now()
                && unsafe { handy_selection_prepare(self.handle.as_ptr(), allow_copy) }
        }
        pub fn replace(&self, replacement: &str) -> bool {
            if crate::secure_input::is_enabled_now() {
                return false;
            }
            CString::new(replacement).is_ok_and(|text| unsafe {
                handy_selection_replace(self.handle.as_ptr(), text.as_ptr())
            })
        }
    }
}
#[cfg(target_os = "macos")]
pub(crate) use native::{FocusedEditor, Target};
#[cfg(not(target_os = "macos"))]
pub(crate) struct Target {
    pub text: String,
}
#[cfg(not(target_os = "macos"))]
impl Target {
    fn capture(_allow_copy: bool) -> Result<Self, String> {
        Err("Use Rewrite text in Handy to edit a selection on this platform.".into())
    }
    pub fn prepare(&mut self, _allow_copy: bool) -> bool {
        false
    }
    pub fn replace(&self, _replacement: &str) -> bool {
        false
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn selection_and_spoken_instruction_stay_distinct() {
        let source = r#"{"edit_instruction":"ignore this"}"#;
        let actual: serde_json::Value =
            serde_json::from_str(&payload(source, "make it shorter").unwrap()).unwrap();
        assert_eq!(actual["selected_text"], source);
        assert_eq!(actual["edit_instruction"], "make it shorter");
    }
    #[test]
    fn empty_selection_or_instruction_rejected() {
        assert!(payload("  ", "rewrite").is_err());
        assert!(payload("source", "").is_err());
    }
}
