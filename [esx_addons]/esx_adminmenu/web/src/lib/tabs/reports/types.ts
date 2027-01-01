/*
 * SPDX-License-Identifier: GPL-3.0-only
 * Copyright (C) 2022-2026 ESX Framework
 */

import type { NuiSuccess } from "$lib/shared/nui/admin";

export const categories = ["general", "player", "bug", "other"] as const;
export type ReportCategory = (typeof categories)[number];
export type ReportStatus = "open" | "claimed" | "resolved";
export type ReportFilter = "active" | "all" | ReportStatus;
export type ReportAction = "claim" | "release" | "resolve";

export type Report = {
    id: number;
    reporter_name: string;
    reporterSource?: number | null;
    category: ReportCategory;
    message: string;
    status: ReportStatus;
    assignee_name?: string | null;
    assignedToMe: boolean;
    resolution?: string | null;
    version: number;
    created_at: number;
    updated_at: number;
    resolved_at?: number | null;
};

export type ReportSummary = Pick<Report, "id" | "reporter_name" | "category" | "status" | "version" | "created_at"> & {
    preview: string;
};

export type ReportPage = NuiSuccess & {
    reports?: ReportSummary[];
    hasMore?: boolean;
    nextCursor?: number | null;
};

export type ReportDetail = NuiSuccess & {
    report?: Report;
    maxResolutionLength?: number;
};

export type CreateReportResponse = NuiSuccess & { id?: number };

export type PersonalReport = Pick<Report, "id" | "category" | "message" | "status" | "created_at" | "resolution" | "resolved_at">;
export type PersonalReportPage = NuiSuccess & { reports?: PersonalReport[]; hasMore?: boolean; nextCursor?: number | null };
