use std::path::PathBuf;
use std::sync::Arc;

use clap::Parser;
use futures::FutureExt;
use serde::{Deserialize, Serialize};
use sha1::{Digest, Sha1};
use ym_api::models::Track;
use ym_api::{LyricsFormat, SearchType, YmClient};
use ym_lyrics::{LyricsFetcher, LyricsQuery, YandexLrc};
use ym_platform::TokenStore;

#[derive(Parser, Debug)]
#[command(name = "caelestia-lyrics", about = "Fetch synced lyrics via ym-lyrics")]
struct Args {
    #[arg(long, default_value = "")]
    title: String,
    #[arg(long, default_value = "")]
    artist: String,
    #[arg(long, default_value = "")]
    album: String,
    #[arg(long, default_value_t = 0.0)]
    duration: f64,
    /// Optional single provider name (e.g. "LRCLIB", "NetEase", "Musixmatch", "BetterLyrics", "Яндекс")
    #[arg(long, default_value = "")]
    provider: String,
    /// Clear lyrics cache and exit
    #[arg(long, default_value_t = false)]
    clear_cache: bool,
}

#[derive(Deserialize, Default)]
struct ProvidersConfig {
    #[serde(default)]
    order: Vec<String>,
    #[serde(default)]
    enabled: Vec<String>,
}

fn load_providers_config() -> ProvidersConfig {
    let path = dirs::config_dir()
        .unwrap_or_else(|| PathBuf::from("."))
        .join("caelestia")
        .join("lyrics_providers.json");
    let Ok(raw) = std::fs::read_to_string(path) else {
        return ProvidersConfig::default();
    };
    serde_json::from_str(&raw).unwrap_or_default()
}

#[derive(Serialize)]
struct OutLine {
    t: f64,
    text: String,
}

#[derive(Serialize)]
struct OutPayload {
    ok: bool,
    source: String,
    lines: Vec<OutLine>,
    #[serde(skip_serializing_if = "Option::is_none")]
    error: Option<String>,
}

fn cache_dir() -> PathBuf {
    dirs::cache_dir()
        .unwrap_or_else(std::env::temp_dir)
        .join("caelestia")
        .join("lyrics-helper")
}

fn make_track_key(artist: &str, title: &str, album: &str, duration: f64) -> String {
    let raw = format!(
        "{}|{}|{}|{}",
        artist.trim().to_lowercase(),
        title.trim().to_lowercase(),
        album.trim().to_lowercase(),
        duration.round() as i64
    );
    hex::encode(Sha1::digest(raw.as_bytes()))
}

fn norm_ascii_ish(s: &str) -> String {
    s.to_lowercase()
        .chars()
        .filter(|c| c.is_alphanumeric())
        .collect()
}

fn pick_best_yandex_track<'a>(tracks: &'a [Track], title: &str, artist: &str, duration: f64) -> Option<&'a Track> {
    let target_title = norm_ascii_ish(title);
    let target_artist = norm_ascii_ish(artist);

    let mut best: Option<(&Track, i32)> = None;
    for tr in tracks {
        let Some(id) = tr.id.as_ref().map(|i| i.as_str()).filter(|s| !s.is_empty()) else {
            continue;
        };
        let _ = id;
        let tr_title = norm_ascii_ish(tr.title.as_deref().unwrap_or_default());
        let tr_artists = tr
            .artists
            .as_deref()
            .unwrap_or_default()
            .iter()
            .filter_map(|a| a.name.as_deref())
            .collect::<Vec<_>>()
            .join(", ");
        let tr_artist_norm = norm_ascii_ish(&tr_artists);

        let dur_sec = tr.duration_ms.unwrap_or(0) as f64 / 1000.0;
        if duration > 0.0 && dur_sec > 0.0 && (dur_sec - duration).abs() > 8.0 {
            continue;
        }

        let mut score = 0;
        if !target_title.is_empty() && (tr_title == target_title || tr_title.contains(&target_title) || target_title.contains(&tr_title)) {
            score += 10;
        }
        if !target_artist.is_empty() && (tr_artist_norm.contains(&target_artist) || target_artist.contains(&tr_artist_norm)) {
            score += 10;
        }
        if tr.lyrics_info.as_ref().and_then(|l| l.has_available_sync_lyrics) == Some(true) {
            score += 5;
        }
        if best.is_none_or(|(_, bscore)| score > bscore) {
            best = Some((tr, score));
        }
    }
    best.filter(|(_, s)| *s >= 10).map(|(t, _)| t)
}

fn make_yandex_lrc(title: String, artist: String, duration: f64) -> YandexLrc {
    Arc::new(move || {
        let (title, artist) = (title.clone(), artist.clone());
        async move {
            let token = TokenStore::new().load().await.map_err(|e| e.to_string())?;
            let Some(token) = token.filter(|t| !t.trim().is_empty()) else {
                return Ok(None);
            };
            let client = YmClient::new(Some(token)).map_err(|e| e.to_string())?;
            let q = if artist.trim().is_empty() {
                title.clone()
            } else {
                format!("{artist} - {title}")
            };
            let search = client
                .search(&q, SearchType::Track, false, 0)
                .await
                .map_err(|e| e.to_string())?;
            let tracks = search
                .tracks
                .as_ref()
                .map(|b| b.items())
                .unwrap_or_default();
            let Some(best) = pick_best_yandex_track(tracks, &title, &artist, duration) else {
                return Ok(None);
            };
            let Some(track_id) = best.id.as_ref().map(|i| i.as_str()).filter(|s| !s.is_empty()) else {
                return Ok(None);
            };
            let info = client
                .tracks_lyrics(track_id, LyricsFormat::Lrc)
                .await
                .map_err(|e| e.to_string())?;
            let Some(url) = info.and_then(|i| i.download_url).filter(|u| !u.is_empty()) else {
                return Ok(None);
            };
            client
                .download_text(&url)
                .await
                .map(Some)
                .map_err(|e| e.to_string())
        }
        .boxed()
    })
}

#[tokio::main(flavor = "current_thread")]
async fn main() {
    let args = Args::parse();
    if args.clear_cache {
        let dir = cache_dir();
        let _ = std::fs::remove_dir_all(&dir);
        let _ = std::fs::create_dir_all(&dir);
        println!(r#"{{"ok":true,"cleared":true}}"#);
        return;
    }

    let track_id = make_track_key(&args.artist, &args.title, &args.album, args.duration);
    let query = LyricsQuery {
        track_id,
        title: args.title.clone(),
        artist: args.artist.clone(),
        album: args.album.clone(),
        duration: args.duration,
    };

    let (order, enabled): (Vec<String>, Vec<String>) = {
        let p = args.provider.trim();
        if p.is_empty() || p.eq_ignore_ascii_case("Auto") || p.eq_ignore_ascii_case("All") {
            let cfg = load_providers_config();
            (cfg.order, cfg.enabled)
        } else {
            (Vec::new(), vec![p.to_owned()])
        }
    };

    let fetcher = LyricsFetcher::new(cache_dir());
    let yandex = make_yandex_lrc(args.title, args.artist, args.duration);
    let res = fetcher
        .fetch_cached_ordered(&query, Some(yandex), &order, &enabled)
        .await;

    let payload = if res.ok {
        let lines = res
            .lines
            .into_iter()
            .map(|ln| {
                let t = ln.start();
                let text = ln.text().trim().to_owned();
                OutLine { t, text }
            })
            .collect();
        OutPayload {
            ok: true,
            source: res.source,
            lines,
            error: None,
        }
    } else {
        OutPayload {
            ok: false,
            source: String::new(),
            lines: Vec::new(),
            error: res.error.or_else(|| Some("not found".to_owned())),
        }
    };

    println!(
        "{}",
        serde_json::to_string(&payload).unwrap_or_else(|_| r#"{"ok":false,"source":"","lines":[]}"#.to_owned())
    );
}
