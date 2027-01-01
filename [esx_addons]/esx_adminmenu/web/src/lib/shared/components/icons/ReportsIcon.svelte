<!--
  SPDX-License-Identifier: GPL-3.0-only
  Copyright (C) 2022-2026 ESX Framework
-->
<script lang="ts">
  const { class: className } = $props<{ class?: string }>();
</script>

<svg class={`data-component-icon ${className ?? ""}`} viewBox="0 0 16 16" fill="none" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
    <path d="M2 2.5H14V11.5H7L3 14.5V11.5H2V2.5Z" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M8 5V7.5M8 9.5V9.6" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/>
</svg>
