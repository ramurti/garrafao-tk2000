#!/usr/bin/env python3
"""Converts a .ct2 file (TK2000 tape) into a WAV to load with LOADT.

Reuses the timings measured on a real TK2000 recording (the same as bas2wav.py):
  pilot  : 9468 half-cycles of ~493 us             (one per file recorded, marker CA)
  block  : 63 half-cycles of ~666 us + sync (204 us + 238 us) + bytes   (marker CB + DA)
  bit 0  : 2 half-cycles of ~246 us
  bit 1  : 2 half-cycles of ~493 us
  bytes  : MSB first; the DA block's bytes already carry the checksum

Usage: python3 ct2wav.py game.ct2 [game.wav] [pause_between_files_in_seconds]
"""
import sys
import wave

SAMPLE_RATE = 44100
AMPLITUDE = 110            # 128 +/- 110 (8-bit unsigned)
PILOT_US, PILOT_N = 493, 9468
LEAD_US, LEAD_N = 666, 63
SYNC_US = (204, 238)
BIT0_US, BIT1_US = 246, 493


class Wave:
    def __init__(self):
        self.samples = bytearray()
        self.t = 0.0          # accumulated time in samples (avoids rounding error)
        self.n = 0
        self.level = 0

    def half(self, us):
        self.t += us * SAMPLE_RATE / 1e6
        end = round(self.t)
        v = 128 + AMPLITUDE if self.level else 128 - AMPLITUDE
        self.samples.extend(bytes([v]) * (end - self.n))
        self.n = end
        self.level ^= 1

    def silence(self, sec):
        self.samples.extend(bytes([128]) * int(sec * SAMPLE_RATE))
        self.n = len(self.samples); self.t = float(self.n)

    def byte(self, b):
        for k in range(7, -1, -1):
            us = BIT1_US if (b >> k) & 1 else BIT0_US
            self.half(us); self.half(us)

    def block(self, data):
        for _ in range(LEAD_N):
            self.half(LEAD_US)
        self.half(SYNC_US[0]); self.half(SYNC_US[1])
        for b in data:
            self.byte(b)


def ler_ct2(dados):
    """Returns a list of files; each file is a list of blocks (bytes with checksum)."""
    if dados[:4] != b"CTK2":
        raise ValueError("not a .ct2 file (the 'CTK2' header is missing)")
    arquivos, pos = [], 4
    while pos < len(dados):
        tag = dados[pos:pos + 2]
        if tag == b"CA":
            arquivos.append([])
            pos += 4
        elif tag == b"CB":
            pos += 4
        elif tag == b"DA":
            if pos + 4 > len(dados):
                raise ValueError(f"file cut short at byte {pos}")
            n = dados[pos + 2] | (dados[pos + 3] << 8)
            bloco = dados[pos + 4:pos + 4 + n]
            if len(bloco) != n:
                raise ValueError(f"DA block cut short at byte {pos}")
            if not arquivos:
                arquivos.append([])
            arquivos[-1].append(bloco)
            pos += 4 + n
        else:
            raise ValueError(f"unknown marker {tag!r} at byte {pos}")
    return arquivos


def gerar_wav(ct2_filename, wav_filename, pausa=2.0):
    with open(ct2_filename, "rb") as f:
        arquivos = ler_ct2(f.read())

    w = Wave()
    w.silence(1.0)
    for i, blocos in enumerate(arquivos):
        if i:
            w.silence(pausa)
        for _ in range(PILOT_N):
            w.half(PILOT_US)
        for b in blocos:
            w.block(b)
        w.half(LEAD_US)        # final edge that closes the checksum's last bit
    w.silence(1.0)

    with wave.open(wav_filename, "w") as wf:
        wf.setnchannels(1); wf.setsampwidth(1); wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(w.samples))
    total = sum(len(b) for bl in arquivos for b in bl)
    print(f"{wav_filename}: {len(arquivos)} file(s), {sum(len(a) for a in arquivos)} block(s), "
          f"{total} bytes, {len(w.samples)/SAMPLE_RATE:.2f} s")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python3 ct2wav.py file.ct2 [output.wav] [pause_between_files_in_seconds]")
        sys.exit(1)
    src = sys.argv[1]
    dst = sys.argv[2] if len(sys.argv) > 2 else src.rsplit(".", 1)[0] + ".wav"
    try:
        gerar_wav(src, dst, float(sys.argv[3]) if len(sys.argv) > 3 else 2.0)
    except (OSError, ValueError) as e:
        print(f"[Error] {e}")
        sys.exit(1)
