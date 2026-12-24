"""Recreate the shipped posters directly from the final H.264 streams.

Run with the encoding version of FFmpeg for an exact JPEG byte comparison.
Use Tools/check.py for the version-independent checks in CI.
"""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import json
import subprocess

studio = Path(__file__).resolve().parents[1] / "Resources/Studio"


def verify(clip):
    key = clip["id"]
    movie = studio / (key + ".mp4")
    poster = studio / (key + ".jpg")
    info = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_streams", "-of", "json", movie,
    ]))
    stream, = info["streams"]
    assert stream["codec_name"] == "h264" and stream["pix_fmt"] == "yuv420p", key
    assert int(stream["nb_frames"]) == clip["frames"], key
    assert abs(float(stream["duration"]) - clip["duration"]) < .002, key
    assert (stream["width"], stream["height"]) == (clip["width"], clip["height"]), key
    frame = subprocess.check_output([
        "ffmpeg", "-v", "error", "-xerror", "-threads", "1", "-filter_threads", "1",
        "-i", movie, "-vf", f"select=eq(n\\,{clip['frame']})", "-frames:v", "1",
        "-threads", "1", "-q:v", "2", "-c:v", "mjpeg", "-f", "image2pipe", "-",
    ])
    assert poster.read_bytes() == frame, f"{key} does not match frame {clip['frame']}"


if __name__ == "__main__":
    clips = json.loads((studio / "index.json").read_text())
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(verify, clips))
    print(f"Re-extracted and byte-matched {len(clips)} thumbnails from their own videos.")
