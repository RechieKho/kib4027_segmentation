# Method 1 (Role B): Semi-automatic Chan–Vese bladder segmentation

KIB4027 Group 3 — *Performance Evaluation of Bladder Segmentation Techniques in Pelvic MRI*.

This folder contains **Method 1**, a semi-automatic Chan–Vese active contour method for segmenting the urinary bladder in 3-D pelvic MRI. It follows the shared project conventions described in the [group README](../README.md). The method processes the same **49 test cases** used for group evaluation.

**Requirements:** MATLAB R2022b or later and the Image Processing Toolbox.

## Quick start

1. Follow the [group README](../README.md) to set up the repository and download the MRI dataset using Git LFS.
2. Open the repository's main folder in MATLAB.
3. Run:

   ```matlab
   run('method1/run_method1.m')
   ```

4. If a case has no saved initialisation, select a starting slice, draw a rectangular region of interest (ROI), and draw a contour inside the bladder. Double-click to finish each drawing.
5. The script saves each predicted mask to `results/masks/method1/<caseId>_pred.nii`. Cases with existing prediction files are skipped.

## Files

| File | Purpose |
|---|---|
| `run_method1.m` | Runs Method 1 for the shared test cases and saves the predicted masks. |
| `segmentBladderMethod1.m` | Implements preprocessing, manual initialisation, Chan–Vese segmentation, slice propagation and cleanup. |
| `validateMethod1.m` | Checks the saved masks for existence, readable NIfTI data, correct dimensions, binary values and nonempty predictions. |
| `visualizeMethod1.m` | Shows original MRI and ground-truth/prediction overlays for the best, median and worst cases using the preliminary evaluation CSV. |
| `README.md` | Method 1 instructions and description. |

## Method

| Stage | Implementation |
|---|---|
| Preprocessing | Apply `intensityWindow` intensity normalisation to `[0,1]`, followed by 3-D Gaussian smoothing (`smoothSigma = 1`). |
| Manual initialisation | Select a starting MRI slice, draw a rectangular ROI and an initial contour inside the bladder; save the inputs for later reuse. |
| Initial segmentation | Run MATLAB's `activecontour` with the `'Chan-Vese'` option for 200 iterations within the ROI. |
| Slice propagation | Use the accepted mask from one slice to initialise the adjacent slice in both directions. |
| Cleanup and stopping | Retain the connected component with the greatest overlap with the previous mask; stop propagation if the segmentation is empty or the area ratio falls outside `0.3–2.0`. |
| Output | Return a 3-D logical bladder mask matching the original MRI array dimensions. |

### Parameters

| Parameter | Value |
|---|---|
| `smoothSigma` | `1` |
| `iterations` | `200` |
| `minAreaRatio` | `0.3` |
| `maxAreaRatio` | `2.0` |
| `roiPadding` | `0` pixels |
| `initializationMode` | `auto` (reuse saved inputs, otherwise ask for manual initialisation) |

The segmentation algorithm uses the MRI and manually selected inputs. **It does not use ground-truth annotations for segmentation.** Ground truth is used only to assess performance.

## Outputs

| Location | Contents |
|---|---|
| `results/masks/method1/` | Predicted 3-D bladder masks, one NIfTI file per case. |
| `results/initializations/method1/` | Saved starting slices, ROI positions and initial masks for reproducibility. |
| `results/tables/method1_validation.csv` | Technical validation status of predicted masks. |
| `results/tables/method1_preliminary_evaluation.csv` | Preliminary per-case Dice, IoU and voxel counts. |

### Results summary

The preliminary evaluation of 49 cases produced:

| Metric | Result |
|---|---:|
| Valid predicted masks | 49 / 49 |
| Mean Dice | 0.8236 |
| Median Dice | 0.8593 |
| Mean IoU | 0.7143 |
| Median IoU | 0.7532 |
| Highest Dice | 0.9598 (case `002008`) |
| Lowest Dice | 0.3271 (case `001002`) |

Performance varies across MRI cases. In particular, segmentation errors may accumulate as the contour propagates between slices, and a fixed ROI may limit or distort the segmented region. These results are preliminary Method 1 checks; Role D performs the final comparison using the group's shared evaluation workflow.

## Validation and visualisation

From the repository's main folder, run:

```matlab
run('method1/validateMethod1.m')
run('method1/visualizeMethod1.m')
```

`visualizeMethod1.m` requires `results/tables/method1_preliminary_evaluation.csv`. When reading this CSV, the `caseId` column must be imported as text so leading zeros are preserved.

## Notes for teammates

- Method 1 uses the shared `projectConfig`, `readTestCases`, `loadCase` and `savePredictedMask` functions. Do not change the shared case list or MRI array orientation.
- The **49 saved initialisations** allow Method 1 to run again without redrawing the manual inputs.
- The group repository ignores `results/masks/`, so predicted NIfTI files are **not included in normal Git commits**. Obtain them separately or regenerate them with `run_method1.m` before running the group evaluation.
- The final Method 1 versus Method 2 comparison is performed by Role D using the same cases and ground-truth masks.
