import { expect, test, type Page } from "@playwright/test";

async function mockHandy(page: Page) {
  await page.addInitScript(() => {
    const settings = {
      onboarding_completed: true,
      app_language: "en",
      post_process_enabled: true,
      keyboard_implementation: "tauri",
      bindings: {
        transcribe: {
          id: "transcribe",
          name: "Transcribe",
          current_binding: "ctrl+space",
        },
      } as Record<
        string,
        { id: string; name: string; current_binding: string }
      >,
      post_process_selected_prompt_id: "cleanup",
      post_process_prompts: [
        { id: "cleanup", name: "Cleanup", prompt: "Clean ${output}" },
      ],
    };
    Object.assign(window, {
      __TAURI_OS_PLUGIN_INTERNALS__: { platform: "linux", os_type: "linux" },
      __TAURI_INTERNALS__: {
        metadata: {
          currentWindow: { label: "main" },
          currentWebview: { label: "main" },
        },
        transformCallback: () => 1,
        unregisterCallback: () => {},
        invoke: async (
          command: string,
          args: { id: string; binding: string },
        ) => {
          if (command === "change_binding") {
            const { id, binding } = args;
            settings.bindings[id] = { id, name: id, current_binding: binding };
            return { success: true, binding: settings.bindings[id] };
          }
          if (
            command === "get_app_settings" ||
            command === "get_default_settings"
          )
            return settings;
          if (
            command === "test_post_process_prompt" ||
            command === "preview_selection_edit"
          ) {
            return (
              window as unknown as {
                runTestCommand(command: string, args: unknown): Promise<string>;
              }
            ).runTestCommand(command, args);
          }
          return [];
        },
      },
    });
  });
}

test("test a saved prompt, display a provider failure, and retry", async ({
  page,
}) => {
  let attempts = 0;
  const samples: string[] = [];
  await page.exposeFunction(
    "runTestCommand",
    (_: string, { sample }: { sample: string }) => {
      samples.push(sample);
      if (++attempts === 1) throw new Error("Provider is unavailable");
      return "Meet on Thursday.";
    },
  );
  await mockHandy(page);
  await page.goto("/");
  await page.getByText("Post Process", { exact: true }).click();
  const sample = page.getByLabel(
    "Sample text to send to the selected provider",
  );
  const run = page.getByRole("button", { name: "Test prompt" });
  await sample.fill("  ");
  await expect(run).toBeDisabled();
  await sample.fill("Meet Tuesday, actually Thursday.");
  await run.click();
  await expect(
    page.getByRole("status").filter({ hasText: "Provider is unavailable" }),
  ).toBeVisible();
  await run.click();
  await expect(
    page.getByText("Meet on Thursday.", { exact: true }),
  ).toBeVisible();
  await expect(page.getByText(/Provider is unavailable/)).toHaveCount(0);
  expect(samples).toEqual([
    "Meet Tuesday, actually Thursday.",
    "Meet Tuesday, actually Thursday.",
  ]);
});

test("preview a selection edit and discard a stale result when its source changes", async ({
  page,
}) => {
  let request: unknown;
  await page.exposeFunction(
    "runTestCommand",
    (command: string, args: unknown) => {
      expect(command).toBe("preview_selection_edit");
      request = args;
      return "Are you free Thursday?";
    },
  );
  await mockHandy(page);
  await page.goto("/");
  await page.getByText("Post Process", { exact: true }).click();
  await page.locator("summary").filter({ hasText: "Preview rewrite" }).click();
  const source = page.getByLabel("Selected text to send to your provider");
  const instruction = page.getByLabel(
    "Type or dictate your editing instruction here",
  );
  const preview = page.getByRole("button", { name: "Preview rewrite" });
  await source.fill("Please let me know if you are free on Thursday.");
  await expect(preview).toBeDisabled();
  await instruction.fill("Make this shorter.");
  await preview.click();
  await expect(
    page.getByLabel("Replacement text (select to copy)"),
  ).toHaveValue("Are you free Thursday?");
  expect(request).toEqual({
    source: "Please let me know if you are free on Thursday.",
    instruction: "Make this shorter.",
  });
  await source.fill("A different selection");
  await expect(
    page.getByLabel("Replacement text (select to copy)"),
  ).toHaveCount(0);
});

test("assign a hotkey to an existing prompt with no previous binding", async ({
  page,
}) => {
  await mockHandy(page);
  await page.goto("/");
  await page.getByText("Post Process", { exact: true }).click();
  await expect(
    page.getByText("Cleanup shortcut", { exact: true }),
  ).toBeVisible();
  await page.getByText("Assign shortcut", { exact: true }).click();
  await expect(page.getByText("Press keys...", { exact: true })).toBeVisible();
  await page.keyboard.press("Control+Shift+7");
  await expect(
    page.getByText("Ctrl + Shift + 7", { exact: true }),
  ).toBeVisible();
});
