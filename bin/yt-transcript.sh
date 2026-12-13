#!/usr/bin/env bash
# yt-transcript.sh [-c|-w] URL: print a Markdown transcript of a YouTube video to stdout.
#   Source: human subtitles if any; else Whisper large-v3-turbo (faster-whisper, batched) on
#   the GPU; else YouTube auto-captions. -c forces captions (fastest), -w forces Whisper.
#   Warnings (possible gaps, repetition loops) go to stderr with the progress messages.
#   Examples: yt-transcript.sh URL > talk.md;  yt-transcript.sh URL | wl-copy
# Needs: yt-dlp, jq, python3; for Whisper: whisper-ctranslate2. All come from ./install.sh
#   (packages, apps), which adds the CUDA libraries for the GPU when there is an NVIDIA one.
# Settings below were chosen by benchmarking against human subtitles (en + ru).
set -euo pipefail

mode=auto
while getopts cw o; do case $o in c) mode=captions ;; w) mode=whisper ;; *) exit 2 ;; esac; done
shift $((OPTIND - 1))
[ $# -eq 1 ] || { sed -n '2,6s/^# \{0,1\}//p' "$0" >&2; exit 2; }
url=$1
log() { printf 'yt-transcript: %s\n' "$*" >&2; }
W=$(mktemp -d "${TMPDIR:-/tmp}/yt-transcript.XXXXXX")
trap 'rm -rf "$W"' EXIT

# yt-dlp, retried only on transient failures (YouTube intermittently answers 403).
ytdl() {
  local i e; e=$(mktemp -p "$W")
  for i in 1 2 3; do
    yt-dlp -q --no-warnings --no-playlist "$@" 2> "$e" && return
    grep -q -E 'HTTP Error (403|429|5[0-9]{2})|timed out|[Cc]onnection|Temporary failure' "$e" || break
    sleep "$i"
  done
  grep -v '^WARNING' "$e" >&2; return 1
}

# 1. Metadata, plus human ru/en subtitles if the video has any (one request each).
ytdl --skip-download --write-info-json --write-subs --sub-langs '^(ru|en)([-_][A-Za-z0-9-]+)?$' \
  --sub-format json3 -o "$W/v" "$url" || { log "cannot fetch the video (see the error above)"; exit 1; }
M=$W/v.info.json

# Language = original audio track > uploader's language > original-ASR captions
#   > the human subtitles' language, if they exist in exactly one language.
read -r L sub kind < <(jq -r '
  def lang: (. // "") | split("-") | .[0] // "";
  ((.automatic_captions // {}) | keys) as $a
  | ((.subtitles // {}) | keys | map(lang) | unique) as $ml
  | ([.formats[]? | select((.format_note // "") | test("original"; "i")) | .language | lang]
     + [.language | lang] + [$a[] | select(endswith("-orig")) | sub("-orig$"; "")]
     + (if ($ml | length) == 1 then $ml else [] end)
     | map(select(. != "")) | first // "") as $L
  | ((.subtitles // {}) | keys | map(select($L != "" and test("^" + $L + "($|[-_])"))) | first) as $m
  | ($m // ([$L + "-orig", $L] | map(select(. as $k | $a | index($k))) | first)) as $s
  | "\(if $L == "" then "-" else $L end) \($s // "-") \(if $m then "manual" elif $s then "auto" else "none" end)"
' "$M")
[ "$L" = - ] && L=""

# Human subtitles count only if downloaded and covering the speech (>= 50 words/min).
if [ "$kind" = manual ]; then
  wpm=$(python3 -I -c 'import json,sys
d = json.load(open(sys.argv[1])); m = json.load(open(sys.argv[2])).get("duration") or 1
print(int(60 * len("".join(s.get("utf8", "") for e in d.get("events", []) for s in e.get("segs") or []).split()) / m))' \
    "$W/v.$sub.json3" "$M" 2> /dev/null || echo 0)
  [ "$wpm" -ge 50 ] || { log "human subtitles look incomplete ($wpm words/min); not using them"; kind=auto; }
fi

gpu=false; nvidia-smi -L > /dev/null 2>&1 && gpu=true
hasw=false; command -v whisper-ctranslate2 > /dev/null && hasw=true
case $mode in
  auto) if [ "$kind" = manual ]; then src=manual
        elif $hasw && $gpu; then src=whisper
        elif [ "$sub" != - ]; then src=captions
        else src=whisper; fi ;;
  captions) [ "$kind" = manual ] && src=manual || src=captions ;;
  whisper) src=whisper ;;
esac
asr=$L-orig; jq -e --arg k "$asr" '.automatic_captions[$k]' "$M" > /dev/null 2>&1 || asr=$L
[ "$src" = captions ] && [ "$sub" = - ] && { log "no captions for this video; drop -c"; exit 1; }
[ "$src" = whisper ] && ! $hasw && { log "whisper-ctranslate2 not installed (see the header of $0)"; exit 1; }

auto_caps() {  # YouTube's auto-captions in the original language -> $W/auto.<lang>.json3
  ytdl --load-info-json "$M" --skip-download --write-auto-subs --sub-langs "^$asr\$" \
    --sub-format json3 -o "subtitle:$W/auto"
}

check=""
case $src in
  manual)
    log "using the video's human subtitles ($sub)"
    in=$W/v.$sub.json3; label="YouTube subtitles ($sub)" ;;
  captions)
    log "using YouTube auto-captions ($asr)"
    auto_caps; in=$W/auto.$asr.json3; label="YouTube auto-captions ($asr)" ;;
  whisper)
    if $gpu; then dev=(--device cuda --compute_type int8_float16); else dev=(--device cpu --compute_type int8); fi
    log "transcribing with Whisper on ${dev[1]} (GPU: ~45 s per 20 min of video; CPU: much slower)"
    # Captions for the completeness check download in parallel with the audio and Whisper.
    if [ -n "$L" ] && [ "$sub" != - ]; then auto_caps > /dev/null 2>&1 & caps=$!; fi
    # Saved metadata first (no re-extraction); on failure re-extract, since a 403'd link stays bad.
    yt-dlp -q --no-warnings --load-info-json "$M" -f 'ba/b' -o "$W/audio.%(ext)s" 2> /dev/null \
      || ytdl -f 'ba/b' -o "$W/audio.%(ext)s" "$url" || { log "cannot download the audio"; exit 1; }
    nv=$(printf '%s\n' "$(uv tool dir 2> /dev/null)"/whisper-ctranslate2/lib/python3*/site-packages/nvidia | head -1)
    export LD_LIBRARY_PATH="$nv/cublas/lib:$nv/cudnn/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    # Prompt: title + chapter titles as sentences (helps names and terms; tags hurt, lists cost punctuation).
    prompt=$(jq -r '[.title, (.chapters // [])[].title] | map(sub("[.!?…\\s]+$"; "")) | join(". ") | .[0:400] + "."' "$M")
    whisper-ctranslate2 "$W"/audio.* --model large-v3-turbo ${L:+--language "$L"} "${dev[@]}" \
      --batched True --batch_size 8 --initial_prompt "$prompt" \
      --output_format json --output_dir "$W" --verbose False > /dev/null 2> "$W/whisper.log" \
      || { tail -5 "$W/whisper.log" >&2; exit 1; }
    in=$W/audio.json; label="Whisper large-v3-turbo (faster-whisper, ${dev[1]})"
    if [ -n "${caps:-}" ] && wait "$caps"; then check=$W/auto.$asr.json3; fi ;;
esac

# JSON -> Markdown (header, chapter headings, ~25 s timestamped paragraphs) + integrity warnings.
python3 -I - "$M" "$in" "$label" "$check" << 'PY'
import collections, json, os, re, sys
meta, src, label, check = json.load(open(sys.argv[1])), json.load(open(sys.argv[2])), sys.argv[3], sys.argv[4]
def warn(msg): print(f"yt-transcript: WARNING: {msg}", file=sys.stderr)
def caption_words(d): return [(e["tStartMs"] + s.get("tOffsetMs", 0), s.get("utf8", ""))
                              for e in d.get("events", []) for s in e.get("segs") or []]
whisper = "segments" in src  # whisper segments end at pauses; captions need a sentence end
w = caption_words(src) + [(int(s["start"] * 1000), " " + s["text"]) for s in src.get("segments", [])]
long = (meta.get("duration") or 0) >= 3600
def ts(ms):
    h, r = divmod(ms // 1000, 3600); m, s = divmod(r, 60)
    return f"{h}:{m:02d}:{s:02d}" if long else f"{m:02d}:{s:02d}"
FILL = re.compile(r"(?<![\w-])(?:э+(?:-э+)*|а-а+|м-м+|uh|um|erm)(?![\w-]),?", re.I)
END = re.compile(r"[.!?…]\s*$")
def clean(t):
    t = re.sub(r"\[[^\]]*\]", " ", t)  # [Музыка], [Applause]
    t = re.sub(r"\s+", " ", FILL.sub(" ", t.replace("\n", " ")))
    t = re.sub(r"([,.!?…:;]),+", r"\1", re.sub(r"\s+([,.!?…:;])", r"\1", t)).strip(" ,")
    return re.sub(r"(^|[.!?…] )(\w)", lambda m: m[1] + m[2].upper(), t)
chap = sorted((int(c["start_time"] * 1000), c["title"]) for c in meta.get("chapters") or [])
paras, cur, t0 = [], "", None
def flush():
    global cur, t0
    if clean(cur):
        paras.append(f"[{ts(t0)}] {clean(cur)}")
    cur, t0 = "", None
for ms, t in w:
    if chap and ms >= chap[0][0] and (whisper or not cur.strip() or END.search(cur) or ms - chap[0][0] > 10000):
        flush(); paras.append(f"## {chap[0][1]}")
        while chap and ms >= chap[0][0]:
            chap.pop(0)
    t0 = ms if t0 is None else t0
    cur += t if cur.endswith(" ") or t.startswith(" ") else " " + t
    if whisper or ms - t0 > 25000 and END.search(cur) or ms - t0 > 60000:  # whisper: ~30 s chunks
        flush()
flush()
d = meta.get("upload_date") or ""
print(f"# {meta['title']}\n")
for k, v in [("Channel", meta.get("channel") or meta.get("uploader")), ("URL", f"https://youtu.be/{meta['id']}"),
             ("Published", d and f"{d[:4]}-{d[4:6]}-{d[6:]}"), ("Duration", meta.get("duration_string")),
             ("Source", label)]:
    if v:
        print(f"- {k}: {v}")
print("\n" + "\n\n".join(paras))
words = re.findall(r"\w+", " ".join(p for p in paras if p[0] == "[").lower())
print(f"yt-transcript: {sum(p[0] == '[' for p in paras)} paragraphs, {len(words)} words", file=sys.stderr)
loops = [" ".join(g) for g, n in collections.Counter(zip(*(words[i:] for i in range(6)))).items() if n >= 3]
if loops:
    warn(f"phrase repeated 3+ times, possible Whisper loop: \"{loops[0]}\"")
if check and os.path.exists(check):
    ref = len(re.findall(r"\w+", "".join(t for _, t in caption_words(json.load(open(check))))))
    if ref and len(words) < 0.85 * ref:
        warn(f"Whisper gave {len(words)} words but YouTube's captions have {ref}; "
             "some speech may be missing (compare with -c)")
PY
