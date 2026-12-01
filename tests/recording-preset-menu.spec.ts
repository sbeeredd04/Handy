import { expect, test } from "@playwright/test";

test("recording pill opens the preset picker only while listening", async ({
  page,
}) => {
  let opened = 0;
  await page.exposeFunction("openPicker", () => opened++);
  await page.addInitScript(() => {
    const callbacks = new Map<number, (event: { payload: string }) => void>();
    Object.assign(window, {
      __TAURI_INTERNALS__: {
        transformCallback(fn: (event: { payload: string }) => void) {
          const id = callbacks.size + 1;
          callbacks.set(id, fn);
          return id;
        },
        invoke(command: string, args: { event: string; handler: number }) {
          if (command === "get_app_settings")
            return Promise.resolve({
              post_process_enabled: true,
              app_language: "en",
            });
          if (
            command === "plugin:event|listen" &&
            args.event === "show-overlay"
          ) {
            window.addEventListener("test-overlay", (e) =>
              callbacks.get(args.handler)?.({
                payload: (e as CustomEvent<string>).detail,
              }),
            );
          }
          if (command === "show_recording_preset_menu")
            return (
              window as unknown as { openPicker(): Promise<void> }
            ).openPicker();
          return Promise.resolve(1);
        },
      },
    });
  });
  await page.goto("/src/overlay/index.html");
  const picker = page.getByRole("button", { name: "Use for This Recording" });
  await expect(async () => {
    await page.evaluate(() =>
      window.dispatchEvent(
        new CustomEvent("test-overlay", { detail: "recording" }),
      ),
    );
    await expect(picker).toBeVisible({ timeout: 300 });
  }).toPass({ timeout: 5000 });
  await picker.click();
  await expect.poll(() => opened).toBe(1);
  await page.evaluate(() =>
    window.dispatchEvent(
      new CustomEvent("test-overlay", { detail: "processing" }),
    ),
  );
  await expect(picker).toHaveCount(0);
});
