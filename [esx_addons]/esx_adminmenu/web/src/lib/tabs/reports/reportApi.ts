/*
 * SPDX-License-Identifier: GPL-3.0-only
 * Copyright (C) 2022-2026 ESX Framework
 */
import { fetchNui } from "$lib/shared/nui/fetchNUI";
import type { CreateReportResponse, PersonalReportPage, Report, ReportAction, ReportCategory, ReportDetail, ReportFilter, ReportPage } from "./types";
import type { NuiSuccess } from "$lib/shared/nui/admin";

export function listMyReports(beforeId?: number): Promise<PersonalReportPage | null> {
    return fetchNui<PersonalReportPage>("reports:listMyReports", { beforeId });
}

export function createReport(category: ReportCategory, message: string): Promise<CreateReportResponse | null> {
    return fetchNui<CreateReportResponse>("reports:create", { category, message });
}

export function listReports(status: ReportFilter, search: string, beforeId?: number): Promise<ReportPage | null> {
    return fetchNui<ReportPage>("reports:listReports", { status, search, beforeId });
}

export function getReportDetail(id: number): Promise<ReportDetail | null> {
    return fetchNui<ReportDetail>("reports:getReportDetail", { id });
}

export function updateReport(report: Report, action: ReportAction, resolution: string): Promise<NuiSuccess | null> {
    return fetchNui<NuiSuccess>("reports:updateReport", { id: report.id, version: report.version, action, resolution });
}
