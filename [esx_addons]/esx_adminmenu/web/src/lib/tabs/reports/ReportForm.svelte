<!--
  SPDX-License-Identifier: GPL-3.0-only
  Copyright (C) 2022-2026 ESX Framework
-->
<script lang="ts">
    import "./Reports.css";
    import { uiState } from "$lib/shared/stores/user.svelte";
    import { t } from "$lib/shared/util/util";
    import { createReport } from "./reportApi";
    import ReportHistory from "./ReportHistory.svelte";
    import ReportsIcon from "$lib/shared/components/icons/ReportsIcon.svelte";
    import { categories, type ReportCategory } from "./types";

    const { onClose } = $props<{ onClose: () => void | Promise<void> }>();
    let view = $state<"new" | "history">("new");
    let category = $state<ReportCategory>("general");
    let message = $state("");
    let busy = $state(false);
    let error = $state("");
    const length = $derived(Array.from(message.trim()).length);
    const valid = $derived(length >= uiState.reportSettings.minMessageLength && length <= uiState.reportSettings.maxMessageLength);

    async function submit(event: SubmitEvent) {
        event.preventDefault();

        if (busy || !valid) {
            return;
        }

        busy = true;
        error = "";
        const result = await createReport(category, message.trim());
        busy = false;

        if (!result?.success) {
            error = result?.err ?? t("reports_unavailable");
        }

        // The Lua client closes the NUI and releases focus only after the insert is confirmed.
    }
</script>

<div class="report-form" role="dialog" aria-modal="true" aria-labelledby="report-form-title">
    <header class="report-form-header">
        <div class="report-form-icon"><ReportsIcon /></div>
        <div>
            <h1 id="report-form-title">{t("reports_title")}</h1>
            {#if view === "new"}
                <p>{t("reports_submit_hint")}</p>
            {/if}
        </div>
        <button
            type="button"
            class="report-close"
            onclick={onClose}
            aria-label={t("reports_close")}
            disabled={busy}
        >×</button>
    </header>
    <nav class="report-form-tabs" aria-label={t("reports_title")}>
        <button
            type="button"
            class:active={view === "new"}
            aria-pressed={view === "new"}
            disabled={busy}
            onclick={() => view = "new"}
        >{t("reports_new")}</button>
        <button
            type="button"
            class:active={view === "history"}
            aria-pressed={view === "history"}
            disabled={busy}
            onclick={() => view = "history"}
        >{t("reports_my_reports")}</button>
    </nav>
    {#if view === "new"}
        <form onsubmit={submit}>
            <label for="report-category">{t("reports_category")}</label>
            <select id="report-category" class="report-field" bind:value={category} disabled={busy}>
                {#each categories as option}
                    <option value={option}>{t(`reports_category_${option}`)}</option>
                {/each}
            </select>
            <label for="report-message">{t("reports_message")}</label>
            <textarea
                id="report-message"
                class="report-field"
                placeholder={t("reports_message_placeholder")}
                bind:value={message}
                maxlength={uiState.reportSettings.maxMessageLength}
                rows={6}
                disabled={busy}
            ></textarea>
            <div class="report-counter"><span>{t("reports_length_hint")}: {uiState.reportSettings.minMessageLength}</span><span>{length}/{uiState.reportSettings.maxMessageLength}</span></div>
            {#if error}
                <p class="report-error" role="alert">{error}</p>
            {/if}
            <footer class="report-actions">
                <button type="button" class="report-button" onclick={onClose} disabled={busy}>{t("reports_cancel")}</button>
                <button type="submit" class="report-button primary" disabled={!valid || busy}>{busy ? t("reports_sending") : t("reports_submit")}</button>
            </footer>
        </form>
    {:else}
        <ReportHistory />
    {/if}
</div>
