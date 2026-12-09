# Study Hub artwork sizes

Use PNG or WebP. Keep transparent backgrounds where specified. Use the exact filename in the Admin Studio Artwork URL field, such as `./avatars/my-pfp.png`.

| Asset | Recommended canvas | Format | Design notes |
|---|---:|---|---|
| Profile picture (PFP) | **512 × 512 px** | PNG/WebP | Square; keep the face/design centered with safe padding. |
| PFP frame | **512 × 512 px** | Transparent PNG/WebP | Ring or border only; leave the center transparent so the PFP shows through. |
| Nameplate | **1024 × 256 px** | Transparent PNG/WebP | 4:1 wide strip; leave room for the username in the middle. |
| Rank icon | **128 × 128 px** | SVG preferred | Square emblem; vector SVG stays sharp at every size. |
| Banner | **1600 × 400 px** | PNG/WebP | 4:1 wide crop; keep important artwork near the center. |
| Battle Pass reward thumbnail | **512 × 512 px** | PNG/WebP | Square artwork for reward cards. |

## Ready-to-use rank icons

The SVG icons are in `assets/ranks/`: `unranked.svg`, `bronze.svg`, `silver.svg`, `gold.svg`, `platinum.svg`, and `diamond.svg`.

## Profile-picture filenames

Achievement PFPs: `pfp-ach-first.png`, `pfp-ach-25.png`, `pfp-ach-75.png`, `pfp-ach-150.png`.

Rank PFPs: `pfp-rank-bronze.png`, `pfp-rank-silver.png`, `pfp-rank-gold.png`, `pfp-rank-platinum.png`, `pfp-rank-diamond.png`.

Upload your friend's artwork into `avatars/`, then enter the matching `./avatars/filename.png` path when adding or editing the shop item. This update adds the rank emblems, but it does not create your friend's PFP artwork.
