/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

/// Computes a safe Material Design 3 progress indicator value in `[0.0, 1.0]`.
///
/// Returns `null` (indeterminate state) whenever [min] or [max] is missing,
/// non-finite, or [max] is non-positive, preventing `NaN` and `Infinity`
/// division-by-zero errors when downloads start.
double? safeDownloadProgress(num? min, num? max) {
  if (min == null || max == null) {
    return null;
  }
  final minValue = min.toDouble();
  final maxValue = max.toDouble();
  if (!minValue.isFinite || !maxValue.isFinite || maxValue <= 0) {
    return null;
  }
  final ratio = minValue / maxValue;
  if (!ratio.isFinite) {
    return null;
  }
  return ratio.clamp(0.0, 1.0).toDouble();
}
