<!--
  SPDX-License-Identifier: GPL-3.0-only
  Copyright (C) 2022-2026 ESX Framework
-->
<script lang="ts">
    import { onMount } from "svelte";
    import "./Reports.css";
    import { t } from "$lib/shared/util/util";
    import { notifications } from "$lib/shared/stores/notifications.svelte";
    import { formatLastVisited, getTimestampMs } from "$lib/shared/util/formatter";
    import { listenNui } from "$lib/shared/nui/receiveNUI";
    import ReportsIcon from "$lib/shared/components/icons/ReportsIcon.svelte";
    import ReportPaginator from "./ReportPaginator.svelte";
    import { getReportDetail, listReports, updateReport } from "./reportApi";
    import type { Report, ReportAction, ReportFilter, ReportSummary } from "./types";

    let reports = $state<ReportSummary[]>([]);
    let selectedId = $state<number | null>(null);
    let selected = $state<Report | null>(null);
    let status = $state<ReportFilter>("active");
    let search = $state("");
    let loading = $state(false);
    let detailLoading = $state(false);
    let busy = $state(false);
    let error = $state("");
    let detailError = $state("");
    let pageCursors = $state<(number | null)[]>([null]);
    let nextCursor = $state<number | null>(null);
    let listElement = $state<HTMLDivElement>();
    let resolution = $state("");
    let maxResolutionLength = $state(500);
    let confirmRelease = $state(false);
    let appliedStatus = $state<ReportFilter>("active");
    let appliedSearch = $state("");
    let searchTimer: ReturnType<typeof setTimeout> | undefined;
    let refreshTimer: ReturnType<typeof setTimeout> | undefined;
    let listRequest = 0;
    let detailRequest = 0;
    let disposed = false;

    const queryChanged = $derived(status !== appliedStatus || search.trim() !== appliedSearch);
    const resolutionLength = $derived(Array.from(resolution.trim()).length);
    const date = (value?: number | null) => formatLastVisited(getTimestampMs(value), "-");

    async function select(id: number | null, force = false) {
        if (disposed) {
            return;
        }

        const changed = selectedId !== id;

        if (!changed && !force && (selected || detailLoading)) {
            return;
        }

        if (changed) {
            resolution = "";
            confirmRelease = false;
        }

        selectedId = id;
        selected = null;
        detailError = "";
        const request = ++detailRequest;
        detailLoading = id !== null;

        if (id === null) {
            return;
        }

        const response = await getReportDetail(id);

        if (disposed || request !== detailRequest || selectedId !== id) {
            return;
        }

        detailLoading = false;

        if (!response?.success || !response.report || response.report.id !== id) {
            detailError = response?.err ?? t("reports_unavailable");
            return;
        }

        const currentSummary = reports.find((row) => row.id === id);

        if (currentSummary && currentSummary.version > response.report.version) {
            detailError = t("reports_conflict");
            return;
        }

        selected = response.report;
        maxResolutionLength = response.maxResolutionLength ?? 500;

        if (selected.status !== "claimed" || !selected.assignedToMe) {
            resolution = "";
        }

        confirmRelease = false;
    }

    async function load(target = pageCursors, forceDetail = false) {
        if (disposed) {
            return;
        }

        const query = search.trim();
        const filter = status;
        const changed = query !== appliedSearch || filter !== appliedStatus;
        const cursors = changed ? [null] : [...target];
        const request = ++listRequest;
        error = "";

        if (changed) {
            appliedSearch = query;
            appliedStatus = filter;
            reports = [];
            pageCursors = [null];
            nextCursor = null;
            void select(null, true);
        }

        if (Array.from(query).length === 1 && !/^\d$/.test(query)) {
            error = t("reports_search_short");
            loading = false;
            return;
        }

        loading = true;
        const response = await listReports(filter, query, cursors[cursors.length - 1] ?? undefined);

        if (disposed || request !== listRequest) {
            return;
        }

        loading = false;

        if (!response?.success) {
            error = response?.err ?? t("reports_unavailable");
            return;
        }

        const rows = Array.isArray(response.reports) ? response.reports : [];

        if (!rows.length && cursors.length > 1) {
            await load([null], forceDetail);
            return;
        }

        if (changed || cursors.length !== pageCursors.length) {
            if (listElement) {
                listElement.scrollTop = 0;
            }
        }

        reports = rows;
        pageCursors = cursors;
        nextCursor = response.hasMore === true ? response.nextCursor ?? null : null;
        const summary = rows.find((row) => row.id === selectedId) ?? rows[0];
        const refreshDetail = forceDetail || (!!selected && summary?.version !== selected.version);

        if (!summary) {
            void select(null, true);
        } else if (summary.id !== selectedId || refreshDetail || (!selected && !detailLoading)) {
            void select(summary.id, refreshDetail);
        }
    }

    function refresh() {
        clearTimeout(searchTimer);
        searchTimer = undefined;
        clearTimeout(refreshTimer);
        refreshTimer = undefined;

        void load(queryChanged ? [null] : pageCursors, true);
    }

    function changeFilter(event: Event) {
        status = (event.currentTarget as HTMLSelectElement).value as ReportFilter;
        clearTimeout(searchTimer);
        searchTimer = undefined;

        void load([null]);
    }

    function onSearchInput() {
        clearTimeout(searchTimer);

        searchTimer = setTimeout(() => {
            searchTimer = undefined;
            void load([null]);
        }, 350);
    }

    function previousPage() {
        if (!loading && !busy && !queryChanged && pageCursors.length > 1) {
            void load(pageCursors.slice(0, -1));
        }
    }

    function nextPage() {
        if (!loading && !busy && !queryChanged && nextCursor !== null) {
            void load([...pageCursors, nextCursor]);
        }
    }

    // Coalesce refreshes without starvation and jitter staff requests so they
    // do not all refresh the database simultaneously after a notification.
    function scheduleRefresh() {
        if (disposed || refreshTimer !== undefined) {
            return;
        }

        refreshTimer = setTimeout(() => {
            refreshTimer = undefined;

            if (busy || loading || detailLoading || searchTimer !== undefined) {
                scheduleRefresh();
                return;
            }

            void load(pageCursors);
        }, 700 + Math.floor(Math.random() * 400));
    }

    onMount(() => {
        void load();

        const stop = listenNui<{ action: string }>((message) => {
            if (message.action === "reportsChanged") {
                scheduleRefresh();
            }
        });

        return () => {
            disposed = true;
            clearTimeout(searchTimer);
            clearTimeout(refreshTimer);
            stop();
        };
    });

    async function act(action: ReportAction) {
        if (!selected || busy || loading || detailLoading || queryChanged) {
            return;
        }

        if (action === "resolve" && (resolutionLength < 1 || resolutionLength > maxResolutionLength)) {
            return;
        }

        const report = selected;
        busy = true;
        const response = await updateReport(report, action, resolution.trim());

        if (disposed) {
            return;
        }

        busy = false;
        confirmRelease = false;

        if (response?.success) {
            notifications.success(t("reports_update_success"));
            resolution = "";
        }

        await load(pageCursors, true);

        if (!disposed && !response?.success) {
            error = response?.err ?? t("reports_unavailable");
        }
    }
</script>

<div class="reports-page">
    <header class="reports-heading">
        <div>
            <h1>{t("reports_title")}</h1>
            <p>{reports.length} · {t("reports_count")}</p>
        </div>
        <div class="reports-filters">
            <select
                class="report-field"
                value={status}
                onchange={changeFilter}
                disabled={busy}
                aria-label={t("reports_status_filter")}
            >
                <option value="active">{t("reports_active")}</option>
                <option value="open">{t("reports_status_open")}</option>
                <option value="claimed">{t("reports_status_claimed")}</option>
                <option value="resolved">{t("reports_status_resolved")}</option>
                <option value="all">{t("reports_all")}</option>
            </select>
            <div class="report-search">
                <svg viewBox="0 0 16 16" fill="none" aria-hidden="true"><circle cx="7" cy="7" r="4.5" stroke="currentColor" stroke-width="1.7"/><path d="m10.5 10.5 3.5 3.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>
                <input
                    class="report-field"
                    bind:value={search}
                    oninput={onSearchInput}
                    disabled={busy}
                    maxlength="100"
                    placeholder={t("reports_search")}
                    aria-label={t("reports_search")}
                />
            </div>
            <button
                type="button"
                class="report-button icon"
                onclick={refresh}
                disabled={loading || busy}
                title={t("reports_refresh")}
                aria-label={t("reports_refresh")}
            >
                <svg viewBox="0 0 16 16" fill="none" aria-hidden="true"><path d="M13.5 6A5.7 5.7 0 1 0 13 11M13.5 2.5V6.5H9.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
            </button>
        </div>
    </header>
    {#if error}
        <div class="report-error reports-error" role="alert">{error}<button class="report-button" type="button" onclick={refresh}>{t("reports_retry")}</button></div>
    {/if}
    <div class="reports-content">
        <div class="reports-list-panel">
            <div class="reports-list" bind:this={listElement} aria-label={t("reports_title")}>
                {#if loading && reports.length === 0}
                    <div class="report-empty"><div class="spinner"></div><span>{t("reports_loading")}</span></div>
                {:else if reports.length === 0}
                    <div class="report-empty"><ReportsIcon /><span>{t("reports_empty")}</span></div>
                {:else}
                    {#each reports as report (report.id)}
                        <button
                            type="button"
                            class="report-row"
                            class:active={selectedId === report.id}
                            onclick={() => select(report.id)}
                            aria-pressed={selectedId === report.id}
                            disabled={busy || loading || queryChanged}
                        >
                            <div class="report-row-top"><span class="report-id">#{report.id}</span><span class={`report-status ${report.status}`}>{t(`reports_status_${report.status}`)}</span></div>
                            <div class="report-row-name">{report.reporter_name}</div>
                            <div class="report-row-preview">{report.preview}</div>
                            <div class="report-row-meta"><span>{t(`reports_category_${report.category}`)}</span><span>{date(report.created_at)}</span></div>
                        </button>
                    {/each}
                {/if}
            </div>
            <ReportPaginator
                page={pageCursors.length}
                canPrevious={pageCursors.length > 1}
                canNext={nextCursor !== null}
                disabled={loading || busy || queryChanged}
                onPrevious={previousPage}
                onNext={nextPage}
            />
        </div>
        <section class="report-detail" aria-label={t("reports_title")}>
            {#if detailLoading}
                <div class="report-empty"><div class="spinner"></div><span>{t("reports_loading")}</span></div>
            {:else if detailError}
                <div class="report-empty"><p class="report-error" role="alert">{detailError}</p><button class="report-button" type="button" onclick={() => select(selectedId, true)}>{t("reports_retry")}</button></div>
            {:else if selected}
                <header class="report-detail-header">
                    <div class="report-detail-title"><span class="report-id">#{selected.id}</span><h2>{t(`reports_category_${selected.category}`)}</h2></div>
                    <span class={`report-status ${selected.status}`}>{t(`reports_status_${selected.status}`)}</span>
                </header>
                <div class="report-detail-meta">
                    <div><span>{t("reports_reporter")}</span><strong>{selected.reporter_name}</strong><small class:connected={!!selected.reporterSource}><i></i>{selected.reporterSource ? `${t("reports_online")} · ID ${selected.reporterSource}` : t("reports_offline")}</small></div>
                    <div><span>{t("reports_assignee")}</span><strong>{selected.assignee_name || t("reports_unassigned")}{selected.assignedToMe ? ` (${t("reports_you")})` : ""}</strong></div>
                    <div><span>{t("reports_created")}</span><strong>{date(selected.created_at)}</strong></div>
                    {#if selected.resolved_at}
                        <div><span>{t("reports_resolved_at")}</span><strong>{date(selected.resolved_at)}</strong></div>
                    {/if}
                </div>
                <div class="report-detail-body">
                    <h3>{t("reports_message")}</h3>
                    <p class="report-text">{selected.message}</p>
                </div>
                {#if selected.status === "resolved"}
                    <div class="report-detail-body"><h3>{t("reports_resolution")}</h3><p class="report-text resolution">{selected.resolution || "—"}</p></div>
                {:else if selected.status === "claimed" && selected.assignedToMe}
                    <div class="report-detail-body">
                        <label for="report-resolution">{t("reports_resolution")}</label>
                        <span class="report-note">{t("reports_resolution_hint")}</span>
                        <textarea
                            id="report-resolution"
                            class="report-field"
                            rows={3}
                            bind:value={resolution}
                            placeholder={t("reports_resolution_placeholder")}
                            maxlength={maxResolutionLength}
                            disabled={busy || loading || detailLoading || queryChanged}
                        ></textarea>
                        <div class="report-counter"><span></span><span>{resolutionLength}/{maxResolutionLength}</span></div>
                    </div>
                {/if}
                {#if selected.status !== "resolved"}
                    <footer class="report-actions report-detail-actions">
                        {#if selected.status === "open"}
                            <button
                                type="button"
                                class="report-button primary"
                                disabled={busy || loading || detailLoading || queryChanged}
                                onclick={() => act("claim")}
                            >{t("reports_claim")}</button>
                        {:else if confirmRelease}
                            <span class="report-confirm-text">{t("reports_release_confirm")}</span>
                            <button type="button" class="report-button" disabled={busy} onclick={() => confirmRelease = false}>{t("reports_cancel")}</button>
                            <button
                                type="button"
                                class="report-button primary"
                                disabled={busy || loading || detailLoading || queryChanged}
                                onclick={() => act("release")}
                            >{t("reports_confirm")}</button>
                        {:else}
                            <button
                                type="button"
                                class="report-button"
                                disabled={busy || loading || detailLoading || queryChanged}
                                onclick={() => confirmRelease = true}
                            >{t("reports_release")}</button>
                            {#if selected.assignedToMe}
                                <button
                                    type="button"
                                    class="report-button primary"
                                    disabled={busy || loading || detailLoading || queryChanged || resolutionLength < 1 || resolutionLength > maxResolutionLength}
                                    onclick={() => act("resolve")}
                                >{t("reports_resolve")}</button>
                            {/if}
                        {/if}
                    </footer>
                {/if}
            {:else}
                <div class="report-empty"><ReportsIcon /><span>{t("reports_select")}</span></div>
            {/if}
        </section>
    </div>
</div>
