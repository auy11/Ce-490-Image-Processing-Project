# Restoring Noisy and Blurred Grayscale Images in MATLAB

Term project for **CE 490 – Introduction to Digital Image Processing** (Fall 2026–2027), İzmir Ekonomi Üniversitesi.

**Authors:** Ali Uğur Yalçın, Can Ulaş Akgün

## Overview

This project restores 24 grayscale images from the Kodak dataset that are degraded by **unknown noise and unknown blur**. A single, fully automatic MATLAB pipeline is applied to every image. It uses only classical spatial-domain methods taught in the course, and all of its parameters are estimated from the degraded image itself.

Project rules:

- Only the degraded 8-bit grayscale images are used as input.
- One algorithm is used for all 24 images, with no per-image manual tuning.
- The clean images are read only after restoration, to compute the full-reference metrics.

## Pipeline

| Step | Method | Purpose |
|---|---|---|
| 1 | Histogram analysis and robust (MAD) noise estimate | Estimate impulse density (spikes at gray levels 0 and 255) and the Gaussian-type noise level σ |
| 2 | 3x3 median filter (a second pass if more than 0.5% of the pixels are still 0 or 255) | Remove impulse (salt-and-pepper) noise |
| 3 | Alpha-trimmed mean filter (5x5 window, trimming chosen from the impulse density) | Suppress mixed impulse and Gaussian noise |
| 4 | 3x3 geometric mean filter, then detail-adaptive blending with a 5x5 binomial weighted averaging filter | Reduce residual noise strongly in flat areas and keep detail in textured areas |
| 5 | Laplacian sharpening, kernel `[0 -1 0; -1 5 -1; 0 -1 0]` | Partly restore the sharpness lost in smoothing |

All neighbourhood operations replicate the border pixels. The median, alpha-trimmed mean and geometric mean filters are implemented as pixel-loop functions (`myMedFilt`, `myAlphaTrimFilt`, `myGeoMeanFilt`).

## Results

Average over the 24 images:

| Metric | Degraded | Enhanced |
|---|---|---|
| PSNR (dB) | 17.384 | 24.711 |
| MSE | 1195.6 | 260.6 |
| SSIM | 0.143 | 0.618 |
| MS-SSIM | 0.637 | 0.839 |
| BRISQUE | 43.272 | 54.347 |
| NIQE | 14.664 | 6.446 |
| PIQE | 66.943 | 79.165 |

- PSNR, MSE, SSIM, MS-SSIM and NIQE improved on all 24 images.
- Best PSNR: kodim03 (28.00 dB). Lowest PSNR: kodim08 (19.28 dB), a dense-texture image where noise removal also removes detail.
- BRISQUE and PIQE became worse (lower is better for both), likely because of the strong smoothing and sharpening.

## Requirements

- MATLAB with the **Image Processing Toolbox** (for `psnr`, `immse`, `ssim`, `multissim`, `brisque`, `niqe`, `piqe`, `padarray`)

## How to run

1. Place the dataset folder next to the script with this layout:

   ```
   project_images/
   ├── clean/      kodim01.png ... kodim24.png
   └── degraded/   degraded_kodim01.png ... degraded_kodim24.png
   ```

2. Open `restore_all_commented.m` in MATLAB and run it.

The script processes all 24 images, which takes a while because the filters use pixel loops. It creates a `results` folder with:

- `results/enhanced/`: the restored images
- `results/comparisons/`: side-by-side images (Original | Degraded | Enhanced)
- `results/Table1_degraded.csv` and `results/Table2_enhanced.csv`: the seven metrics for every image, with an average row

## Limitations

- Smoothing trades noise removal against fine texture, so highly textured images have the lowest PSNR.
- The blur kernel is not estimated, so blur is only partly compensated, and Laplacian sharpening also amplifies residual noise.
- The thresholds (for example σ > 10, and 0.4σ and 0.9σ for the detail weight) are fixed heuristic values.
- The pipeline was refined over several development runs while the evaluation tables were being examined. These tables use the clean images for the full-reference metrics, but the final algorithm itself uses only the degraded image.

## Acknowledgements

The input images are derived from the Kodak Lossless True Color Image Suite. This project was prepared for the CE 490 course; MATLAB's built-in functions and AI-based guidance were used for parts of the code and documentation and were reviewed by the authors.
