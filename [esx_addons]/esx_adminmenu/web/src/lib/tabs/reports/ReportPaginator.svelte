<!--
  SPDX-License-Identifier: GPL-3.0-only
  Copyright (C) 2022-2026 ESX Framework
-->
<script lang="ts">
    import { t } from "$lib/shared/util/util";

    const { page, canPrevious, canNext, disabled = false, onPrevious, onNext } = $props<{
        page: number;
        canPrevious: boolean;
        canNext: boolean;
        disabled?: boolean;
        onPrevious: () => void;
        onNext: () => void;
    }>();
</script>

<nav class="report-paginator" aria-label={t("reports_pagination")}>
    <button
        class="report-button icon"
        type="button"
        title={t("reports_previous_page")}
        aria-label={t("reports_previous_page")}
        disabled={disabled || !canPrevious}
        onclick={onPrevious}
    >
        <svg viewBox="0 0 16 16" fill="none" aria-hidden="true"><path d="m10 3.5-4.5 4.5 4.5 4.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
    </button>
    <span class="report-page-number" aria-live="polite">{t("reports_page")} <strong>{page}</strong></span>
    <button
        class="report-button icon"
        type="button"
        title={t("reports_next_page")}
        aria-label={t("reports_next_page")}
        disabled={disabled || !canNext}
        onclick={onNext}
    >
        <svg viewBox="0 0 16 16" fill="none" aria-hidden="true"><path d="m6 3.5 4.5 4.5-4.5 4.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
    </button>
</nav>
