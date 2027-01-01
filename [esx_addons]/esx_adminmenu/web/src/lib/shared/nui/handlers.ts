/*
 * SPDX-License-Identifier: GPL-3.0-only
 * Copyright (C) 2022-2026 ESX Framework
 */

import { listenNui } from "./receiveNUI";
import type { ServerEnvironmentState, ServerState } from "../types/server";
import { server } from "../stores/server.svelte";
import type { Translations } from "../stores/translations.svelte";
import { translations } from "../stores/translations.svelte";
import { uiState } from "../stores/user.svelte";
import type { VehicleSpawnerConfig } from "../stores/user.svelte";
import { currentPage } from "../stores/navigation.svelte";
import { stopSpectate } from "./admin";
import { copyToClipboardChromium } from "../util/util";
import { fetchNui } from "./fetchNUI";
import { clipboard } from "../stores/clipboard.svelte";
import type { Player } from "../../tabs/players/types/player";
import type { Impound } from "../types/impounds";

type NuiMessage =
	| { action: "initResource"; data: { translations: Translations; serverData: ServerState; impounds: Record<string, Impound> | Impound[]; vehicleConfig?: VehicleSpawnerConfig; canManageReports?: boolean } }
	| { action: "openAdmin"; data: Player[] }
	| { action: "openAdminDashboard"; data: { players: Player[]; serverData?: ServerState; selectedPlayerId?: number; selectedPage?: "reports"; canManageReports?: boolean; impounds?: Record<string, Impound> | Impound[] } }
	| { action: "reportFormPing" }
	| { action: "openReportForm"; data: { translations: Translations; minMessageLength: number; maxMessageLength: number } }
	| { action: "openAdminMenu"; data?: { canManageReports?: boolean; serverData?: ServerState; impounds?: Record<string, Impound> | Impound[] } }
	| { action: "updateServerData"; data: ServerState }
	| { action: "updatePopulationDensity"; data: Partial<ServerEnvironmentState> }
	| { action: "adminMenuState"; data: { action: string; active: boolean; value?: string } }
	| { action: "updatePlayers"; data: Player[] }
	| { action: "stopSpectate"; data: boolean }
	| { action: "closeAdmin" }
	| { action: "copyToClipboard"; data: string; requestId?: number }
	| { action: "showClipboard"; data: string; requestId?: number }
	| { action: "closeClipboard"; requestId?: number };

listenNui<NuiMessage>((msg) => {
	switch (msg.action) {
		case "initResource":
			if (!msg.data) return;

			server.set(msg.data.serverData);

			if (msg.data.translations && Object.keys(msg.data.translations).length > 0) {
				translations.set(msg.data.translations);
			}

			uiState.setImpounds(msg.data.impounds ?? {});
			uiState.setVehicleConfig(msg.data.vehicleConfig);

			if (msg.data.canManageReports !== undefined) {
				uiState.canManageReports = msg.data.canManageReports;
			}

			break;

		case "openAdmin":
			if (!msg.data) return null;
			uiState.openDashboard(msg.data);
			break;

		case "openAdminDashboard":
			if (!msg.data) return null;
			if (msg.data.serverData) {
				server.set(msg.data.serverData);
			}
			if (msg.data.impounds) {
				uiState.setImpounds(msg.data.impounds);
			}

			if (msg.data.canManageReports !== undefined) {
				uiState.canManageReports = msg.data.canManageReports;
			}

			uiState.openDashboard(msg.data.players ?? [], msg.data.selectedPlayerId ?? null);

			if (msg.data.selectedPage === "reports" && uiState.canManageReports) {
				currentPage.set("reports");
			} else if (msg.data.selectedPlayerId !== undefined) {
				currentPage.set("ply_management");
			}
			break;

		case "reportFormPing":
			void fetchNui("reports:ready");
			break;

		case "openReportForm":
			translations.set(msg.data.translations ?? {});
			uiState.openReportForm({ minMessageLength: msg.data.minMessageLength, maxMessageLength: msg.data.maxMessageLength });
			break;

		case "openAdminMenu":
			if (msg.data?.canManageReports !== undefined) {
				uiState.canManageReports = msg.data.canManageReports;
			}

			if (msg.data?.serverData) {
				server.set(msg.data.serverData);
			}
			if (msg.data?.impounds) {
				uiState.setImpounds(msg.data.impounds);
			}
			uiState.openMenu();
			break;

		case "updateServerData":
			if (!msg.data) return null;
			server.set(msg.data);
			break;

		case "updatePopulationDensity":
			server.setEnvironment(msg.data);
			break;

		case "adminMenuState":
			if (!msg.data) return null;
			uiState.setAdminMenuState(msg.data.action, msg.data.active);
			uiState.setAdminMenuBadge(msg.data.action, msg.data.value);
			break;

		case "updatePlayers":
			if (!msg.data) return null;
			uiState.setPlayers(msg.data);
			break;
		case "stopSpectate":
			if (!msg.data) return null;
			stopSpectate(msg.data);
			break;

		case "closeAdmin":
			uiState.close();
			clipboard.close();
			break;
		case "showClipboard":
			clipboard.open(msg.data, msg.requestId);
			break;
		case "closeClipboard":
			clipboard.close(msg.requestId);
			break;

		case "copyToClipboard":
			if (!msg.data) return null;
			void copyToClipboardChromium(msg.data).then((success) => {
				if (Number.isSafeInteger(msg.requestId)) {
					void fetchNui("clipboardResult", { requestId: msg.requestId, success });
				}
			});
			break;
	}
});
