<!--
  SPDX-License-Identifier: GPL-3.0-only
  Copyright (C) 2022-2026 ESX Framework
-->
<script lang="ts">
    import { onMount } from "svelte";
    import { t } from "$lib/shared/util/util";
    import { listMyReports } from "./reportApi";
    import { formatLastVisited, getTimestampMs } from "$lib/shared/util/formatter";
    import type { PersonalReport } from "./types";
    import ReportPaginator from "./ReportPaginator.svelte";

    let rows = $state<PersonalReport[]>([]);
    let loading = $state(false);
    let error = $state("");
    let pageCursors = $state<(number | null)[]>([null]);
    let nextCursor = $state<number | null>(null);
    let listElement = $state<HTMLDivElement>();
    let disposed = false;

    async function load(target = pageCursors) {
        if (loading || disposed) {
            return;
        }

        const cursors = [...target];
        loading = true;
        error = "";
        const response = await listMyReports(cursors[cursors.length - 1] ?? undefined);

        if (disposed) {
            return;
        }

        loading = false;

        if (!response?.success) {
            error = response?.err ?? t("reports_unavailable");
            return;
        }

        const page = Array.isArray(response.reports) ? response.reports : [];

        if (!page.length && cursors.length > 1) {
            await load([null]);
            return;
        }

        if (cursors.length !== pageCursors.length && listElement) {
            listElement.scrollTop = 0;
        }

        rows = page;
        pageCursors = cursors;
        nextCursor = response.hasMore === true ? response.nextCursor ?? null : null;
    }

    function previousPage() {
        if (!loading && pageCursors.length > 1) {
            void load(pageCursors.slice(0, -1));
        }
    }

    function nextPage() {
        if (!loading && nextCursor !== null) {
            void load([...pageCursors, nextCursor]);
        }
    }

    onMount(() => {
        void load();

        return () => {
            disposed = true;
        };
    });
</script>

<div class="report-personal-list">
    <div class="report-personal-toolbar"><span>{rows.length} · {t("reports_count")}</span><button type="button" class="report-button" disabled={loading} onclick={() => load()}>{t("reports_refresh")}</button></div>
    {#if error}
        <p class="report-error" role="alert">{error}</p>
    {/if}
    <div class="report-personal-rows" bind:this={listElement}>
        {#if loading && !rows.length}
            <div class="report-empty"><div class="spinner"></div><span>{t("reports_loading")}</span></div>
        {:else if !rows.length && !error}
            <div class="report-empty">{t("reports_empty")}</div>
        {:else}
            {#each rows as row (row.id)}
                <article class="report-personal-item">
                    <div class="report-row-top"><span class="report-id">#{row.id} · {t(`reports_category_${row.category}`)}</span><span class={`report-status ${row.status}`}>{t(`reports_status_${row.status}`)}</span></div>
                    <div class="report-row-meta">{formatLastVisited(getTimestampMs(row.created_at), "—")}</div>
                    <p class="report-text">{row.message}</p>
                    {#if row.status === "resolved" && row.resolution}
                        <h3>{t("reports_resolution")}</h3><p class="report-text resolution">{row.resolution}</p>
                    {/if}
                </article>
            {/each}
        {/if}
    </div>
    <ReportPaginator
        page={pageCursors.length}
        canPrevious={pageCursors.length > 1}
        canNext={nextCursor !== null}
        disabled={loading}
        onPrevious={previousPage}
        onNext={nextPage}
    />
</div>
