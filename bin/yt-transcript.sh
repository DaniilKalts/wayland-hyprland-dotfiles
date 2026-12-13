#!/usr/bin/env bash
# yt-transcript.sh [-c|-w] URL > transcript.md
exec python3 -I - "$@" <<'PY'
import argparse
from bisect import bisect_right
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time


def log(message):
    print(f"yt-transcript: {message}", file=sys.stderr, flush=True)


def download(*args):
    command = ["yt-dlp", "-q", "--no-warnings", "--no-playlist", *map(str, args)]
    for attempt in range(3):
        result = subprocess.run(command, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                                encoding="utf-8", errors="replace")
        if result.returncode == 0:
            return
        error = result.stderr.strip() or f"yt-dlp exited with status {result.returncode}"
        if attempt == 2 or not re.search(r"HTTP Error (403|429|5\d\d)|timed out|connection|temporary failure", error, re.I):
            raise ValueError(error)
        time.sleep(2 ** attempt)


def read_json(path):
    with path.open(encoding="utf-8") as stream:
        return json.load(stream)


def base_language(tag):
    return re.split("[-_]", tag.lower(), maxsplit=1)[0]


def select_tracks(meta):
    manual = meta.get("subtitles") or {}
    automatic = meta.get("automatic_captions") or {}
    originals = [tag for tag in automatic if tag.endswith("-orig")]
    audio = next((fmt["language"] for fmt in meta.get("formats", [])
                  if fmt.get("language") and "original" in (fmt.get("format_note") or "").lower()), None)
    language = audio or (originals[0][:-5] if len(originals) == 1 else None) or meta.get("language")
    candidates = [tag for tag in manual if tag != "live_chat"]
    target = language
    if not target and len({base_language(tag) for tag in candidates}) == 1:
        target = candidates[0]
    def rank(tag):
        return (tag != target, tag != base_language(target), tag)

    human = sorted((tag for tag in candidates if target and base_language(tag) == base_language(target)), key=rank)
    native = []
    for tag, formats in automatic.items():
        if not language or base_language(tag) != base_language(language):
            continue
        if tag.endswith("-orig") or (tag in {language, base_language(language)} and
                                     all("tlang=" not in fmt.get("url", "") for fmt in formats)):
            native.append(tag)
    native.sort(key=lambda tag: (not tag.endswith("-orig"), rank(tag.removesuffix("-orig"))))
    return language, human, native


def millis(value, scale):
    if not isinstance(value, (float, int)) or not math.isfinite(value) or value < 0:
        raise ValueError(f"invalid timestamp {value!r}")
    return round(value * scale)


def cues(document, whisper=False):
    result = []
    if whisper:
        for segment in document["segments"]:
            start = millis(segment["start"], 1000)
            end = millis(segment["end"], 1000)
            text = segment["text"].strip()
            if text:
                result.append((start, max(start, end), text))
    else:
        for event in document["events"]:
            parts = event.get("segs") or []
            if not parts:
                continue
            start = millis(event["tStartMs"], 1)
            end = start + millis(event.get("dDurationMs", 0), 1)
            text = "".join(part["utf8"] for part in parts).strip()
            if text:
                first = next(part for part in parts if part["utf8"].strip())
                first_ms = start + millis(first.get("tOffsetMs", 0), 1)
                last_ms = start + millis(parts[-1].get("tOffsetMs", 0), 1)
                result.append((first_ms, max(first_ms, end, last_ms), text))
    if not result:
        raise ValueError("track contains no timed text")
    result.sort(key=lambda cue: cue[0])
    return result


def fetch_track(directory, info, tags, automatic):
    prefix = "auto" if automatic else "manual"
    for tag in tags:
        try:
            download("--load-info-json", info, "--skip-download",
                     "--write-auto-subs" if automatic else "--write-subs",
                     "--sub-langs", "^" + re.escape(tag) + "$", "--sub-format", "json3",
                     "-o", directory / (prefix + ".%(ext)s"))
            return cues(read_json(directory / f"{prefix}.{tag}.json3")), tag
        except (OSError, ValueError, TypeError, KeyError) as error:
            log(f"cannot use {prefix} track {tag}: {error}")
    return None


def missing_speech(candidate, reference):
    ends = []
    starts = []
    for start, end, _ in candidate:
        starts.append(start)
        ends.append(max(end, ends[-1] if ends else 0))
    first_gap = None
    missed_words = 0
    for start, end, text in reference:
        index = bisect_right(starts, end + 3000) - 1
        if index < 0 or ends[index] < start - 3000:
            if first_gap is None:
                first_gap = start
            missed_words += len(text.split())
            if missed_words >= 12:
                return first_gap
    return None


def timestamp(ms, hours=False):
    minutes, seconds = divmod(ms // 1000, 60)
    if hours or minutes >= 60:
        return f"{minutes // 60}:{minutes % 60:02}:{seconds:02}"
    return f"{minutes:02}:{seconds:02}"


def transcribe(directory, info, url, meta, language, device):
    audio = directory / "audio.media"
    if not audio.exists():
        choices = []
        if language and re.fullmatch(r"[a-zA-Z0-9_-]+", language):
            base = base_language(language)
            for condition in ("[format_note*=original]", f"[language={language}]",
                              f"[language={base}]", f"[language^={base}-]"):
                choices.extend(fmt + condition for fmt in ("ba", "b"))
            if any(fmt.get("language") and fmt.get("acodec") != "none" for fmt in meta.get("formats", [])):
                choices.extend(("ba[language=?und]", "b[language=?und]"))
            else:
                choices.extend(("ba", "b"))
        selector = "/".join(choices) or "ba/b"
        options = ("-f", selector, "-o", audio)
        try:
            download("--load-info-json", info, *options)
        except ValueError:
            download(*options, "--", url)
    environment = os.environ.copy()
    if device == "cuda" and shutil.which("uv"):
        root = subprocess.run(["uv", "tool", "dir"], capture_output=True, text=True)
        if root.returncode == 0:
            libraries = sorted(Path(root.stdout.strip()).glob("whisper-ctranslate2/lib/python*/site-packages/nvidia/*/lib"))
            if libraries:
                paths = list(map(str, libraries))
                if environment.get("LD_LIBRARY_PATH"):
                    paths.append(environment["LD_LIBRARY_PATH"])
                environment["LD_LIBRARY_PATH"] = os.pathsep.join(paths)
    prompt = ". ".join(filter(None, [meta.get("title"), *(chapter.get("title") for chapter in meta.get("chapters") or [])]))
    command = ["whisper-ctranslate2", str(audio), "--model", "large-v3-turbo", "--device", device,
               "--compute_type", "int8_float16" if device == "cuda" else "int8",
               "--batched", "True", "--batch_size", "8", "--output_format", "json",
               "--output_dir", str(directory), "--verbose", "False"]
    if language:
        command.extend(("--language", base_language(language)))
    if prompt:
        command.extend(("--initial_prompt", prompt[:400]))
    log(f"transcribing with Whisper on {device}")
    result = subprocess.run(command, env=environment, stdout=subprocess.DEVNULL,
                            stderr=subprocess.PIPE, encoding="utf-8", errors="replace")
    if result.returncode:
        raise ValueError("\n".join(result.stderr.splitlines()[-5:]) or f"Whisper exited with status {result.returncode}")
    return cues(read_json(directory / "audio.json"), whisper=True)


def choose_source(directory, info, url, meta, mode):
    language, human, native = select_tracks(meta)
    has_whisper = shutil.which("whisper-ctranslate2")
    with ThreadPoolExecutor(max_workers=1) as pool:
        reference = pool.submit(fetch_track, directory, info, native, True)
        manual = fetch_track(directory, info, human, False) if mode != "whisper" else None
        if manual:
            auto = reference.result()
            gap = missing_speech(manual[0], auto[0]) if auto else None
            if gap is None:
                return manual[0], f"YouTube subtitles ({manual[1]})"
            log(f"human subtitles lack captioned speech near {timestamp(gap)}")
            reverse_gap = missing_speech(auto[0], manual[0])
            if reverse_gap is not None:
                log(f"WARNING: auto-captions also lack speech near {timestamp(reverse_gap)}; keeping human subtitles")
                return manual[0], f"YouTube subtitles ({manual[1]})"
        gpu = (mode != "captions" and has_whisper and shutil.which("nvidia-smi") and
               subprocess.run(["nvidia-smi", "-L"], capture_output=True).returncode == 0)
        for device in ("cuda", "cpu"):
            if device == "cuda" and not gpu:
                continue
            if device == "cpu" and mode != "whisper":
                auto = reference.result()
                if auto:
                    return auto[0], f"YouTube auto-captions ({auto[1]})"
            if mode == "captions" or not has_whisper:
                break
            try:
                speech = transcribe(directory, info, url, meta, language, device)
            except (OSError, ValueError, TypeError, KeyError) as error:
                log(f"Whisper on {device} failed: {error}")
                continue
            auto = reference.result()
            gap = missing_speech(speech, auto[0]) if auto else None
            if gap is not None:
                log(f"WARNING: YouTube captions contain speech missing from Whisper near {timestamp(gap)}")
                if mode != "whisper" and missing_speech(auto[0], speech) is None:
                    return auto[0], f"YouTube auto-captions ({auto[1]})"
            elif auto:
                spoken_words = sum(len(text.split()) for _, _, text in speech)
                caption_words = sum(len(text.split()) for _, _, text in auto[0])
                if spoken_words < 0.85 * caption_words:
                    log(f"WARNING: Whisper has {spoken_words} words versus {caption_words} in captions; compare with -c")
            return speech, f"Whisper large-v3-turbo (faster-whisper, {device})"
    if mode == "captions":
        raise ValueError("no usable original-language captions; drop -c to try Whisper")
    if not has_whisper:
        raise ValueError("whisper-ctranslate2 is not installed")
    raise ValueError("could not transcribe the audio")


def render(meta, transcript, label):
    duration = meta.get("duration") or 0
    hours = max(duration, transcript[-1][0] / 1000) >= 3600
    chapters = sorted((millis(chapter["start_time"], 1000), chapter["title"])
                      for chapter in meta.get("chapters") or [] if chapter.get("title") and chapter.get("start_time") is not None)
    lines = [f"# {meta['title']}", ""]
    date = meta.get("upload_date") or ""
    for key, value in (("Channel", meta.get("channel") or meta.get("uploader")),
                       ("URL", f"https://youtu.be/{meta['id']}"),
                       ("Published", f"{date[:4]}-{date[4:6]}-{date[6:]}" if date else ""),
                       ("Duration", meta.get("duration_string")), ("Source", label)):
        if value:
            lines.append(f"- {key}: {value}")
    parts = []
    paragraphs = 0
    chapter_index = 0
    start = previous_end = 0
    for position, end, raw in transcript:
        heading = chapter_index < len(chapters) and chapters[chapter_index][0] <= position
        if parts and (heading or position - previous_end >= 5000 or position - start >= 60000 or
                      (position - start >= 25000 and re.search(r"[.!?…][\"'»”)]*$", parts[-1]))):
            lines.extend(("", f"[{timestamp(start, hours)}] {' '.join(parts)}"))
            parts.clear()
            paragraphs += 1
        while chapter_index < len(chapters) and chapters[chapter_index][0] <= position:
            lines.extend(("", f"## {chapters[chapter_index][1]}"))
            chapter_index += 1
        if not parts:
            start = position
        parts.append(" ".join(raw.split()))
        previous_end = end
    lines.extend(("", f"[{timestamp(start, hours)}] {' '.join(parts)}"))
    for _, title in chapters[chapter_index:]:
        lines.extend(("", f"## {title}"))
    words = re.findall(r"\w+", " ".join(text for _, _, text in transcript).casefold())
    log(f"{paragraphs + 1} paragraphs, {len(words)} words")
    if label.startswith("Whisper"):
        phrases = Counter(tuple(words[index:index + 6]) for index in range(len(words) - 5))
        loop = next((phrase for phrase, count in phrases.items() if count >= 3), None)
        if loop:
            log(f"WARNING: repeated phrase, possible Whisper loop: {' '.join(loop)}")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(prog="yt-transcript.sh", description="Print a timestamped Markdown transcript.")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("-c", dest="mode", action="store_const", const="captions", help="captions only")
    modes.add_argument("-w", dest="mode", action="store_const", const="whisper", help="Whisper only")
    parser.add_argument("url", metavar="URL")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="yt-transcript.") as temp:
        directory = Path(temp)
        info = directory / "video.info.json"
        download("--skip-download", "--write-info-json", "--ignore-no-formats-error",
                 "-o", directory / "video.%(ext)s", "--", args.url)
        meta = read_json(info)
        transcript, label = choose_source(directory, info, args.url, meta, args.mode)
        log(f"using {label}")
        print(render(meta, transcript, label))


try:
    main()
except (OSError, ValueError, TypeError, KeyError) as error:
    log(str(error))
    sys.exit(1)
PY
