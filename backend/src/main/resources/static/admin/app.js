const STORAGE_TOKEN_KEY = "dispatch_admin_jwt";
const ALEXANDRIA_CENTER = [31.209, 29.925];
const STATS_POLL_MS = 5000;
const PAGE_LIMIT = 200;

const SEVERITY_COLORS = {
    1: "#84cc16",
    2: "#eab308",
    3: "#f59e0b",
    4: "#ea580c",
    5: "#dc2626"
};

const state = {
    token: sessionStorage.getItem(STORAGE_TOKEN_KEY) || "",
    map: null,
    canvasRenderer: null,
    incidentLayer: null,
    operatorLayer: null,
    incidents: new Map(),
    operators: new Map(),
    incidentMarkers: new Map(),
    operatorMarkers: new Map(),
    dirtyIncidents: new Set(),
    dirtyOperators: new Set(),
    renderScheduled: false,
    showResolved: true,
    showOffDuty: true,
    minSeverity: 1,
    statsTimer: null,
    ws: null,
    wsReconnectTimer: null,
    wsBackoffMs: 1000,
    wsBuffer: ""
};

const els = {
    loginOverlay: document.getElementById("login-overlay"),
    loginForm: document.getElementById("login-form"),
    emailInput: document.getElementById("email-input"),
    passwordInput: document.getElementById("password-input"),
    loginError: document.getElementById("login-error"),
    loginBtn: document.getElementById("login-btn"),
    app: document.getElementById("app"),
    wsStatus: document.getElementById("ws-status"),
    hdrActiveIncidents: document.getElementById("hdr-active-incidents"),
    hdrOnDutyUnits: document.getElementById("hdr-onduty-units"),
    hdrTotalUnits: document.getElementById("hdr-total-units"),
    toggleResolved: document.getElementById("toggle-resolved"),
    toggleOffDuty: document.getElementById("toggle-offduty"),
    severityFilter: document.getElementById("severity-filter"),
    fitBtn: document.getElementById("fit-btn"),
    reloadBtn: document.getElementById("reload-btn"),
    logoutBtn: document.getElementById("logout-btn"),
    statsHours: document.getElementById("stats-hours"),
    refreshStatsBtn: document.getElementById("refresh-stats-btn"),
    statsUpdated: document.getElementById("stats-updated"),
    statRtAvg: document.getElementById("stat-rt-avg"),
    statRtMin: document.getElementById("stat-rt-min"),
    statRtMax: document.getElementById("stat-rt-max"),
    statUtilPct: document.getElementById("stat-util-pct"),
    statUtilBar: document.getElementById("stat-util-bar"),
    statUOnDuty: document.getElementById("stat-u-onduty"),
    statUBusy: document.getElementById("stat-u-busy"),
    statUAvail: document.getElementById("stat-u-avail"),
    statUOff: document.getElementById("stat-u-off"),
    statIncTotal: document.getElementById("stat-inc-total"),
    statIPending: document.getElementById("stat-i-pending"),
    statIAssigned: document.getElementById("stat-i-assigned"),
    statIArrived: document.getElementById("stat-i-arrived"),
    statIResolved: document.getElementById("stat-i-resolved"),
    hourlyChart: document.getElementById("hourly-chart")
};

function escapeHtml(value) {
    return String(value ?? "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;");
}

function formatDuration(seconds) {
    if (seconds == null || Number.isNaN(seconds)) {
        return "--";
    }
    const s = Number(seconds);
    if (s < 60) {
        return `${s.toFixed(1)}s`;
    }
    const mins = Math.floor(s / 60);
    const rem = Math.round(s % 60);
    return `${mins}m ${rem}s`;
}

function formatTime(iso) {
    if (!iso) {
        return "--";
    }
    const d = new Date(iso);
    return Number.isNaN(d.getTime()) ? String(iso) : d.toLocaleTimeString();
}

function isOnMission(status) {
    return status === "on_mission" || status === "busy";
}

function setWsStatus(label, cls) {
    els.wsStatus.textContent = label;
    els.wsStatus.className = `pill ${cls}`;
}

function showLoginError(msg) {
    els.loginError.textContent = msg;
    els.loginError.classList.remove("hidden");
}

function clearLoginError() {
    els.loginError.textContent = "";
    els.loginError.classList.add("hidden");
}

async function apiFetch(path, options = {}) {
    const headers = { ...(options.headers || {}) };
    if (state.token) {
        headers.Authorization = `Bearer ${state.token}`;
    }
    if (options.body && !headers["Content-Type"]) {
        headers["Content-Type"] = "application/json";
    }
    const res = await fetch(path, { ...options, headers });
    if (res.status === 401) {
        handleUnauthorized();
        throw new Error("Session expired");
    }
    if (!res.ok) {
        let msg = `Request failed (${res.status})`;
        try {
            const err = await res.json();
            if (err?.error?.message) {
                msg = err.error.message;
            }
        } catch (_) {}
        throw new Error(msg);
    }
    if (res.status === 204) {
        return null;
    }
    return res.json();
}

async function fetchAllPages(basePath) {
    const sep = basePath.includes("?") ? "&" : "?";
    const first = await apiFetch(`${basePath}${sep}page=1&limit=${PAGE_LIMIT}`);
    const items = [...(first.items || [])];
    const totalPages = Math.ceil((first.total || 0) / PAGE_LIMIT);
    if (totalPages <= 1) {
        return items;
    }
    const promises = [];
    for (let p = 2; p <= totalPages; p++) {
        promises.push(apiFetch(`${basePath}${sep}page=${p}&limit=${PAGE_LIMIT}`));
    }
    const pages = await Promise.all(promises);
    for (const page of pages) {
        if (page?.items) {
            items.push(...page.items);
        }
    }
    return items;
}

function initMap() {
    if (state.map) {
        state.map.invalidateSize();
        return;
    }
    state.canvasRenderer = L.canvas({ padding: 0.5 });
    state.map = L.map("map", { preferCanvas: true }).setView(ALEXANDRIA_CENTER, 14);
    L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", {
        maxZoom: 19,
        attribution: "&copy; OpenStreetMap contributors"
    }).addTo(state.map);
    state.incidentLayer = L.layerGroup().addTo(state.map);
    state.operatorLayer = L.layerGroup().addTo(state.map);
}

function incidentStyle(inc) {
    const sevColor = SEVERITY_COLORS[inc.severity] || "#f59e0b";
    if (inc.status === "resolved") {
        return {
            radius: 4,
            fillColor: "#64748b",
            color: "#cbd5e1",
            weight: 1,
            fillOpacity: 0.45
        };
    }
    if (inc.status === "assigned") {
        return {
            radius: 5 + inc.severity,
            fillColor: "#2563eb",
            color: sevColor,
            weight: 2.5,
            fillOpacity: 0.9
        };
    }
    if (inc.status === "arrived") {
        return {
            radius: 5 + inc.severity,
            fillColor: "#9333ea",
            color: sevColor,
            weight: 2.5,
            fillOpacity: 0.9
        };
    }
    return {
        radius: 5 + inc.severity,
        fillColor: sevColor,
        color: "#ffffff",
        weight: 2,
        fillOpacity: 0.92
    };
}

function operatorStyle(op) {
    if (op.status === "available") {
        return {
            radius: 6,
            fillColor: "#10b981",
            color: "#064e3b",
            weight: 2.5,
            fillOpacity: 0.95
        };
    }
    if (isOnMission(op.status)) {
        return {
            radius: 6.5,
            fillColor: "#06b6d4",
            color: "#0f172a",
            weight: 2.5,
            fillOpacity: 0.95
        };
    }
    return {
        radius: 4.5,
        fillColor: "#475569",
        color: "#1e293b",
        weight: 1.5,
        fillOpacity: 0.65
    };
}

function shouldShowIncident(inc) {
    if (inc.lat == null || inc.lng == null) {
        return false;
    }
    if (!state.showResolved && inc.status === "resolved") {
        return false;
    }
    return (inc.severity || 1) >= state.minSeverity;
}

function shouldShowOperator(op) {
    if (op.lat == null || op.lng == null) {
        return false;
    }
    if (!state.showOffDuty && op.status === "off_duty") {
        return false;
    }
    return true;
}

function incidentPopupHtml(inc) {
    const assigned = inc.assignment
        ? `<div><strong>Operator:</strong> ${escapeHtml(inc.assignment.operatorName || `#${inc.assignment.operatorId}`)}</div>`
        : "";
    return `
        <div><strong>Incident #${inc.id}</strong> (${escapeHtml(inc.status)})</div>
        <div><strong>Severity:</strong> ${inc.severity} | <strong>Priority:</strong> ${Number(inc.effectivePriority || 0).toFixed(1)}</div>
        <div>${escapeHtml(inc.description)}</div>
        ${assigned}
        <div><strong>Reported:</strong> ${formatTime(inc.createdAt)}</div>
    `;
}

function operatorPopupHtml(op) {
    const statusLabel = isOnMission(op.status) ? "on_mission" : op.status;
    const mission = op.activeIncidentId
        ? `<div><strong>Active Incident:</strong> #${op.activeIncidentId}</div>`
        : "";
    return `
        <div><strong>${escapeHtml(op.name || `Unit #${op.userId}`)}</strong> (#${op.userId})</div>
        <div><strong>Status:</strong> ${escapeHtml(statusLabel)}</div>
        ${mission}
        <div><strong>Coords:</strong> ${Number(op.lat).toFixed(5)}, ${Number(op.lng).toFixed(5)}</div>
        <div><strong>Updated:</strong> ${formatTime(op.updatedAt)}</div>
    `;
}

function syncIncidentMarker(id) {
    const inc = state.incidents.get(id);
    const existing = state.incidentMarkers.get(id);
    if (!inc || !shouldShowIncident(inc)) {
        if (existing) {
            state.incidentLayer.removeLayer(existing);
            state.incidentMarkers.delete(id);
        }
        return;
    }
    const style = incidentStyle(inc);
    if (existing) {
        existing.setLatLng([Number(inc.lat), Number(inc.lng)]);
        existing.setStyle(style);
        existing.setRadius(style.radius);
        if (existing.isPopupOpen()) {
            existing.setPopupContent(incidentPopupHtml(inc));
        }
    } else {
        const marker = L.circleMarker([Number(inc.lat), Number(inc.lng)], {
            renderer: state.canvasRenderer,
            ...style
        });
        marker.on("click", () => {
            const current = state.incidents.get(id);
            if (current) {
                marker.bindPopup(incidentPopupHtml(current)).openPopup();
            }
        });
        marker.addTo(state.incidentLayer);
        state.incidentMarkers.set(id, marker);
    }
}

function syncOperatorMarker(userId) {
    const op = state.operators.get(userId);
    const existing = state.operatorMarkers.get(userId);
    if (!op || !shouldShowOperator(op)) {
        if (existing) {
            state.operatorLayer.removeLayer(existing);
            state.operatorMarkers.delete(userId);
        }
        return;
    }
    const style = operatorStyle(op);
    if (existing) {
        existing.setLatLng([Number(op.lat), Number(op.lng)]);
        existing.setStyle(style);
        existing.setRadius(style.radius);
        if (existing.isPopupOpen()) {
            existing.setPopupContent(operatorPopupHtml(op));
        }
    } else {
        const marker = L.circleMarker([Number(op.lat), Number(op.lng)], {
            renderer: state.canvasRenderer,
            ...style
        });
        marker.on("click", () => {
            const current = state.operators.get(userId);
            if (current) {
                marker.bindPopup(operatorPopupHtml(current)).openPopup();
            }
        });
        marker.addTo(state.operatorLayer);
        state.operatorMarkers.set(userId, marker);
    }
}

function updateHeaderCounts() {
    let activeIncidents = 0;
    for (const inc of state.incidents.values()) {
        if (inc.status !== "resolved") {
            activeIncidents++;
        }
    }
    let onDuty = 0;
    for (const op of state.operators.values()) {
        if (op.status === "available" || isOnMission(op.status)) {
            onDuty++;
        }
    }
    els.hdrActiveIncidents.textContent = String(activeIncidents);
    els.hdrOnDutyUnits.textContent = String(onDuty);
    els.hdrTotalUnits.textContent = String(state.operators.size);
}

function scheduleRender() {
    if (state.renderScheduled) {
        return;
    }
    state.renderScheduled = true;
    requestAnimationFrame(() => {
        state.renderScheduled = false;
        for (const id of state.dirtyIncidents) {
            syncIncidentMarker(id);
        }
        state.dirtyIncidents.clear();
        for (const id of state.dirtyOperators) {
            syncOperatorMarker(id);
        }
        state.dirtyOperators.clear();
        updateHeaderCounts();
    });
}

function redrawAllMarkers() {
    for (const id of state.incidents.keys()) {
        state.dirtyIncidents.add(id);
    }
    for (const id of state.operators.keys()) {
        state.dirtyOperators.add(id);
    }
    scheduleRender();
}

function clearMapEntities() {
    state.incidents.clear();
    state.operators.clear();
    state.incidentLayer?.clearLayers();
    state.operatorLayer?.clearLayers();
    state.incidentMarkers.clear();
    state.operatorMarkers.clear();
    state.dirtyIncidents.clear();
    state.dirtyOperators.clear();
    updateHeaderCounts();
}

function upsertIncident(inc) {
    if (!inc || inc.id == null) {
        return;
    }
    state.incidents.set(inc.id, inc);
    state.dirtyIncidents.add(inc.id);
}

function upsertOperator(op) {
    if (!op || op.userId == null) {
        return;
    }
    const prev = state.operators.get(op.userId);
    const merged = { ...prev, ...op };
    if (prev?.updatedAt && (!op.updatedAt || new Date(prev.updatedAt) > new Date(op.updatedAt))) {
        merged.lat = prev.lat;
        merged.lng = prev.lng;
        merged.updatedAt = prev.updatedAt;
    }
    state.operators.set(op.userId, merged);
    state.dirtyOperators.add(op.userId);
}

function applyLocationUpdate(loc) {
    if (!loc || loc.userId == null) {
        return;
    }
    const prev = state.operators.get(loc.userId);
    if (prev) {
        prev.lat = loc.lat;
        prev.lng = loc.lng;
        prev.updatedAt = loc.updatedAt;
    } else {
        state.operators.set(loc.userId, {
            userId: loc.userId,
            name: `Unit #${loc.userId}`,
            status: "off_duty",
            lat: loc.lat,
            lng: loc.lng,
            updatedAt: loc.updatedAt,
            activeAssignmentId: null,
            activeIncidentId: null
        });
    }
    state.dirtyOperators.add(loc.userId);
}

function handleAdminEvent(envelope) {
    if (!envelope || !envelope.event) {
        return;
    }
    const { event, data } = envelope;
    if (event === "map:batch" && data) {
        if (Array.isArray(data.incidents)) {
            for (const inc of data.incidents) {
                upsertIncident(inc);
            }
        }
        if (Array.isArray(data.operators)) {
            for (const op of data.operators) {
                upsertOperator(op);
            }
        }
        if (Array.isArray(data.locations)) {
            for (const loc of data.locations) {
                applyLocationUpdate(loc);
            }
        }
        scheduleRender();
    } else if (event === "map:reset") {
        clearMapEntities();
        loadInitialState();
    } else if (event === "incident:created" || event === "incident:updated") {
        upsertIncident(data);
        scheduleRender();
    } else if (event === "operator:status_updated") {
        upsertOperator(data);
        scheduleRender();
    } else if (event === "operator:location_updated") {
        applyLocationUpdate(data);
        scheduleRender();
    }
}

function buildStompFrame(command, headers, body = "") {
    let frame = `${command}\n`;
    for (const [k, v] of Object.entries(headers)) {
        frame += `${k}:${v}\n`;
    }
    frame += `\n${body}\0`;
    return frame;
}

function parseStompFrame(raw) {
    const clean = raw.replace(/^\r?\n+/, "");
    if (!clean) {
        return null;
    }
    const splitIdx = clean.indexOf("\n\n");
    const crlfIdx = clean.indexOf("\r\n\r\n");
    let headerPart = clean;
    let body = "";
    if (splitIdx !== -1 && (crlfIdx === -1 || splitIdx < crlfIdx)) {
        headerPart = clean.slice(0, splitIdx);
        body = clean.slice(splitIdx + 2);
    } else if (crlfIdx !== -1) {
        headerPart = clean.slice(0, crlfIdx);
        body = clean.slice(crlfIdx + 4);
    }
    const lines = headerPart.split(/\r?\n/);
    const command = lines[0];
    const headers = {};
    for (let i = 1; i < lines.length; i++) {
        const colon = lines[i].indexOf(":");
        if (colon > 0) {
            headers[lines[i].slice(0, colon)] = lines[i].slice(colon + 1);
        }
    }
    return { command, headers, body };
}

function disconnectWs() {
    if (state.wsReconnectTimer) {
        clearTimeout(state.wsReconnectTimer);
        state.wsReconnectTimer = null;
    }
    if (state.ws) {
        const socket = state.ws;
        state.ws = null;
        socket.onclose = null;
        socket.onerror = null;
        socket.onmessage = null;
        socket.close();
    }
    state.wsBuffer = "";
}

function connectWs() {
    disconnectWs();
    if (!state.token) {
        return;
    }
    const protocol = window.location.protocol === "https:" ? "wss:" : "ws:";
    const wsUrl = `${protocol}//${window.location.host}/ws`;
    setWsStatus("Connecting", "pill-warn");

    const ws = new WebSocket(wsUrl);
    state.ws = ws;

    ws.onopen = () => {
        ws.send(buildStompFrame("CONNECT", {
            "accept-version": "1.2",
            "heart-beat": "0,0",
            Authorization: `Bearer ${state.token}`
        }));
    };

    ws.onmessage = (evt) => {
        state.wsBuffer += evt.data;
        let nullIdx = state.wsBuffer.indexOf("\0");
        while (nullIdx !== -1) {
            const rawFrame = state.wsBuffer.slice(0, nullIdx);
            state.wsBuffer = state.wsBuffer.slice(nullIdx + 1);
            const frame = parseStompFrame(rawFrame);
            if (frame) {
                if (frame.command === "CONNECTED") {
                    state.wsBackoffMs = 1000;
                    setWsStatus("Live", "pill-live");
                    ws.send(buildStompFrame("SUBSCRIBE", {
                        id: "admin-map-sub",
                        destination: "/topic/admin.map"
                    }));
                } else if (frame.command === "MESSAGE" && frame.body) {
                    try {
                        handleAdminEvent(JSON.parse(frame.body));
                    } catch (_) {}
                } else if (frame.command === "ERROR") {
                    setWsStatus("Auth Error", "pill-offline");
                }
            }
            nullIdx = state.wsBuffer.indexOf("\0");
        }
    };

    ws.onerror = () => {
        setWsStatus("Error", "pill-offline");
    };

    ws.onclose = () => {
        if (!state.token) {
            setWsStatus("Offline", "pill-offline");
            return;
        }
        setWsStatus("Reconnecting", "pill-warn");
        const delay = state.wsBackoffMs;
        state.wsBackoffMs = Math.min(state.wsBackoffMs * 2, 10000);
        state.wsReconnectTimer = setTimeout(() => {
            connectWs();
            loadInitialState();
        }, delay);
    };
}

function fitBounds() {
    if (!state.map) {
        return;
    }
    const coords = [];
    for (const marker of state.incidentMarkers.values()) {
        coords.push(marker.getLatLng());
    }
    for (const marker of state.operatorMarkers.values()) {
        coords.push(marker.getLatLng());
    }
    if (coords.length === 0) {
        state.map.setView(ALEXANDRIA_CENTER, 14);
        return;
    }
    state.map.fitBounds(L.latLngBounds(coords).pad(0.15), { maxZoom: 16 });
}

function renderStats(stats) {
    if (!stats) {
        return;
    }
    const rt = stats.responseTimeSeconds || {};
    els.statRtAvg.textContent = formatDuration(rt.avg);
    els.statRtMin.textContent = formatDuration(rt.min);
    els.statRtMax.textContent = formatDuration(rt.max);

    const u = stats.unitUtilization || {};
    const pct = Math.round((Number(u.utilizationRate) || 0) * 1000) / 10;
    els.statUtilPct.textContent = `${pct.toFixed(1)}%`;
    els.statUtilBar.style.width = `${Math.min(100, Math.max(0, pct))}%`;
    els.statUOnDuty.textContent = String(u.onDuty ?? 0);
    els.statUBusy.textContent = String(u.busy ?? 0);
    els.statUAvail.textContent = String(u.available ?? 0);
    els.statUOff.textContent = String(u.offDuty ?? 0);

    const inc = stats.incidents || {};
    const total = (inc.pending || 0) + (inc.assigned || 0) + (inc.arrived || 0) + (inc.resolved || 0);
    els.statIncTotal.textContent = `${total} total`;
    els.statIPending.textContent = String(inc.pending ?? 0);
    els.statIAssigned.textContent = String(inc.assigned ?? 0);
    els.statIArrived.textContent = String(inc.arrived ?? 0);
    els.statIResolved.textContent = String(inc.resolved ?? 0);

    renderHourlyChart(stats.incidentsPerHour || []);
    els.statsUpdated.textContent = `Updated ${new Date().toLocaleTimeString()}`;
}

function renderHourlyChart(buckets) {
    if (!buckets.length) {
        els.hourlyChart.innerHTML = `<div class="empty-chart">No incidents in selected window</div>`;
        return;
    }
    const visible = buckets.slice(-12);
    const maxCount = Math.max(1, ...visible.map((b) => Number(b.count) || 0));
    els.hourlyChart.innerHTML = visible.map((bucket) => {
        const count = Number(bucket.count) || 0;
        const heightPct = Math.max(4, Math.round((count / maxCount) * 100));
        const hourLabel = String(bucket.hour || "").slice(11, 13) + "h";
        return `
            <div class="bar-col" title="${escapeHtml(bucket.hour)}: ${count}">
                <span class="bar-count">${count}</span>
                <div class="bar-fill" style="height:${heightPct}%"></div>
                <span class="bar-label">${escapeHtml(hourLabel)}</span>
            </div>
        `;
    }).join("");
}

async function fetchStats() {
    if (!state.token) {
        return;
    }
    try {
        const hours = Number(els.statsHours.value) || 24;
        const stats = await apiFetch(`/api/stats?hours=${hours}`);
        renderStats(stats);
    } catch (_) {}
}

function startStatsPolling() {
    stopStatsPolling();
    fetchStats();
    state.statsTimer = setInterval(fetchStats, STATS_POLL_MS);
}

function stopStatsPolling() {
    if (state.statsTimer) {
        clearInterval(state.statsTimer);
        state.statsTimer = null;
    }
}

async function loadInitialState() {
    if (!state.token) {
        return;
    }
    try {
        const [operators, incidents] = await Promise.all([
            fetchAllPages("/api/operators"),
            fetchAllPages("/api/incidents?sort=priority")
        ]);
        clearMapEntities();
        for (const op of operators) {
            upsertOperator(op);
        }
        for (const inc of incidents) {
            upsertIncident(inc);
        }
        scheduleRender();
    } catch (_) {}
}

function handleUnauthorized() {
    state.token = "";
    sessionStorage.removeItem(STORAGE_TOKEN_KEY);
    disconnectWs();
    stopStatsPolling();
    clearMapEntities();
    els.app.classList.add("hidden");
    els.loginOverlay.classList.remove("hidden");
}

async function startDashboard() {
    els.loginOverlay.classList.add("hidden");
    els.app.classList.remove("hidden");
    initMap();
    await loadInitialState();
    fitBounds();
    connectWs();
    startStatsPolling();
}

els.loginForm.addEventListener("submit", async (e) => {
    e.preventDefault();
    clearLoginError();
    els.loginBtn.disabled = true;
    try {
        const res = await fetch("/api/auth/login", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                email: els.emailInput.value.trim(),
                password: els.passwordInput.value
            })
        });
        const data = await res.json();
        if (!res.ok) {
            throw new Error(data?.error?.message || "Invalid credentials");
        }
        if (data?.user?.role !== "admin") {
            throw new Error("Admin account required");
        }
        state.token = data.token;
        sessionStorage.setItem(STORAGE_TOKEN_KEY, state.token);
        els.passwordInput.value = "";
        await startDashboard();
    } catch (err) {
        showLoginError(err.message || "Sign in failed");
    } finally {
        els.loginBtn.disabled = false;
    }
});

els.toggleResolved.addEventListener("change", () => {
    state.showResolved = els.toggleResolved.checked;
    redrawAllMarkers();
});

els.toggleOffDuty.addEventListener("change", () => {
    state.showOffDuty = els.toggleOffDuty.checked;
    redrawAllMarkers();
});

els.severityFilter.addEventListener("change", () => {
    state.minSeverity = Number(els.severityFilter.value) || 1;
    redrawAllMarkers();
});

els.fitBtn.addEventListener("click", fitBounds);
els.reloadBtn.addEventListener("click", async () => {
    await loadInitialState();
    await fetchStats();
});
els.refreshStatsBtn.addEventListener("click", fetchStats);
els.statsHours.addEventListener("change", fetchStats);

els.logoutBtn.addEventListener("click", async () => {
    try {
        await apiFetch("/api/auth/logout", { method: "POST" });
    } catch (_) {}
    handleUnauthorized();
});

if (state.token) {
    apiFetch("/api/auth/me")
        .then((user) => {
            if (user?.role === "admin") {
                return startDashboard();
            }
            handleUnauthorized();
        })
        .catch(() => handleUnauthorized());
}
