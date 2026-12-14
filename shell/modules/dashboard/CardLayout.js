.pragma library

const keys = ["weather", "profile", "clock", "calendar", "resources", "media"];

function read(cards) {
    let saved = {};
    try {
        saved = JSON.parse(cards.customLayout || "{}") || {};
    } catch (_) {}
    const order = keys.slice(0, 5);
    if (cards.profileFirst)
        order.splice(0, 2, "profile", "weather");
    if (cards.resourcesFirst)
        order.splice(2, 3, "resources", "calendar", "clock");
    const valid = Array.isArray(saved.order) && saved.order.length === 5 && order.every(k => saved.order.includes(k));
    const sizes = {}, heights = {};
    for (const key of keys) {
        const value = saved.sizes?.[key];
        sizes[key] = Number.isInteger(value) ? Math.max(-25, Math.min(50, value)) : 0;
        const height = saved.heights?.[key];
        heights[key] = Number.isInteger(height) ? Math.max(0, Math.min(100, height)) : 0;
    }
    return { order: valid ? saved.order : order, sizes, heights };
}

function arrange(cards, tokens, gap, weatherHeight = 140, calendarHeight = 250, mediaHeight = 355) {
    const state = read(cards);
    const result = {};
    const rows = [state.order.slice(0, 2), state.order.slice(2)].map(row => row.filter(k => cards[k]));
    const base = tokens.userWidth + tokens.weatherWidth + gap + Math.max(0, Math.min(100, cards.extraWidth));
    const hasRows = rows.some(row => row.length);
    const player = cards.media || !hasRows;
    const widths = { profile: tokens.userWidth, weather: tokens.weatherWidth, clock: tokens.dateTimeWidth, calendar: 300, resources: 100 };
    const heights = { profile: 140, weather: Math.max(140, weatherHeight), clock: 220, calendar: calendarHeight, resources: 220 };
    const mediaWidth = Math.round((hasRows ? tokens.mediaWidth : base) * (1 + state.sizes.media / 100));
    const offset = player && cards.mediaLeft ? mediaWidth + gap : 0;
    let y = 0;
    for (const row of rows) {
        if (!row.length)
            continue;
        const natural = Math.max(...row.map(k => heights[k]));
        const height = natural + Math.max(...row.map(k => state.heights[k]));
        const available = base - gap * (row.length - 1);
        const minimum = row.reduce((sum, k) => sum + widths[k], 0);
        const flexible = row.includes("calendar") ? ["calendar"] : row;
        const weight = flexible.reduce((sum, k) => sum + widths[k], 0);
        const free = Math.max(0, available - minimum);
        const weights = {};
        for (const key of row) {
            const share = flexible.includes(key) ? widths[key] / weight : 0;
            weights[key] = (widths[key] + share * free) * (1 + state.sizes[key] / 100);
        }
        const total = row.reduce((sum, k) => sum + weights[k], 0);
        let x = offset;
        for (const key of row) {
            const width = available * weights[key] / total;
            result[key] = { x: Math.round(x), y, w: Math.round(x + width) - Math.round(x), h: natural + state.heights[key], minWidth: widths[key] };
            x += width + gap;
        }
        y += height + gap;
    }
    const height = Math.max(y - gap, player ? mediaHeight : 0) + (player ? state.heights.media : 0);
    if (player)
        result.media = { x: cards.mediaLeft || !hasRows ? 0 : base + gap, y: 0, w: mediaWidth, h: height, minWidth: tokens.mediaWidth };
    return { boxes: result, width: hasRows ? base + (player ? mediaWidth + gap : 0) : mediaWidth, height };
}
