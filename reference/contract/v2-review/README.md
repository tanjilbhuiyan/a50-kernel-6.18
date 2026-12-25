# ioctl contract tables, review re-run (2026-12-25)

Same raw captures (`../raw/`) and 4.14 tree as the M1.3 tables in `..`, regenerated with the corrected
`tools/ioctl_summary.py` (review M1-R2, M1-R3). The M1.3 tables are kept unchanged as the historical evidence.

What changed:
- 46,204 calls counted instead of 41,686: strace -f's `<unfinished ...>` / `<... ioctl resumed>` pairs are now joined
  (the first version dropped them), and strace notices spliced into call lines are removed first.
- No earlier row lost or reduced. Ten request rows appear only now: ALSA `SNDRV_PCM_IOCTL_DROP`,
  `SNDRV_PCM_IOCTL_TTSTAMP` (strace prints it ambiguously as `AGPIOC_SETUP or SNDRV_PCM_IOCTL_TTSTAMP`), and Samsung's
  `DMA_BUF_IOCTL_TRACK` on an ION dma-buf (lomiri-system-compositor, scenario ui2).
- New columns: `raw_request` (token exactly as captured) and `abi` (32 when strace reported the process in 32-bit
  mode). Vendor-header matches by (type, nr) are labelled `candidate:`; named values for 32-bit processes are marked as
  the 64-bit header value.
- `skipped.tsv` lists the 40 lines still not parsed (32 calls unfinished when the capture stopped, 8 truncated lines).
