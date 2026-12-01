import { useState } from "react";
import { useTranslation } from "react-i18next";
import { invoke } from "@tauri-apps/api/core";
import { Textarea } from "@/components/ui";
import { Button } from "@/components/ui/Button";

export function SelectionEditor() {
  const { t } = useTranslation();
  const [source, setSource] = useState("");
  const [instruction, setInstruction] = useState("");
  const [result, setResult] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function rewrite() {
    setBusy(true);
    setError("");
    setResult("");
    try {
      setResult(
        await invoke<string>("preview_selection_edit", { source, instruction }),
      );
    } catch (cause) {
      setError(String(cause));
    } finally {
      setBusy(false);
    }
  }

  return (
    <details className="rounded-md border border-line p-3">
      <summary className="cursor-pointer font-semibold">
        {t("settings.postProcessing.rewrite.title")}
      </summary>
      <div className="mt-3 flex flex-col gap-2">
        <label htmlFor="edit-source">
          {t("settings.postProcessing.rewrite.source")}
        </label>
        <Textarea
          id="edit-source"
          value={source}
          disabled={busy}
          onChange={(e) => {
            setSource(e.target.value);
            setResult("");
          }}
        />
        <label htmlFor="edit-instruction">
          {t("settings.postProcessing.rewrite.instruction")}
        </label>
        <Textarea
          id="edit-instruction"
          value={instruction}
          disabled={busy}
          onChange={(e) => {
            setInstruction(e.target.value);
            setResult("");
          }}
        />
        <Button
          onClick={rewrite}
          disabled={busy || !source.trim() || !instruction.trim()}
        >
          {t(
            busy
              ? "settings.postProcessing.rewrite.pending"
              : "settings.postProcessing.rewrite.run",
          )}
        </Button>
        {error && <p role="alert">{error}</p>}
        {result && (
          <>
            <label htmlFor="edit-result">
              {t("settings.postProcessing.rewrite.result")}
            </label>
            <Textarea
              readOnly
              id="edit-result"
              value={result}
              onFocus={(e) => e.currentTarget.select()}
            />
          </>
        )}
      </div>
    </details>
  );
}
